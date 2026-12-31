class_name DayScreen
extends Screen
## One date's fixtures in one country, grouped by competition: results once
## played, "V" before. Shown after CONTINUE on a day the user's club isn't
## playing, and from the hub's TODAY'S GAMES button. The < > arrows step
## through the other countries with games that day.
## params: date (defaults to the current matchday), country (defaults to the
## user's), then (exit screen; default hub), comps (after CONTINUE: show only
## these competitions - the ones the manager is in)


func _ready() -> void:
	if params.has("comps"):
		_mine()
		return
	var c := career()
	var date: int = params.get("date", c.date)
	var fixtures := c.fixtures_on(date)
	var played := false
	var by_country := {}
	for f in fixtures:
		if f.played:
			played = true
		var code: String = c.comps[f.comp_id].country
		if not by_country.has(code):
			by_country[code] = []
		by_country[code].append(f)
	var home: String = GameState.user_club().country
	var countries := []
	for n in World.countries():
		if by_country.has(n["code"]):
			countries.append(n["code"])
	if countries.has(home):
		countries.erase(home)
		countries.push_front(home)
	if by_country.has(""):
		# European ties first: they're the big nights.
		countries.push_front("")
	var code: String = params.get("country", countries[0] if not countries.is_empty() else home)

	var root := make_root(3, 2)
	bar(root, "%s - %s" % [DateUtil.format(date), "RESULTS" if played else "FIXTURES"], Pal.TITLE, Pal.TITLE_TEXT, 16)
	if countries.size() > 1:
		var nav := hrow(root, 2)
		btn(nav, "<", Pal.AMBER, _step.bind(countries, code, -1), 18).custom_minimum_size.x = 28
		var n: int = by_country.get(code, []).size()
		expand(bar(nav, "%s (%d)" % [World.country_name(code), n], Pal.BLUE, Color.WHITE, 18, true))
		btn(nav, ">", Pal.AMBER, _step.bind(countries, code, 1), 18).custom_minimum_size.x = 28
	var list := scroll_list(root, 1)
	var mine_today: Array = by_country.get(code, [])
	if mine_today.is_empty():
		label(list, "NO FIXTURES TODAY", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for comp in c.country_comps(code):
		var mine := []
		for f in mine_today:
			if f.comp_id == comp.id:
				mine.append(f)
		if mine.is_empty():
			continue
		spacer(list, 2)
		bar(list, "%s - %s" % [comp.name, TieRow.round_title(comp, mine[0])], Pal.PANEL, Color.WHITE, 12, true)
		for f in mine:
			var row := TieRow.build(c, f)
			if row.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				row.pressed.connect(func(): Router.goto("post_match", {"report": c.reports[str(f.id)], "back": "hub"}))
			list.add_child(row)
	var then: String = params.get("then", "hub")
	btn(root, "CONTINUE" if played else "BACK", Pal.GREEN if played else Pal.RED, func(): Router.goto(then), 24)


## After CONTINUE: only the competitions the manager is in (params.comps);
## everything else is under TODAY'S GAMES and WORLD.
func _mine() -> void:
	var c := career()
	var date: int = params.get("date", c.date)
	var root := make_root(3, 2)
	bar(root, "%s - YOUR RESULTS" % DateUtil.format(date), Pal.TITLE, Pal.TITLE_TEXT, 16)
	var list := scroll_list(root, 1)
	var day := c.fixtures_on(date)
	for id in params["comps"]:
		var comp: Competition = c.comps.get(id)
		if comp == null:
			continue
		var mine := day.filter(func(f): return f.comp_id == id)
		if mine.is_empty():
			continue
		spacer(list, 2)
		bar(list, "%s - %s" % [comp.name, TieRow.round_title(comp, mine[0])], Pal.PANEL, Color.WHITE, 12, true)
		for f in mine:
			var row := TieRow.build(c, f)
			if row.mouse_filter != Control.MOUSE_FILTER_IGNORE:
				row.pressed.connect(func(): Router.goto("post_match", {"report": c.reports[str(f.id)], "back": "hub"}))
			list.add_child(row)
	spacer(list, 4)
	label(list, "OTHER GAMES: TODAY'S GAMES ON THE HOME SCREEN, OR WORLD.", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	btn(root, "CONTINUE", Pal.GREEN, func(): Router.goto(params.get("then", "hub")), 24)


func _step(countries: Array, code: String, dir: int) -> void:
	var i := countries.find(code)
	var p := params.duplicate()
	p["country"] = countries[posmod(i + dir, countries.size())]
	Router.goto("day", p)
