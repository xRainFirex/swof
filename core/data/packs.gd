class_name Packs
extends RefCounted
## User data packs: sparse JSON patches in user://packs/ that rename and
## recolour the world. A pack never changes structure (league sizes, splits,
## play-offs), only what things are called and what they look like, so any
## pack works with any version of the world data. Ids a pack doesn't know are
## ignored; anything it leaves out keeps the built-in value.
##
## A pack file:
##   {"pack": "My Names",
##    "clubs":   {"<club id>": {name?, short?, stadium?, capacity?, kit1?, kit2?, away1?, away2?}},
##    "leagues": {"<league id>": {name?, short?, po_venue?}},
##    "cups":    {"<cup id>": {name?, short?, venue?}},     (Scotland's are LC and SC)
##    "euro":    {"UCL"|"UEL"|"UECL": {name?, short?, finals? [[venue, capacity], ...]}},
##    "cont":    {"SACL"|"SAC"|"NACC"|"ASCC"|"CAFCL"|"ICC": {name?, short?, venues? [[venue, capacity], ...]}},
##    "intl":    {"EURO"|"COPA"|"AFCON"|"ASIA"|"GOLD"|"OFC"|"WC": {name?, short?, venues? [[venue, capacity], ...]}},
##    "players": {"<club id>": [{last, pos, first?, rating?, age?, nat?, shirt?}, ...]}}
## Club ids are the abbreviation in Scotland and "<country>_<abbr>" elsewhere
## (World._club_def). Files load in name order; later files win (a club's
## player list is replaced whole, not merged).
##
## Club names, kits, stadiums and players are copied into the save when a
## career starts, so installing or removing a pack never changes an existing
## career's clubs. Players a pack lists replace generated ones; anything a
## player entry leaves out is generated at the club's usual level
## (PlayerGenerator.add_pack_players).
## Competitions are rebuilt each season, so their names follow the installed
## packs from the next season.

const DIR := "user://packs/"
const SECTIONS := ["clubs", "leagues", "cups", "euro", "cont", "intl", "players"]
## Sections whose entries may carry a venue list (finals for Europe, venues for the rest).
const VENUE_LIST := {"euro": "finals", "cont": "venues", "intl": "venues"}
const CLUB_TEXT := ["name", "short", "stadium"]
const CLUB_KIT := ["kit1", "kit2", "away1", "away2"]
const COMP_TEXT := ["name", "short", "venue", "po_venue"]
const MAX_TEXT := 40

## Off in the tests, so installed packs can't change their expectations.
static var enabled := true
static var _merged = null
## The folder's signature when _merged was built (see refresh).
static var _seen := ""


## Merged patch of every installed pack: {section: {id: {field: value}}}.
static func merged() -> Dictionary:
	if not enabled:
		return {}
	if _merged == null:
		_seen = _signature()
		_merged = {}
		for s in SECTIONS:
			_merged[s] = {}
		for file in installed():
			var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + file))
			if typeof(d) == TYPE_DICTIONARY:
				_merge(_merged, clean(d))
	return _merged


static func club(id: String) -> Dictionary:
	return merged().get("clubs", {}).get(id, {})


static func league(id: String) -> Dictionary:
	return merged().get("leagues", {}).get(id, {})


static func cup(id: String) -> Dictionary:
	return merged().get("cups", {}).get(id, {})


static func euro(id: String) -> Dictionary:
	return merged().get("euro", {}).get(id, {})


## The other continents' club cups (Continental.INFO ids).
static func cont(id: String) -> Dictionary:
	return merged().get("cont", {}).get(id, {})


## National-team tournaments (IntlComps.DEF keys).
static func intl(id: String) -> Dictionary:
	return merged().get("intl", {}).get(id, {})


## {club id: [player entries]} from every installed pack.
static func players() -> Dictionary:
	return merged().get("players", {})


## Pack file names, in load order.
static func installed() -> Array:
	var out := []
	var dir := DirAccess.open(DIR)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.get_extension() == "json":
			out.append(f)
	out.sort()
	return out


## Display name of an installed pack file.
static func title(file: String) -> String:
	var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + file))
	return str(d.get("pack", file.get_basename())) if typeof(d) == TYPE_DICTIONARY else file.get_basename()


## Validates pack text and installs it. Returns "" on success, else the problem.
static func install(text: String) -> String:
	var d = JSON.parse_string(text.strip_edges())
	if typeof(d) != TYPE_DICTIONARY:
		return "NOT A VALID PACK (EXPECTED JSON)"
	var c := clean(d)
	var n := 0
	for s in SECTIONS:
		n += c[s].size()
	if n == 0:
		return "THE PACK CHANGES NOTHING"
	var name := str(d.get("pack", "pack")).strip_edges()
	c["pack"] = name.left(MAX_TEXT) if name != "" else "pack"
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR + _file_name(c["pack"]), FileAccess.WRITE)
	if f == null:
		return "COULD NOT SAVE THE PACK"
	f.store_string(JSON.stringify(c, " "))
	f.close()
	reload()
	return ""


static func remove(file: String) -> void:
	DirAccess.remove_absolute(DIR + file)
	reload()


## Packs dropped into (or deleted from) the folder while the game runs: reload
## when the folder has changed since the patch was merged. Called on the main
## thread when the packs screen opens and before a new career is built.
static func refresh() -> void:
	if _merged != null and _signature() != _seen:
		reload()


## The installed files and when each was last written.
static func _signature() -> String:
	var parts := []
	for f in installed():
		parts.append("%s@%d" % [f, FileAccess.get_modified_time(DIR + f)])
	return "|".join(parts)


## Forget the merged patch and the world data built from it.
static func reload() -> void:
	_merged = null
	World.reload()


## Only the known sections and fields, with the right types; everything else dropped.
static func clean(d: Dictionary) -> Dictionary:
	var out := {}
	for s in SECTIONS:
		out[s] = {}
		var sec = d.get(s, {})
		if typeof(sec) != TYPE_DICTIONARY:
			continue
		for id in sec:
			var e = sec[id]
			if s == "players":
				var squad := _clean_squad(e)
				if not squad.is_empty():
					out[s][str(id)] = squad
				continue
			if typeof(e) != TYPE_DICTIONARY:
				continue
			var ce := _clean_club(e) if s == "clubs" else _clean_comp(e, VENUE_LIST.get(s, ""))
			if not ce.is_empty():
				out[s][str(id)] = ce
	return out


## A club's player list: entries need a surname and a known position; at most
## a full squad.
static func _clean_squad(list) -> Array:
	var out := []
	if typeof(list) != TYPE_ARRAY:
		return out
	for e in list:
		if out.size() >= PlayerGenerator.SQUAD_SIZE:
			break
		if typeof(e) != TYPE_DICTIONARY or _text(e.get("last")) == "" or not Positions.ALL.has(str(e.get("pos", "")).to_upper()):
			continue
		var p := {"last": _text(e["last"]), "pos": str(e["pos"]).to_upper()}
		if _text(e.get("first")) != "":
			p["first"] = _text(e["first"])
		if typeof(e.get("rating")) in [TYPE_INT, TYPE_FLOAT]:
			p["rating"] = clampf(snappedf(float(e["rating"]), 0.1), PlayerGenerator.MIN_RATING, PlayerGenerator.MAX_RATING)
		if typeof(e.get("age")) in [TYPE_INT, TYPE_FLOAT]:
			p["age"] = clampi(int(e["age"]), 15, 45)
		if typeof(e.get("shirt")) in [TYPE_INT, TYPE_FLOAT]:
			p["shirt"] = clampi(int(e["shirt"]), 1, 99)
		var nat := _text(e.get("nat")).to_upper()
		if nat.length() == 3:
			p["nat"] = nat
		out.append(p)
	return out


static func _clean_club(e: Dictionary) -> Dictionary:
	var out := {}
	for k in CLUB_TEXT:
		if e.has(k) and _text(e[k]) != "":
			out[k] = _text(e[k])
	for k in CLUB_KIT:
		if e.has(k) and typeof(e[k]) == TYPE_STRING and Color.html_is_valid(e[k]):
			out[k] = Color(e[k]).to_html(false)
	if e.has("capacity") and typeof(e["capacity"]) in [TYPE_INT, TYPE_FLOAT]:
		out["capacity"] = clampi(int(e["capacity"]), 100, 150000)
	return out


## `venue_key`: the field holding a list of [venue, capacity] ("" for none).
static func _clean_comp(e: Dictionary, venue_key: String) -> Dictionary:
	var out := {}
	for k in COMP_TEXT:
		if e.has(k) and _text(e[k]) != "":
			out[k] = _text(e[k])
	if venue_key != "" and typeof(e.get(venue_key)) == TYPE_ARRAY:
		var venues := []
		for v in e[venue_key]:
			if typeof(v) == TYPE_ARRAY and v.size() >= 2 and _text(v[0]) != "" and typeof(v[1]) in [TYPE_INT, TYPE_FLOAT]:
				venues.append([_text(v[0]), clampi(int(v[1]), 1000, 150000)])
		if not venues.is_empty():
			out[venue_key] = venues
	return out


static func _text(v) -> String:
	return str(v).strip_edges().left(MAX_TEXT) if typeof(v) == TYPE_STRING else ""


static func _merge(into: Dictionary, patch: Dictionary) -> void:
	for s in SECTIONS:
		for id in patch[s]:
			if s == "players":
				into[s][id] = patch[s][id]
				continue
			if not into[s].has(id):
				into[s][id] = {}
			into[s][id].merge(patch[s][id], true)


static func _file_name(pack: String) -> String:
	var out := ""
	for ch in pack.to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	return out.left(32) + ".json"


## A full pack of the built-in names, kits and stadiums (packs ignored): the
## starting point for writing one.
static func template(pack_name: String = "Template") -> Dictionary:
	var was := enabled
	enabled = false
	World.reload()
	var out := {"pack": pack_name, "clubs": {}, "leagues": {}, "cups": {}, "euro": {}, "cont": {}, "intl": {}, "players": {}}
	for l in World.leagues():
		var le := {"name": l["name"], "short": l["short"]}
		if l.has("po_venue"):
			le["po_venue"] = l["po_venue"]
		out["leagues"][l["id"]] = le
		for d in l["defs"]:
			var c := {"name": d["name"], "short": d["short"], "stadium": d["stadium"], "capacity": d["capacity"], "kit1": d["kit1"], "kit2": d["kit2"]}
			if d.has("away1"):
				c["away1"] = d["away1"]
				c["away2"] = d["away2"]
			out["clubs"][d["id"]] = c
	for country in World.countries():
		for cup in country["cups"]:
			out["cups"][cup["id"]] = {"name": cup["name"], "short": cup.get("short", cup["name"]), "venue": cup.get("venue", "")}
	for id in Cups.BUILT_IN:
		out["cups"][id] = Cups.BUILT_IN[id].duplicate()
	for id in Europe.IDS:
		out["euro"][id] = {"name": Europe.INFO[id]["name"], "short": Europe.INFO[id]["short"], "finals": Europe.INFO[id]["finals"].duplicate(true)}
	for id in Continental.IDS:
		out["cont"][id] = {"name": Continental.INFO[id]["name"], "short": Continental.INFO[id]["short"], "venues": Continental.INFO[id]["venues"].duplicate(true)}
	for id in IntlComps.ORDER:
		out["intl"][id] = {"name": IntlComps.DEF[id]["name"], "short": IntlComps.DEF[id]["short"], "venues": IntlComps.DEF[id]["venues"].duplicate(true)}
	enabled = was
	World.reload()
	return out
