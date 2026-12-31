class_name JobsScreen
extends Screen
## The manager's situation: reputation, the board's confidence, the clubs he
## has managed, and any job offers (ACCEPT / REJECT).


func _ready() -> void:
	var c := career()
	var root := make_root(3, 2)
	bar(root, "JOBS - " + str(c.manager.get("name", "")), Pal.TITLE, Pal.TITLE_TEXT, 16)
	root.add_child(DrawBox.new(40, _draw_status))
	var f := Jobs.filter(c)
	var fb := btn(root, "OFFERS FROM: " + Jobs.FILTER_NAMES[f], Pal.PURPLE if f == "all" else Pal.AMBER, func():
		Jobs.next_filter(c)
		GameState.commit()
		Router.goto("jobs"), 20)
	fb.text_size = 8
	var list := scroll_list(root, 2)
	var offers: Array = c.manager.get("offers", [])
	bar(list, "JOB OFFERS", Pal.AMBER, Color.WHITE, 13, true)
	if offers.is_empty():
		if Jobs.managing(c) and f == "none":
			label(list, "YOU'RE NOT INTERESTED IN OTHER JOBS. TAP THE BUTTON ABOVE TO HEAR OFFERS AGAIN.", Pal.DIM)
		else:
			label(list, "NO OFFERS. CLUBS THAT SACK THEIR MANAGER MAY COME FOR YOU - MOSTLY AT THE END OF THE SEASON, OR AFTER A BAD START.", Pal.DIM)
	if not Jobs.managing(c) and f != "all":
		label(list, "OUT OF WORK, YOU HEAR EVERY OFFER WHATEVER THE SETTING.", Pal.AMBER)
	for o in offers:
		var club := c.club(o["club"])
		var league := c.league_of(club.id)
		var pos := LeagueTable.position_of(c, league, club.id) if league != null else 0
		var row := CellRow.new([
			{"x": 0, "w": 0, "t": club.name.to_upper(), "bg": Pal.kit_bg(club)},
		], 16)
		row.make_pressable()
		row.pressed.connect(func(): Router.goto("team", {"club": club.id, "back": "jobs"}))
		list.add_child(row)
		label(list, "%s - %s   BANK %s   OFFER ENDS %s" % [World.league_name(club.league), ordinal(pos) if pos > 0 else "-",
			Fmt.money(club.balance), DateUtil.format_short(int(o["exp"]))], Pal.DIM)
		var r := hrow(list, 3)
		expand(btn(r, "ACCEPT", Pal.GREEN, func():
			var err := Jobs.accept(c, club.id)
			if err != "":
				c.add_news(err)
			GameState.commit()
			Router.goto("hub"), 20))
		expand(btn(r, "REJECT", Pal.RED, func():
			Jobs.reject(c, club.id)
			GameState.commit()
			Router.goto("jobs"), 20))
		spacer(list, 3)
	# National teams: run alongside a club job.
	spacer(list, 4)
	bar(list, "NATIONAL TEAMS", Pal.AMBER, Color.WHITE, 13, true)
	var mine := Intl.user_nation(c)
	if mine != "":
		label(list, "YOU MANAGE %s ALONGSIDE YOUR CLUB. SWITCH TO IT WITH NATIONAL TEAM ON THE HOME SCREEN; RESIGN IS ON ITS HOME SCREEN." % c.club(mine).name.to_upper(), Color.WHITE)
	var nat_offers := Intl.offers(c)
	if mine == "" and nat_offers.is_empty():
		label(list, "NO OFFERS. NATIONS LOOK FOR A MANAGER EACH SUMMER; YOUR REPUTATION DECIDES WHICH.", Pal.DIM)
	for o in nat_offers:
		var nat := c.club(Intl.nation_id(o["nation"]))
		list.add_child(CellRow.new([{"x": 0, "w": 0, "t": nat.name.to_upper(), "bg": Pal.kit_bg(nat)}], 16))
		label(list, "STRENGTH %d   OFFER ENDS %s" % [nat.reputation, DateUtil.format_short(int(o["exp"]))], Pal.DIM)
		var nr := hrow(list, 3)
		expand(btn(nr, "ACCEPT", Pal.GREEN, func():
			Intl.accept(c, o["nation"])
			GameState.commit()
			Router.goto("hub"), 20))
		expand(btn(nr, "REJECT", Pal.RED, func():
			Intl.reject(c, o["nation"])
			GameState.commit()
			Router.goto("jobs"), 20))
		spacer(list, 3)
	spacer(list, 4)
	bar(list, "CAREER", Pal.AMBER, Color.WHITE, 13, true)
	for h in c.manager.get("clubs", []):
		var club := c.club(h["club"])
		if club != null:
			label(list, "%s  %s (FROM %s)" % [Fmt.season(int(h["season"])), club.name.to_upper(), DateUtil.format_short(int(h["day"]))], Color.WHITE)
	btn(root, "BACK", Pal.RED, func(): Router.goto("hub"), 24)


func _draw_status(ci: Control) -> void:
	var c := career()
	var w := ci.size.x
	Retro.bevel(ci, Rect2(0, 0, w, 40), Pal.PANEL_DARK)
	Retro.text(ci, Vector2(6, 4), "MANAGER REPUTATION %d" % Jobs.rep(c), Color.WHITE)
	if not Jobs.managing(c):
		Retro.text(ci, Vector2(6, 18), "OUT OF WORK", Pal.RED)
		return
	var conf := Jobs.conf(c)
	var col := Pal.LIME if conf >= 45 else (Pal.AMBER if conf >= 25 else Pal.RED)
	Retro.text(ci, Vector2(6, 18), "BOARD: " + Jobs.mood(c), col)
	var bw := w - 12
	Retro.bevel(ci, Rect2(6, 29, bw, 8), Pal.PANEL, true)
	ci.draw_rect(Rect2(7, 30, (bw - 2) * conf / 100.0, 6), col)
