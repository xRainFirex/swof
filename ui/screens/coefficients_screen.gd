class_name CoefficientsScreen
extends Screen
## UEFA coefficients. params: tab ("countries" / "clubs").
##   COUNTRIES - rank, nation, this season's points so far and the five-season
##               total at the end of last season. That ranking decides next
##               season's places, listed under each nation. Tap a nation for
##               its season-by-season breakdown and what each place earns.
##   CLUBS     - the top 100 clubs by coefficient (they seed the draws); * marks
##               a club on the 20%-of-its-country floor

const TOP_CLUBS := 100

var tab: String


func _ready() -> void:
	tab = params.get("tab", "countries")
	var root := make_root(3, 2)
	bar(root, "EURO COEFFICIENTS", Pal.TITLE, Pal.TITLE_TEXT, 16)
	var r := hrow(root, 2)
	for t in [["countries", "COUNTRIES"], ["clubs", "CLUBS"]]:
		var b := expand(btn(r, t[1], Pal.BLUE if tab == t[0] else Pal.PURPLE, func(): Router.goto("coeffs", {"tab": t[0]}), 18)) as SwosButton
		b.text_size = 8
	var list := scroll_list(root, 1)
	if tab == "clubs":
		_clubs(list)
	else:
		_countries(list)
	back_row(root, func(): Router.goto("world", {"mode": "world", "region": "UEFA"}))


func _countries(list: VBoxContainer) -> void:
	var c := career()
	var now: Dictionary = Europe.season_points(c)["cc"]
	var ranked := Europe.ranking(c)
	var labels := Europe.season_labels(c)
	var nxt := c.season + 1
	label(list, "RANKING AT THE END OF %s: IT DECIDES THE %d/%02d PLACES." % [labels[4], nxt, (nxt + 1) % 100], Pal.AMBER)
	var nw := 120 if Ui.phone else 150
	list.add_child(CellRow.new([
		{"x": 0, "w": 18, "t": "#", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
		{"x": 20, "w": nw, "t": "NATION", "bg": Pal.ORANGE},
		{"x": 22 + nw, "w": 40, "t": "NOW", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
		{"x": 64 + nw, "w": 0, "t": "5 YRS", "bg": Pal.ORANGE, "al": Retro.RIGHT},
	], 12))
	var home: String = GameState.user_club().country
	for i in ranked.size():
		var code: String = ranked[i]
		var mine := code == home
		var row := CellRow.new([
			{"x": 0, "w": 18, "t": str(i + 1), "bg": Pal.PANEL, "al": Retro.RIGHT, "pad": 1},
			{"x": 20, "w": nw, "t": World.country_name(code), "bg": Pal.SELECT.darkened(0.2) if mine else Pal.CYAN, "fg": Pal.YELLOW if mine else Color.WHITE},
			{"x": 22 + nw, "w": 40, "t": "%.1f" % float(now.get(code, 0.0)), "bg": Pal.CELL, "al": Retro.CENTER, "pad": 0},
			{"x": 64 + nw, "w": 0, "t": "%.3f" % Europe.country_coeff(c, code), "bg": Pal.PANEL_DARK, "al": Retro.RIGHT},
		], 13)
		row.make_pressable()
		row.pressed.connect(func(): Router.goto("world", {"mode": "world", "country": code}))
		list.add_child(row)
		label(list, "      " + Europe.places_text(i + 1), Pal.YELLOW if mine else Pal.DIM)
	spacer(list, 3)
	label(list, "5 YRS = %s TO %s. NOW = %d/%02d SO FAR. A SEASON'S SCORE IS THE POINTS OF ALL THE COUNTRY'S CLUBS IN EUROPE DIVIDED BY HOW MANY IT ENTERED: 2 A WIN, 1 A DRAW (HALF IN QUALIFYING), PLUS BONUSES FOR THE LEAGUE PHASE, WHERE YOU FINISH IN IT AND EACH KNOCKOUT ROUND. Q = QUALIFYING PLACES. TAP A NATION FOR MORE." % [labels[0], labels[4], c.season, (c.season + 1) % 100], Pal.DIM)


func _clubs(list: VBoxContainer) -> void:
	var c := career()
	var now: Dictionary = Europe.season_points(c)["clubs"]
	var ids: Array = c.clubs.keys()
	var coef := {}
	for id in ids:
		coef[id] = Europe.club_coeff(c, id)
	ids.sort_custom(func(a, b): return coef[a] > coef[b] if coef[a] != coef[b] else a < b)
	var cw := 104 if Ui.phone else 140
	list.add_child(CellRow.new([
		{"x": 0, "w": 22, "t": "#", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
		{"x": 24, "w": cw, "t": "CLUB", "bg": Pal.ORANGE},
		{"x": 26 + cw, "w": 40, "t": "NOW", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
		{"x": 68 + cw, "w": 0, "t": "5 YRS", "bg": Pal.ORANGE, "al": Retro.RIGHT},
	], 12))
	for i in ids.size():
		var club := c.club(ids[i])
		var mine := club.id == c.user_club
		if i >= TOP_CLUBS and not mine:
			continue
		if i >= TOP_CLUBS and mine:
			label(list, "...", Pal.DIM)
		var floored := Europe.on_floor(c, club.id)
		var row := CellRow.new([
			{"x": 0, "w": 22, "t": str(i + 1), "bg": Pal.PANEL, "al": Retro.RIGHT, "pad": 1},
			{"x": 24, "w": cw, "t": club.short_name, "bg": Pal.kit_bg(club), "fg": Pal.YELLOW if mine else Color.WHITE},
			{"x": 26 + cw, "w": 40, "t": "%.1f" % float(now.get(club.id, 0.0)), "bg": Pal.CELL, "al": Retro.CENTER, "pad": 0},
			{"x": 68 + cw, "w": 0, "t": ("*" if floored else "") + "%.3f" % float(coef[club.id]), "bg": Pal.PANEL_DARK, "fg": Pal.DIM if floored else Color.WHITE, "al": Retro.RIGHT},
		], 13)
		row.make_pressable()
		row.pressed.connect(func(): Router.goto("team", {"club": club.id, "back": "coeffs", "back_params": {"tab": "clubs"}}))
		list.add_child(row)
	spacer(list, 3)
	label(list, "A CLUB'S COEFFICIENT IS ITS OWN POINTS OVER FIVE SEASONS, OR 20% OF ITS COUNTRY'S IF THAT IS HIGHER (* = ON THE 20% FLOOR). IT SEEDS THE EUROPEAN DRAWS.", Pal.DIM)
