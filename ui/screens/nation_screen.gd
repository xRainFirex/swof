class_name NationScreen
extends Screen
## A national team. params:
##   code        - the nation to show (default: the one the user manages)
##   back        - screen for BACK (default hub), with back_params
## Any nation (from WORLD): its squad, or the likely one before it's named,
## and its matches; tap a player for his profile. The manager's own nation
## adds CALL UPS, where its squad is picked (the hub's national view).

var nat: Club
var mine := false
var status: Label
## The players listed, in order (the profile's arrows step through them).
var shown: Array = []


func _ready() -> void:
	var c := career()
	var code: String = params.get("code", "")
	nat = c.club(Intl.nation_id(code) if code != "" else Intl.user_nation(c))
	# View only: the manager's own squad is picked on CALL UPS.
	var own := nat.id == Intl.user_nation(c)
	mine = false
	var root := make_root(3, 2)
	bar(root, nat.name.to_upper() + " - NATIONAL TEAM", Pal.kit_bg(nat), Color.WHITE, 16, true)
	root.add_child(DrawBox.new(30, _draw_info))
	status = label(root, "", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var list := scroll_list(root, 1)
	var squad := c.club_players(nat.id)
	var named := not squad.is_empty()
	if not mine and not named:
		squad = Intl.best_squad(c, nat.country).map(func(pid): return c.players[pid])
	squad.sort_custom(func(a, b): return Positions.ORDER[a.position] < Positions.ORDER[b.position] if a.position != b.position else a.rating > b.rating)
	var head := "SQUAD %d/%d - TAP TO DROP" % [squad.size(), Intl.SQUAD]
	if not mine:
		head = ("SQUAD" if named else "LIKELY SQUAD") + " - TAP FOR A PLAYER"
	bar(list, head, Pal.AMBER, Color.WHITE, 12, true)
	for p in squad:
		list.add_child(_row(p, true))
	if squad.is_empty():
		label(list, "NOT ENOUGH FIT PLAYERS FROM %s IN THE GAME." % nat.name.to_upper(), Pal.DIM)
	if mine:
		spacer(list, 4)
		bar(list, "ELIGIBLE - TAP TO CALL UP", Pal.AMBER, Color.WHITE, 12, true)
		var n := 0
		for p in Intl.eligible(c, nat.country):
			if nat.player_ids.has(p.id):
				continue
			list.add_child(_row(p, false))
			n += 1
			if n >= 60:
				break
		if n == 0:
			label(list, "NOBODY ELSE IS FIT AND ELIGIBLE.", Pal.DIM)
	_matches(list)
	var foot := hrow(root, 3)
	expand(btn(foot, "BACK", Pal.RED, _back, 24))
	if params.get("back", "hub") != "hub":
		hub_btn(foot)
	if own:
		expand(btn(foot, "CALL UPS", Pal.BLUE, func(): Router.goto("callups"), 24))


func _back() -> void:
	Router.goto(params.get("back", "hub"), params.get("back_params", {}))


## This season's matches: results, then what's to come.
func _matches(list: VBoxContainer) -> void:
	var c := career()
	var fx := c.club_fixtures(nat.id)
	if fx.is_empty():
		return
	spacer(list, 4)
	bar(list, "MATCHES", Pal.BLUE, Color.WHITE, 12, true)
	for f in fx:
		var opp := c.club(f.opponent(nat.id))
		var comp: Competition = c.comps.get(f.comp_id)
		var score := "%d-%d" % [f.score_for(nat.id).x, f.score_for(nat.id).y] if f.played else "-"
		var res: String = f.result_for(nat.id) if f.played else ""
		list.add_child(CellRow.new([
			{"x": 0, "w": 44, "t": DateUtil.format_short(f.date), "bg": Pal.PANEL, "pad": 2},
			{"x": 46, "wf": 0.42, "t": ("V " if f.home == nat.id else "AT ") + (opp.short_name if opp != null else "?"), "bg": Pal.kit_bg(opp) if opp != null else Pal.PANEL},
			{"xf": 0.55, "wf": 0.30, "t": comp.short_name if comp != null else "", "bg": Pal.PANEL_DARK},
			{"xf": 0.86, "wf": 0.14, "t": score, "al": Retro.CENTER, "pad": 0,
				"bg": {"W": Pal.GREEN.darkened(0.2), "D": Pal.AMBER.darkened(0.2), "L": Pal.RED.darkened(0.2)}.get(res, Pal.CELL)},
		], 13))


func _row(p: Player, picked: bool) -> CellRow:
	var club := career().club(p.club_id)
	var row := CellRow.new([
		{"x": 0, "w": 26, "t": p.position, "bg": Pal.PANEL, "al": Retro.CENTER, "pad": 0},
		{"x": 28, "wf": 0.45, "t": p.display_name(), "bg": Pal.CYAN if picked else Pal.PANEL_DARK},
		{"xf": 0.55, "wf": 0.33, "t": club.short_name if club != null else "", "bg": Pal.kit_bg(club) if club != null else Pal.PANEL},
		{"xf": 0.89, "wf": 0.11, "t": "%.1f" % p.rating, "bg": Pal.CELL, "al": Retro.CENTER, "pad": 0},
	], 13)
	row.make_pressable()
	# The profile's arrows step through the squad as listed (filled in as it's built).
	shown.append(p.id)
	row.pressed.connect(func():
		if not mine:
			Router.goto("player", {"pid": p.id, "back": "nation", "back_params": params, "ids": shown})
			return
		var err := Intl.toggle(career(), p.id)
		if err != "":
			status.text = err
			status.add_theme_color_override("font_color", Pal.RED)
			return
		Router.goto("nation", params))
	return row


func _draw_info(ci: Control) -> void:
	var c := career()
	var w := ci.size.x
	Retro.bevel(ci, Rect2(0, 0, w, 30), Pal.PANEL_DARK)
	Retro.text(ci, Vector2(6, 4), "%s   STRENGTH %d" % [World.country_name(Intl.conf(nat.country)) if Intl.conf(nat.country) != World.UEFA else "EUROPE", nat.reputation], Color.WHITE)
	var next: Fixture = null
	for f in c.club_fixtures(nat.id):
		if not f.played:
			next = f
			break
	var line := "NO MATCHES DRAWN YET - SQUADS ARE NAMED 3 WEEKS BEFORE EACH WINDOW"
	if next != null:
		var opp := c.club(next.opponent(nat.id))
		line = "NEXT: %s V %s  %s" % [c.club(next.home).short_name, c.club(next.away).short_name, DateUtil.format_short(next.date)]
		if opp == null:
			line = "NEXT MATCH " + DateUtil.format_short(next.date)
	Retro.text(ci, Vector2(6, 16), line, Pal.AMBER)
