class_name ManagementRecordScreen
extends Screen
## SWOS-style "management record": one season per page (arrows browse earlier
## seasons), trophies, how far the club went in each competition, all-matches
## record, the season's top scorer / assists / clean sheets / man of the match
## awards, the longest runs, and the manager's career total. ALL-TIME lists
## the best players and runs across every season under this manager.
## CLUB | NATIONAL TEAM tabs switch between the club record and the national
## team's (shown once the manager has had a national job).
## params: index (record to show; default latest), then (screen for EXIT;
## default hub), all (true = the all-time page), nat (true = national team)

const LAVENDER := Color("a898f0")

var records: Array
var national := false
var index := 0
var page: DrawBox
var prev_btn: SwosButton
var next_btn: SwosButton


func _ready() -> void:
	national = params.get("nat", false)
	records = ManagementRecord.national_records(career()) if national else ManagementRecord.all_records(career())
	index = clampi(int(params.get("index", records.size() - 1)), 0, maxi(0, records.size() - 1))
	if params.get("all", false):
		_all_time()
		return
	var root := make_root(4, 3)
	var top := hrow(root, 2)
	prev_btn = btn(top, "<", Pal.RED, _browse.bind(-1), 16)
	prev_btn.custom_minimum_size.x = 26
	expand(bar(top, "MANAGEMENT RECORD OF %s" % str(career().manager.get("name", "")).to_upper(), Pal.TITLE, Pal.TITLE_TEXT, 16))
	next_btn = btn(top, ">", Pal.RED, _browse.bind(1), 16)
	next_btn.custom_minimum_size.x = 26
	_tabs(root)
	page = DrawBox.new(0, _draw_page)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(page)
	var foot := hrow(root, 3)
	expand(btn(foot, "ALL-TIME", Pal.BLUE, func():
		var q := params.duplicate()
		q["all"] = true
		Router.goto("record", q), 18))
	expand(btn(foot, "EXIT", Pal.RED, func(): Router.goto(params.get("then", "hub")), 18))
	_update_arrows()


## Every season under this manager: top 10s and the best runs.
func _all_time() -> void:
	var at := ManagementRecord.all_time(records)
	var root := make_root(3, 2)
	bar(root, "ALL-TIME RECORDS OF %s" % str(career().manager.get("name", "")).to_upper(), Pal.TITLE, Pal.TITLE_TEXT, 16)
	_tabs(root)
	var list := scroll_list(root, 1)
	var r: Dictionary = at["runs"]
	label(list, "%d SEASON%s   %d TROPH%s" % [at["seasons"], "" if at["seasons"] == 1 else "S", at["trophies"], "Y" if at["trophies"] == 1 else "IES"], Pal.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	label(list, "LONGEST RUNS:  WON %d   DRAWN %d   LOST %d" % [r["w"], r["d"], r["l"]], Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	# [stat, heading, its column, the rate column: "90" per 90 minutes,
	# "%" per appearance, "MIN" total minutes]
	for sec in [["g", "TOP SCORERS", "G", "90"], ["a", "TOP ASSISTS", "A", "90"], ["cs", "MOST CLEAN SHEETS", "CS", "%"],
			["mm", "MAN OF THE MATCH AWARDS", "MOM", "%"], ["ap", "MOST APPEARANCES", "", "MIN"]]:
		spacer(list, 4)
		bar(list, sec[1], Pal.AMBER, Color.WHITE, 13, true)
		var rows: Array = at["tops"][sec[0]]
		if rows.is_empty():
			label(list, "NONE YET", Pal.DIM)
			continue
		var rate_head: String = {"90": sec[2] + "/90", "%": "PER GM", "MIN": "MINS"}[sec[3]]
		list.add_child(_stat_row("#", "PLAYER", "CLUB", "AP", sec[2], rate_head, true))
		for i in rows.size():
			var e: Dictionary = rows[i]
			var rate := ""
			match sec[3]:
				"90":
					rate = "%.2f" % ManagementRecord.per90(e, sec[0])
				"%":
					rate = "%d%%" % roundi(100.0 * int(e[sec[0]]) / maxi(1, int(e["ap"])))
				"MIN":
					rate = str(int(e.get("mi", 0)))
			list.add_child(_stat_row(str(i + 1), e["name"], str(e["club"]).to_upper(), str(e["ap"]),
				str(e[sec[0]]) if sec[2] != "" else "", rate, false))
	label(list, "AP = APPEARANCES. /90 = PER 90 MINUTES PLAYED. SEASONS SAVED BEFORE MINUTES WERE COUNTED ASSUME %d MINUTES A GAME." % ManagementRecord.EST_MINS, Pal.DIM)
	var foot := hrow(root, 3)
	expand(btn(foot, "SEASONS", Pal.BLUE, func():
		var q := params.duplicate()
		q.erase("all")
		Router.goto("record", q), 22))
	expand(btn(foot, "EXIT", Pal.RED, func(): Router.goto(params.get("then", "hub")), 22))


## CLUB | NATIONAL TEAM, once the manager has had a national job.
func _tabs(root: Control) -> void:
	if not national and Intl.user_nation(career()) == "" and ManagementRecord.national_records(career()).is_empty():
		return
	var r := hrow(root, 2)
	for t in [[false, "CLUB"], [true, "NATIONAL TEAM"]]:
		var b := expand(btn(r, t[1], Pal.BLUE if t[0] == national else Pal.PURPLE, func():
			var q := params.duplicate()
			q["nat"] = t[0]
			q.erase("index")
			Router.goto("record", q), 16)) as SwosButton
		b.text_size = 8


## One line of an all-time table: # | player | club | apps | stat | rate.
## The stat column is dropped for MOST APPEARANCES (`stat` "").
func _stat_row(n: String, player: String, club: String, ap: String, stat: String, rate: String, head: bool) -> CellRow:
	var cw := 46 if Ui.phone else 72
	var num := 26 if Ui.phone else 30
	var rw := 36 if Ui.phone else 44
	var hb := Pal.ORANGE
	var cells := [
		{"x": 0, "w": 18, "t": n, "bg": hb if head else Pal.PANEL, "al": Retro.RIGHT, "pad": 1},
		{"x": 20, "w": -(cw + num * 2 + rw + 8), "t": player, "bg": hb if head else Pal.CYAN},
		{"xr": cw + num * 2 + rw + 6, "w": cw, "t": club.left(8 if Ui.phone else 12), "bg": hb if head else Pal.PANEL_DARK},
		{"xr": num * 2 + rw + 4, "w": num, "t": ap, "bg": hb if head else Pal.PANEL, "al": Retro.CENTER, "pad": 0},
		{"xr": num + rw + 2, "w": num, "t": stat, "bg": hb if head else Pal.GREEN.darkened(0.2), "al": Retro.CENTER, "pad": 0},
		{"xr": rw, "w": 0, "t": rate, "bg": hb if head else Pal.PANEL_DARK, "al": Retro.CENTER, "pad": 0},
	]
	return CellRow.new(cells, 12 if head else 13)


func _browse(dir: int) -> void:
	index = clampi(index + dir, 0, records.size() - 1)
	_update_arrows()
	page.queue_redraw()


func _update_arrows() -> void:
	if records.is_empty():
		prev_btn.disabled = true
		next_btn.disabled = true
		return
	prev_btn.disabled = index <= 0
	next_btn.disabled = index >= records.size() - 1


func _centre(ci: Control, y: float, t: String, col: Color, size: int = 8) -> void:
	Retro.text_in(ci, Rect2(0, y, ci.size.x, 7 * size / 8 + 2), t, col, Retro.CENTER, size, true, 0)


func _record_line(ci: Control, y: float, r: Dictionary) -> void:
	var t := "PL %d   W %d   D %d   L %d   F %d   A %d" % [r["pl"], r["w"], r["d"], r["l"], r["f"], r["a"]]
	if Retro.text_width(t) > ci.size.x - 8:
		t = "PL %d  W %d  D %d  L %d  F %d  A %d" % [r["pl"], r["w"], r["d"], r["l"], r["f"], r["a"]]
	_centre(ci, y, t, Color.WHITE)


func _draw_page(ci: Control) -> void:
	var w := ci.size.x
	var h := ci.size.y
	if records.is_empty():
		_centre(ci, h * 0.4, "NO NATIONAL TEAM GAMES YET", Color.WHITE)
		_centre(ci, h * 0.4 + 14, "THE RECORD STARTS WITH YOUR FIRST MATCH IN CHARGE", LAVENDER)
		return
	var rec: Dictionary = records[index]
	# Centre the season block in the space above the pinned career total.
	var block := 210.0 + (rec["comps"] as Array).size() * 11
	var y := maxf(6.0, (h - 44 - block) * 0.4)

	# Trophies won that season, SWOS-style along the top: gold cup for a league
	# title, silver for a cup, a star for a play-off win.
	var trophies: Array = rec["trophies"]
	var tw := 24
	var tx := floorf((w - trophies.size() * tw) / 2.0)
	for i in trophies.size():
		var kind: String = trophies[i]
		var pos := Vector2(tx + i * tw + 3, y)
		match kind:
			"league":
				Retro.pattern(ci, pos, CUP, {"o": Pal.GOLD, "d": Pal.GOLD.darkened(0.45)}, 2)
			"cup":
				Retro.pattern(ci, pos, CUP, {"o": Color("d8dce8"), "d": Color("8088a0")}, 2)
			_:
				Retro.icon(ci, pos + Vector2(2, 2), "star", 2)
	y += 26

	_centre(ci, y, "%s SEASON" % Fmt.season(int(rec["season"])), Color.WHITE, 16)
	y += 20
	var club_name: String = str(rec["club_name"]).to_upper()
	var big := Retro.text_width(club_name, 16) <= w - 8
	_centre(ci, y, club_name, Color.WHITE, 16 if big else 8)
	y += 18 if big else 12
	var cl := career().club(str(rec["club"]))
	_centre(ci, y, "(NATIONAL TEAM)" if rec.get("national", false) else "(%s)" % (World.country_name(cl.country) if cl != null else ""), LAVENDER)
	y += 16

	var mid := floorf(w * 0.55)
	for c in rec["comps"]:
		var won: bool = c["won"]
		Retro.text_in(ci, Rect2(0, y, mid - 6, 10), c["name"], Color.WHITE, Retro.RIGHT, 8, true, 0)
		Retro.text_in(ci, Rect2(mid + 6, y, w - mid - 6, 10), c["result"], Pal.YELLOW if won else Color.WHITE, Retro.LEFT, 8, true, 0)
		y += 11
	y += 8
	_centre(ci, y, "ALL MATCHES", LAVENDER)
	y += 11
	_record_line(ci, y, rec["all"])
	y += 18
	_centre(ci, y, "SEASON'S BEST", LAVENDER)
	y += 11
	var top: Dictionary = rec["top"]
	var lines := [["GOALS", top["name"] if not top.is_empty() else "", top.get("goals", 0)]]
	for k in [["ASSISTS", "top_assists"], ["CLEAN SHEETS", "top_cs"], ["MAN OF MATCH", "top_mm"]]:
		var b: Dictionary = rec.get(k[1], {})
		lines.append([k[0], b.get("name", ""), b.get("n", 0)])
	# Labels and names as one block centred under the heading.
	var lw := 0.0
	var vw := 0.0
	var gap := 8.0
	for ln in lines:
		ln.append(("%s %d" % [ln[1], ln[2]]) if ln[1] != "" else "-")
		lw = maxf(lw, Retro.text_width(ln[0]))
		vw = maxf(vw, Retro.text_width(ln[3]))
	vw = minf(vw, w - lw - gap - 4)
	var x0 := floorf(maxf(2.0, (w - lw - gap - vw) / 2.0))
	for ln in lines:
		Retro.text_in(ci, Rect2(x0, y, lw, 10), ln[0], LAVENDER, Retro.RIGHT, 8, true, 0)
		Retro.text_in(ci, Rect2(x0 + lw + gap, y, w - x0 - lw - gap, 10), ln[3], Color.WHITE, Retro.LEFT, 8, true, 0)
		y += 11
	var runs: Dictionary = rec.get("runs", {})
	if not runs.is_empty():
		y += 4
		_centre(ci, y, "LONGEST RUNS:  WON %d   DRAWN %d   LOST %d" % [runs["w"], runs["d"], runs["l"]], Color.WHITE)

	# Career total pinned to the bottom of the page.
	var total := ManagementRecord.career_total(records)
	var by := maxf(y + 24, h - 34)
	_centre(ci, by, "CAREER TOTAL", Color.WHITE, 16)
	_record_line(ci, by + 20, total)


const CUP := [
	"o.ooooo.o",
	"o.ooooo.o",
	".ooooooo.",
	"..ooooo..",
	"...ooo...",
	"....o....",
	"....o....",
	"...ddd...",
	"..ooooo..",
]
