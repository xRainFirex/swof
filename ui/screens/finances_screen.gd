class_name FinancesScreen
extends Screen
## The user's club accounts: balance, this season's income and spending by
## category, wage bill and top earners, and previous seasons.

var club: Club
var list: VBoxContainer


func _ready() -> void:
	var c := career()
	club = GameState.user_club()
	var root := make_root(3, 2)
	bar(root, club.name.to_upper() + " - FINANCES", Pal.kit_bg(club), Color.WHITE, 16, true)
	root.add_child(DrawBox.new(46, _draw_balance))
	# PC: two columns - the season's accounts and the ground | standing, top
	# earners and history.
	var right_list: VBoxContainer = null
	if Ui.pc:
		var cols := columns(root, [1.0, 1.0], 6)
		list = scroll_list(cols[0], 1)
		right_list = scroll_list(cols[1], 1)
	else:
		list = scroll_list(root, 1)
	var red := Jobs.red_weeks(c)
	if red >= 0 and Jobs.managing(c):
		label(list, "IN THE RED FOR %d WEEK%s. THE BOARD WILL SACK YOU IF IT LASTS %d WEEKS." % [red, "" if red == 1 else "S", Jobs.RED_SACK_WEEKS], Pal.RED, HORIZONTAL_ALIGNMENT_CENTER)

	_heading(Fmt.season(c.season) + " SEASON SO FAR")
	for k in ["gate", "tv", "commercial", "prize", "europe"]:
		_money_row(Finance.LABELS[k], int(club.fin.get(k, 0)))
	_money_row("TOTAL INCOME", Finance.income(club.fin), true)
	spacer(list, 3)
	for k in ["wages", "running", "loan"]:
		if k != "loan" or int(club.fin.get(k, 0)) != 0:
			_money_row(Finance.LABELS[k], int(club.fin.get(k, 0)))
	_money_row("TOTAL SPENDING", -Finance.spending(club.fin), true)
	spacer(list, 3)
	_money_row("PROFIT / LOSS", Finance.income(club.fin) - Finance.spending(club.fin), true)
	spacer(list, 3)
	_money_row(Finance.LABELS["transfers"], int(club.fin.get("transfers", 0)))
	if int(club.fin.get("stadium", 0)) != 0:
		_money_row(Finance.LABELS["stadium"], int(club.fin.get("stadium", 0)))
	_money_row("TRANSFER BUDGET", Transfers.budget(c, club))

	_stadium()

	if right_list != null:
		list = right_list
	_heading("CLUB AND COUNTRY STANDING")
	var trend := "" if club.rep_trend == 0 else " (%s%d LAST SEASON)" % ["+" if club.rep_trend > 0 else "", club.rep_trend]
	_text_row("CLUB REPUTATION", "%d%s" % [club.reputation, trend])
	var rank := Europe.ranking(c).find(club.country)
	_text_row(World.country_name(club.country), Europe.ordinal(rank + 1) + " IN EUROPE" if rank >= 0 else ("OUTSIDE EUROPE" if not World.is_uefa(club.country) else "-"))
	for k in [["TV MONEY", "tv"], ["SPONSORSHIP", "com"], ["CROWDS", "crowd"], ["WAGE LEVELS", "wage"]]:
		_text_row(k[0], _percent(Standing.factor(club.country, k[1])))

	_heading("TOP EARNERS (PER WEEK)")
	var players := c.club_players(club.id)
	players.sort_custom(func(a, b): return a.wage > b.wage)
	for p in players.slice(0, 5):
		var row := CellRow.new([
			{"x": 0, "w": -76, "t": p.display_name(), "bg": Pal.CYAN},
			{"xr": 74, "w": 0, "t": Fmt.money(p.wage), "bg": Pal.CELL, "al": Retro.RIGHT},
		], 13)
		row.make_pressable()
		row.pressed.connect(func(): Router.goto("player", {"pid": p.id, "back": "finances"}))
		list.add_child(row)

	if not club.fin_history.is_empty():
		_heading("PREVIOUS SEASONS")
		for h in club.fin_history:
			var net := Finance.income(h["fin"]) - Finance.spending(h["fin"])
			list.add_child(CellRow.new([
				{"x": 0, "wf": 0.34, "t": Fmt.season(int(h["s"])), "bg": Pal.PANEL},
				{"xf": 0.35, "wf": 0.32, "t": _signed(net), "bg": Pal.GREEN.darkened(0.25) if net >= 0 else Pal.RED.darkened(0.25), "al": Retro.RIGHT},
				{"xf": 0.68, "wf": 0.32, "t": "BAL " + _signed(int(h["bal"])), "bg": Pal.PANEL_DARK, "al": Retro.RIGHT},
			], 13))
	spacer(list, 4)
	label(list, "GATES COME FROM HOME GAMES (SEMI-FINALS AND FINALS ARE SHARED). WAGES, STAFF AND RUNNING COSTS, TV MONEY AND SPONSORSHIP ARE WEEKLY. PRIZE MONEY IS PAID AT THE END OF THE SEASON. TV, SPONSORS, CROWDS AND WAGES RISE AND FALL WITH YOUR COUNTRY'S PLACE IN THE EURO RANKINGS (AGAINST YOUR FIRST SEASON), AND YOUR CLUB'S REPUTATION MOVES WITH ITS RESULTS EACH SUMMER. THE BOARD SETS TICKET PRICES EVERY SUMMER AND BUILDS WHEN THE GROUND KEEPS SELLING OUT, PAYING CASH, BORROWING OR WAITING AS FUNDS ALLOW.", Pal.DIM)
	btn(root, "BACK", Pal.RED, func(): Router.goto("hub"), 24)


func _heading(t: String) -> void:
	spacer(list, 4)
	bar(list, t, Pal.AMBER, Color.WHITE, 13, true)


func _signed(v: int) -> String:
	return ("-" if v < 0 else "") + Fmt.money(absi(v))


## The ground: capacity, prices, this season's gates, any building and loan.
## The board decides all of it; the manager can only name a new stadium.
func _stadium() -> void:
	_heading("STADIUM")
	_text_row(club.stadium.to_upper(), Stadium._thousands(club.capacity))
	_text_row("TICKETS (EURO NIGHTS)", "£%d (£%d)" % [Stadium.ticket(club), Stadium.ticket_for(club, "UCL")])
	var n := Stadium.games(club)
	_text_row("HOME GAMES SOLD OUT", "%d OF %d" % [Stadium.sold_out(club), n] if n > 0 else "NONE PLAYED")
	if Stadium.sold_out(club) > 0:
		_text_row("FANS TURNED AWAY A GAME", "ABOUT " + Stadium._thousands(Stadium.turned_away(club)))
	var proj := Stadium.project(club)
	if not proj.is_empty():
		var od := DateUtil.to_dict(int(proj["opens"]))
		var opens := "%s %d" % [DateUtil.MONTHS[od["month"] - 1], od["year"]]
		if proj["kind"] == "stand":
			_text_row("NEW STAND +" + Stadium._thousands(proj["seats"]), "OPENS " + opens)
		else:
			_text_row("NEW STADIUM " + Stadium._thousands(proj["full"]), "OPENS " + opens)
			var r := hrow(list, 3)
			var edit := LineEdit.new()
			edit.text = proj["name"]
			edit.max_length = Stadium.NAME_MAX
			edit.custom_minimum_size = Vector2(0, Ui.h(20))
			edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			edit.add_theme_color_override("font_color", Color.WHITE)
			r.add_child(edit)
			var rb := btn(r, "RENAME", Pal.BLUE, func():
				if Stadium.rename(club, edit.text):
					Router.goto("finances"), 20)
			rb.custom_minimum_size.x = 72
	if Stadium.debt(club) > 0:
		_text_row("STADIUM LOAN LEFT", Fmt.money(Stadium.debt(club)))
		_text_row("REPAYMENTS", Fmt.money(int(club.ground.get("repay", 0))) + "/WK")


func _percent(f: float) -> String:
	var p := roundi((f - 1.0) * 100.0)
	return "NO CHANGE" if p == 0 else "%s%d%%" % ["+" if p > 0 else "", p]


func _text_row(k: String, v: String) -> void:
	list.add_child(CellRow.new([
		{"x": 0, "w": -96, "t": k, "bg": Pal.PANEL},
		{"xr": 94, "w": 0, "t": v, "bg": Pal.PANEL_DARK, "al": Retro.RIGHT},
	], 13))


func _money_row(k: String, v: int, bold: bool = false) -> void:
	var col := Color.WHITE
	if bold:
		col = Pal.LIME if v >= 0 else Pal.RED
	list.add_child(CellRow.new([
		{"x": 0, "w": -96, "t": k, "bg": Pal.PANEL_DARK if bold else Pal.PANEL},
		{"xr": 94, "w": 0, "t": _signed(v), "bg": Pal.PANEL_DARK, "fg": col, "al": Retro.RIGHT},
	], 13))


func _draw_balance(ci: Control) -> void:
	var w := ci.size.x
	Retro.bevel(ci, Rect2(0, 0, w, 46), Pal.PANEL_DARK)
	Retro.text_in(ci, Rect2(0, 3, w, 10), "BANK BALANCE", Pal.DIM, Retro.CENTER)
	Retro.text_in(ci, Rect2(0, 13, w, 16), _signed(club.balance), Pal.LIME if club.balance >= 0 else Pal.RED, Retro.CENTER, 16, true, 0)
	var line := "WAGE BILL %s/WK   TICKETS £%d" % [Fmt.money(Finance.weekly_wages(career(), club)), Finance.ticket_price(club)]
	Retro.text_in(ci, Rect2(0, 33, w, 10), line, Color.WHITE, Retro.CENTER)
