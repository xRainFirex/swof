extends SceneTree
## Scratch: what a successful Dumbarton needs before its board builds - the
## crowd it would draw at each reputation in each Scottish division against its
## ground, and what the stand would cost against what it could fund.
##   godot --headless --path . -s tests/_dum_ground_probe.gd


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var gs := root.get_node("GameState")
	gs.autosave = false
	Packs.enabled = false
	World.reload()
	var c := CareerFactory.create("DUM", 5)
	gs.career = c
	var dum := c.club("DUM")
	print("DUM start: rep %d league %s capacity %d scale %.3f balance %s" % [dum.reputation, dum.league, dum.capacity, Stadium.scale(dum), Fmt.money(dum.balance)])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grow="):
			_grow(c, dum, int(a.trim_prefix("--grow=")))
			quit(0)
			return
	var leagues := {}
	for cl in c.clubs.values():
		if cl.country == "SCO" and Finance.in_game(cl):
			if not leagues.has(cl.league):
				leagues[cl.league] = []
			leagues[cl.league].append(cl.reputation)
	for lg in leagues:
		var reps: Array = leagues[lg]
		reps.sort()
		print("%s: %d clubs, rep %d-%d, avg %.1f" % [lg, reps.size(), reps[0], reps[-1], Finance.avg_rep(lg)])
	var home_league := dum.league
	for lg in leagues:
		dum.league = lg
		var away := Finance.avg_rep(lg)
		print("--- DUM in %s (capacity %d, needs avg demand %d+ and 60%% sell-outs, two seasons running)" % [lg, dum.capacity, roundi(dum.capacity * 1.1)])
		for r in range(20, 81, 5):
			dum.reputation = r
			var demand := Finance.expected_crowd(dum) * (1.0 + away / 300.0) * Stadium.scale(dum)
			var growth := maxi(0, roundi(demand) - dum.capacity)
			var need := roundi(growth * Stadium.BUILD_SHARE)
			var what := "-"
			if growth >= dum.capacity * Stadium.TURN_SHARE:
				if need <= dum.capacity * Stadium.STAND_MAX:
					var seats := clampi(roundi(need / 500.0) * 500, Stadium.STAND_MIN, maxi(Stadium.STAND_MIN, roundi(dum.capacity * Stadium.STAND_MAX / 500.0) * 500))
					what = "stand +%d (%s)" % [seats, Fmt.money(seats * Stadium.STAND_COST * Stadium.ticket(dum))]
				else:
					var total := mini(mini(roundi((dum.capacity + need) * 0.95 / 1000.0) * 1000, roundi(dum.capacity * Stadium.NEW_MAX / 1000.0) * 1000), Stadium.MAX_CAPACITY)
					what = "new %d (%s)" % [total, Fmt.money(total * Stadium.NEW_COST * Stadium.ticket(dum))]
			var reserve := (Finance.weekly_wages(c, dum) + Finance.weekly_running(dum)) * Stadium.RESERVE_WEEKS
			var max_loan := roundi(Stadium.appetite(c, dum) * Finance.expected_weekly_income(dum) / float(Stadium.repayment(1000000, 8)) * 1000000)
			print("  rep %2d: crowd %6d  vs cap %d  -> %s   [ticket £%d, reserve %s, 8-yr loan up to %s]" % [r, roundi(demand), dum.capacity, what, Stadium.ticket(dum), Fmt.money(reserve), Fmt.money(max_loan)])
	dum.league = home_league
	quit(0)


## --grow=REP: a Dumbarton that has climbed to REP in the Premiership, summer by
## summer: its crowd, the board's decisions, the ground, and a year's profit
## (income less wages and running costs) into the bank.
func _grow(c: CareerState, dum: Club, rep: int) -> void:
	dum.league = "PREM"
	dum.reputation = rep
	dum.balance = 2000000
	for year in 30:
		var demand := Finance.expected_crowd(dum) * (1.0 + Finance.avg_rep("PREM") / 300.0) * Stadium.scale(dum)
		dum.ground["g"] = 19
		dum.ground["so"] = 19 if demand >= dum.capacity else 0
		dum.ground["dem"] = 19 * roundi(demand)
		dum.ground["att"] = 19 * mini(roundi(demand), dum.capacity)
		c.season += 1
		c.date = DateUtil.from_ymd(c.season, 7, 1)
		var news := Stadium.summer(c)
		for d in [DateUtil.from_ymd(c.season + 1, 1, 1), DateUtil.from_ymd(c.season + 1, 7, 1)]:
			c.date = d
			news.append_array(Stadium.open_due(c))
		var profit := (Finance.expected_weekly_income(dum) - Finance.weekly_wages(c, dum) - Finance.weekly_running(dum)) * 52
		dum.balance += roundi(profit)
		Stadium.repay(dum, 52.0)
		print("%d: crowd %6d ground %6d bank %8s debt %8s ticket £%d  %s" % [c.season, roundi(demand), dum.capacity, Fmt.money(dum.balance), Fmt.money(Stadium.debt(dum)), Stadium.ticket(dum), " | ".join(news)])
