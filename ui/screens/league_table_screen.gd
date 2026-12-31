class_name LeagueTableScreen
extends Screen
## League tables, cup groups / draws, latest results and stat leaderboards.
## params: comp (id), tab (table/results/goals/assists/clean/cards), then (screen for the exit button)
## The < > arrows cycle through the competition's own country; NATIONS opens any other.
const TABS := [["table", "TABLE"], ["results", "RESULTS"], ["goals", "SCORERS"], ["assists", "ASSISTS"], ["clean", "CLN SHEETS"], ["cards", "CARDS"]]
const COLS := ["PL", "W", "D", "L", "F", "A", "GD", "PTS"]
const COL_W := 31

var comp: Competition
var tab: String
var content: VBoxContainer
var tab_buttons := {}


func _ready() -> void:
	var c := career()
	comp = c.comps.get(params.get("comp", ""), GameState.user_league())
	tab = params.get("tab", "table")

	var root := make_root(3, 2)
	var top := hrow(root, 2)
	btn(top, "<", Pal.AMBER, _cycle.bind(-1), 18).custom_minimum_size.x = 28
	expand(bar(top, comp.name, Pal.TITLE, Pal.TITLE_TEXT, 18))
	btn(top, ">", Pal.AMBER, _cycle.bind(1), 18).custom_minimum_size.x = 28
	for row_i in 2:
		var r := hrow(root, 2)
		for t in TABS.slice(row_i * 3, row_i * 3 + 3):
			var label_text: String = "OVERVIEW" if t[0] == "table" and not comp.is_league() else t[1]
			var b := btn(r, label_text, Pal.PURPLE, _show.bind(t[0]), 18)
			expand(b)
			tab_buttons[t[0]] = b
	content = scroll_list(root, 1)
	var then: String = params.get("then", "")
	if then != "":
		btn(root, "CONTINUE", Pal.GREEN, func(): Router.goto(then), 24)
	else:
		var foot := hrow(root, 3)
		expand(btn(foot, "BACK", Pal.RED, func(): Router.goto(params.get("back", "hub"), params.get("back_params", {})), 24))
		expand(btn(foot, "WORLD", Pal.BLUE, func(): Router.goto("world", {"mode": "world"}), 24))
		if params.get("back", "hub") != "hub":
			hub_btn(foot)
	_show(tab)


func _cycle(dir: int) -> void:
	var order := []
	for cmp in career().country_comps(comp.country):
		order.append(cmp.id)
	var i := order.find(comp.id)
	var next: String = order[posmod(i + dir, order.size())]
	var p := params.duplicate()
	p["comp"] = next
	p["tab"] = tab
	Router.goto("tables", p)


func _show(t: String) -> void:
	tab = t
	for k in tab_buttons:
		tab_buttons[k].color = Pal.BLUE if k == t else Pal.PURPLE
	clear(content)
	match t:
		"table":
			_table()
		"results":
			_results()
		"goals":
			_leaders("g", "GOALS", false)
		"assists":
			_leaders("a", "ASSISTS", false)
		"clean":
			_leaders("cs", "CLEAN SHEETS", true)
		"cards":
			_leaders("cards", "CARDS", false)


# --- table ---------------------------------------------------------------------

func _zone(pos: int) -> Color:
	var n := comp.club_ids.size()
	if comp.country == World.HOME:
		if pos == 1:
			return Pal.GREEN
		if comp.tier == 1:
			if pos == n - 1:
				return Pal.AMBER
			if pos == n:
				return Pal.RED
			return Pal.PURPLE
		if pos <= 4:
			return Pal.BLUE
		if comp.tier < 4 and pos == n - 1:
			return Pal.AMBER
		if pos == n:
			return Pal.AMBER if comp.tier == 4 else Pal.RED
		return Pal.PURPLE
	var l := World.league(comp.id)
	if pos == 1 or pos <= int(l["up"]):
		return Pal.GREEN
	if pos <= int(l["up"]) + int(l["po"]):
		return Pal.BLUE
	if pos > n - int(l["down"]):
		return Pal.RED
	return Pal.PURPLE


func _table() -> void:
	if comp.kind == "euro":
		_euro_overview()
		return
	if comp.kind == "cont":
		_cont_overview()
		return
	if comp.kind == "intl":
		_intl_overview()
		return
	if comp.kind == "cup":
		_cup_overview()
		return
	if comp.kind == "playoff":
		_playoff_overview()
		return
	_table_header("TEAM")
	var rows := LeagueTable.build(career(), comp)
	var breaks := {}
	if comp.split_done:
		var at := 0
		for g in comp.groups.slice(0, comp.groups.size() - 1):
			at += (g as Array).size()
			breaks[at] = true
	for i in rows.size():
		if breaks.has(i):
			var line := ColorRect.new()
			line.color = Pal.YELLOW
			line.custom_minimum_size = Vector2(0, 2)
			content.add_child(line)
		_table_row(i, rows[i], _zone(i + 1), true)
	spacer(content, 6)
	_legend()


func _legend() -> void:
	var items := []
	if comp.country != World.HOME:
		var l := World.league(comp.id)
		items.append([Pal.GREEN, "CHAMPIONS" if comp.tier == 1 else "PROMOTED"])
		if int(l["po"]) > 0:
			items.append([Pal.BLUE, "PLAY-OFFS"])
		if int(l["down"]) > 0:
			items.append([Pal.RED, "RELEGATED"])
	else:
		match comp.tier:
			1:
				items = [[Pal.GREEN, "CHAMPIONS"], [Pal.AMBER, "PLAY-OFF"], [Pal.RED, "RELEGATED"]]
			4:
				items = [[Pal.GREEN, "PROMOTED"], [Pal.BLUE, "PLAY-OFFS"], [Pal.AMBER, "PYRAMID PLAY-OFF"]]
			_:
				items = [[Pal.GREEN, "PROMOTED"], [Pal.BLUE, "PLAY-OFFS"], [Pal.AMBER, "PLAY-OFF"], [Pal.RED, "DOWN"]]
	var cells := []
	var x := 0
	for it in items:
		cells.append({"x": x, "w": 8, "bg": it[0]})
		cells.append({"x": x + 9, "w": Retro.text_width(it[1]) + 6, "t": it[1], "fg": Pal.DIM})
		x += 9 + Retro.text_width(it[1]) + 10
	content.add_child(CellRow.new(cells, 10))
	if comp.split_round > 0:
		var note := "TOP SIX / BOTTOM SIX SPLIT AFTER MATCHDAY %d" % comp.split_round
		if comp.split_done:
			note = "SPLIT: BOTTOM SIX CANNOT FINISH ABOVE 7TH"
		if comp.country != World.HOME:
			var sp: Dictionary = World.league(comp.id).get("split", {})
			var bands := []
			for b in sp.get("groups", []):
				bands.append("%d-%d" % [int(b[0]), int(b[1])])
			note = "SPLITS INTO %s AFTER MATCHDAY %d%s. GROUPS KEEP THEIR PLACES." % [" / ".join(bands), comp.split_round, ", POINTS HALVED" if sp.get("halve", false) else ""]
		label(content, note, Pal.DIM)


# --- results -------------------------------------------------------------------

func _results() -> void:
	var fixtures := career().comp_fixtures(comp.id)
	var last_round := 0
	var next_round := 9999
	for f in fixtures:
		if f.played:
			last_round = maxi(last_round, f.round)
		else:
			next_round = mini(next_round, f.round)
	if last_round > 0:
		_round_block(fixtures, last_round, true)
	if next_round < 9999:
		spacer(content, 4)
		_round_block(fixtures, next_round, false)
	if last_round == 0 and next_round == 9999:
		label(content, "NO FIXTURES", Pal.DIM)


func _round_block(fixtures: Array, round_no: int, played: bool) -> void:
	var first: Fixture = null
	var list := []
	for f in fixtures:
		if f.round == round_no and f.played == played:
			list.append(f)
			if first == null:
				first = f
	if first == null:
		return
	var round_name := TieRow.round_title(comp, first)
	var title := "%s - %s" % ["RESULTS" if played else "NEXT", round_name]
	bar(content, "%s  %s" % [title, DateUtil.format_short(first.date)], Pal.PANEL, Color.WHITE, 12, true)
	for f in list:
		_tie_row(f)


func _tie_row(f: Fixture) -> void:
	var row := TieRow.build(career(), f)
	if row.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		row.pressed.connect(_open_report.bind(f.id))
	content.add_child(row)

# --- cups ----------------------------------------------------------------------

func _cup_overview() -> void:
	var winner: String = comp.data.get("winner", "")
	if winner != "":
		var club := career().club(winner)
		bar(content, "WINNERS: " + club.name.to_upper(), Pal.GOLD, Color.WHITE, 16, true)
		spacer(content, 4)
	# Knockout rounds, latest first.
	var fixtures := career().comp_fixtures(comp.id)
	var rounds: Array = comp.data.get("rounds", [])
	for i in range(int(comp.data.get("drawn", 0)) - 1, -1, -1):
		var rd: Dictionary = rounds[i]
		bar(content, "%s  %s" % [rd["label"], DateUtil.format_short(int(rd["date"]))], Pal.PANEL, Color.WHITE, 12, true)
		for f in fixtures:
			if f.round == int(rd["round"]):
				_tie_row(f)
		if i == int(comp.data["drawn"]) - 1 and (comp.data["carry"] as Array).size() > 0:
			var names := []
			for id in comp.data["carry"]:
				names.append(career().club(id).short_name)
			label(content, "BYES: " + ", ".join(names), Pal.DIM)
		spacer(content, 4)
	# Upcoming rounds not yet drawn.
	for i in range(int(comp.data.get("drawn", 0)), rounds.size()):
		var rd: Dictionary = rounds[i]
		var extra := ""
		if rd.has("enter") and (rd["enter"] as Array).size() > 0:
			extra = " - %d CLUBS ENTER" % (rd["enter"] as Array).size()
		label(content, "%s  %s%s" % [rd["label"], DateUtil.format_short(int(rd["date"])), extra], Pal.DIM)
	# League Cup groups.
	if comp.groups.size() > 0:
		spacer(content, 4)
		for g in comp.groups.size():
			_group_table(g)
		label(content, "WIN 3 PTS. DRAWS GO TO PENALTIES: WINNER 2, LOSER 1. GROUP WINNERS AND THE 3 BEST RUNNERS-UP JOIN THE 5 SEEDED CLUBS IN THE LAST 16.", Pal.DIM)


## European competition: winner, knockout rounds (latest first), the
## league-phase table and the qualifying rounds.
func _euro_overview() -> void:
	var c := career()
	var winner: String = comp.data.get("winner", "")
	if winner != "":
		bar(content, "WINNERS: " + c.club(winner).name.to_upper(), Pal.GOLD, Color.WHITE, 16, true)
		spacer(content, 4)
	var fixtures := c.comp_fixtures(comp.id)
	for r in range(Europe.KO_BASE + Europe.KO_NAMES.size(), Europe.KO_BASE, -1):
		var ties := Europe._ties(comp, r)
		if ties.is_empty():
			continue
		bar(content, Europe.KO_NAMES[r - Europe.KO_BASE - 1], Pal.PANEL, Color.WHITE, 12, true)
		_euro_ties(ties)
	var lp: Array = comp.data.get("lp", [])
	if not lp.is_empty():
		_table_header("LEAGUE PHASE")
		var rows := Europe.table(c, comp)
		for i in rows.size():
			var zone := Pal.GREEN if i < 8 else (Pal.BLUE if i < 24 else Pal.RED)
			_table_row(i, rows[i], zone, true)
		spacer(content, 3)
		var cells := []
		var x := 0
		for it in [[Pal.GREEN, "ROUND OF 16"], [Pal.BLUE, "KO PLAY-OFF"], [Pal.RED, "OUT"]]:
			cells.append({"x": x, "w": 8, "bg": it[0]})
			cells.append({"x": x + 9, "w": Retro.text_width(it[1]) + 6, "t": it[1], "fg": Pal.DIM})
			x += 9 + Retro.text_width(it[1]) + 10
		content.add_child(CellRow.new(cells, 10))
		spacer(content, 4)
	var order: Array = comp.data.get("qual_order", [])
	for i in range(order.size() - 1, -1, -1):
		var qr: Dictionary = comp.data["qual"][order[i]]
		if not qr["drawn"]:
			continue
		bar(content, qr["name"], Pal.PANEL, Color.WHITE, 12, true)
		_euro_ties(Europe._ties(comp, int(qr["round"])))
		if not (qr["carry"] as Array).is_empty():
			label(content, "BYE: " + c.club(qr["carry"][0]).short_name, Pal.DIM)
		label(content, Europe.drop_text(qr), Pal.AMBER)
		spacer(content, 3)
	if lp.is_empty() and order.is_empty():
		label(content, "THE LEAGUE PHASE IS DRAWN IN LATE AUGUST.", Pal.DIM)
	label(content, "36 CLUBS, 8 GAMES EACH (TWO OPPONENTS FROM EACH POT). TOP 8 TO THE LAST 16, 9TH-24TH TO A TWO-LEGGED PLAY-OFF. TWO-LEGGED KNOCKOUTS, ONE-OFF FINAL AT %s." % str(comp.data.get("venue", "")).to_upper(), Pal.DIM)


## A continental competition: winner, knockout stages (latest first), then the
## groups or league stage, and how it works.
func _cont_overview() -> void:
	var c := career()
	var winner: String = comp.data.get("winner", "")
	if winner != "":
		bar(content, "WINNERS: " + c.club(winner).name.to_upper(), Pal.GOLD, Color.WHITE, 16, true)
		spacer(content, 4)
	var stages: Array = Continental.INFO[comp.id]["stages"]
	for k in range(stages.size(), 0, -1):
		var ties := Continental.ties(comp, Continental.KO_BASE + k)
		if ties.is_empty():
			continue
		bar(content, stages[k - 1], Pal.PANEL, Color.WHITE, 12, true)
		_euro_ties(ties)
	if comp.data["fmt"] == "groups":
		for g in comp.groups.size():
			_table_header("GROUP %s" % char(65 + g))
			var rows := Continental.group_table(c, comp, g)
			for i in rows.size():
				_table_row(i, rows[i], Pal.GREEN if i < 2 else (Pal.BLUE if i == 2 and comp.id == "SACL" else Pal.PURPLE), false)
			spacer(content, 3)
	elif comp.data["fmt"] == "league":
		_table_header("LEAGUE STAGE")
		var rows := Continental.league_table(c, comp)
		for i in rows.size():
			_table_row(i, rows[i], Pal.GREEN if i < 8 else Pal.RED, true)
		spacer(content, 3)
	label(content, Continental.describe(comp), Pal.DIM)


## International football: friendlies (latest results), or a tournament /
## qualifying competition (winner, knockouts latest first, then the groups).
func _intl_overview() -> void:
	var c := career()
	if comp.id == Intl.COMP:
		var played := c.comp_fixtures(comp.id).filter(func(f): return f.played)
		if played.is_empty():
			label(content, "FRIENDLIES ARE DRAWN THREE WEEKS BEFORE EACH INTERNATIONAL WINDOW.", Pal.DIM)
		var shown := 0
		for i in range(played.size() - 1, -1, -1):
			_tie_row(played[i])
			shown += 1
			if shown >= 40:
				break
		return
	var winner: String = comp.data.get("winner", "")
	if winner != "":
		bar(content, "WINNERS: " + c.club(winner).name.to_upper(), Pal.GOLD, Color.WHITE, 16, true)
		spacer(content, 4)
	for r in range(IntlComps.KO_BASE + 6, IntlComps.KO_BASE, -1):
		var ties := IntlComps.ties(comp, r)
		if ties.is_empty():
			continue
		var f: Fixture = c.fixtures[int(ties[0]["legs"][0])]
		bar(content, f.label.replace(" 1ST LEG", "").replace(" 2ND LEG", ""), Pal.PANEL, Color.WHITE, 12, true)
		_euro_ties(ties)
	var fmt: String = comp.data.get("fmt", "")
	var rounds := 3 if fmt == "finals" else int(comp.data.get("rounds", 6))
	# Qualifying leagues: about this many places per group (the rest of the
	# places go by points a game across the groups).
	var zone_places := 0
	if fmt == "zone":
		var z: Dictionary = IntlComps.DEF[comp.data["key"]]["zones"][comp.data["zone"]]
		var places := int(comp.data.get("places", z["places"]))
		zone_places = maxi(1, places / maxi(comp.groups.size(), 1))
		label(content, "%d PLACES AT THE %s, AND %d IN THE INTERCONTINENTAL PLAY-OFF." % [places, IntlComps.info(comp.data["key"])["name"], int(z.get("ic", 0))], Pal.DIM)
	for g in comp.groups.size():
		_table_header("GROUP %s" % char(65 + g) if comp.groups.size() > 1 or fmt != "zone" else "TABLE")
		var rows := LeagueTable.build_rounds(c, comp, comp.groups[g], 1, rounds)
		for i in rows.size():
			var colour := Pal.GREEN if i < 2 else (Pal.BLUE if i == 2 else Pal.PURPLE)
			if fmt == "zone":
				colour = Pal.GREEN if i < zone_places else Pal.PURPLE
			_table_row(i, rows[i], colour, false)
		spacer(content, 3)


func _euro_ties(ties: Array) -> void:
	var c := career()
	for t in ties:
		for fid in t["legs"]:
			_tie_row(c.fixtures[int(fid)])
		if (t["legs"] as Array).size() == 2:
			var agg := Playoffs.aggregate(c, t)
			if agg["winner"] != "":
				label(content, _agg_text(agg), Pal.LIME)
		spacer(content, 2)


func _agg_text(agg: Dictionary) -> String:
	var w: String = career().club(agg["winner"]).short_name
	var hi: int = maxi(agg["high_goals"], agg["low_goals"])
	var lo: int = mini(agg["high_goals"], agg["low_goals"])
	if hi == lo:
		return "%s WIN ON PENALTIES (AGG %d-%d)" % [w, hi, lo]
	return "%s WIN %d-%d ON AGGREGATE" % [w, hi, lo]


func _playoff_overview() -> void:
	var c := career()
	var winner: String = comp.data.get("winner", "")
	if winner != "":
		bar(content, "WINNERS: " + c.club(winner).name.to_upper(), Pal.GOLD, Color.WHITE, 16, true)
		spacer(content, 4)
	var stages: Array = Playoffs.ladder(comp)["stages"]
	var drawn := int(comp.data.get("drawn", 0))
	for i in range(drawn - 1, -1, -1):
		bar(content, stages[i]["name"], Pal.PANEL, Color.WHITE, 12, true)
		for t in comp.data["ties"]:
			if int(t["stage"]) != i:
				continue
			for fid in t["legs"]:
				_tie_row(c.fixtures[int(fid)])
			if (t["legs"] as Array).size() == 1:
				spacer(content, 3)
				continue
			var agg := Playoffs.aggregate(c, t)
			var txt := "AGGREGATE %s %d-%d %s" % [c.club(agg["high"]).short_name, agg["high_goals"], agg["low_goals"], c.club(agg["low"]).short_name]
			if agg["winner"] != "":
				txt = _agg_text(agg)
			label(content, txt, Pal.LIME if agg["winner"] != "" else Pal.DIM)
			spacer(content, 3)
	for i in range(drawn, stages.size()):
		var ties := []
		for spec in stages[i]["ties"]:
			ties.append("%s V %s" % [_ref_text(spec[0]), _ref_text(spec[1])])
		label(content, "%s: %s" % [stages[i]["name"], ", ".join(ties)], Pal.DIM)
	spacer(content, 4)
	var note := "TWO LEGS. THE HIGHER-PLACED CLUB IS AT HOME IN THE 2ND LEG, WHERE A LEVEL AGGREGATE GOES TO EXTRA TIME AND PENALTIES."
	if stages[stages.size() - 1].get("single", false):
		note += " THE FINAL IS ONE MATCH AT %s." % str(stages[stages.size() - 1].get("venue", "")).to_upper()
	label(content, note, Pal.DIM)


func _ref_text(ref: Array) -> String:
	match ref[0]:
		"W":
			return "WINNER"
		"NL":
			return "NON-LEAGUE CHAMPION"
	return "%s %s" % [career().comps[ref[0]].short_name, ordinal(int(ref[1]))]


func _group_table(g: int) -> void:
	_table_header("GROUP %s" % char(65 + g))
	var rows := Cups.group_table(career(), comp, g)
	for i in rows.size():
		_table_row(i, rows[i], Pal.GREEN if i == 0 else (Pal.BLUE if i == 1 else Pal.PURPLE), false)
	spacer(content, 3)


## Column layout. Phones drop goals for / against to fit 270px; PC spreads
## the table across its wider column.
func _cols() -> Dictionary:
	if Ui.pc:
		return {"team_w": 196, "x": 216, "w": 50, "keys": ["pl", "w", "d", "l", "f", "a", "gd", "pts"], "names": COLS}
	if Ui.phone:
		return {"team_w": 78, "x": 96, "w": 27, "keys": ["pl", "w", "d", "l", "gd", "pts"], "names": ["PL", "W", "D", "L", "GD", "PTS"]}
	return {"team_w": 84, "x": 102, "w": COL_W, "keys": ["pl", "w", "d", "l", "f", "a", "gd", "pts"], "names": COLS}


func _table_header(title: String) -> void:
	var c := _cols()
	var header := [{"x": 0, "w": 15, "t": ""}, {"x": 16, "w": c["team_w"], "t": title, "bg": Pal.ORANGE}]
	for i in c["names"].size():
		header.append({"x": c["x"] + i * c["w"], "w": c["w"] - 1, "t": c["names"][i], "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0})
	content.add_child(CellRow.new(header, 12))


func _table_row(i: int, r: Dictionary, zone: Color, highlight_mine: bool) -> void:
	var c := _cols()
	var club := career().club(r["club"])
	var mine := club.id == career().user_club
	var fg := Pal.YELLOW if mine else Color.WHITE
	var cells := [
		{"x": 0, "w": 15, "t": str(i + 1), "al": Retro.RIGHT, "pad": 1, "fg": fg},
		{"x": 16, "w": c["team_w"], "t": club.short_name, "bg": zone, "fg": fg},
	]
	var keys: Array = c["keys"]
	for k in keys.size():
		var v: int = r[keys[k]]
		var txt := ("+%d" % v) if keys[k] == "gd" and v > 0 else str(v)
		var bg := Pal.SELECT.darkened(0.2) if mine and highlight_mine else Pal.CELL
		cells.append({"x": c["x"] + k * c["w"], "w": c["w"] - 1, "t": txt, "bg": bg, "al": Retro.CENTER, "pad": 0})
	var row := CellRow.new(cells, 12)
	row.make_pressable()
	var here := params.duplicate()
	here["comp"] = comp.id
	here["tab"] = tab
	row.pressed.connect(func(): Router.goto("team", {"club": club.id, "back": "tables", "back_params": here}))
	content.add_child(row)

func _open_report(fid: int) -> void:
	Router.goto("post_match", {"report": career().reports[str(fid)], "back": "tables"})


# --- leaderboards ----------------------------------------------------------------

func _leaders(key: String, title: String, keepers_only: bool) -> void:
	var list := []
	for p in career().players.values():
		if not p.stats.has(comp.id) or not comp.club_ids.has(p.club_id):
			continue
		if keepers_only and p.position != "GK":
			continue
		var s: Array = p.stats[comp.id]
		var v := 0
		var shown := ""
		if key == "cards":
			v = s[PlayerSeasonStats.R] * 3 + s[PlayerSeasonStats.Y]
			shown = "%dY %dR" % [s[PlayerSeasonStats.Y], s[PlayerSeasonStats.R]]
		else:
			v = s[PlayerSeasonStats.STAT_KEYS.find(key)]
			shown = str(v)
		if v > 0:
			list.append([v, p, shown, PlayerSeasonStats.apps(s), PlayerSeasonStats.avg_rating(s)])
	list.sort_custom(func(a, b):
		if a[0] != b[0]:
			return a[0] > b[0]
		return a[4] > b[4])
	# [player x, player w, club x, club w, app x, avg x (-1 = hidden), value x]
	var L := [18, 100, 120, 66, 188, -1, 216] if Ui.phone else ([18, 250, 272, 190, 466, 504, 542] if Ui.pc else [18, 124, 144, 84, 230, 262, 294])
	var head := [
		{"x": L[0], "w": L[1], "t": "PLAYER", "bg": Pal.ORANGE},
		{"x": L[2], "w": L[3], "t": "CLUB", "bg": Pal.ORANGE},
		{"x": L[4], "w": 26 if Ui.phone else 30, "t": "APP", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
		{"x": L[6], "w": 0, "t": title if title.length() <= 7 else title.left(5), "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
	]
	if L[5] >= 0:
		head.append({"x": L[5], "w": 30, "t": "AVG", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0})
	content.add_child(CellRow.new(head, 12))
	if list.is_empty():
		label(content, "NO %s YET" % title, Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	for i in mini(list.size(), 25):
		var e: Array = list[i]
		var p: Player = e[1]
		var club := career().club(p.club_id)
		var mine := club.id == career().user_club
		var cells := [
			{"x": 0, "w": 17, "t": str(i + 1), "al": Retro.RIGHT, "pad": 1},
			{"x": L[0], "w": L[1], "t": p.display_name(), "bg": Pal.CYAN, "fg": Pal.YELLOW if mine else Color.WHITE},
			{"x": L[2], "w": L[3], "t": club.short_name, "bg": Pal.kit_bg(club)},
			{"x": L[4], "w": 26 if Ui.phone else 30, "t": str(e[3]), "bg": Pal.CELL, "al": Retro.CENTER, "pad": 0},
			{"x": L[6], "w": 0, "t": e[2], "bg": Pal.GREEN.darkened(0.2), "al": Retro.CENTER, "pad": 0},
		]
		if L[5] >= 0:
			cells.append({"x": L[5], "w": 30, "t": "%.1f" % e[4], "bg": Pal.CELL, "al": Retro.CENTER, "pad": 0})
		var row := CellRow.new(cells, 12)
		row.make_pressable()
		row.pressed.connect(func(): Router.goto("player", {"pid": p.id, "back": "tables", "back_params": {"comp": comp.id, "tab": tab}}))
		content.add_child(row)
