class_name TransfersScreen
extends Screen
## The transfer market. Tabs:
##   SEARCH    - every player in the world, filtered by position, fee, rating,
##               age and country (best first)
##   LISTED    - the transfer list: players clubs want to sell, at their asking
##               price (same filters)
##   SHORTLIST - players you've starred on their profiles
##   BIDS      - your bids: replies, counter-offers and personal terms to answer
##   OFFERS    - other clubs' bids for your players: accept, reject or counter
##   DEALS     - the window's completed transfers
## params: tab, pos, fee, rat, age, nat (search filters)

const TABS := [["search", "SEARCH"], ["listed", "LISTED"], ["shortlist", "STARRED"], ["bids", "BIDS"], ["offers", "OFFERS"], ["deals", "DEALS"]]
## The position filter: one button each (params pos: "" for all).
const POS := ["GK", "RB", "CB", "LB", "RM", "CM", "LM", "AMC", "RW", "ST", "LW"]
const RATINGS := [0.0, 1.0, 2.0, 2.5, 3.0, 3.5, 4.0, 4.5]
const AGES := [99, 20, 23, 26, 30]
const SHOW := 60

var tab: String
var content: VBoxContainer
var tab_buttons := {}
## The players listed, in order (the profile's arrows step through them).
var shown: Array = []


func _ready() -> void:
	var c := career()
	var user := GameState.user_club()
	tab = params.get("tab", "search")
	var root := make_root(3, 2)
	bar(root, "TRANSFERS", Pal.TITLE, Pal.TITLE_TEXT, 16)
	var status := "WINDOW OPEN - %d DAYS LEFT" % Transfers.days_left(c) if Transfers.window_open(c) else "WINDOW CLOSED - OPENS 1 JAN / END OF SEASON"
	bar(root, status, Pal.GREEN.darkened(0.2) if Transfers.window_open(c) else Pal.RED.darkened(0.2), Color.WHITE, 12, true)
	bar(root, "BUDGET %s   WAGE ROOM %s/WK" % [Fmt.money(Transfers.budget(c, user)), Fmt.money(maxi(0, Transfers.wage_room(c, user)))], Pal.PANEL, Pal.YELLOW, 12)
	# Phones get the tabs in two rows of three so the labels (and counts) fit.
	var r := hrow(root, 2)
	for i in TABS.size():
		var t: Array = TABS[i]
		if Ui.phone and i == 3:
			r = hrow(root, 2)
		var text: String = t[1]
		var n := 0
		if t[0] == "bids":
			n = _count(c.transfers["bids"], ["countered", "terms"])
		elif t[0] == "offers":
			n = _count(c.transfers["offers"], ["open"])
		if n > 0:
			text += " (%d)" % n
		var b := expand(btn(r, text, Pal.PURPLE, _show.bind(t[0]), 18)) as SwosButton
		b.text_size = 8
		# Flashes while something there needs an answer.
		b.set_meta("waiting", n > 0)
		tab_buttons[t[0]] = b
	content = scroll_list(root, 1)
	btn(root, "BACK", Pal.RED, func(): Router.goto("hub"), 24)
	_show(tab)


func _count(list: Array, statuses: Array) -> int:
	var n := 0
	for b in list:
		if b["status"] in statuses:
			n += 1
	return n


func _show(t: String) -> void:
	tab = t
	params["tab"] = t
	for k in tab_buttons:
		tab_buttons[k].color = Pal.BLUE if k == t else Pal.PURPLE
		tab_buttons[k].flash = tab_buttons[k].get_meta("waiting", false) and k != t
	clear(content)
	shown = []
	match t:
		"search":
			_search(false)
		"listed":
			_search(true)
		"shortlist":
			_shortlist()
		"bids":
			_bids()
		"offers":
			_offers()
		"deals":
			_deals()


func _reload() -> void:
	Router.goto("transfers", params)


# --- search -------------------------------------------------------------------------

func _filter_button(parent: Node, key: String, text: String, count: int) -> void:
	var b := expand(btn(parent, text, Pal.AMBER, func():
		params[key] = (int(params.get(key, 0)) + 1) % count
		_reload(), 18)) as SwosButton
	b.text_size = 8


func _search(listed_only: bool) -> void:
	var c := career()
	var pos := str(params.get("pos", ""))
	if not POS.has(pos):
		pos = ""
	# The fee filter is a value (0 = any), cycled through levels scaled to the budget.
	var fee_max := int(params.get("fee", 0))
	if fee_max < 1000:
		fee_max = 0
	var rat_i := int(params.get("rat", 0))
	var age_i := int(params.get("age", 0))
	# The league filter: a country code ("" = all), chosen in a CountryPicker.
	var nat := str(params.get("nat", "")) if typeof(params.get("nat", "")) == TYPE_STRING else ""
	var rp := hrow(content, 2)
	var all_pos: Array = [""] + POS
	for p in all_pos:
		# Phones: two rows, so the labels fit.
		if Ui.phone and p == all_pos[6]:
			rp = hrow(content, 2)
		var pb := expand(btn(rp, "ALL" if p == "" else p, Pal.BLUE if p == pos else Pal.PURPLE, func():
			params["pos"] = p
			_reload(), 16)) as SwosButton
		pb.text_size = 8
	var r1 := hrow(content, 2)
	var levels := Transfers.fee_levels(Transfers.budget(c, c.club(c.user_club)))
	var fb := expand(btn(r1, "FEE " + ("ANY" if fee_max == 0 else "<" + Fmt.money(fee_max)), Pal.AMBER, func():
		var i := levels.find(fee_max)
		params["fee"] = levels[(i + 1) % levels.size()]
		_reload(), 18)) as SwosButton
	fb.text_size = 8
	_filter_button(r1, "rat", "RATING " + ("ANY" if rat_i == 0 else "%.1f+" % RATINGS[rat_i]), RATINGS.size())
	var r2 := hrow(content, 2)
	_filter_button(r2, "age", "AGE " + ("ANY" if AGES[age_i] == 99 else "<=%d" % AGES[age_i]), AGES.size())
	var lb := expand(btn(r2, "LEAGUE " + ("ALL" if nat == "" else World.country_name(nat)), Pal.AMBER, func():
		CountryPicker.open(self, _market_countries(), nat, func(code):
			params["nat"] = code
			_reload()), 18)) as SwosButton
	lb.text_size = 8
	spacer(content, 2)
	var found := []
	var pool: Array = []
	if listed_only:
		for pid in Transfers.listed_ids(c):
			pool.append(c.player(pid))
	else:
		pool = c.players.values()
	for p in pool:
		if p.club_id == c.user_club or p.youth:
			continue
		if pos != "" and p.position != pos:
			continue
		if rat_i > 0 and p.rating < RATINGS[rat_i]:
			continue
		if p.age > AGES[age_i]:
			continue
		if fee_max > 0 and (Transfers.list_price(c, p.id) if listed_only else p.value) > fee_max:
			continue
		var club := c.club(p.club_id)
		if nat != "" and club.country != nat:
			continue
		if not Finance.in_game(club):
			continue
		found.append(p)
	found.sort_custom(func(a, b): return a.rating > b.rating if a.rating != b.rating else a.value < b.value)
	_player_header("ASKING" if listed_only else "VALUE")
	for p in found.slice(0, SHOW):
		_player_row(p, listed_only)
	if found.is_empty():
		label(content, "NOBODY MATCHES", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	elif found.size() > SHOW:
		label(content, "SHOWING THE BEST %d OF %d" % [SHOW, found.size()], Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)


## Countries whose clubs are in the market (full squads, not background).
func _market_countries() -> Array:
	var seen := {}
	for club in career().clubs.values():
		if Finance.in_game(club):
			seen[club.country] = true
	return seen.keys()


func _cols() -> Array:
	# name x/w, club x/w, pos x, rating x, value x
	return [0, 92, 94, 62, 158, 184, 212] if Ui.phone else [0, 118, 120, 84, 206, 232, 262]


## Where the player, club, position, rating and money cells go. PC: the money
## in a fixed box at the right, POS and RAT beside it, and the player and club
## sharing the rest. Phone / tablet: fixed columns (_cols).
func _geometry() -> Array:
	if Ui.pc:
		return [{"x": 0, "wf": 0.45}, {"xf": 0.455, "w": -126}, {"xr": 124, "w": 24}, {"xr": 100, "w": 24}, {"xr": 74, "w": 0}]
	var L := _cols()
	return [{"x": L[0], "w": L[1]}, {"x": L[2], "w": L[3]}, {"x": L[4], "w": 24}, {"x": L[5], "w": 26}, {"x": L[6], "w": 0}]


## The five cells, each its geometry plus `extra` (text, colours, alignment).
func _place(extra: Array) -> Array:
	var g := _geometry()
	var out := []
	for i in g.size():
		var cell: Dictionary = g[i].duplicate()
		cell.merge(extra[i], true)
		out.append(cell)
	return out


func _player_header(money_title: String = "VALUE") -> void:
	content.add_child(CellRow.new(_place([
		{"t": "PLAYER", "bg": Pal.ORANGE},
		{"t": "CLUB", "bg": Pal.ORANGE},
		{"t": "POS", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
		{"t": "RAT", "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0},
		{"t": money_title, "bg": Pal.ORANGE, "al": Retro.RIGHT},
	]), 12))


func _player_row(p: Player, asking: bool = false) -> void:
	var c := career()
	var club := c.club(p.club_id)
	var blocked := Transfers.blocked_until(c, p.id) > 0
	var row := CellRow.new(_place([
		{"t": ("%s %s" % [p.first_name, p.last_name]).strip_edges().to_upper() if Ui.pc else p.display_name(), "bg": Pal.GREY if blocked else Pal.CYAN},
		{"t": club.name.to_upper() if Ui.pc else club.short_name, "bg": Pal.kit_bg(club)},
		{"t": p.position, "bg": Pal.PANEL_DARK, "al": Retro.CENTER, "pad": 0},
		{"t": "%.1f" % p.rating, "bg": Pal.CELL, "al": Retro.CENTER, "pad": 0},
		{"t": Fmt.money(Transfers.list_price(c, p.id) if asking else p.value), "bg": Pal.AMBER.darkened(0.4) if Transfers.is_listed(c, p.id) else Pal.PANEL_DARK, "al": Retro.RIGHT},
	]), 13)
	row.make_pressable()
	# The profile's arrows step through the list as shown (filled in as it's built).
	shown.append(p.id)
	row.pressed.connect(func(): Router.goto("player", {"pid": p.id, "back": "transfers", "back_params": params, "ids": shown}))
	content.add_child(row)


func _shortlist() -> void:
	var c := career()
	var list: Array = c.transfers["shortlist"]
	if list.is_empty():
		label(content, "OPEN A PLAYER'S PROFILE AND PRESS SHORTLIST TO KEEP AN EYE ON HIM.", Pal.DIM)
		return
	_player_header()
	for pid in list:
		var p := c.player(int(pid))
		if p != null:
			_player_row(p)


# --- bids and offers ---------------------------------------------------------------

func _deal_line(text: String, col: Color) -> void:
	var l := label(content, text, col)
	l.custom_minimum_size = Vector2(0, Ui.h(12))


func _bids() -> void:
	var c := career()
	var list: Array = c.transfers["bids"]
	if list.is_empty():
		label(content, "NO BIDS YET. FIND A PLAYER UNDER SEARCH AND PRESS MAKE BID ON HIS PROFILE.", Pal.DIM)
		return
	for b in list:
		var p := c.player(int(b["pid"]))
		var who := p.display_name() if p != null else "PLAYER"
		var club := c.club(p.club_id).short_name if p != null else ""
		spacer(content, 2)
		match b["status"]:
			"pending":
				_deal_line("%s (%s): %s BID - THEY'RE THINKING ABOUT IT" % [who, club, Fmt.money(int(b["fee"]))], Color.WHITE)
			"countered":
				_deal_line("%s (%s): THEY WANT %s (YOU OFFERED %s) - %s TO DECIDE" % [who, club, Fmt.money(int(b["ask"])), Fmt.money(int(b["last"])), Transfers.days_left_text(c, b)], Pal.YELLOW)
				var r := hrow(content, 2)
				expand(btn(r, "PAY " + Fmt.money(int(b["ask"])), Pal.GREEN, _act.bind("accept_counter", int(b["id"])), 18))
				expand(btn(r, "TALK", Pal.AMBER, func(): Router.goto("bid", {"pid": int(b["pid"]), "bid": int(b["id"])}), 18))
				expand(btn(r, "WALK AWAY", Pal.RED, _act.bind("walk", int(b["id"])), 18))
			"terms":
				_deal_line("%s: FEE %s AGREED. HE WANTS %s A WEEK - CONFIRM TO SIGN HIM" % [who, Fmt.money(int(b["fee"])), Fmt.money(int(b["wage"]))], Pal.LIME)
				var r := hrow(content, 2)
				expand(btn(r, "CONFIRM TRANSFER", Pal.GREEN, _act.bind("terms", int(b["id"])), 18))
				expand(btn(r, "DECLINE", Pal.RED, _act.bind("walk", int(b["id"])), 18))
			"done":
				_deal_line("%s SIGNED FOR %s" % [who, Fmt.money(int(b["fee"]))], Pal.LIME)
			"failed":
				_deal_line("%s: %s" % [who, b["note"]], Pal.DIM)


func _offers() -> void:
	var c := career()
	var list: Array = c.transfers["offers"]
	if list.is_empty():
		label(content, "NO OFFERS FOR YOUR PLAYERS. TRANSFER-LIST A PLAYER ON HIS PROFILE TO ATTRACT BIDS.", Pal.DIM)
		return
	for o in list:
		var p := c.player(int(o["pid"]))
		var who := p.display_name() if p != null else "PLAYER"
		var buyer := c.club(o["club"])
		spacer(content, 2)
		match o["status"]:
			"open":
				if p != null:
					# Tap his name for his profile; BACK comes straight back here.
					var name_row := CellRow.new([{"x": 0, "w": 0, "t": "%s  %s  %.1f  - PROFILE" % [who, p.position, p.rating], "bg": Pal.CYAN}], 13)
					name_row.make_pressable()
					name_row.pressed.connect(func(): Router.goto("player", {"pid": p.id, "back": "transfers", "back_params": params.duplicate()}))
					content.add_child(name_row)
				var agreed: bool = o.get("agreed", false)
				var head := "PRICE AGREED: " if agreed else ("FINAL OFFER: " if o.get("final", false) else "")
				_deal_line(head + "%s BID %s (VALUE %s) - %s TO DECIDE" % [buyer.name.to_upper(), Fmt.money(int(o["fee"])), Fmt.money(p.value) if p else "-", Transfers.days_left_text(c, o)], Pal.LIME if agreed else Pal.YELLOW)
				var r := hrow(content, 2)
				# Selling takes two taps: ACCEPT, then CONFIRM SALE.
				var sure := agreed or int(params.get("confirm", -1)) == int(o["id"])
				if sure:
					expand(btn(r, "CONFIRM SALE", Pal.LIME, _act.bind("accept_offer", int(o["id"])), 18))
				else:
					expand(btn(r, "ACCEPT", Pal.GREEN, _confirm.bind(int(o["id"])), 18))
				if not agreed:
					expand(btn(r, "COUNTER", Pal.AMBER, func(): Router.goto("bid", {"pid": int(o["pid"]), "offer": int(o["id"]), "ret": {"back": "transfers", "back_params": params.duplicate()}}), 18))
				expand(btn(r, "REJECT", Pal.RED, _act.bind("reject_offer", int(o["id"])), 18))
				if p != null:
					# Where he fits in your team, highlighted; BACK comes straight back here.
					btn(r, "SQUAD", Pal.BLUE, func(): Router.goto("squad", {"club": c.user_club, "highlight": p.id, "back": "transfers", "back_params": params.duplicate()}), 18).custom_minimum_size.x = 48
			"done":
				_deal_line("%s SOLD TO %s FOR %s" % [who, buyer.name.to_upper(), Fmt.money(int(o["fee"]))], Pal.LIME)
			"failed":
				_deal_line("%s BID FOR %s: %s" % [buyer.short_name, who, o.get("note", "ENDED")], Pal.DIM)


## First tap on ACCEPT: ask for a CONFIRM SALE.
func _confirm(id: int) -> void:
	var q := params.duplicate()
	q["confirm"] = id
	Router.goto("transfers", q)


func _act(what: String, id: int) -> void:
	var c := career()
	var err := ""
	match what:
		"accept_counter":
			err = Transfers.accept_counter(c, id)
		"walk":
			Transfers.walk_away(c, id)
		"terms":
			err = Transfers.accept_terms(c, id)
		"accept_offer":
			err = Transfers.accept_offer(c, id)
		"reject_offer":
			Transfers.reject_offer(c, id)
	if err != "":
		c.add_news(err)
	GameState.commit()
	_reload()


func _deals() -> void:
	var c := career()
	var list: Array = c.transfers["deals"]
	if list.is_empty():
		label(content, "NO DEALS YET THIS WINDOW.", Pal.DIM)
		return
	for d in list.slice(0, 80):
		var from := c.club(d["from"])
		var to := c.club(d["to"])
		var mine: bool = d["from"] == c.user_club or d["to"] == c.user_club
		# Date | player | from | > to | fee, all on one line.
		var club_w := 50 if Ui.phone else 62
		var fee_w := 44 if Ui.phone else 56
		var to_xr := fee_w + 2 + club_w
		var from_xr := to_xr + 2 + club_w
		var row := CellRow.new([
			{"x": 0, "w": 40, "t": DateUtil.format_short(int(d["d"])), "bg": Pal.PANEL, "fg": Pal.AMBER},
			{"x": 42, "w": -(from_xr + 2), "t": d["name"], "bg": Pal.CYAN, "fg": Pal.YELLOW if mine else Color.WHITE},
			{"xr": from_xr, "w": club_w, "t": from.short_name if from else "?", "bg": Pal.kit_bg(from) if from else Pal.PANEL},
			{"xr": to_xr, "w": club_w, "t": ">" + (to.short_name if to else "?"), "bg": Pal.kit_bg(to) if to else Pal.PANEL},
			{"xr": fee_w, "w": 0, "t": Fmt.money(int(d["fee"])), "bg": Pal.PANEL_DARK, "fg": Pal.LIME if mine else Color.WHITE, "al": Retro.RIGHT},
		], 13)
		content.add_child(row)
