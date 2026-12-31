class_name SavesScreen
extends Screen
## The save slots (SaveManager.SLOTS). params:
##   mode    - "load" (main menu: pick a career to carry on, or delete one),
##             "new" (main menu: pick the slot a new career goes in) or
##             "save" (in game: save to this career's slot or another one)
##   back    - screen to return to in "save" mode
##   confirm - slot waiting for a second tap to replace / delete
##   what    - "replace" or "delete"

var mode: String


func _ready() -> void:
	mode = params.get("mode", "load")
	var root := make_root(4, 3)
	var titles := {"load": "LOAD CAREER", "new": "NEW CAREER - CHOOSE A SLOT", "save": "SAVE GAME"}
	bar(root, titles[mode], Pal.TITLE, Pal.TITLE_TEXT, 16)
	var list := scroll_list(root, 3)
	for s in SaveManager.SLOTS:
		_slot(list, s)
	var help := {
		"load": "TAP LOAD TO CARRY ON A CAREER. DELETE ASKS TWICE.",
		"new": "THE NEW CAREER SAVES HERE. REPLACING A CAREER ASKS TWICE.",
		"save": "YOUR CAREER SAVES TO ITS OWN SLOT AFTER EVERY MATCHDAY. SAVE IT TO ANOTHER SLOT TO KEEP A COPY: THAT SLOT BECOMES ITS HOME FROM THEN ON.",
	}
	label(list, help[mode], Pal.DIM)
	var foot := hrow(root, 3)
	expand(btn(foot, "BACK", Pal.RED, _back, 24))
	if mode != "new":
		var q := params.duplicate()
		q.erase("confirm")
		expand(btn(foot, "CLOUD SAVES", Pal.BLUE, func(): Router.goto("cloud", {"back_params": q, "in_game": mode == "save"}), 24))


func _slot(list: VBoxContainer, s: int) -> void:
	var meta := SaveManager.read_meta(s)
	var empty := meta.is_empty()
	var old: bool = meta.get("old", false)
	var here := mode == "save" and s == GameState.slot
	var head := "SLOT %d" % (s + 1)
	if here:
		head += " - THIS CAREER"
	elif mode != "new" and not empty and s == SaveManager.last_slot():
		head += " - LAST PLAYED"
	bar(list, head, Pal.BLUE if here else Pal.PANEL, Color.WHITE, 12, true)
	if empty:
		label(list, "EMPTY", Pal.DIM)
	elif old:
		label(list, "A SAVE FROM AN OLDER VERSION - IT CAN'T BE LOADED", Pal.AMBER)
	else:
		var who := str(meta.get("manager", ""))
		var club := str(meta.get("club", "")).to_upper()
		if meta.get("unemployed", false):
			club = "OUT OF WORK (LAST: %s)" % club
		label(list, club + ("  -  " + who if who != "" else ""), Color.WHITE)
		var season := int(meta.get("season", 0))
		var when := "%d/%02d" % [season, (season + 1) % 100]
		if meta.has("date"):
			when += "  " + DateUtil.format(int(meta["date"]))
		if str(meta.get("league", "")) != "":
			when = str(meta["league"]) + "  " + when
		label(list, when, Pal.DIM)
	var r := hrow(list, 3)
	var asking := int(params.get("confirm", -1)) == s
	var what: String = params.get("what", "")
	match mode:
		"load":
			if not empty and not old:
				expand(btn(r, "LOAD", Pal.GREEN, _load.bind(s), 20))
			if not empty:
				var sure := asking and what == "delete"
				expand(btn(r, "SURE? DELETE" if sure else "DELETE", Pal.RED, _delete.bind(s, sure), 20)).size_flags_stretch_ratio = 0.6
		"new":
			var sure := asking and what == "replace"
			if empty:
				expand(btn(r, "START HERE", Pal.GREEN, _new.bind(s), 20))
			else:
				expand(btn(r, "SURE? REPLACE IT" if sure else "REPLACE", Pal.AMBER if not sure else Pal.RED,
					_new.bind(s) if sure else _ask.bind(s, "replace"), 20))
		"save":
			var sure := asking and what == "replace"
			if here or empty:
				expand(btn(r, "SAVE", Pal.GREEN, _save.bind(s), 20))
			else:
				expand(btn(r, "SURE? REPLACE IT" if sure else "SAVE HERE (REPLACE)", Pal.AMBER if not sure else Pal.RED,
					_save.bind(s) if sure else _ask.bind(s, "replace"), 20))
	spacer(list, 2)


func _ask(s: int, what: String) -> void:
	var p := params.duplicate()
	p["confirm"] = s
	p["what"] = what
	Router.goto("saves", p)


func _load(s: int) -> void:
	Music.end_intro()
	Router.goto("loading", {"job": "load", "slot": s, "back": "saves", "back_params": {"mode": "load"}})


func _delete(s: int, sure: bool) -> void:
	if not sure:
		_ask(s, "delete")
		return
	SaveManager.delete_save(s)
	if GameState.has_career() and GameState.slot == s:
		# The career in memory was that save: it's gone too.
		GameState.career = null
	var p := params.duplicate()
	p.erase("confirm")
	Router.goto("saves" if SaveManager.last_slot() >= 0 else "menu", p)


func _new(s: int) -> void:
	# Only taken up once the new career actually starts.
	GameState.new_slot = s
	Router.goto("manager")


func _save(s: int) -> void:
	GameState.save(s)
	Router.goto(params.get("back", "hub"))


func _back() -> void:
	Router.goto(params.get("back", "hub") if mode == "save" else "menu")
