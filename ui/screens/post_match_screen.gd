class_name PostMatchScreen
extends Screen
## Post-match report: header, then STATS / LINEUPS / EVENTS tabs.
## params: report (optional, view an old report), back (screen to return to).

const TABS := ["STATS", "LINEUPS", "EVENTS"]

var rep: Dictionary
var view_only := false
var home: Club
var away: Club
## [home kit, away kit] as worn (Kits).
var kits: Array
var content: VBoxContainer
var tab_buttons: Array = []


func _ready() -> void:
	view_only = params.has("report")
	rep = params["report"] if view_only else GameState.pending_report
	if rep.is_empty():
		Router.goto("hub")
		return
	home = career().club(rep["home"])
	away = career().club(rep["away"])
	kits = Kits.for_match(home, away)

	var root := make_root(3, 2, Ui.pc)
	bar(root, "%s - %s" % [rep["comp_name"], rep["round_label"]], Pal.TITLE, Pal.TITLE_TEXT, 14)
	root.add_child(ScoreHeader.new(rep, home, away))
	var first := 0
	if Ui.pc:
		# PC: the stats stay on the left; LINEUPS / EVENTS tabs on the right.
		var cols := columns(root, [1.0, 1.0])
		bar(cols[0], "STATS", Pal.BLUE, Color.WHITE, 20, true)
		content = scroll_list(cols[0], 2)
		_stats_tab()
		var tabs_pc := hrow(cols[1], 2)
		tab_buttons.append(null)
		for i in range(1, TABS.size()):
			var b := btn(tabs_pc, TABS[i], Pal.PURPLE, _show_tab.bind(i), 20)
			expand(b)
			tab_buttons.append(b)
		content = scroll_list(cols[1], 2)
		first = 1
	else:
		var tabs := hrow(root, 2)
		for i in TABS.size():
			var b := btn(tabs, TABS[i], Pal.PURPLE, _show_tab.bind(i), 20)
			expand(b)
			tab_buttons.append(b)
		content = scroll_list(root, 2)
	if view_only:
		btn(root, "BACK", Pal.RED, func(): Router.goto(params.get("back", "fixtures"), params.get("back_params", {})), 26)
	else:
		var cont := btn(root, "CONTINUE", Pal.GREEN, _continue, 26)
		cont.text_size = 16
	_show_tab(first)


func _continue() -> void:
	var comp_id: String = rep["comp_id"]
	GameState.continue_after_match()
	Router.goto("tables", {"comp": comp_id, "tab": "results", "then": "hub"})


func _show_tab(i: int) -> void:
	for j in tab_buttons.size():
		if tab_buttons[j] != null:
			tab_buttons[j].color = Pal.BLUE if j == i else Pal.PURPLE
	clear(content)
	match i:
		0:
			_stats_tab()
		1:
			_lineups_tab()
		2:
			_events_tab()
	(content.get_parent() as ScrollContainer).scroll_vertical = 0


# --- STATS ---------------------------------------------------------------------

func _stats_tab() -> void:
	var hs: Dictionary = rep["stats"][0]
	var as_: Dictionary = rep["stats"][1]
	var hc: Color = kits[0][0]
	var ac: Color = kits[1][0]
	for s in [
		["POSSESSION", "poss", "%"], ["SHOTS", "shots", ""], ["ON TARGET", "on", ""],
		["CORNERS", "corners", ""], ["FOULS", "fouls", ""], ["OFFSIDES", "offsides", ""],
		["YELLOW CARDS", "yel", ""], ["RED CARDS", "red", ""], ["SAVES", "saves", ""],
	]:
		content.add_child(StatRow.new(s[0], int(hs[s[1]]), int(as_[s[1]]), hc, ac, s[2]))

	spacer(content, 4)
	var forms: Array = rep["formations"]
	content.add_child(CellRow.new([
		{"x": 0, "wf": 0.3, "t": forms[0], "al": Retro.LEFT},
		{"xf": 0.3, "wf": 0.4, "t": "FORMATION", "fg": Pal.DIM, "al": Retro.CENTER},
		{"xf": 0.7, "wf": 0.3, "t": forms[1], "al": Retro.RIGHT},
	], 12))

	spacer(content, 4)
	bar(content, "GOALS", Pal.PANEL, Color.WHITE, 12, true)
	var goals := [[], []]
	for e in rep["events"]:
		if e["type"] in ["GOAL", "PEN_GOAL", "OWN_GOAL"]:
			var suffix := " (P)" if e["type"] == "PEN_GOAL" else (" (OG)" if e["type"] == "OWN_GOAL" else "")
			goals[int(e["team"])].append("%s %s%s" % [e["name"], EventRow.minute_text(e), suffix])
	if goals[0].is_empty() and goals[1].is_empty():
		label(content, "NO GOALS", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for i in maxi(goals[0].size(), goals[1].size()):
		var l: String = goals[0][i] if i < goals[0].size() else ""
		var r: String = goals[1][i] if i < goals[1].size() else ""
		content.add_child(CellRow.new([
			{"x": 0, "wf": 0.5, "t": l, "al": Retro.LEFT},
			{"xf": 0.5, "wf": 0.5, "t": r, "al": Retro.RIGHT},
		], 11))

	var motm := {}
	var motm_side := 0
	for side in 2:
		for l in rep["lines"][side]:
			if l["motm"]:
				motm = l
				motm_side = side
	if not motm.is_empty():
		spacer(content, 4)
		var club := home if motm_side == 0 else away
		content.add_child(CellRow.new([
			{"x": 0, "w": 0, "bg": Pal.PANEL_DARK},
			{"x": 4, "w": 12, "icon": "star"},
			{"x": 16, "w": -40, "t": "MAN OF THE MATCH: %s (%s)" % [motm["name"], club.short_name], "fg": Pal.GOLD},
			{"x": 0, "w": -4, "t": "%.1f" % float(motm["rating"]), "al": Retro.RIGHT},
		], 14))


# --- LINEUPS -------------------------------------------------------------------

func _lineups_tab() -> void:
	for side in 2:
		var club := home if side == 0 else away
		var form: String = rep["formations"][side]
		var shirt: Color = kits[side][0]
		bar(content, "%s  %s" % [club.name.to_upper(), form], shirt, Pal.ink(shirt), 14, Pal.lum(shirt) < 0.6)
		for l in rep["lines"][side]:
			var row := LineupRow.new(l, club, kits[side])
			row.pressed.connect(func(pid): Router.goto("player", {"pid": pid, "back": "post_match", "back_params": params}))
			content.add_child(row)
		spacer(content, 4)
	label(content, "RATINGS OUT OF 10. UNUSED SUBSTITUTES NOT SHOWN. TAP A PLAYER FOR HIS PROFILE.", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)


# --- EVENTS --------------------------------------------------------------------

func _events_tab() -> void:
	var cols := [kits[0][0], kits[1][0]]
	bar(content, "KICK OFF", Pal.PANEL, Pal.DIM, 11)
	for e in rep["events"]:
		var s: Array = e["score"]
		match e["type"]:
			"HT":
				bar(content, "HALF TIME  %d-%d" % [s[0], s[1]], Pal.PANEL, Pal.DIM, 11)
			"FT90":
				bar(content, "90 MINUTES  %d-%d - EXTRA TIME" % [s[0], s[1]], Pal.PANEL, Pal.DIM, 11)
			"FT":
				bar(content, "FULL TIME  %d-%d" % [s[0], s[1]], Pal.PANEL, Color.WHITE, 11)
			_:
				content.add_child(EventRow.new(e, cols[int(e["team"])]))
	var shootout: Array = rep["shootout"]
	if not shootout.is_empty():
		spacer(content, 4)
		bar(content, "PENALTY SHOOT-OUT", Pal.AMBER, Color.WHITE, 12, true)
		var score := [0, 0]
		for k in shootout:
			var team := int(k["team"])
			if k["scored"]:
				score[team] += 1
			content.add_child(CellRow.new([
				{"x": 0, "w": 4, "bg": cols[team]},
				{"x": 8, "w": 12, "icon": "ball" if k["scored"] else "miss"},
				{"x": 22, "w": -80, "t": k["name"]},
				{"x": 0, "w": -34, "t": "SCORED" if k["scored"] else "MISSED", "fg": Pal.LIME if k["scored"] else Pal.RED, "al": Retro.RIGHT},
				{"x": 0, "w": 0, "t": "%d-%d" % [score[0], score[1]], "al": Retro.RIGHT},
			], 12))
