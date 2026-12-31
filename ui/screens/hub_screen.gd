class_name HubScreen
extends Screen
## Manager's office: date, club banner, next fixture, form, menu and news.

var club: Club
var fixture: Fixture
var league: Competition
var main_btn: SwosButton
## CONTINUE is simming days.
var busy := false
## Which news the hub shows ("team" / "world"); kept while the game runs.
static var news_tab := "team"
## Which side the hub is about: "club", or "nation" (the national team the
## manager runs: its fixtures, CALL UPS for transfers). Kept while the game runs.
static var view := "club"
var national := false
var news_list: VBoxContainer
var news_buttons := {}
var resign_btn: SwosButton


func _news_tab(which: String) -> void:
	news_tab = which
	for k in news_buttons:
		news_buttons[k].color = Pal.BLUE if k == which else Pal.PURPLE
	clear(news_list)
	var world := which == "world"
	var items := career().news.filter(func(n): return n.get("w", false) == world)
	if items.is_empty():
		label(news_list, "NOTHING YET" if world else "NO NEWS YET", Pal.DIM)
	for n in items.slice(0, 30 if Ui.pc else 12):
		var row := hrow(news_list, 4)
		var d := Label.new()
		d.text = DateUtil.format_short(n["d"])
		d.add_theme_color_override("font_color", Pal.AMBER)
		d.custom_minimum_size = Vector2(40, 0)
		row.add_child(d)
		var t := Label.new()
		t.text = n["t"]
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)


func _ready() -> void:
	club = GameState.user_club()
	fixture = GameState.user_fixture()
	league = GameState.user_league()
	var nat_id := Intl.user_nation(career())
	if view == "nation" and nat_id == "":
		view = "club"
	national = view == "nation"
	if national:
		club = career().club(nat_id)
		league = null
	if Ui.pc:
		_build_pc()
	else:
		_build_portrait()
	# One popup at a time: the prompt waits for the next visit.
	if not _summer_popup():
		_rate_popup()


## A panel in the middle of a dimmed screen. Returns the box to fill; its "dim"
## meta is what to free to close it.
func _popup(width: float) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(centre)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Pal.PANEL_DARK
	sb.border_color = Pal.TITLE
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(minf(width, get_viewport_rect().size.x - 16.0), 0)
	centre.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 3)
	panel.add_child(outer)
	outer.set_meta("dim", dim)
	return outer


## The summer at the club: who retired, who came up from the youth team, and
## the rest of its news (pay, tickets, the ranking, reputation...), shown once
## at the start of the season (manager["summer"], SeasonRollover).
## True if it was shown.
func _summer_popup() -> bool:
	var c := career()
	var s: Dictionary = c.manager.get("summer", {})
	if s.is_empty() or s.get("seen", true) or int(s.get("season", -1)) != c.season or not GameState.managing():
		return false
	var retired: Array = s.get("retired", [])
	var youth: Array = (s.get("youth", []) as Array).map(func(pid): return c.player(int(pid))).filter(func(p): return p != null and p.club_id == c.user_club)
	var summer_news: Array = s.get("news", [])
	s["seen"] = true
	if retired.is_empty() and youth.is_empty() and summer_news.is_empty():
		return false
	var outer := _popup(380.0)
	var dim: Control = outer.get_meta("dim")
	bar(outer, "%d/%02d - THE SUMMER AT %s" % [c.season, (c.season + 1) % 100, GameState.user_club().short_name], Pal.TITLE, Pal.TITLE_TEXT, 14)
	# Scrolls when there's more than fits.
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cap := minf(get_viewport_rect().size.y - 90.0, 300.0)
	sc.custom_minimum_size = Vector2(0, cap)
	outer.add_child(sc)
	# As tall as what's in it (once laid out), up to the cap.
	var fit := func():
		if is_instance_valid(sc):
			sc.custom_minimum_size.y = minf(sc.get_child(0).get_combined_minimum_size().y, cap)
	(func(): get_tree().process_frame.connect(fit, CONNECT_ONE_SHOT)).call_deferred()
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	sc.add_child(v)
	if not summer_news.is_empty():
		bar(v, "CLUB NEWS", Pal.BLUE, Color.WHITE, 12, true)
		for t in summer_news:
			label(v, str(t), Color.WHITE)
	if not retired.is_empty():
		bar(v, "RETIRED", Pal.AMBER, Color.WHITE, 12, true)
		for r in retired:
			v.add_child(CellRow.new([
				{"x": 0, "w": -76, "t": str(r["name"]), "bg": Pal.GREY},
				{"xr": 74, "w": 26, "t": str(r["pos"]), "bg": Pal.PANEL, "al": Retro.CENTER, "pad": 0},
				{"xr": 46, "w": 0, "t": "AGE %d" % int(r["age"]), "bg": Pal.PANEL, "al": Retro.RIGHT},
			], 13))
	if not youth.is_empty():
		bar(v, "FROM THE YOUTH TEAM", Pal.GREEN.darkened(0.2), Color.WHITE, 12, true)
		for p in youth:
			var star: bool = p.id == int(s.get("wonderkid", -1))
			if star:
				label(v, "A WONDERKID! HE'S READY FOR THE FIRST TEAM.", Pal.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
			var row := CellRow.new([
				{"x": 0, "w": -104, "t": ("%s %s" % [p.first_name, p.last_name]).to_upper(), "bg": Pal.GOLD.darkened(0.25) if star else Pal.CYAN},
				{"xr": 102, "w": 26, "t": p.position, "bg": Pal.PANEL, "al": Retro.CENTER, "pad": 0},
				{"xr": 74, "w": 26, "t": "%.1f" % p.rating, "bg": Pal.CELL, "al": Retro.CENTER, "pad": 0},
				{"xr": 46, "w": 0, "t": "AGE %d" % p.age, "bg": Pal.PANEL, "al": Retro.RIGHT},
			], 13)
			row.make_pressable()
			row.pressed.connect(func():
				GameState.commit()
				Router.goto("player", {"pid": p.id, "back": "hub"}))
			v.add_child(row)
		label(v, "TAP A YOUNGSTER FOR HIS PROFILE.", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	btn(outer, "OK", Pal.GREEN, func():
		GameState.commit()
		dim.queue_free(), 20)
	return true


## Once, after the manager's first trophy: would he rate the game? (Rate). Not
## in the tour and the like, which run with autosave off.
func _rate_popup() -> void:
	if not GameState.autosave or not GameState.managing() or not Rate.due(career()):
		return
	Rate.mark_asked(career())
	GameState.commit()
	var outer := _popup(300.0)
	var dim: Control = outer.get_meta("dim")
	bar(outer, "A TROPHY WINNER!", Pal.TITLE, Pal.TITLE_TEXT, 14)
	spacer(outer, 3)
	label(outer, "CONGRATULATIONS! IF YOU'RE ENJOYING THE GAME, AN HONEST RATING ON ITCH.IO HELPS OTHER PEOPLE FIND IT.", Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	label(outer, "IT NEEDS A FREE ITCH.IO ACCOUNT. YOU WON'T BE ASKED AGAIN.", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	spacer(outer, 3)
	var foot := hrow(outer, 3)
	expand(btn(foot, "NOT NOW", Pal.BLUE, dim.queue_free, 22))
	var yes := expand(btn(foot, "RATE THIS GAME", Pal.GREEN, func(): pass, 22)) as SwosButton
	yes.pressed.connect(func():
		if Rate.open():
			dim.queue_free()
		else:
			yes.disabled = true
			label(outer, "IT'S AT " + Rate.ADDRESS, Pal.GOLD, HORIZONTAL_ALIGNMENT_CENTER))


func _build_portrait() -> void:
	var c := career()
	var over := GameState.season_over()

	var root := make_root(4, 3, true)
	var title := "SEASON %d/%02d COMPLETE" % [c.season, (c.season + 1) % 100] if over else DateUtil.format(c.date)
	title += "  -  " + str(c.manager.get("name", ""))
	bar(root, title, Pal.TITLE, Pal.TITLE_TEXT, 16)
	# Portrait: one stack. PC: the club and next match on the left, the menu in
	# the middle, the news on the right.
	var left := root
	var mid := root
	var right := root
	if Ui.pc:
		var cols := columns(root, [1.25, 0.8, 1.25])
		left = cols[0]
		mid = cols[1]
		right = cols[2]
	left.add_child(DrawBox.new(36, _draw_banner))
	left.add_child(DrawBox.new(64, _draw_next))
	left.add_child(DrawBox.new(14, _draw_form))

	var grid := GridContainer.new()
	grid.columns = 1 if Ui.pc else 2
	mid.add_child(grid)
	var working := GameState.managing() or national
	var jobs: int = (c.manager.get("offers", []) as Array).size() + Intl.offers(c).size()
	var buttons := {}
	var portrait_items := [
		["SQUAD & TACTICS", Pal.AMBER, func(): Router.goto("squad")],
		["COMPETITIONS", Pal.AMBER, func(): Router.goto("tables", {"comp": league.id})],
		["FIXTURES", Pal.AMBER, func(): Router.goto("fixtures")],
		["TODAY'S GAMES", Pal.AMBER, func(): Router.goto("day", {"date": c.date})],
		["WORLD", Pal.AMBER, func(): Router.goto("world", {"mode": "world"})],
		["FINANCES", Pal.AMBER, func(): Router.goto("finances")],
		["RECORD", Pal.AMBER, func(): Router.goto("record")],
		["TRANSFERS" + _pending(), Pal.GREEN.darkened(0.25) if Transfers.window_open(c) else Pal.AMBER, func(): Router.goto("transfers")],
		["JOBS" + (" (%d)" % jobs if jobs > 0 else ""), Pal.AMBER, func(): Router.goto("jobs")],
	] + ([["NATIONAL TEAM", Pal.BLUE, _switch.bind("nation")]] if Intl.user_nation(c) != "" else [])
	if national:
		# The national team's menu, each button where its club counterpart is.
		portrait_items = [
			["SQUAD & TACTICS", Pal.AMBER, func(): Router.goto("squad", {"club": club.id, "back": "hub"})],
			["COMPETITIONS", Pal.AMBER, _nat_competitions],
			["FIXTURES", Pal.AMBER, func(): Router.goto("fixtures", {"club": club.id})],
			["TODAY'S GAMES", Pal.AMBER, func(): Router.goto("day", {"date": c.date})],
			["WORLD", Pal.AMBER, func(): Router.goto("world", {"mode": "world"})],
			["RESIGN", Pal.RED.darkened(0.3), _resign],
			["RECORD", Pal.AMBER, func(): Router.goto("record", {"nat": true})],
			["CALL UPS", Pal.BLUE, func(): Router.goto("callups")],
			["JOBS" + (" (%d)" % jobs if jobs > 0 else ""), Pal.AMBER, func(): Router.goto("jobs")],
			["CLUB TEAM", Pal.BLUE, _switch.bind("club")],
		]
	for item in portrait_items:
		var b := SwosButton.new(item[0], item[1], 30 if Ui.pc else 22)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(item[2])
		grid.add_child(b)
		buttons[item[0].split(" (")[0]] = b
	# Flash when something is waiting for the manager.
	if buttons.has("TRANSFERS"):
		buttons["TRANSFERS"].flash = _pending() != "" and working
		buttons["TRANSFERS"].disabled = not working
	if buttons.has("JOBS"):
		buttons["JOBS"].flash = jobs > 0
	if buttons.has("SQUAD & TACTICS"):
		buttons["SQUAD & TACTICS"].disabled = not working
	resign_btn = buttons.get("RESIGN")

	if national:
		var st := _status_line()
		if st[0] != "":
			bar(left, st[0], st[1], Color.WHITE, 12, true)
	elif not working:
		bar(left, "OUT OF WORK - " + ("%d JOB OFFER%s WAITING" % [jobs, "" if jobs == 1 else "S"] if jobs > 0 else "WAITING FOR OFFERS"), Pal.RED, Color.WHITE, 12, true)
	elif Transfers.deadline_day(c):
		bar(left, "DEADLINE DAY - THE WINDOW SHUTS TONIGHT", Pal.RED, Color.WHITE, 12, true)
	elif Transfers.window_open(c):
		bar(left, "TRANSFER WINDOW OPEN - %d DAYS LEFT" % Transfers.days_left(c), Pal.GREEN.darkened(0.3), Color.WHITE, 12, true)
	# (The national view's status line already says so.)
	if fixture != null and not national and not GameState.lineup_problems().is_empty():
		bar(left, "FIX UNAVAILABLE PLAYERS BEFORE KICK-OFF", Pal.RED, Color.WHITE, 12, true)
	# TEAM NEWS (your club) | WORLD NEWS (everyone else).
	var tabs := hrow(right, 2)
	for tb in [["team", "TEAM NEWS"], ["world", "WORLD NEWS"]]:
		var b := expand(btn(tabs, tb[1], Pal.PURPLE, _news_tab.bind(tb[0]), 16)) as SwosButton
		news_buttons[tb[0]] = b
	news_list = scroll_list(right, 3)
	_news_tab(news_tab)

	if Ui.pc:
		# PC has room for the next few fixtures under the club.
		var ahead := c.club_fixtures(club.id).filter(func(f): return not f.played).slice(0, 6)
		if working and not ahead.is_empty():
			spacer(left, 4)
			bar(left, "COMING UP", Pal.PURPLE, Color.WHITE, 12, true)
			for f in ahead:
				var r := hrow(left, 2)
				var d := bar(r, "%s  %s" % [DateUtil.format_short(f.date), c.comps[f.comp_id].short_name], Pal.PANEL_DARK, Pal.DIM, 13)
				d.custom_minimum_size.x = 120
				var tie := TieRow.build(c, f)
				tie.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r.add_child(tie)
		spacer(left)
	var foot := hrow(left, 3)
	if fixture != null:
		# Final tweaks happen on the squad screen, which has the PLAY MATCH button.
		main_btn = btn(foot, "GO TO MATCH", Pal.GREEN, func(): Router.goto("squad", {"club": GameState.user_side(fixture).id}), 28)
	elif not over:
		main_btn = btn(foot, "CONTINUE", Pal.GREEN, _advance, 28)
	else:
		main_btn = btn(foot, "SEASON REVIEW", Pal.LIME, func(): Router.goto("record", {"then": "review"}), 28)
	main_btn.text_size = 16
	expand(main_btn)
	bottom_bar(left, "hub")



## PC: laid out like SWOS's club screen. A header strip (manager | club |
## date), the fixture list with the next match on a highlighted bar, the news
## beside it, and a grid of chunky buttons under a big CONTINUE.
func _build_pc() -> void:
	var c := career()
	var over := GameState.season_over()
	var working := GameState.managing() or national
	var root := make_root(4, 3, true)
	var head := hrow(root, 3)
	expand(bar(head, str(c.manager.get("name", "")).to_upper(), Pal.TITLE, Pal.TITLE_TEXT, 13))
	expand(bar(head, club.name.to_upper() if working else "OUT OF WORK", Pal.TITLE, Pal.TITLE_TEXT, 13))
	var when := "SEASON %d/%02d COMPLETE" % [c.season, (c.season + 1) % 100] if over else DateUtil.format(c.date)
	expand(bar(head, when, Pal.TITLE, Pal.TITLE_TEXT, 13))

	var cols := columns(root, [1.35, 1.0], 6)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	left.add_child(DrawBox.new(32, _draw_banner))
	if not working:
		left.add_child(DrawBox.new(64, _draw_next))
	else:
		left.add_child(DrawBox.new(14, _draw_form))
		var status := _status_line()
		if status[0] != "":
			bar(left, status[0], status[1], Color.WHITE, 11, true)
		var list := scroll_list(left, 1)
		_fixture_rows(list)
	# TEAM NEWS (your club) | WORLD NEWS (everyone else).
	var tabs := hrow(right, 2)
	for tb in [["team", "TEAM NEWS"], ["world", "WORLD NEWS"]]:
		news_buttons[tb[0]] = expand(btn(tabs, tb[1], Pal.PURPLE, _news_tab.bind(tb[0]), 13)) as SwosButton
	news_list = scroll_list(right, 2)
	_news_tab(news_tab)

	if fixture != null:
		# Final tweaks happen on the squad screen, which has the PLAY MATCH button.
		main_btn = btn(root, "GO TO MATCH", Pal.GREEN, func(): Router.goto("squad", {"club": GameState.user_side(fixture).id}), 22)
	elif not over:
		main_btn = btn(root, "CONTINUE", Pal.GREEN, _advance, 22)
	else:
		main_btn = btn(root, "SEASON REVIEW", Pal.LIME, func(): Router.goto("record", {"then": "review"}), 22)
	main_btn.text_size = 16
	var jobs: int = (c.manager.get("offers", []) as Array).size() + Intl.offers(c).size()
	var items := _menu(jobs)
	var grid := GridContainer.new()
	grid.columns = ceili(items.size() / 3.0)
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 3)
	root.add_child(grid)
	for item in items:
		var b := SwosButton.new(item[0], item[1], 19)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(item[2])
		grid.add_child(b)
		match item[3]:
			"TRANSFERS":
				# Flash when something is waiting for the manager.
				b.flash = _pending() != "" and working
				b.disabled = not working
				if Transfers.window_open(c) and working:
					b.color = Pal.GREEN.darkened(0.25)
			"SQUAD":
				b.disabled = not working
			"JOBS":
				b.flash = jobs > 0
			"RESIGN":
				resign_btn = b


## The hub's buttons: [label, colour, action, key] for the club, or for the
## national team (CALL UPS instead of TRANSFERS, CLUB TEAM to switch back).
func _menu(jobs: int) -> Array:
	var c := career()
	var tail := [
		["TODAY'S GAMES", Pal.AMBER, func(): Router.goto("day", {"date": c.date}), ""],
		["VIEW WORLD", Pal.AMBER, func(): Router.goto("world", {"mode": "world"}), ""],
		["SAVE", Pal.PURPLE, func(): Router.goto("saves", {"mode": "save", "back": "hub"}), ""],
		["SETTINGS", Pal.PURPLE, func(): Router.goto("settings", {"back": "hub"}), ""],
		["EXIT", Pal.RED, func():
			GameState.commit()
			Router.goto("menu"), ""],
	]
	var jobs_item := ["JOBS (%d)" % jobs if jobs > 0 else "NO JOB OFFERS", Pal.PANEL if jobs == 0 else Pal.BLUE, func(): Router.goto("jobs"), "JOBS"]
	# Teal like the squad list (TRANSFERS goes green while a window is open).
	var squad_col := PlayerRow.swos_colour(0).darkened(0.15)
	if national:
		# Slot for slot with the club menu below: CALL UPS for TRANSFERS, CLUB
		# TEAM for NATIONAL TEAM, RESIGN for CLUB BUSINESS.
		return [
			["CALL UPS", Pal.BLUE, func(): Router.goto("callups"), "CALLUPS"],
			["SQUAD", squad_col, func(): Router.goto("squad", {"club": club.id, "back": "hub"}), ""],
			["COMPETITIONS", Pal.AMBER, _nat_competitions, ""],
			jobs_item,
			["CLUB TEAM", Pal.BLUE.darkened(0.2), _switch.bind("club"), ""],
			["RESIGN", Pal.RED.darkened(0.3), _resign, "RESIGN"],
			tail[0], tail[1],
			["RECORD", Pal.PURPLE, func(): Router.goto("record", {"nat": true}), ""],
			tail[2], tail[3], tail[4],
		]
	var items := [
		["TRANSFERS" + _pending(), Pal.BLUE, func(): Router.goto("transfers"), "TRANSFERS"],
		["SQUAD", squad_col, func(): Router.goto("squad"), "SQUAD"],
		["COMPETITIONS", Pal.AMBER, func(): Router.goto("tables", {"comp": league.id}), ""],
		jobs_item,
		["CLUB BUSINESS", Pal.BLUE, func(): Router.goto("finances"), ""],
	] + tail
	items.insert(7, ["RECORD", Pal.PURPLE, func(): Router.goto("record"), ""])
	if Intl.user_nation(c) != "":
		items.insert(4, ["NATIONAL TEAM", Pal.BLUE.darkened(0.2), _switch.bind("nation"), ""])
	return items


## RESIGN as national manager: the first press asks, the second does it.
func _resign() -> void:
	if resign_btn != null and not resign_btn.flash:
		resign_btn.text = "SURE? PRESS AGAIN"
		resign_btn.flash = true
		return
	Intl.resign(career())
	view = "club"
	GameState.commit()
	Router.goto("hub")


## Club <-> national team.
func _switch(to: String) -> void:
	view = to
	Router.goto("hub")


## The national team's competitions: its next tournament or qualifying
## group, else the world's national-team competitions.
func _nat_competitions() -> void:
	var c := career()
	for f in c.club_fixtures(club.id):
		var comp: Competition = c.comps.get(f.comp_id)
		if not f.played and comp != null and comp.id != Intl.COMP:
			Router.goto("tables", {"comp": comp.id})
			return
	for comp in c.comps.values():
		if comp.kind == "intl" and comp.id != Intl.COMP and comp.club_ids.has(club.id):
			Router.goto("tables", {"comp": comp.id})
			return
	Router.goto("world", {"mode": "world", "region": "FIFA"})


## The one-line notice under the form: [text, colour] ("" when none).
func _status_line() -> Array:
	var c := career()
	if fixture != null and not GameState.lineup_problems().is_empty():
		return ["FIX UNAVAILABLE PLAYERS BEFORE KICK-OFF", Pal.RED]
	if national:
		var lk := Intl.lock(c)
		if not lk.is_empty():
			return ["SQUAD NAMED FOR %s" % lk["what"], Pal.PURPLE.darkened(0.2)]
		var day := Intl.next_naming(c)
		if day > 0:
			return ["PICK YOUR SQUAD - NAMED ON %s (%d DAYS)" % [DateUtil.format_short(day), day - c.date], Pal.GREEN.darkened(0.3)]
		return ["", Color.WHITE]
	if Transfers.deadline_day(c):
		return ["DEADLINE DAY - THE WINDOW SHUTS TONIGHT", Pal.RED]
	if Transfers.window_open(c):
		return ["TRANSFER WINDOW OPEN - %d DAYS LEFT" % Transfers.days_left(c), Pal.GREEN.darkened(0.3)]
	return ["", Color.WHITE]


## SWOS's fixture list: the whole season in a scrolling list, opened at the
## next match (on a bright bar). Each row: date, competition and (H)/(A), the
## match. Click one of your results to reopen its report.
func _fixture_rows(list: VBoxContainer) -> void:
	var c := career()
	var all := c.club_fixtures(club.id)
	# The club's list also shows the national team's games, marked INTERNATIONAL.
	var nat_id := Intl.user_nation(c)
	if not national and nat_id != "":
		all.append_array(c.club_fixtures(nat_id))
		all.sort_custom(func(a, b): return a.date < b.date if a.date != b.date else a.id < b.id)
	if all.is_empty():
		label(list, "NO FIXTURES", Pal.DIM)
		return
	var ahead := all.filter(func(f): return not f.played)
	var next_id: int = ahead[0].id if not ahead.is_empty() else -1
	var focus: Control = null
	for i in all.size():
		var f: Fixture = all[i]
		var row := _fixture_row(f, f.id == next_id)
		list.add_child(row)
		# Open with the last two results above the next match.
		if f.id == next_id:
			focus = list.get_child(maxi(0, list.get_child_count() - 3))
	if focus == null:
		focus = list.get_child(list.get_child_count() - 1)
	var sc := list.get_parent() as ScrollContainer
	(func():
		if is_instance_valid(focus) and is_instance_valid(sc):
			sc.scroll_vertical = int(focus.position.y)).call_deferred()


func _fixture_row(f: Fixture, is_next: bool) -> FixtureLine:
	var c := career()
	var intl := not f.involves(club.id)
	var row := FixtureLine.new(c, f, Intl.user_nation(c) if intl else club.id, is_next, intl)
	if f.played and c.reports.has(str(f.id)):
		row.pressed.connect(func(): Router.goto("post_match", {"report": c.reports[str(f.id)], "back": "hub"}))
	return row


## One line of the hub's fixture list, drawn as in SWOS: date and
## competition on the left, HOME  2 - 0  AWAY centred on the rest. The next
## match sits on a bright bar. Tappable (a played match opens its report).
class FixtureLine extends Control:
	signal pressed
	var c: CareerState
	var f: Fixture
	var mine: String
	var is_next: bool
	## The national team's game, in the club's list.
	var intl := false
	var _tap := Tap.new()

	func _init(career: CareerState, fixture: Fixture, club_id: String, next: bool, international := false) -> void:
		c = career
		f = fixture
		mine = club_id
		is_next = next
		intl = international
		custom_minimum_size = Vector2(0, Ui.h(12))
		mouse_filter = Control.MOUSE_FILTER_PASS
		if f.played and c.reports.has(str(f.id)):
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _gui_input(e: InputEvent) -> void:
		if _tap.released(self, e):
			pressed.emit()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if is_next:
			Retro.gradient_bar(self, Rect2(0, 0, w, h), Pal.PURPLE.lightened(0.15), Pal.PURPLE.darkened(0.35))
		elif intl:
			draw_rect(Rect2(0, 0, w, h), Pal.BLUE.darkened(0.45))
		var comp: Competition = c.comps[f.comp_id]
		var side := "(H)" if f.home == mine else "(A)"
		var label_col := Color.WHITE if is_next else (Pal.DIM if f.played else Pal.CYAN.lightened(0.3))
		Retro.text_in(self, Rect2(2, 0, 46, h), DateUtil.format_short(f.date), label_col)
		Retro.text_in(self, Rect2(48, 0, 92, h), "INTERNATIONAL" if intl else "%s %s" % [comp.short_name, side], Pal.YELLOW if intl and not is_next else label_col)
		var col := Color.WHITE
		if f.played:
			match f.result_for(mine):
				"W": col = Pal.LIME
				"L": col = Pal.RED.lightened(0.3)
				_: col = Pal.YELLOW
		var x0 := 140.0
		var cw := w - x0
		var mid := "%d - %d" % [f.hg, f.ag] if f.played else "V"
		Retro.text_in(self, Rect2(x0, 0, cw / 2.0 - 18, h), c.club(f.home).short_name, col, Retro.RIGHT)
		Retro.text_in(self, Rect2(x0 + cw / 2.0 - 18, 0, 36, h), mid, col, Retro.CENTER)
		Retro.text_in(self, Rect2(x0 + cw / 2.0 + 18, 0, cw / 2.0 - 18, h), c.club(f.away).short_name, col, Retro.LEFT)


## " (2)" when bids or offers are waiting for the manager's answer.
func _pending() -> String:
	var n := GameState.attention() - (career().manager.get("offers", []) as Array).size()
	return " (%d)" % n if n > 0 else ""


## Not playing today: sim on, straight past days that only have games in
## competitions the manager isn't in, to the next day that matters - results
## in his competitions, his own match, the end of the season, or something
## new to answer (a bid, a job offer), or transfer deadline day. Then show his
## competitions' results.
## Out of work, one day at a time with everything shown.
func _advance() -> void:
	if busy:
		return
	var c := career()
	if not GameState.managing():
		var d := c.date
		GameState.advance_day()
		Router.goto("day", {"date": d, "then": "hub"})
		return
	busy = true
	# Nothing else on the hub can be pressed while it sims.
	var blocker := Control.new()
	blocker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(blocker)
	var before := GameState.attention()
	var show := -1
	var comps := []
	for i in 200:
		var day := c.date
		var mine := GameState.relevant_on(day)
		for f in mine:
			if not comps.has(f.comp_id):
				comps.append(f.comp_id)
		if main_btn != null:
			main_btn.text = "SIMULATING " + DateUtil.format_short(day)
		# Let the button text draw between days.
		await get_tree().process_frame
		GameState.advance_day()
		if not mine.is_empty():
			show = day
			break
		if GameState.user_fixture() != null or GameState.season_over() or GameState.attention() > before or Transfers.deadline_day(c):
			break
	busy = false
	if show >= 0:
		Router.goto("day", {"date": show, "then": "hub", "comps": comps})
	else:
		Router.goto("hub")


func _draw_banner(ci: Control) -> void:
	var w := ci.size.x
	if not GameState.managing() and not national:
		Retro.gradient_bar(ci, Rect2(0, 0, w, ci.size.y), Pal.GREY, Pal.GREY.darkened(0.4))
		Retro.text(ci, Vector2(8, 4), "UNEMPLOYED", Color.WHITE, 16)
		Retro.text(ci, Vector2(8, 24), "LAST CLUB: %s   REPUTATION %d" % [club.name.to_upper(), Jobs.rep(career())], Pal.YELLOW)
		return
	var bg := Pal.kit_bg(club)
	Retro.gradient_bar(ci, Rect2(0, 0, w, ci.size.y), bg, bg.darkened(0.4))
	ci.draw_rect(Rect2(4, 4, 6, ci.size.y - 8), Pal.kit_fg(club))
	ci.draw_rect(Rect2(12, 4, 3, ci.size.y - 8), club.kit1 if bg != club.kit1 else club.kit2)
	var club_name := club.name.to_upper()
	var fsize := 16 if Retro.text_width(club_name, 16) <= w - 26 else 8
	Retro.text(ci, Vector2(20, 4 if fsize == 16 else 8), club_name, Color.WHITE, fsize)
	var line := "NATIONAL TEAM - STRENGTH %d" % club.reputation if national else league.name
	if not national and _league_started():
		line += " - " + ordinal(LeagueTable.position_of(career(), league, club.id))
	Retro.flag(ci, Rect2(20, 25, 12, 7), club.country)
	Retro.text(ci, Vector2(36, 24), line, Pal.YELLOW)


func _draw_next(ci: Control) -> void:
	var w := ci.size.x
	var h := ci.size.y
	Retro.bevel(ci, Rect2(0, 0, w, h), Pal.PANEL_DARK)
	var c := career()
	if not GameState.managing():
		var offers: Array = c.manager.get("offers", [])
		Retro.text_in(ci, Rect2(0, 6, w, 12), "JOB OFFERS", Pal.AMBER, Retro.CENTER)
		if offers.is_empty():
			Retro.text_in(ci, Rect2(0, 26, w, 12), "NO OFFERS YET - KEEP PRESSING CONTINUE", Pal.DIM, Retro.CENTER)
		var y := 22
		for o in offers:
			var oc := c.club(o["club"])
			Retro.text_in(ci, Rect2(0, y, w, 12), "%s (%s)" % [oc.name.to_upper(), World.league_name(oc.league)], Color.WHITE, Retro.CENTER)
			y += 13
		return
	if fixture == null:
		if GameState.season_over():
			var top: Competition = c.country_comps(club.country)[0]
			var t := LeagueTable.build(c, top)
			Retro.text_in(ci, Rect2(0, 12, w, 14), "SEASON COMPLETE", Pal.YELLOW, Retro.CENTER)
			Retro.text_in(ci, Rect2(0, 32, w, 14), "%s CHAMPIONS: %s" % [top.short_name, c.club(t[0]["club"]).name.to_upper()], Color.WHITE, Retro.CENTER)
			return
		# What's on today instead of the user's (absent) match.
		Retro.text_in(ci, Rect2(0, 2, w, 12), "NO MATCH FOR %s TODAY" % club.short_name, Pal.AMBER, Retro.CENTER)
		var counts := {}
		var order := []
		var abroad := 0
		for f in c.fixtures_on(c.date):
			var comp: Competition = c.comps[f.comp_id]
			if comp.country != club.country and comp.kind != "euro":
				abroad += 1
				continue
			var key: String = comp.name + " - " + TieRow.round_title(comp, f)
			if not counts.has(key):
				order.append(key)
			counts[key] = counts.get(key, 0) + 1
		var y := 18
		for key in order.slice(0, 3):
			Retro.text_in(ci, Rect2(0, y, w, 12), "%s (%d)" % [key, counts[key]], Color.WHITE, Retro.CENTER)
			y += 13
		if order.size() > 3:
			Retro.text_in(ci, Rect2(0, y, w, 12), "+ %d MORE" % (order.size() - 3), Pal.DIM, Retro.CENTER)
		elif abroad > 0:
			Retro.text_in(ci, Rect2(0, y, w, 12), "%d GAMES ABROAD" % abroad, Pal.DIM, Retro.CENTER)
		return
	var comp: Competition = c.comps[fixture.comp_id]
	Retro.text_in(ci, Rect2(0, 2, w, 12), "NEXT MATCH - %s - %s" % [comp.short_name, fixture.label], Pal.AMBER, Retro.CENTER)
	var home := c.club(fixture.home)
	var away := c.club(fixture.away)
	var bw := floorf((w - 36) / 2.0)
	var kits := Kits.for_match(home, away)
	_team_bar(ci, Rect2(4, 18, bw - 4, 18), home, kits[0], Retro.RIGHT)
	Retro.text_in(ci, Rect2(bw, 18, 36, 18), "V", Color.WHITE, Retro.CENTER, 16, true, 0)
	_team_bar(ci, Rect2(bw + 36, 18, bw - 4, 18), away, kits[1], Retro.LEFT)
	var venue := "%s (%s)" % [home.stadium.to_upper(), "HOME" if home == club else "AWAY"]
	var opts := GameState.match_opts(fixture)
	if opts.get("neutral", false):
		venue = "%s (NEUTRAL)" % str(opts["venue"]).to_upper()
	Retro.text_in(ci, Rect2(0, 40, w, 10), venue, Pal.DIM, Retro.CENTER)
	var opp := away if home == club else home
	var opp_pos := LeagueTable.position_of(c, league, opp.id) if league.club_ids.has(opp.id) else 0
	if opp_pos > 0 and _league_started():
		Retro.text_in(ci, Rect2(0, 51, w, 10), "OPPONENTS ARE %s IN THE TABLE" % ordinal(opp_pos), Pal.DIM, Retro.CENTER)


## A side in the kit it will wear, with a little shirt at the outer end.
func _team_bar(ci: Control, r: Rect2, cl: Club, kit: Array, align: int) -> void:
	var bg: Color = kit[0]
	Retro.bevel(ci, r, bg)
	var sx := r.position.x + 3 if align == Retro.LEFT else r.end.x - 11
	Retro.shirt(ci, Vector2(sx, r.position.y + floorf((r.size.y - 7) / 2.0)), kit[0], Pal.trim(kit))
	var tr := Rect2(r.position.x + (10 if align == Retro.LEFT else 0), r.position.y, r.size.x - 10, r.size.y)
	Retro.text_in(ci, tr, cl.short_name, Pal.ink(bg), align, 8, Pal.lum(bg) < 0.6)


func _draw_form(ci: Control) -> void:
	var c := career()
	if not GameState.managing() and not national:
		Retro.text(ci, Vector2(0, 3), "BOARD: N/A - OUT OF WORK", Pal.DIM)
		return
	var played := []
	for f in c.club_fixtures(club.id):
		if f.played:
			played.append(f)
	Retro.text(ci, Vector2(0, 3), "FORM", Pal.DIM)
	var recent := played.slice(maxi(0, played.size() - 6))
	for i in recent.size():
		var res: String = recent[i].result_for(club.id)
		var col := Pal.GREEN if res == "W" else (Pal.AMBER if res == "D" else Pal.RED)
		var r := Rect2(30 + i * 15, 0, 14, 14)
		Retro.bevel(ci, r, col)
		Retro.text_in(ci, r, res, Color.WHITE, Retro.CENTER, 8, true, 0)
	var row := {}
	for r in (LeagueTable.build(c, league) if league != null else []):
		if r["club"] == club.id:
			row = r
	if not row.is_empty():
		var s := "P%d W%d D%d L%d  PTS %d" % [row["pl"], row["w"], row["d"], row["l"], row["pts"]]
		Retro.text_in(ci, Rect2(0, 0, ci.size.x, 14), s, Color.WHITE, Retro.RIGHT, 8, true, 0)


func _league_started() -> bool:
	for f in career().comp_fixtures(league.id):
		if f.played:
			return true
	return false