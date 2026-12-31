class_name FixturesScreen
extends Screen
## A club's fixtures and results (the user's unless params.club is given).
## Tap one of the user's results to reopen its report. params: club, back, back_params


func _ready() -> void:
	var c := career()
	var club := c.club(params.get("club", c.user_club))
	var root := make_root(3, 2)
	bar(root, club.name.to_upper() + " - FIXTURES", Pal.kit_bg(club), Color.WHITE, 16, true)
	var list := scroll_list(root, 1)
	var next_marked := false
	var all := c.club_fixtures(club.id)
	# The user's club list also shows the national team's games, marked INTL.
	var nat_id := Intl.user_nation(c)
	if club.id == c.user_club and nat_id != "":
		all.append_array(c.club_fixtures(nat_id))
		all.sort_custom(func(a, b): return a.date < b.date if a.date != b.date else a.id < b.id)
	for fx in all:
		var f: Fixture = fx
		var comp: Competition = c.comps[f.comp_id]
		var intl := not f.involves(club.id)
		var side := nat_id if intl else club.id
		var home := f.home == side
		var opp := c.club(f.opponent(side))
		var res_cell := {"xr": 50 if Ui.phone else 90, "w": 0, "t": "-", "bg": Pal.PANEL_DARK, "al": Retro.CENTER, "pad": 0}
		if f.played:
			var s := f.score_for(side)
			var r := f.result_for(side)
			res_cell["t"] = "%d-%d%s %s" % [s.x, s.y, "P" if f.ph >= 0 else "", r]
			res_cell["bg"] = Pal.GREEN if r == "W" else (Pal.AMBER if r == "D" else Pal.RED)
		elif not next_marked:
			res_cell["t"] = "NEXT"
			res_cell["bg"] = Pal.BLUE
			next_marked = true
		# [date w, comp x, comp w, H/A x, opponent x]; opponent stretches up to the result cell.
		var L := [38, 40, 32, 74, 88] if Ui.phone else [44, 46, 40, 88, 104]
		var row := CellRow.new([
			{"x": 0, "w": L[0], "t": DateUtil.format_short(f.date), "bg": Pal.BLUE.darkened(0.3) if intl else Pal.PANEL_DARK, "pad": 1},
			{"x": L[1], "w": L[2], "t": "INTL" if intl else comp.short_name, "bg": Pal.BLUE if intl else Pal.PANEL, "al": Retro.CENTER, "pad": 0},
			{"x": L[3], "w": 12 if Ui.phone else 14, "t": "N" if GameState.match_opts(f).get("neutral", false) else ("H" if home else "A"), "bg": Pal.BLUE if intl else Pal.PANEL, "al": Retro.CENTER, "pad": 0},
			{"x": L[4], "w": -(res_cell["xr"] + 2), "t": ("%s V %s" % [c.club(side).short_name, opp.short_name] if intl else (opp.short_name if Ui.phone else opp.name)).to_upper(), "bg": Pal.kit_bg(opp)},
			res_cell,
		], 13)
		if f.played and c.reports.has(str(f.id)):
			row.make_pressable()
			row.pressed.connect(func(): Router.goto("post_match", {"report": c.reports[str(f.id)], "back": "fixtures", "back_params": params}))
		list.add_child(row)
	btn(root, "BACK", Pal.RED, func(): Router.goto(params.get("back", "hub"), params.get("back_params", {})), 24)
