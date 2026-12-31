class_name CallUpsScreen
extends Screen
## CALL UPS: the national team's transfer market. Tabs:
##   SEARCH  - every player of the nation's nationality, wherever he plays,
##             filtered by position, rating, age and the league he plays in
##   SQUAD   - the players called up (with the keepers count) and AUTO PICK
##   STARRED - the manager's scouting list (STAR on a player's profile)
## Click a player for his profile, where CALL UP / DROP and STAR are. Once a
## squad is named (Intl.lock) only injured or suspended players can be swapped.
## params: tab, pos, rat, age, nat (search filters)

const TABS := [["search", "SEARCH"], ["squad", "SQUAD"], ["starred", "STARRED"]]
const RATINGS := [0.0, 1.0, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5]
const AGES := [99, 20, 23, 26, 30]
const SHOW := 80

var nat: Club
var tab: String
var content: VBoxContainer
var status: Label


func _ready() -> void:
	var c := career()
	var id := Intl.user_nation(c)
	if id == "":
		Router.goto.call_deferred("hub")
		return
	nat = c.club(id)
	tab = params.get("tab", "squad")
	var root := make_root(3, 2)
	bar(root, nat.name.to_upper() + " - CALL UPS", Pal.kit_bg(nat), Color.WHITE, 16, true)
	var lk := Intl.lock(c)
	if not lk.is_empty():
		var named := "SQUAD NAMED - INJURY SWAPS ONLY" if Ui.phone else "SQUAD NAMED FOR %s - ONLY INJURED OR SUSPENDED PLAYERS CAN BE REPLACED" % lk["what"]
		bar(root, named, Pal.RED.darkened(0.2), Color.WHITE, 12, true)
	else:
		var day := Intl.next_naming(c)
		var when := ("NAMED %s" if Ui.phone else "NEXT SQUAD NAMED ON %s (%d DAYS)") % ([DateUtil.format_short(day)] if Ui.phone else [DateUtil.format_short(day), day - c.date]) if day > 0 else "PICK YOUR SQUAD"
		bar(root, "FREE TO PICK - " + when, Pal.GREEN.darkened(0.2), Color.WHITE, 12, true)
	status = label(root, "", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var r := hrow(root, 2)
	for t in TABS:
		var text: String = t[1]
		if t[0] == "squad":
			text += " (%d/%d)" % [nat.player_ids.size(), Intl.SQUAD]
		var b := expand(btn(r, text, Pal.BLUE if t[0] == tab else Pal.PURPLE, func():
			params["tab"] = t[0]
			Router.goto("callups", params), 18)) as SwosButton
		b.text_size = 8
	content = scroll_list(root, 1)
	var foot := hrow(root, 3)
	expand(btn(foot, "BACK", Pal.RED, func(): Router.goto("hub"), 24))
	expand(btn(foot, "AUTO PICK", Pal.AMBER, func():
		Intl.auto_pick(c)
		GameState.commit()
		params["tab"] = "squad"
		Router.goto("callups", params), 24))
	match tab:
		"search":
			_search()
		"starred":
			_list(Intl.scouted(c).map(func(pid): return c.player(pid)).filter(func(p): return p != null), "STAR PLAYERS ON THEIR PROFILES TO KEEP AN EYE ON THEM.")
		_:
			_squad()


func _squad() -> void:
	var c := career()
	var squad := c.club_players(nat.id)
	var keepers := squad.filter(func(p): return p.position == "GK").size()
	bar(content, "%d CALLED UP - %d KEEPER%s (%d NEEDED)" % [squad.size(), keepers, "" if keepers == 1 else "S", Intl.KEEPERS], Pal.AMBER if keepers >= Intl.KEEPERS else Pal.RED, Color.WHITE, 12, true)
	_list(squad, "NOBODY CALLED UP YET - SEARCH, OR AUTO PICK.")


func _search() -> void:
	var c := career()
	var pos := str(params.get("pos", ""))
	var rat_i := int(params.get("rat", 0))
	var age_i := int(params.get("age", 0))
	# The league filter: a country code ("" = all), chosen in a CountryPicker.
	var league := str(params.get("nat", "")) if typeof(params.get("nat", "")) == TYPE_STRING else ""
	var rp := hrow(content, 2)
	var all_pos: Array = [""] + Positions.ALL
	for p in all_pos:
		# Phones: two rows, so the labels fit.
		if Ui.phone and p == all_pos[6]:
			rp = hrow(content, 2)
		var pb := expand(btn(rp, "ALL" if p == "" else p, Pal.BLUE if p == pos else Pal.PURPLE, func():
			params["pos"] = p
			Router.goto("callups", params), 16)) as SwosButton
		pb.text_size = 8
	var r := hrow(content, 2)
	_cycle(r, "rat", "RATING " + ("ANY" if rat_i == 0 else "%.1f+" % RATINGS[rat_i]), RATINGS.size())
	_cycle(r, "age", "AGE " + ("ANY" if AGES[age_i] == 99 else "<=%d" % AGES[age_i]), AGES.size())
	var lb := expand(btn(r, "LEAGUE " + ("ALL" if league == "" else World.country_name(league)), Pal.AMBER, func():
		CountryPicker.open(self, _leagues_played_in(), league, func(code):
			params["nat"] = code
			Router.goto("callups", params)), 18)) as SwosButton
	lb.text_size = 8
	var found := []
	for p in c.players.values():
		if p.nationality != nat.country or p.youth:
			continue
		if pos != "" and p.position != pos:
			continue
		if rat_i > 0 and p.rating < RATINGS[rat_i]:
			continue
		if p.age > AGES[age_i]:
			continue
		var club := c.club(p.club_id)
		if club == null or Intl.is_nation(club.id) or (league != "" and club.country != league):
			continue
		found.append(p)
	found.sort_custom(func(a, b): return a.rating > b.rating if a.rating != b.rating else a.age < b.age)
	_list(found.slice(0, SHOW), "NOBODY MATCHES")
	if found.size() > SHOW:
		label(content, "SHOWING THE BEST %d OF %d" % [SHOW, found.size()], Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)


## The countries whose leagues have players of this nationality.
func _leagues_played_in() -> Array:
	var c := career()
	var seen := {}
	for p in c.players.values():
		if p.nationality == nat.country and not p.youth:
			var club := c.club(p.club_id)
			if club != null and not Intl.is_nation(club.id):
				seen[club.country] = true
	return seen.keys()


func _cycle(parent: Node, key: String, text: String, count: int) -> void:
	var b := expand(btn(parent, text, Pal.AMBER, func():
		params[key] = (int(params.get(key, 0)) + 1) % count
		Router.goto("callups", params), 18)) as SwosButton
	b.text_size = 8


## Player | club | pos | rating | status (SQUAD, starred, injured).
func _list(players: Array, empty_text: String) -> void:
	var c := career()
	content.add_child(CellRow.new([
		{"x": 0, "wf": 0.42, "t": "PLAYER", "bg": Pal.ORANGE},
		{"xf": 0.425, "wf": 0.29, "t": "CLUB", "bg": Pal.ORANGE},
		{"xf": 0.72, "wf": 0.07, "t": "POS", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
		{"xf": 0.795, "wf": 0.07, "t": "RAT", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
		{"xf": 0.87, "w": 0, "t": "", "bg": Pal.ORANGE},
	], 12))
	if players.is_empty():
		label(content, empty_text, Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var starred := Intl.scouted(c)
	players.sort_custom(func(a, b): return Positions.order(a.position) < Positions.order(b.position) if tab == "squad" and a.position != b.position else a.rating > b.rating)
	for p in players:
		var club := c.club(p.club_id)
		var in_squad := nat.player_ids.has(p.id)
		var state := "SQUAD" if in_squad else ("*" if starred.has(p.id) else "")
		var state_bg := Pal.GREEN.darkened(0.2) if in_squad else Pal.PANEL_DARK
		if not p.is_available():
			state = p.status_text()
			state_bg = Pal.RED.darkened(0.3)
		var shown: String = ("%s %s" % [p.first_name, p.last_name]).strip_edges().to_upper() if Ui.pc else p.display_name()
		var row := CellRow.new([
			{"x": 0, "wf": 0.42, "t": shown, "bg": Pal.CYAN if in_squad else Pal.PANEL},
			{"xf": 0.425, "wf": 0.29, "t": (club.name.to_upper() if Ui.pc else club.short_name) if club != null else "", "bg": Pal.kit_bg(club) if club != null else Pal.PANEL},
			{"xf": 0.72, "wf": 0.07, "t": p.position, "bg": Pal.PANEL_DARK, "al": Retro.CENTER, "pad": 0},
			{"xf": 0.795, "wf": 0.07, "t": "%.1f" % p.rating, "bg": Pal.CELL, "al": Retro.CENTER, "pad": 0},
			{"xf": 0.87, "w": 0, "t": state, "bg": state_bg, "al": Retro.CENTER, "pad": 0},
		], 13)
		row.make_pressable()
		row.pressed.connect(func(): Router.goto("player", {"pid": p.id, "back": "callups", "back_params": params.duplicate(), "ids": players.map(func(x): return x.id)}))
		content.add_child(row)
