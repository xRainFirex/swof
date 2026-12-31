class_name CloudScreen
extends Screen
## CLOUD SAVES (from the save slots screen): upload a slot to the cloud, or
## download one, through the cloud save Worker (CloudSave). The cloud code
## links devices: enter one device's code on another to reach the same saves.
## Replacing anything asks first. The career being played can't be replaced
## from inside the game (go to the main menu first).
## params: back + back_params (the saves screen to return to), in_game

var http: HTTPRequest
var status: Label
var code_label: Label
var code_edit: LineEdit
var slots_box: VBoxContainer
## Slot -> {meta, uploaded, size} for what's in the cloud; null until fetched.
var cloud = null
var busy := false
## [slot, "up" / "down"] waiting for a second press.
var asking := []
## The request in flight: ["list"] / ["up", slot] / ["down", slot].
var job := []


func _ready() -> void:
	var root := make_root(4, 3)
	bar(root, "CLOUD SAVES", Pal.TITLE, Pal.TITLE_TEXT, 16)
	var list := scroll_list(root, 3)
	if not CloudSave.ready():
		label(list, "CLOUD SAVES AREN'T SET UP IN THIS VERSION YET.", Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
		btn(root, "BACK", Pal.RED, _back, 24)
		return
	bar(list, "YOUR CLOUD CODE", Pal.BLUE, Color.WHITE, 12, true)
	code_label = label(list, "", Pal.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	code_label.add_theme_font_size_override("font_size", 16)
	label(list, "KEEP IT SAFE - IT'S THE KEY TO YOUR CLOUD SAVES. TO REACH THEM ON ANOTHER PHONE OR PC, ENTER THIS CODE THERE.", Pal.DIM)
	var r := hrow(list, 3)
	code_edit = LineEdit.new()
	code_edit.placeholder_text = "CODE FROM ANOTHER DEVICE"
	code_edit.max_length = 24
	code_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_edit.custom_minimum_size = Vector2(0, Ui.h(20))
	code_edit.add_theme_color_override("font_color", Color.WHITE)
	code_edit.text_submitted.connect(func(_t): _use_code())
	r.add_child(code_edit)
	btn(r, "USE CODE", Pal.PURPLE, _use_code, 20).custom_minimum_size.x = 90
	status = label(list, "", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	slots_box = VBoxContainer.new()
	slots_box.add_theme_constant_override("separation", 3)
	list.add_child(slots_box)
	var foot := hrow(root, 3)
	expand(btn(foot, "BACK", Pal.RED, _back, 24))
	expand(btn(foot, "REFRESH", Pal.BLUE, _refresh, 24))
	http = HTTPRequest.new()
	http.timeout = 60.0
	http.request_completed.connect(_done)
	add_child(http)
	_show_code()
	_render()
	_refresh()


func _show_code() -> void:
	code_label.text = CloudSave.pretty(CloudSave.code())


func _use_code() -> void:
	if job.size() > 1 and busy:
		return  # An upload or download is going: let it finish.
	if not CloudSave.set_code(code_edit.text):
		_say("THAT ISN'T A CLOUD CODE - IT'S 16 LETTERS AND NUMBERS", Pal.RED)
		return
	# A check of the old code still going: drop it.
	if busy:
		http.cancel_request()
		busy = false
	cloud = null
	code_edit.text = ""
	_show_code()
	_say("CODE CHANGED - THESE ARE THAT CODE'S SAVES", Pal.LIME)
	_refresh()


func _say(t: String, col: Color = Pal.DIM) -> void:
	status.text = t
	status.add_theme_color_override("font_color", col)


# --- the slots ---------------------------------------------------------------------

## Two lists: what's in the cloud for this code (each downloadable into any
## slot), then this device's saves (each uploadable).
func _render() -> void:
	clear(slots_box)
	bar(slots_box, "IN THE CLOUD", Pal.BLUE, Color.WHITE, 12, true)
	if cloud == null:
		label(slots_box, "CHECKING..." if busy else "COULDN'T CHECK - PRESS REFRESH", Pal.DIM)
	elif (cloud as Dictionary).is_empty():
		label(slots_box, "NOTHING UPLOADED WITH THIS CODE YET", Pal.DIM)
	else:
		var keys: Array = (cloud as Dictionary).keys()
		keys.sort()
		for cs in keys:
			var there: Dictionary = cloud[cs]
			label(slots_box, _describe(there.get("meta", {})), Pal.CYAN.lightened(0.3))
			var r := hrow(slots_box, 2)
			var lbl := label(r, "DOWNLOAD TO SLOT", Pal.DIM)
			lbl.custom_minimum_size.x = 96 if Ui.phone else 130
			for t in SaveManager.SLOTS:
				var taken := not SaveManager.read_meta(t).is_empty()
				var sure := asking == [cs, "down", t]
				var b := expand(btn(r, "SURE?" if sure else str(t + 1), Pal.RED if sure else (Pal.AMBER if taken else Pal.GREEN), _download.bind(cs, t), 18)) as SwosButton
				b.disabled = busy or _playing(t)
			spacer(slots_box, 3)
		label(slots_box, "GREEN SLOTS ARE EMPTY ON THIS DEVICE; AMBER ONES HAVE A CAREER, WHICH THE DOWNLOAD REPLACES (IT ASKS FIRST).", Pal.DIM)
	spacer(slots_box, 4)
	bar(slots_box, "ON THIS DEVICE", Pal.BLUE, Color.WHITE, 12, true)
	var any := false
	for s in SaveManager.SLOTS:
		var here := SaveManager.read_meta(s)
		if here.is_empty():
			continue
		any = true
		label(slots_box, "SLOT %d: %s" % [s + 1, _describe(here)], Color.WHITE)
		var r := hrow(slots_box, 3)
		var sure := asking == [s, "up"]
		var up := expand(btn(r, "SURE? REPLACE CLOUD SLOT %d" % (s + 1) if sure else "UPLOAD", Pal.RED if sure else Pal.GREEN, _upload.bind(s), 18)) as SwosButton
		up.disabled = busy or here.get("old", false) or cloud == null
	if not any:
		label(slots_box, "NO SAVES ON THIS DEVICE", Pal.DIM)
	if params.get("in_game", false):
		label(slots_box, "THE CAREER YOU'RE PLAYING CAN'T BE REPLACED FROM INSIDE IT - DOWNLOAD OVER IT FROM LOAD CAREER ON THE MAIN MENU.", Pal.DIM)


## "RANGERS - GARY  2031/32 12 MAR  (SAVED 2026-10-15 19:32)"
func _describe(m: Dictionary) -> String:
	if m.is_empty():
		return "EMPTY"
	if m.get("old", false):
		return "AN OLDER VERSION'S SAVE"
	var season := int(m.get("season", 0))
	var t := "%s  %d/%02d" % [str(m.get("club", "")).to_upper(), season, (season + 1) % 100]
	if m.has("date"):
		t += " " + DateUtil.format_short(int(m["date"]))
	var saved := str(m.get("saved", ""))
	if saved != "":
		t += "  (SAVED %s)" % saved.replace("T", " ").left(16)
	return t


## The career in play lives in this slot (it would save straight over a download).
func _playing(s: int) -> bool:
	return params.get("in_game", false) and GameState.has_career() and GameState.slot == s


func _upload(s: int) -> void:
	if busy:
		return
	var there: Dictionary = (cloud as Dictionary).get(s, {})
	if not there.is_empty() and asking != [s, "up"]:
		asking = [s, "up"]
		_say("CLOUD SLOT %d HAS %s - PRESS AGAIN TO REPLACE IT%s" % [s + 1, str(there.get("meta", {}).get("club", "A SAVE")).to_upper(), " (IT'S NEWER!)" if _newer(there.get("meta", {}), SaveManager.read_meta(s)) else ""], Pal.AMBER)
		_render()
		return
	asking = []
	# The career in play: save it first, so the cloud gets today.
	if _playing(s):
		GameState.save(s)
	SaveManager.wait()
	var bytes := FileAccess.get_file_as_bytes(SaveManager.slot_path(s))
	if bytes.is_empty():
		_say("COULDN'T READ THAT SAVE", Pal.RED)
		return
	_start(["up", s], "UPLOADING SLOT %d (%.1f MB)..." % [s + 1, bytes.size() / 1048576.0])
	var err := http.request_raw(CloudSave.slot_url(s), CloudSave.headers([CloudSave.meta_header(SaveManager.read_meta(s)),"Content-Type: application/octet-stream"]), HTTPClient.METHOD_PUT, bytes)
	if err != OK:
		_fail("COULDN'T UPLOAD - CHECK YOUR CONNECTION")


## Cloud slot `cs` into this device's slot `s`.
func _download(cs: int, s: int) -> void:
	if busy:
		return
	var here := SaveManager.read_meta(s)
	if not here.is_empty() and asking != [cs, "down", s]:
		asking = [cs, "down", s]
		var there: Dictionary = (cloud as Dictionary).get(cs, {})
		_say("THAT REPLACES %s IN SLOT %d ON THIS DEVICE - PRESS SURE? TO GO AHEAD%s" % [str(here.get("club", "A CAREER")).to_upper(), s + 1, " (IT'S NEWER!)" if _newer(here, there.get("meta", {})) else ""], Pal.AMBER)
		_render()
		return
	asking = []
	_start(["down", s], "DOWNLOADING INTO SLOT %d..." % (s + 1))
	var err := http.request(CloudSave.slot_url(cs), CloudSave.headers())
	if err != OK:
		_fail("COULDN'T DOWNLOAD - CHECK YOUR CONNECTION")


## a was saved after b (the meta's "saved" times; each device's own clock).
func _newer(a: Dictionary, b: Dictionary) -> bool:
	return str(a.get("saved", "")) > str(b.get("saved", "")) and str(b.get("saved", "")) != ""


func _refresh() -> void:
	if busy or http == null:
		return
	asking = []
	_start(["list"], "CHECKING THE CLOUD...")
	var err := http.request(CloudSave.list_url(), CloudSave.headers())
	if err != OK:
		_fail("COULDN'T REACH THE CLOUD - CHECK YOUR CONNECTION")


func _start(what: Array, text: String) -> void:
	job = what
	busy = true
	_say(text)
	_render()


func _fail(text: String) -> void:
	busy = false
	_say(text, Pal.RED)
	_render()


func _done(result: int, code: int, response_headers: PackedStringArray, body: PackedByteArray) -> void:
	busy = false
	if result != HTTPRequest.RESULT_SUCCESS:
		_fail("NO CONNECTION - TRY AGAIN LATER")
		return
	if code != 200:
		var why := ""
		var j = JSON.parse_string(body.get_string_from_utf8())
		if typeof(j) == TYPE_DICTIONARY:
			why = str(j.get("error", "")).to_upper()
		_fail("THE CLOUD SAID NO (%d)%s" % [code, " - " + why if why != "" else ""])
		return
	match job[0]:
		"list":
			var j = JSON.parse_string(body.get_string_from_utf8())
			cloud = {}
			if typeof(j) == TYPE_DICTIONARY:
				for e in j.get("slots", []):
					cloud[int(e["slot"])] = {"meta": CloudSave.decode_meta(str(e.get("meta", ""))), "uploaded": str(e.get("uploaded", "")), "size": int(e.get("size", 0))}
			_say("UP TO DATE" if not cloud.is_empty() else "NOTHING IN THE CLOUD FOR THIS CODE YET", Pal.DIM)
			_render()
		"up":
			_say("SLOT %d UPLOADED" % (int(job[1]) + 1), Pal.LIME)
			_refresh()
		"down":
			var s: int = job[1]
			var err := SaveManager.install(s, body, CloudSave.meta_from(response_headers))
			if err != "":
				_fail(err)
				return
			# A career in memory from that slot is out of date now.
			if GameState.has_career() and GameState.slot == s:
				GameState.career = null
			_say(("SLOT %d DOWNLOADED - LOAD IT FROM THE MAIN MENU" if params.get("in_game", false) else "SLOT %d DOWNLOADED - PRESS BACK AND LOAD IT") % (s + 1), Pal.LIME)
			_render()


func _back() -> void:
	Router.goto("saves", params.get("back_params", {}))
