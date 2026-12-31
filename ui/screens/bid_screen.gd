class_name BidScreen
extends Screen
## Fee entry with +/- steppers (no keyboard needed) and live negotiation.
## params:
##   pid                    - the player
##   bid                    - an ongoing bid for him (talks, terms or a result)
##   offer                  - a CPU club's bid for your player: counter it
##   list = true            - put your player on the transfer list at a price
##   fee, msg               - the stepper value and the last reply (rebuilds)
##   ret                    - the profile's params, so BACK / DONE return to where
##                            you came from (e.g. TRANSFERS with your filters)
## Tap the player's name for his profile; BACK there returns here.

var p: Player
var fee := 0
var box: DrawBox
var mode := "buy"
var b: Dictionary = {}
var offer: Dictionary = {}
var msg := ""
var msg_col := Color.WHITE


func _ready() -> void:
	var c := career()
	p = c.player(int(params.get("pid", -1)))
	msg = params.get("msg", "")
	msg_col = params.get("msg_col", Color.WHITE)
	if params.get("list", false):
		mode = "list"
	elif params.has("offer"):
		mode = "sell"
		offer = Transfers.find(c.transfers["offers"], int(params["offer"]))
	elif params.has("bid"):
		b = Transfers.find(c.transfers["bids"], int(params["bid"]))
	fee = int(params.get("fee", 0))
	if fee <= 0:
		match mode:
			"list":
				fee = Transfers.list_price(c, p.id) if Transfers.is_listed(c, p.id) else p.value
			"sell":
				fee = Transfers.nice_fee(float(offer["fee"]) * 1.2)
			_:
				fee = int(b.get("last", 0)) if not b.is_empty() else Transfers.opening_bid(c, p)
	var titles := {"list": "TRANSFER LIST", "sell": "COUNTER-OFFER", "buy": "TRANSFER TALKS"}
	var root := make_root(6, 4)
	var club := c.club(p.club_id)
	bar(root, titles[mode], Pal.TITLE, Pal.TITLE_TEXT, 16)
	var who := CellRow.new([{"x": 0, "w": 0, "t": "%s  (%s)  - PROFILE" % [p.display_name(), club.name.to_upper()], "bg": Pal.kit_bg(club), "al": Retro.CENTER}], 14)
	who.make_pressable()
	who.pressed.connect(func(): Router.goto("player", {"pid": p.id, "back": "bid", "back_params": params}))
	root.add_child(who)
	box = DrawBox.new(96, _paint)
	root.add_child(box)
	var status: String = b.get("status", "")
	var stepping: bool = mode == "list" or (mode == "sell" and offer.get("status", "") == "open" and not offer.get("agreed", false)) or (mode == "buy" and (b.is_empty() or status == "countered"))
	if stepping:
		var r1 := hrow(root, 3)
		# Fixed steps, down on the first row and up on the second.
		for step in [-1000000, -100000, -10000, -1000]:
			expand(btn(r1, Transfers.step_label(step), Pal.AMBER, _nudge.bind(step), 24))
		var r2 := hrow(root, 3)
		for step in [1000, 10000, 100000, 1000000]:
			expand(btn(r2, Transfers.step_label(step), Pal.BLUE, _nudge.bind(step), 24))
	spacer(root)
	var foot := hrow(root, 3)
	match mode:
		"list":
			expand(btn(foot, "CANCEL", Pal.RED, _profile, 26)).size_flags_stretch_ratio = 0.6
			if Transfers.is_listed(c, p.id):
				expand(btn(foot, "UNLIST", Pal.AMBER, func():
					Transfers.unlist(c, p.id)
					GameState.commit()
					_profile(), 26)).size_flags_stretch_ratio = 0.6
			expand(btn(foot, "LIST HIM", Pal.GREEN, func():
				Transfers.set_listed(c, p.id, fee)
				c.add_news("%s TRANSFER-LISTED AT %s" % [p.display_name(), Fmt.money(fee)])
				GameState.commit()
				_profile(), 26))
		"sell":
			if offer.get("status", "") == "open" and offer.get("agreed", false):
				# They've agreed your price: nothing happens until you confirm.
				expand(btn(foot, "CALL IT OFF", Pal.RED, func():
					Transfers.reject_offer(c, int(offer["id"]))
					_again("YOU CALLED THE SALE OFF", Pal.RED), 26)).size_flags_stretch_ratio = 0.7
				expand(btn(foot, "CONFIRM SALE " + Fmt.money(int(offer["fee"])), Pal.LIME, func():
					var err := Transfers.accept_offer(c, int(offer["id"]))
					_again(err if err != "" else "SOLD!", Pal.RED if err != "" else Pal.LIME), 26))
			elif offer.get("status", "") == "open":
				expand(btn(foot, "BACK", Pal.RED, _to_transfers.bind("offers"), 26)).size_flags_stretch_ratio = 0.6
				# Keep them waiting: their bid stands a couple of days (TRANSFERS > OFFERS).
				expand(btn(foot, "STALL", Pal.AMBER, func():
					Transfers.stall_offer(c, int(offer["id"]))
					GameState.commit()
					_to_transfers("offers"), 26)).size_flags_stretch_ratio = 0.6
				if offer.get("final", false):
					expand(btn(foot, "ACCEPT " + Fmt.money(int(offer["fee"])), Pal.LIME, func():
						var err := Transfers.accept_offer(c, int(offer["id"]))
						_again(err if err != "" else "SOLD!", Pal.RED if err != "" else Pal.LIME), 26))
				expand(btn(foot, "ASK FOR THIS", Pal.GREEN, _counter_sell, 26))
			else:
				expand(btn(foot, "DONE", Pal.GREEN, _to_transfers.bind("offers"), 26))
		_:
			_buy_buttons(root, foot, status)


func _buy_buttons(root: Node, foot: HBoxContainer, status: String) -> void:
	var c := career()
	match status:
		"":
			expand(btn(foot, "CANCEL", Pal.RED, _profile, 26)).size_flags_stretch_ratio = 0.6
			expand(btn(foot, "MAKE BID", Pal.GREEN, _offer, 26))
		"countered":
			var mid := hrow(root, 3)
			expand(btn(mid, "PAY " + Fmt.money(int(b["ask"])), Pal.LIME, func():
				var err := Transfers.accept_counter(c, int(b["id"]))
				_again(err if err != "" else "FEE AGREED: HE WANTS %s A WEEK - CONFIRM THE TRANSFER" % Fmt.money(int(b["wage"])), Pal.RED if err != "" else Pal.LIME), 24))
			# Sleep on it: their price stands a couple of days (TRANSFERS > BIDS).
			btn(mid, "STALL", Pal.AMBER, func():
				Transfers.stall(c, int(b["id"]))
				GameState.commit()
				_to_transfers("bids"), 24).custom_minimum_size.x = 70
			root.move_child(mid, foot.get_index())
			expand(btn(foot, "WALK AWAY", Pal.RED, func():
				Transfers.walk_away(c, int(b["id"]))
				_again("YOU WALKED AWAY. NO BIDS FOR 30 DAYS.", Pal.RED), 26)).size_flags_stretch_ratio = 0.7
			expand(btn(foot, "OFFER", Pal.GREEN, _offer, 26))
		"terms":
			expand(btn(foot, "DECLINE", Pal.RED, func():
				Transfers.walk_away(c, int(b["id"]))
				_again("YOU TURNED HIM DOWN. NO BIDS FOR 30 DAYS.", Pal.RED), 26)).size_flags_stretch_ratio = 0.7
			# Over the wage room but the budget can cover it: signing tops it up.
			var extra := Transfers.top_up_needed(c, GameState.user_club(), int(b["fee"]), int(b["wage"]))
			var sign := "CONFIRM TRANSFER" if extra <= 0 else "CONFIRM (+%s/WK FROM BUDGET)" % Fmt.money(extra)
			expand(btn(foot, sign, Pal.GREEN if extra <= 0 else Pal.AMBER, func():
				var err := Transfers.accept_terms(c, int(b["id"]), true)
				_again(err if err != "" else "%s HAS SIGNED!" % p.display_name(), Pal.RED if err != "" else Pal.LIME), 26))
		_:
			expand(btn(foot, "DONE", Pal.GREEN, _to_transfers.bind("bids"), 26))


## Exactly the step (no rounding), never below 1K.
func _nudge(step: int) -> void:
	fee = maxi(1000, fee + step)
	msg = ""
	box.queue_redraw()


func _offer() -> void:
	var c := career()
	var r: Dictionary
	if b.is_empty():
		r = Transfers.bid(c, p.id, fee)
	else:
		r = Transfers.negotiate(c, int(b["id"]), fee)
	var colours := {"error": Pal.RED, "refused": Pal.RED, "accepted": Pal.LIME, "counter": Pal.YELLOW, "think": Pal.AMBER}
	var q := {"pid": p.id, "fee": fee, "msg": r["message"], "msg_col": colours.get(r["result"], Color.WHITE), "ret": params.get("ret", {})}
	if int(r["bid"]) >= 0:
		q["bid"] = int(r["bid"])
	GameState.commit()
	Router.goto("bid", q)


func _counter_sell() -> void:
	var r := Transfers.counter_offer(career(), int(offer["id"]), fee)
	_again(r["message"], Pal.LIME if r["result"] == "accepted" else (Pal.YELLOW if r["result"] == "counter" else Pal.RED))


## After a decision: save it, then show the result.
func _again(text: String, col: Color) -> void:
	GameState.commit()
	var q := params.duplicate()
	q["msg"] = text
	q["msg_col"] = col
	q["fee"] = fee
	Router.goto("bid", q)


func _profile() -> void:
	var ret: Dictionary = params.get("ret", {})
	Router.goto("player", ret if not ret.is_empty() else {"pid": p.id, "back": "transfers"})


## Back to where the talks started: TRANSFERS with your filters, if you came from there.
func _to_transfers(tab: String) -> void:
	var ret: Dictionary = params.get("ret", {})
	if ret.get("back", "") == "transfers":
		Router.goto("transfers", ret.get("back_params", {}))
	elif not ret.is_empty():
		Router.goto("player", ret)
	else:
		Router.goto("transfers", {"tab": tab})


func _paint(ci: Control) -> void:
	var c := career()
	var w := ci.size.x
	var user := c.club(c.user_club)
	Retro.bevel(ci, Rect2(0, 0, w, 96), Pal.PANEL_DARK)
	Retro.text_in(ci, Rect2(0, 4, w, 10), "%s  AGE %d  RATING %.1f" % [p.position, p.age, p.rating], Color.WHITE, Retro.CENTER)
	Retro.text_in(ci, Rect2(0, 16, w, 10), "VALUE %s   WAGE %s/WK" % [Fmt.money(p.value), Fmt.money(p.wage)], Pal.DIM, Retro.CENTER)
	var line := "YOUR BUDGET: %s" % Fmt.money(Transfers.budget(c, user))
	match mode:
		"sell":
			line = "THEIR BID: %s" % Fmt.money(int(offer.get("fee", 0)))
			if offer.get("status", "") == "open":
				line += " - " + Transfers.days_left_text(c, offer)
		"list":
			line = "SET HIS ASKING PRICE"
		_:
			if b.get("status", "") == "terms":
				line = "WAGE ROOM AFTER THE FEE: %s/WK" % Fmt.money(Transfers.wage_room(c, user, int(b["fee"])))
			elif b.get("status", "") == "countered":
				line = "THEY WANT %s (ROUND %d/%d) - %s" % [Fmt.money(int(b["ask"])), int(b["round"]), Transfers.MAX_ROUNDS, Transfers.days_left_text(c, b)]
			elif Transfers.is_listed(c, p.id):
				line = "LISTED AT %s - BUDGET %s" % [Fmt.money(Transfers.list_price(c, p.id)), Fmt.money(Transfers.budget(c, user))]
			elif b.is_empty():
				# What they'll want, so an opening bid isn't a shot in the dark.
				line = "ASKING ABOUT %s - BUDGET %s" % [Fmt.money(Transfers.asking_price(c, p)), Fmt.money(Transfers.budget(c, user))]
	Retro.text_in(ci, Rect2(0, 28, w, 10), line, Pal.AMBER, Retro.CENTER)
	var shown := fee
	if b.get("status", "") == "terms":
		shown = int(b["wage"])
	Retro.text_in(ci, Rect2(0, 42, w, 20), Fmt.money(shown) + ("/WK" if b.get("status", "") == "terms" else ""), Pal.LIME, Retro.CENTER, 16, true, 0)
	if msg != "":
		Retro.text_in(ci, Rect2(0, 68, w, 10), msg.left(58), msg_col, Retro.CENTER)
		if msg.length() > 58:
			Retro.text_in(ci, Rect2(0, 80, w, 10), msg.substr(58), msg_col, Retro.CENTER)
