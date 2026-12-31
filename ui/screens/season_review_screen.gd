class_name SeasonReviewScreen
extends Screen
## End-of-season summary for the user's country (plus every other nation's
## champions), then START NEXT SEASON, or career over if the user's club has
## dropped out of the league system.

const LABEL := {"LC": "LEAGUE CUP", "SC": "SCOTTISH CUP"}

var rev: Dictionary
var list: VBoxContainer
var code: String


func _ready() -> void:
	var c := career()
	rev = GameState.season_review()
	code = rev.get("user_country", World.HOME)
	var root := make_root(3, 2)
	bar(root, "SEASON %d/%02d REVIEW" % [c.season, (c.season + 1) % 100], Pal.TITLE, Pal.TITLE_TEXT, 16)
	list = scroll_list(root, 2)

	_you()
	var comps := c.country_comps(code)
	_heading("CHAMPIONS")
	for comp in comps:
		if comp.is_league() and rev["tables"].has(comp.id):
			_club_row(_label(comp), rev["tables"][comp.id][0])
	_heading("CUP WINNERS")
	for comp in comps:
		if comp.kind == "cup" and rev["cups"].get(comp.id, "") != "":
			_club_row(_label(comp), rev["cups"][comp.id])
	var po := comps.filter(func(cp): return cp.kind == "playoff" and rev["playoffs"].get(cp.id, "") != "")
	if not po.is_empty():
		_heading("PLAY-OFF WINNERS")
		for comp in po:
			_club_row(comp.name.replace(" PLAY-OFF", ""), rev["playoffs"][comp.id])
	var up: Array = rev["promoted"].filter(func(id): return c.club(id).country == code)
	var down: Array = rev["relegated"].filter(func(id): return c.club(id).country == code)
	if not up.is_empty():
		_heading("PROMOTED")
		for id in up:
			_club_row("TO " + _league_label(rev["league_moves"][id]), id)
	if not down.is_empty():
		_heading("RELEGATED")
		for id in down:
			_club_row("TO " + _league_label(rev["league_moves"][id]), id)
	_heading("TOP SCORERS")
	for comp in comps:
		if not rev["scorers"].has(comp.id) or comp.kind == "playoff":
			continue
		var s: Dictionary = rev["scorers"][comp.id]
		var club := c.club(s["club"])
		list.add_child(CellRow.new([
			{"x": 0, "w": _label_w(), "t": _label(comp), "bg": Pal.PANEL},
			{"x": _label_w() + 2, "w": -34, "t": "%s (%s)" % [s["name"], club.short_name], "bg": Pal.CYAN},
			{"xr": 32, "w": 0, "t": str(s["goals"]), "bg": Pal.GREEN.darkened(0.2), "al": Retro.CENTER, "pad": 0},
		], 13))
	var eu: Dictionary = rev.get("euro", {})
	if not eu.is_empty():
		_heading("EUROPEAN WINNERS")
		for id in Europe.IDS:
			if eu.get(id, "") != "":
				_club_row(Europe.info(id)["short"], eu[id])
		var rest := Continental.IDS.filter(func(id): return eu.get(id, "") != "")
		if not rest.is_empty():
			_heading("WINNERS AROUND THE WORLD")
			for id in rest:
				_club_row(Continental.info(id)["short"], eu[id])
		var nat_titles := eu.keys().filter(func(id): return not Europe.IDS.has(id) and not Continental.IDS.has(id) and eu[id] != "")
		if not nat_titles.is_empty():
			_heading("INTERNATIONAL WINNERS")
			for id in nat_titles:
				_club_row(c.comps[id].short_name if c.comps.has(id) else id, eu[id])
	_heading("CHAMPIONS AROUND THE WORLD")
	for n in World.countries():
		if n["code"] == code:
			continue
		var top: Array = World.leagues_at(n["code"], 1)
		if top.is_empty() or not rev["tables"].has(top[0]["id"]):
			continue
		_club_row(n["name"], rev["tables"][top[0]["id"]][0])

	if rev["user_out"]:
		bar(root, "YOU HAVE DROPPED OUT OF THE LEAGUE - CAREER OVER", Pal.RED, Color.WHITE, 14, true)
		btn(root, "NEW CAREER", Pal.LIME, func(): Router.goto("manager"), 26)
	else:
		var foot := hrow(root, 3)
		expand(btn(foot, "BACK", Pal.RED, func(): Router.goto("hub"), 26)).size_flags_stretch_ratio = 0.5
		var go := btn(foot, "START %d/%02d" % [c.season + 1, (c.season + 2) % 100], Pal.GREEN, _next_season, 26)
		expand(go)


func _next_season() -> void:
	# The summer runs on a worker thread behind the loading screen.
	Router.goto("loading", {"job": "season"})


func _label(comp: Competition) -> String:
	return LABEL.get(comp.id, comp.short_name)


func _league_label(league_id: String) -> String:
	return LABEL.get(league_id, World.league(league_id).get("short", World.league_name(league_id)))


func _label_w() -> int:
	return 96 if Ui.phone else 120


func _heading(t: String) -> void:
	spacer(list, 3)
	bar(list, t, Pal.AMBER, Color.WHITE, 13, true)


func _club_row(label_text: String, club_id: String) -> void:
	var club := career().club(club_id)
	var mine := club_id == career().user_club
	list.add_child(CellRow.new([
		{"x": 0, "w": _label_w(), "t": label_text, "bg": Pal.PANEL},
		{"x": _label_w() + 2, "w": 0, "t": club.name.to_upper(), "bg": Pal.kit_bg(club), "fg": Pal.YELLOW if mine else Color.WHITE},
	], 13))


func _you() -> void:
	var c := career()
	var club := c.club(c.user_club)
	var line := "%s FINISHED %s IN THE %s" % [club.short_name, ordinal(int(rev["user_pos"])), _league_label(rev.get("user_league", club.league))]
	var move := ""
	if rev["promoted"].has(club.id):
		move = "PROMOTED TO THE " + _league_label(rev["league_moves"][club.id]) + "!"
	elif rev["relegated"].has(club.id):
		move = "RELEGATED TO THE " + _league_label(rev["league_moves"][club.id])
	bar(list, "YOUR SEASON", Pal.kit_bg(club), Color.WHITE, 13, true)
	label(list, line, Color.WHITE)
	if move != "":
		label(list, move, Pal.LIME if rev["promoted"].has(club.id) else Pal.RED)
	for comp in c.country_comps(code):
		if comp.kind == "cup" and rev["cups"].get(comp.id, "") == club.id:
			label(list, "WON THE " + comp.name + "!", Pal.GOLD)
	# Europe (or the club's continent): a trophy, else how far it went.
	for comp in c.comps.values():
		if not comp.kind in ["euro", "cont"]:
			continue
		var mine := c.comp_fixtures(comp.id).filter(func(f): return f.played and f.involves(club.id))
		if mine.is_empty():
			continue
		var res := ManagementRecord.comp_result(c, comp, club.id, mine)
		if res == "WINNERS":
			label(list, "WON THE " + comp.name + "!", Pal.GOLD)
		else:
			label(list, "%s: %s" % [comp.name, res], Color.WHITE)
	# The national team.
	for r in ManagementRecord.compute_national(c):
		var a: Dictionary = r["all"]
		label(list, "%s: PL %d  W %d  D %d  L %d" % [str(r["club_name"]).to_upper(), a["pl"], a["w"], a["d"], a["l"]], Pal.CYAN.lightened(0.3))
		for cr in r["comps"]:
			if cr["name"] == "FRIENDLIES":
				continue
			var nat_name := str(r["club_name"]).to_upper()
			if cr["won"]:
				label(list, "WON THE %s WITH %s!" % [cr["name"], nat_name], Pal.GOLD)
			else:
				label(list, "%s - %s: %s" % [nat_name, cr["name"], cr["result"]], Color.WHITE)
