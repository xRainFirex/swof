class_name TeamScreen
extends Screen
## Any club at a glance: ground, league position, form and the full squad.
## Tap a player for his profile. params: club, back, back_params

var club: Club
## The squad as listed (the profile's arrows step through it).
var ids: Array = []


func _ready() -> void:
	var c := career()
	club = c.club(params.get("club", c.user_club))
	# A background club gets its players the first time anyone looks.
	Background.materialize(c, club)
	var root := make_root(3, 2)
	bar(root, club.name.to_upper(), Pal.kit_bg(club), Color.WHITE, 16, true)
	root.add_child(DrawBox.new(40, _draw_info))
	var list := scroll_list(root, 1)
	var players := c.club_players(club.id)
	players.sort_custom(func(a, b):
		if a.position != b.position:
			return Positions.order(a.position) < Positions.order(b.position)
		return a.rating > b.rating)
	ids = players.map(func(x): return x.id)
	var group := ""
	# Players the manager could call up for his national team are marked.
	var mine_id := Intl.user_nation(c)
	var mine: Club = c.club(mine_id) if mine_id != "" else null
	for p in players:
		var g := "GOALKEEPERS"
		if Positions.is_def(p.position):
			g = "DEFENDERS"
		elif Positions.is_mid(p.position):
			g = "MIDFIELDERS"
		elif Positions.is_att(p.position):
			g = "FORWARDS"
		if g != group:
			group = g
			spacer(list, 2)
			bar(list, g, Pal.PANEL, Pal.DIM, 11)
		var row := PlayerInfoRow.new(p, club)
		if mine != null and p.nationality == mine.country and not p.youth and club.id != mine.id:
			row.nat_mark = 2 if mine.player_ids.has(p.id) else 1
		row.pressed.connect(_open_player)
		list.add_child(row)
	var foot := hrow(root, 3)
	expand(btn(foot, "BACK", Pal.RED, _back, 24))
	expand(btn(foot, "FIXTURES", Pal.AMBER, func(): Router.goto("fixtures", {"club": club.id, "back": "team", "back_params": params}), 24))
	hub_btn(foot)


func _back() -> void:
	Router.goto(params.get("back", "clubs"), params.get("back_params", {"league": club.league}))


func _open_player(pid: int) -> void:
	Router.goto("player", {"pid": pid, "back": "team", "back_params": params, "ids": ids})


func _draw_info(ci: Control) -> void:
	var c := career()
	var w := ci.size.x
	Retro.bevel(ci, Rect2(0, 0, w, 40), Pal.PANEL_DARK)
	Retro.text(ci, Vector2(6, 4), "%s  (%s)" % [club.stadium.to_upper(), ScoreHeader._thousands(club.capacity)], Color.WHITE)
	var league := c.league_of(club.id)
	var line := World.league_name(club.league)
	if league != null:
		var played := false
		for f in c.comp_fixtures(league.id):
			if f.played:
				played = true
				break
		if played:
			line += " - " + ordinal(LeagueTable.position_of(c, league, club.id))
	Retro.flag(ci, Rect2(6, 17, 12, 7), club.country)
	Retro.text(ci, Vector2(22, 16), line, Pal.YELLOW)
	var recent := []
	for f in c.club_fixtures(club.id):
		if f.played:
			recent.append(f)
	recent = recent.slice(maxi(0, recent.size() - 6))
	Retro.text(ci, Vector2(6, 28), "FORM", Pal.DIM)
	for i in recent.size():
		var res: String = recent[i].result_for(club.id)
		var r := Rect2(36 + i * 12, 27, 11, 10)
		Retro.bevel(ci, r, Pal.GREEN if res == "W" else (Pal.AMBER if res == "D" else Pal.RED))
		Retro.text_in(ci, r, res, Color.WHITE, Retro.CENTER, 8, true, 0)
	var squad_value := 0
	for p in c.club_players(club.id):
		squad_value += p.value
	Retro.text_in(ci, Rect2(0, 26, w - 6, 12), "SQUAD " + Fmt.money(squad_value), Pal.DIM, Retro.RIGHT, 8, true, 0)
	# Reputation, and how it moved last summer (Standing.drift).
	var rep := "REP %d" % club.reputation
	if club.rep_trend != 0:
		rep += " (%s%d)" % ["+" if club.rep_trend > 0 else "", club.rep_trend]
	var rep_col := Pal.LIME if club.rep_trend > 0 else (Pal.RED if club.rep_trend < 0 else Pal.DIM)
	Retro.text_in(ci, Rect2(0, 15, w - 6, 12), rep, rep_col, Retro.RIGHT, 8, true, 0)
	var coef := Europe.club_coeff(c, club.id)
	if coef > 0.0:
		var better := 0
		for other in c.clubs:
			if Europe.club_coeff(c, other) > coef:
				better += 1
		Retro.text_in(ci, Rect2(0, 3, w - 6, 12), "EURO %.1f (%s)" % [coef, ordinal(better + 1)], Pal.AMBER, Retro.RIGHT, 8, true, 0)
