class_name PlayerProfileScreen
extends Screen
## Player card: details, this season's stats per competition and a career
## table (past seasons, this season, lifetime totals).
## Small ▲ / ▼ arrows at the header's right step through the team (Up / Down keys too):
## `ids` if the opening screen passed its list, else the player's club squad
## in position order. They wrap round at the ends.
## params: pid, back (screen name), back_params (Dictionary), ids (Array of pids)

## The arrows' width (they stack at the header's right end).
const ARROW_W := 24

var p: Player
var list: VBoxContainer
var team: Array = []


func _ready() -> void:
	var c := career()
	p = c.player(int(params.get("pid", -1)))
	var root := make_root(3, 2)
	if p == null:
		label(root, "PLAYER NOT FOUND", Pal.RED, HORIZONTAL_ALIGNMENT_CENTER)
		spacer(root)
		btn(root, "BACK", Pal.RED, _back, 24)
		return
	var club := c.club(p.club_id)
	bar(root, club.name.to_upper(), Pal.kit_bg(club), Color.WHITE, 14, true)
	team = _team()
	# The header, with a slim pair of arrows tucked in at its right end.
	var top := hrow(root, 2)
	var head := DrawBox.new(44, _draw_header)
	top.add_child(head)
	expand(head)
	if team.size() > 1:
		var arrows := VBoxContainer.new()
		arrows.add_theme_constant_override("separation", 2)
		top.add_child(arrows)
		for d in [-1, 1]:
			var b := SwosButton.new("", Pal.PANEL_DARK.lightened(0.12), 21)
			b.custom_minimum_size.x = ARROW_W
			b.pressed.connect(_step.bind(d))
			b.add_child(_arrow_icon(d))
			arrows.add_child(b)
	list = scroll_list(root, 1)

	_detail("POSITION", "%s (%s)" % [Fmt.position_name(p.position), p.position])
	_detail("NATIONALITY", Nations.name_of(p.nationality))
	_detail("AGE", str(p.age) + ("  (YOUTH CALL-UP)" if p.youth else ""))
	if not p.loan_from.is_empty():
		var lender := c.club(p.loan_from)
		_detail("ON LOAN", "FROM %s UNTIL YOU SIGN A KEEPER" % (lender.name.to_upper() if lender != null else "ANOTHER CLUB"), Pal.CYAN)
	list.add_child(_stars_row())
	_detail("VALUE", Fmt.money(p.value))
	if Transfers.is_listed(c, p.id):
		_detail("TRANSFER LISTED", "ASKING " + Fmt.money(Transfers.list_price(c, p.id)), Pal.AMBER)
	elif p.club_id != c.user_club and p.loan_from.is_empty() and Transfers.in_market(c.club(p.club_id)):
		# Not shown before: bids at his value were often far short of it.
		_detail("ASKING", "ABOUT " + Fmt.money(Transfers.asking_price(c, p)))
	_detail("WAGE", Fmt.money(p.wage) + " A WEEK")
	var status := p.status_text()
	if not p.injury.is_empty():
		status = "%s - %s" % [p.injury["type"], status]
	_detail("STATUS", "FIT" if status == "" else status, Pal.LIME if status == "" else (Pal.AMBER if p.is_available() else Pal.RED))
	_national_detail()

	spacer(list, 4)
	bar(list, Fmt.season(c.season) + " SEASON", Pal.AMBER, Color.WHITE, 13, true)
	_season_table()
	spacer(list, 4)
	bar(list, "CAREER", Pal.AMBER, Color.WHITE, 13, true)
	_career_table()
	_national_buttons(root)
	# From CALL UPS, the national side is what matters: no club business.
	if params.get("back", "") != "callups":
		_market_buttons(root)
	# Just BACK: a profile is always one step from where it was opened.
	btn(root, "BACK", Pal.RED, _back, 24)


## His place in the manager's national team, with the other details.
func _national_detail() -> void:
	var c := career()
	var id := Intl.user_nation(c)
	if id == "" or p.nationality != c.club(id).country or p.youth:
		return
	var nat := c.club(id)
	var in_squad := nat.player_ids.has(p.id)
	_detail("NATIONAL TEAM", "IN YOUR %s SQUAD" % nat.name.to_upper() if in_squad else "ELIGIBLE FOR %s" % nat.name.to_upper(), Pal.LIME if in_squad else Pal.CYAN)


## The manager's national team: CALL UP / DROP and STAR (the scouting list)
## for a player of its nationality.
func _national_buttons(root: Node) -> void:
	var c := career()
	var id := Intl.user_nation(c)
	if id == "" or p.nationality != c.club(id).country or p.youth:
		return
	var nat := c.club(id)
	var in_squad := nat.player_ids.has(p.id)
	var r := hrow(root, 3)
	var err := str(params.get("nat_msg", ""))
	expand(btn(r, "DROP FROM SQUAD" if in_squad else "CALL UP", Pal.GREEN if not in_squad else Pal.RED, func():
		var why := Intl.toggle(c, p.id)
		var q := params.duplicate()
		q["nat_msg"] = why
		if why == "":
			GameState.commit()
		Router.goto("player", q), 20))
	var starred := Intl.scouted(c).has(p.id)
	expand(btn(r, "UNSTAR" if starred else "STAR", Pal.BLUE, func():
		Intl.toggle_scout(c, p.id)
		var q := params.duplicate()
		q.erase("nat_msg")
		Router.goto("player", q), 20))
	if err != "":
		label(root, err, Pal.RED, HORIZONTAL_ALIGNMENT_CENTER)


## Transfer actions: bid / shortlist for other clubs' players, transfer-list /
## release for your own.
func _market_buttons(root: Node) -> void:
	var c := career()
	if not Finance.in_game(c.club(p.club_id)):
		return
	if not p.loan_from.is_empty():
		return  # A loan player can't be listed, sold or released.
	var r := hrow(root, 3)
	if p.club_id == c.user_club:
		var listed := Transfers.is_listed(c, p.id)
		expand(btn(r, "LISTED " + Fmt.money(Transfers.list_price(c, p.id)) if listed else "TRANSFER LIST", Pal.AMBER, func():
			Router.goto("bid", {"pid": p.id, "list": true, "ret": params}), 20))
		var pay := p.wage * Transfers.SEVERANCE_WEEKS
		var confirm: bool = params.get("confirm_release", false)
		expand(btn(r, ("CONFIRM %s" % Fmt.money(pay)) if confirm else "RELEASE", Pal.RED, func():
			if not confirm:
				var q := params.duplicate()
				q["confirm_release"] = true
				Router.goto("player", q)
				return
			var err := Transfers.release(c, p.id)
			if err != "":
				c.add_news(err)
			Router.goto("squad"), 20))
		return
	var why := Transfers.cant_bid(c, p.id)
	var live := Transfers.active_bid(c, p.id)
	if not live.is_empty():
		why = ""
	var bid := expand(btn(r, "TALKS" if not live.is_empty() else "MAKE BID", Pal.GREEN, func():
		Router.goto("bid", {"pid": p.id, "bid": int(live["id"]), "ret": params} if not live.is_empty() else {"pid": p.id, "ret": params}), 20)) as SwosButton
	bid.disabled = why != ""
	var starred: bool = (c.transfers["shortlist"] as Array).has(p.id)
	expand(btn(r, "UNSHORTLIST" if starred else "SHORTLIST", Pal.BLUE, func():
		Transfers.toggle_shortlist(c, p.id)
		Router.goto("player", params), 20))
	if why != "":
		label(root, why, Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER)


func _back() -> void:
	Router.goto(params.get("back", "hub"), params.get("back_params", {}))


## The players the arrows step through: the opening screen's list, else the
## club's squad in position order (best first within a position).
func _team() -> Array:
	var c := career()
	var ids: Array = (params.get("ids", []) as Array).map(func(x): return int(x)).filter(func(pid): return c.player(pid) != null)
	if ids.has(p.id):
		return ids
	var squad := c.club_players(p.club_id)
	squad.sort_custom(func(a, b): return Positions.order(a.position) < Positions.order(b.position) if a.position != b.position else a.rating > b.rating)
	return squad.map(func(x): return x.id)


## The next (d = 1) or previous (-1) player, wrapping round.
func _step(d: int) -> void:
	if team.size() < 2:
		return
	var i := (team.find(p.id) + d + team.size()) % team.size()
	var q := params.duplicate()
	q["pid"] = team[i]
	q["ids"] = team
	q.erase("confirm_release")
	q.erase("nat_msg")
	Router.goto("player", q)


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_UP, KEY_DOWN]:
		_step(-1 if e.keycode == KEY_UP else 1)
		get_viewport().set_input_as_handled()


## A big triangle filling an arrow button (pointing up for d = -1).
func _arrow_icon(d: int) -> Control:
	var icon := Control.new()
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func():
		var s := icon.size
		var hw := minf(s.x * 0.22, 5.0)
		var hh := hw * 1.1
		var cx := s.x / 2.0
		var cy := s.y / 2.0
		var tip := cy - hh / 2.0 if d < 0 else cy + hh / 2.0
		var base := cy + hh / 2.0 if d < 0 else cy - hh / 2.0
		var pts := PackedVector2Array([Vector2(cx, tip), Vector2(cx - hw, base), Vector2(cx + hw, base)])
		icon.draw_colored_polygon(PackedVector2Array([pts[0] + Vector2(1, 1), pts[1] + Vector2(1, 1), pts[2] + Vector2(1, 1)]), Color(0, 0, 0, 0.45))
		icon.draw_colored_polygon(pts, Pal.YELLOW))
	return icon


func _draw_header(ci: Control) -> void:
	var w := ci.size.x
	Retro.bevel(ci, Rect2(0, 0, w, 44), Pal.PANEL_DARK)
	var club := career().club(p.club_id)
	Retro.pattern(ci, Vector2(6, 8), Retro.SHIRT, {"p": club.kit1, "s": club.kit2}, 3)
	Retro.text_in(ci, Rect2(6, 8, 27, 21), str(p.shirt), Color.WHITE, Retro.CENTER, 8, true, 0)
	var full := ("%s %s" % [p.first_name, p.last_name]).strip_edges().to_upper()
	var fsize := 16 if Retro.text_width(full, 16) <= w - 44 else 8
	Retro.text(ci, Vector2(40, 6 if fsize == 16 else 10), full, Color.WHITE, fsize)
	var has_flag := World.country(p.nationality).has("flag")
	if has_flag:
		Retro.flag(ci, Rect2(40, 29, 12, 7), p.nationality)
	var sub := "%s  -  %s" % [p.position, Nations.name_of(p.nationality)]
	Retro.text(ci, Vector2(56 if has_flag else 40, 28), sub, Pal.YELLOW)
	# Where the arrows have got to in the team (if there's room beside that).
	if team.size() > 1 and 56 + Retro.text_width(sub) < w - 64:
		Retro.text_in(ci, Rect2(w - 60, 28, 56, 9), "%d / %d" % [team.find(p.id) + 1, team.size()], Pal.DIM, Retro.RIGHT)


func _label_w() -> int:
	return 84 if Ui.phone else 110


func _detail(k: String, v: String, col: Color = Color.WHITE) -> void:
	list.add_child(CellRow.new([
		{"x": 0, "w": _label_w(), "t": k, "bg": Pal.PANEL},
		{"x": _label_w() + 2, "w": 0, "t": v, "bg": Pal.PANEL_DARK, "fg": col},
	], 13))


func _stars_row() -> Control:
	var lw := _label_w()
	var rating := p.rating
	return DrawBox.new(Ui.h(13), func(ci: Control):
		var h := ci.size.y
		Retro.bevel(ci, Rect2(0, 0, lw, h), Pal.PANEL)
		Retro.text_in(ci, Rect2(0, 0, lw, h), "RATING")
		Retro.bevel(ci, Rect2(lw + 2, 0, ci.size.x - lw - 2, h), Pal.PANEL_DARK)
		Retro.stars(ci, Vector2(lw + 6, floorf((h - 7) / 2.0)), rating)
		Retro.text(ci, Vector2(lw + 50, floorf((h - 7) / 2.0)), "%.1f / 5" % rating, Pal.DIM))


# --- tables ------------------------------------------------------------------------

## Column layout for the stat tables: first column label width, then numbers.
func _cols(first_w: int, keys: Array) -> Dictionary:
	var w := (Ui.PHONE_SIZE.x if Ui.phone else Ui.TABLET_SIZE.x) - 14
	var col_w := int((w - first_w) / keys.size())
	return {"first": first_w, "w": col_w}


func _stat_header(first: String, first_w: int, heads: Array) -> void:
	var c := _cols(first_w, heads)
	var cells := [{"x": 0, "w": first_w, "t": first, "bg": Pal.ORANGE}]
	for i in heads.size():
		cells.append({"x": first_w + 1 + i * c["w"], "w": c["w"] - 1, "t": heads[i], "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0})
	list.add_child(CellRow.new(cells, 12))


func _stat_row(first: String, first_w: int, vals: Array, bg: Color = Pal.CELL, first_bg: Color = Pal.PANEL) -> void:
	var c := _cols(first_w, vals)
	var cells := [{"x": 0, "w": first_w, "t": first, "bg": first_bg}]
	for i in vals.size():
		cells.append({"x": first_w + 1 + i * c["w"], "w": c["w"] - 1, "t": str(vals[i]), "bg": bg, "al": Retro.CENTER, "pad": 0})
	list.add_child(CellRow.new(cells, 12))


func _gk_or_def() -> bool:
	return p.position == "GK" or Positions.is_def(p.position)


func _season_table() -> void:
	var heads := ["APP", "G", "A", "CS" if _gk_or_def() else "Y", "R", "AVG"]
	var fw := 54 if Ui.phone else 90
	_stat_header("COMP", fw, heads)
	var any := false
	var ids: Array = p.stats.keys()
	ids.sort_custom(func(a, b): return _comp_rank(a) < _comp_rank(b))
	for comp_id in ids:
		var s: Array = p.stats[comp_id]
		if PlayerSeasonStats.apps(s) == 0:
			continue
		any = true
		var comp: Competition = career().comps.get(comp_id)
		var comp_name: String = comp.short_name if comp != null else comp_id
		_stat_row(comp_name, fw, [
			PlayerSeasonStats.apps(s), s[PlayerSeasonStats.G], s[PlayerSeasonStats.A],
			s[PlayerSeasonStats.CS] if _gk_or_def() else s[PlayerSeasonStats.Y], s[PlayerSeasonStats.R],
			"%.1f" % PlayerSeasonStats.avg_rating(s),
		])
	if not any:
		label(list, "NO APPEARANCES YET THIS SEASON", Pal.DIM)
		return
	var t := PlayerSeasonStats.season_row(p, career().season)
	_stat_row("TOTAL", fw, _vals(t), Pal.SELECT.darkened(0.3), Pal.PANEL_DARK)


## Leagues first, then cups, then play-offs (European competitions after domestic ones).
func _comp_rank(comp_id: String) -> int:
	var comp: Competition = career().comps.get(comp_id)
	if comp == null:
		return 99
	match comp.kind:
		"league":
			return comp.tier
		"cup":
			return 10
		"playoff":
			return 20
	return 30


func _vals(h: Array) -> Array:
	var avg := PlayerSeasonStats.row_avg(h)
	return [h[PlayerSeasonStats.H_AP], h[PlayerSeasonStats.H_G], h[PlayerSeasonStats.H_A],
		h[PlayerSeasonStats.H_CS] if _gk_or_def() else h[PlayerSeasonStats.H_Y], h[PlayerSeasonStats.H_R], "%.1f" % avg if avg > 0 else "-"]


func _career_table() -> void:
	var heads := ["APP", "G", "A", "CS" if _gk_or_def() else "Y", "R", "AVG"]
	var fw := 70 if Ui.phone else 130
	_stat_header("SEASON", fw, heads)
	var lifetime := PlayerSeasonStats.history_row(0, "")
	for h in p.history:
		var s: int = h[PlayerSeasonStats.H_S]
		var club_id: String = h[PlayerSeasonStats.H_C]
		var season_label := "EARLIER" if s == 0 else Fmt.season(s)
		if s != 0 and not Ui.phone and career().clubs.has(club_id):
			season_label += " " + career().club(club_id).short_name
		_stat_row(season_label, fw, _vals(h))
		lifetime = PlayerSeasonStats.add_rows(lifetime, h)
	var now := PlayerSeasonStats.season_row(p, career().season)
	var now_label := Fmt.season(career().season)
	if not Ui.phone:
		now_label += " " + career().club(p.club_id).short_name
	_stat_row(now_label, fw, _vals(now), Pal.CELL.lightened(0.15))
	lifetime = PlayerSeasonStats.add_rows(lifetime, now)
	_stat_row("LIFETIME", fw, _vals(lifetime), Pal.SELECT.darkened(0.3), Pal.PANEL_DARK)
	if not p.history.is_empty() and p.history[0][PlayerSeasonStats.H_S] == 0:
		label(list, "EARLIER = CAREER BEFORE THE %s SEASON" % Fmt.season(_first_season()), Pal.DIM)


## The first season listed on its own (older ones are in EARLIER).
func _first_season() -> int:
	var first := career().season
	for h in p.history:
		if h[PlayerSeasonStats.H_S] > 0:
			first = mini(first, h[PlayerSeasonStats.H_S])
	return first
