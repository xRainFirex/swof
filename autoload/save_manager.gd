extends Node
## Save slots under user://saves: a small meta file (club, manager, date) for the menus
## and the career itself as Zstandard-compressed JSON (MAGIC). Writes go to a temp file
## first and are then moved into place so a crash mid-write can't corrupt the
## previous save. Saves from before the world update (plain slot_N.json,
## version 2) can't be loaded: the menu says so.

const DIR := "user://saves"
## Save slots 0..SLOTS-1 (shown as 1..SLOTS).
const SLOTS := 5
const LAST := "user://saves/last.cfg"


func slot_path(slot: int) -> String:
	return "%s/slot_%d.sav" % [DIR, slot]


func meta_path(slot: int) -> String:
	return "%s/slot_%d.meta.json" % [DIR, slot]


func old_path(slot: int) -> String:
	return "%s/slot_%d.json" % [DIR, slot]


func has_save(slot: int = 0) -> bool:
	return FileAccess.file_exists(slot_path(slot)) or FileAccess.file_exists(old_path(slot))


## The background save in progress (WorkerThreadPool task id), or -1.
var _task := -1


func save_career(c: CareerState, slot: int = 0) -> bool:
	wait()
	set_last(slot)
	return _write(_snapshot(c), slot)


## save_career for a worker thread that has the career to itself (the
## loading screen): the caller has already wait()ed on the main thread.
func write_now(c: CareerState, slot: int) -> bool:
	set_last(slot)
	return _write(_snapshot(c), slot)


## The slot saved or loaded most recently (CONTINUE CAREER), or -1.
func last_slot() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(LAST) == OK:
		var s := int(cfg.get_value("saves", "last", -1))
		if s >= 0 and has_save(s):
			return s
	# No record (older installs): the newest save there is.
	var best := -1
	var when := ""
	for s in SLOTS:
		var m := read_meta(s)
		if not m.is_empty() and (best < 0 or str(m.get("saved", "")) > when):
			best = s
			when = str(m.get("saved", ""))
	return best


func set_last(slot: int) -> void:
	if slot < 0 or slot >= SLOTS:
		return  # The tests' scratch slot.
	DirAccess.make_dir_recursive_absolute(DIR)
	var cfg := ConfigFile.new()
	cfg.set_value("saves", "last", slot)
	cfg.save(LAST)


## The first slot with nothing in it, or -1.
func free_slot() -> int:
	for s in SLOTS:
		if not has_save(s):
			return s
	return -1


## Save without holding up the screen: the career is copied now (about a
## fifth of the work) and encoded and written on a worker thread. Saves run
## one at a time; loads and blocking saves wait for it.
func save_career_async(c: CareerState, slot: int = 0) -> void:
	var snap := _snapshot(c)
	wait()
	set_last(slot)
	_task = WorkerThreadPool.add_task(_write.bind(snap, slot), false, "save")


## Block until a background save has finished.
func wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _snapshot(c: CareerState) -> Dictionary:
	var club := c.club(c.user_club)
	var meta := {
		"version": CareerState.VERSION,
		"saved": Time.get_datetime_string_from_system(),
		"club": club.name if club else "",
		"manager": str(c.manager.get("name", "")),
		"league": World.league_name(club.league) if club else "",
		"unemployed": not Jobs.managing(c),
		"season": c.season,
		"date": c.date,
	}
	# to_dict copies most things; copy the parts it shares by reference too, so
	# the game can carry on changing the career while this is written.
	var d := c.to_dict()
	# (Player.to_dict already builds fresh stats and history.)
	for k in ["reports", "news", "lc_byes", "history", "manager", "tr", "eu", "intl"]:
		d[k] = d[k].duplicate(true)
	return {"meta": meta, "career": d}


## Save files: MAGIC, then chunks of [raw size u32][packed size u32][zstd
## bytes], each about CHUNK of JSON. Godot's own compressed files work in 4 KB
## blocks, which made saves half as big again; saves from before (no MAGIC)
## still load.
const MAGIC := "SWF1"


## Gathers the JSON text and writes it out a compressed chunk at a time.
class ChunkWriter:
	const CHUNK := 1 << 20
	var f: FileAccess
	var buf := PackedByteArray()

	func _init(file: FileAccess) -> void:
		f = file

	func store_string(s: String) -> void:
		buf.append_array(s.to_utf8_buffer())
		if buf.size() >= CHUNK:
			flush()

	func flush() -> void:
		if buf.is_empty():
			return
		var z := buf.compress(FileAccess.COMPRESSION_ZSTD)
		f.store_32(buf.size())
		f.store_32(z.size())
		f.store_buffer(z)
		buf = PackedByteArray()


## The save's JSON text, from either format; "" if it can't be read.
func _read_text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	if f.get_buffer(4).get_string_from_ascii() != MAGIC:
		f.close()
		var old := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if old == null:
			return ""
		var t := old.get_as_text()
		old.close()
		return t
	var all := PackedByteArray()
	while f.get_position() < f.get_length():
		var raw := f.get_32()
		var n := f.get_32()
		var z := f.get_buffer(n)
		if z.size() != n:
			f.close()
			return ""
		all.append_array(z.decompress(raw, FileAccess.COMPRESSION_ZSTD))
	f.close()
	return all.get_string_from_utf8()


## Write a value as JSON a piece at a time: dictionaries key by key and big
## arrays (players, fixtures, clubs) element by element. Turning the whole
## career into one string at once needs several times the save's size in
## memory (Godot strings are 4 bytes a character), enough to get the app
## killed on a phone in a long career.
func _store_json(f: ChunkWriter, v: Variant) -> void:
	if v is Dictionary:
		f.store_string("{")
		var first := true
		for k in v:
			if not first:
				f.store_string(",")
			first = false
			f.store_string(JSON.stringify(str(k)) + ":")
			_store_json(f, v[k])
		f.store_string("}")
	elif v is Array and (v as Array).size() > 64:
		f.store_string("[")
		for i in (v as Array).size():
			if i > 0:
				f.store_string(",")
			f.store_string(JSON.stringify(v[i]))
		f.store_string("]")
	else:
		f.store_string(JSON.stringify(v))


func _write(snap: Dictionary, slot: int) -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
	var meta: Dictionary = snap["meta"]
	var d := DirAccess.open(DIR)
	var final_name := slot_path(slot).get_file()
	var tmp_name := final_name + ".tmp"
	var f := FileAccess.open(DIR + "/" + tmp_name, FileAccess.WRITE)
	if f == null:
		push_error("Could not write save: %s" % FileAccess.get_open_error())
		return false
	f.store_buffer(MAGIC.to_ascii_buffer())
	var w := ChunkWriter.new(f)
	_store_json(w, snap)
	w.flush()
	f.close()
	if d.file_exists(final_name):
		d.remove(final_name)
	if d.rename(tmp_name, final_name) != OK:
		return false
	var m := FileAccess.open(meta_path(slot), FileAccess.WRITE)
	if m != null:
		m.store_string(JSON.stringify(meta))
		m.close()
	if d.file_exists(old_path(slot).get_file()):
		d.remove(old_path(slot).get_file())
	return true


func load_career(slot: int = 0) -> CareerState:
	wait()
	if not FileAccess.file_exists(slot_path(slot)):
		return null
	var data = JSON.parse_string(_read_text(slot_path(slot)))
	if typeof(data) != TYPE_DICTIONARY or not data.has("career"):
		push_error("Save slot %d is corrupt" % slot)
		return null
	if int(data.get("meta", {}).get("version", 1)) < CareerState.VERSION:
		return null
	return CareerState.from_dict(data["career"])


## {club, season, date, version}; "old": true for a save this version can't load.
func read_meta(slot: int = 0) -> Dictionary:
	wait()
	if FileAccess.file_exists(meta_path(slot)) and FileAccess.file_exists(slot_path(slot)):
		var m = JSON.parse_string(FileAccess.get_file_as_string(meta_path(slot)))
		if typeof(m) == TYPE_DICTIONARY:
			if int(m.get("version", 1)) < CareerState.VERSION:
				m["old"] = true
			return m
	if FileAccess.file_exists(old_path(slot)):
		var data = JSON.parse_string(FileAccess.get_file_as_string(old_path(slot)))
		var m: Dictionary = data.get("meta", {}) if typeof(data) == TYPE_DICTIONARY else {}
		m["old"] = true
		return m
	return {}


## Put a save file from elsewhere (the cloud) into a slot: checked, written
## to a temp file and moved into place like any save. Returns "" or why not.
func install(slot: int, bytes: PackedByteArray, meta: Dictionary) -> String:
	wait()
	if bytes.size() < 8 or bytes.slice(0, 4).get_string_from_ascii() != MAGIC:
		return "THAT ISN'T A SAVE FILE"
	var v := int(meta.get("version", 0))
	if v < CareerState.VERSION:
		return "A SAVE FROM AN OLDER VERSION - IT CAN'T BE LOADED"
	if v > CareerState.VERSION:
		return "A SAVE FROM A NEWER VERSION - UPDATE THE GAME FIRST"
	DirAccess.make_dir_recursive_absolute(DIR)
	var tmp := slot_path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "COULDN'T WRITE THE SAVE"
	f.store_buffer(bytes)
	f.close()
	var d := DirAccess.open(DIR)
	var final_name := slot_path(slot).get_file()
	if d.file_exists(final_name):
		d.remove(final_name)
	if d.rename(tmp.get_file(), final_name) != OK:
		return "COULDN'T WRITE THE SAVE"
	var m := FileAccess.open(meta_path(slot), FileAccess.WRITE)
	if m != null:
		m.store_string(JSON.stringify(meta))
		m.close()
	if d.file_exists(old_path(slot).get_file()):
		d.remove(old_path(slot).get_file())
	return ""


func delete_save(slot: int = 0) -> void:
	wait()
	for p in [slot_path(slot), meta_path(slot), old_path(slot)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
