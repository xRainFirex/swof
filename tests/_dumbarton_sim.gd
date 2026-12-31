extends SceneTree
## Scratch: a long Dumbarton career, trying to sign upgrades every window and
## logging why each attempt can't happen.
##   godot --headless --path . -s tests/_dumbarton_sim.gd -- --seasons=6 --seed=5

var gs: Node
var seasons := 6
var seed_ := 5
var boost := false
var amount := 0.6


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	gs = root.get_node("GameState")
	gs.autosave = false
	Packs.enabled = false
	World.reload()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seasons="):
			seasons = int(a.trim_prefix("--seasons="))
		elif a.begins_with("--seed="):
			seed_ = int(a.trim_prefix("--seed="))
		elif a.begins_with("--boost="):
			boost = true
			amount = float(a.trim_prefix("--boost="))
	var c := CareerFactory.create("DUM", seed_)
	gs.career = c
	if OS.get_cmdline_user_args().has("--buyerprobe"):
		# Share of the clubs that may bid for each of your players that could pay him.
		for start in ["DUM", "HEA", "CEL"]:
			var cc := CareerFactory.create(start, seed_)
			gs.career = cc
			var u := cc.club(start)
			var ok := 0
			var all := 0
			for p in cc.club_players(start):
				for b in cc.clubs.values():
					if b.id == u.id or not Finance.in_game(b) or b.reputation < u.reputation - 5 or b.reputation > u.reputation + 25:
						continue
					if p.value > Transfers.budget(cc, b):
						continue
					all += 1
					var w := Transfers.wage_demand(cc, p, b, RandomNumberGenerator.new())
					if w <= Transfers.wage_room(cc, b, p.value):
						ok += 1
			print("BUYERS %s: %d of %d buyer/player pairs can pay the wage (%.0f%%)" % [start, ok, all, 100.0 * ok / maxi(1, all)])
		quit(0)
		return
	if OS.get_cmdline_user_args().has("--askprobe"):
		# What a bid at the bid screen's default (his value) gets, per class of player.
		var tally := {}
		for p in c.players.values():
			var club := c.club(p.club_id)
			if club == null or club.country != "SCO" or not Finance.in_game(club) or p.club_id == "DUM" or p.youth:
				continue
			var kind := "listed" if Transfers.is_listed(c, p.id) else ("best" if Transfers._is_best(c, p) else ("starter" if Transfers._starter(c, p) else "reserve"))
			var ask := Transfers.asking_price(c, p)
			var res := "accept" if p.value >= ask else ("THINK" if p.value < ask * Transfers.THINK_SHARE or kind == "best" else "counter")
			var k := "%s/%s" % [kind, res]
			tally[k] = tally.get(k, 0) + 1
		print("ASK ", tally)
		quit(0)
		return
	if OS.get_cmdline_user_args().has("--reps"):
		_reps(c)
		quit(0)
		return
	if OS.get_cmdline_user_args().has("--probe"):
		_probe(c)
		for s in 2:
			last_try = 99999999  # No user transfers.
			_season(c)
			gs.start_next_season()
			_probe(c)
		quit(0)
		return
	if boost:
		# A manager who gets the best out of them: a squad good enough to go up.
		for p in c.club_players("DUM"):
			p.rating = minf(5.0, p.rating + amount)
			p.potential = maxf(p.potential, p.rating + 0.3)
		LineupAI.auto_select(c, c.club("DUM"))
	for s in seasons:
		_season(c)
		if not Jobs.managing(c) or c.user_club != "DUM":
			print("  -- no longer managing Dumbarton (%s)" % c.user_club)
			break
		var rev: Dictionary = gs.season_review()
		print("  promoted: %s" % str(rev.get("promoted", [])).contains("DUM"))
		gs.start_next_season()
		var dum := c.club("DUM")
		print("== after season %d: league %s, rep %d, pull %d, mgr rep %d, bal %d" % [c.season, dum.league, dum.reputation, Transfers.pull(c, dum), Jobs.rep(c), dum.balance])
		print("   wages %d/wk, income exp %d/wk recent %d/wk, wage_level %.2f, squad %d, XI mean %.2f" % [Finance.weekly_wages(c, dum), Finance.expected_weekly_income(dum), Finance.recent_weekly_income(dum), dum.wage_level, c.club_players("DUM").size(), PlayerGenerator.club_mean(dum)])
		var top := c.club_players("DUM")
		top.sort_custom(func(a, b): return a.wage > b.wage)
		print("   top wages: ", top.slice(0, 5).map(func(p): return "%.1f*/%d/%d" % [p.rating, p.age, p.wage]))
	quit(0)


var last_try := -999
var tally := {}


## Reputation over several seasons: a Dumbarton good enough to keep going up
## (rich, so money doesn't end it), every promoted Scottish club, and the
## world's mean reputation (inflation check).
func _reps(c: CareerState) -> void:
	last_try = 99999999
	boost = true
	var start_mean := _mean_rep(c)
	for s in seasons:
		for p in c.club_players("DUM"):
			p.rating = clampf(PlayerGenerator.club_mean(c.club("CEL")) - 0.2 + randf_range(-0.2, 0.2), 1.0, 5.0)
			p.potential = p.rating
		LineupAI.auto_select(c, c.club("DUM"))
		var guard := 0
		while not gs.season_over() and guard < 400:
			guard += 1
			c.club("DUM").balance = 50000000
			c.manager["conf"] = 80.0
			if gs.user_fixture() != null:
				LineupAI.repair(c, gs.user_club())
				gs.play_user_match()
				gs.continue_after_match()
			else:
				gs.advance_day()
		var rev: Dictionary = gs.season_review()
		var before := {}
		for id in rev["promoted"]:
			before[id] = c.club(id).reputation
		gs.start_next_season()
		var ups := []
		for id in before:
			var cl := c.club(id)
			if cl.country == "SCO":
				ups.append("%s %d->%d (%s)" % [id, before[id], cl.reputation, cl.league])
		var dum := c.club("DUM")
		print("== %d DUM %s rep %d stature %d | promoted SCO: %s | world mean rep %.2f (start %.2f)" % [c.season, dum.league, dum.reputation, Transfers.stature(c, dum), ", ".join(ups), _mean_rep(c), start_mean])
		for lg in ["PREM", "CHAMP", "L1", "L2"]:
			var r := []
			for cl in c.clubs.values():
				if cl.league == lg:
					r.append(cl.reputation)
			r.sort()
			print("   %s: %s" % [lg, str(r)])


func _mean_rep(c: CareerState) -> float:
	var t := 0.0
	var n := 0
	for cl in c.clubs.values():
		if Finance.in_game(cl):
			t += cl.reputation
			n += 1
	return t / maxi(1, n)


func _probe(c: CareerState) -> void:
	print("== %d" % c.season)
	for lg in ["PREM", "CHAMP", "L1", "L2"]:
		var rows := []
		for club in c.clubs.values():
			if club.league == lg:
				rows.append("%s r%d bal %dK bud %dK wage %dK inc %dK" % [club.id, club.reputation, club.balance / 1000, Transfers.budget(c, club) / 1000, Finance.weekly_wages(c, club) / 1000, Finance.expected_weekly_income(club) / 1000])
		print("  ", lg, ": ", " | ".join(rows))


func _season(c: CareerState) -> void:
	var guard := 0
	while not gs.season_over() and guard < 400:
		guard += 1
		if Transfers.window_open(c) and Jobs.managing(c) and c.date - last_try >= 12:
			last_try = c.date
			_window(c)
		if boost:
			c.manager["conf"] = 80.0
		if gs.user_fixture() != null:
			LineupAI.repair(c, gs.user_club())
			gs.play_user_match()
			gs.continue_after_match()
		else:
			gs.advance_day()


## Look at every realistic upgrade and say what stops it, then sign the best few.
func _window(c: CareerState) -> void:
	var user := c.club(c.user_club)
	var xi := []
	for i in Selection.XI:
		var pid: int = user.selection.slots[i]
		if pid >= 0 and c.players.has(pid):
			xi.append(c.players[pid])
	var worst_at := {}
	var mean := 0.0
	for p in xi:
		mean += p.rating
		if not worst_at.has(p.position) or p.rating < worst_at[p.position]:
			worst_at[p.position] = p.rating
	mean /= maxf(1, xi.size())
	var counts := {}
	var ok := []
	var budget := Transfers.budget(c, user)
	for p in c.players.values():
		if p.club_id == user.id or p.age > 31 or p.youth or not p.loan_from.is_empty() or not worst_at.has(p.position):
			continue
		if p.rating < worst_at[p.position] + 0.3 or p.rating > mean + 1.2:
			continue
		var seller := c.club(p.club_id)
		if seller == null or not Transfers.in_market(seller) or seller.country != "SCO":
			continue
		var why := ""
		if Transfers.not_for_sale(c, p, user) != "":
			why = "not for sale"
		elif Transfers.refuses(c, p, user):
			why = "player refuses"
		else:
			var fee := Transfers.asking_price(c, p)
			if fee > budget:
				why = "fee over budget"
			else:
				var w := Transfers.wage_demand(c, p, user, RandomNumberGenerator.new())
				if Transfers.top_up_needed(c, user, fee, w) < 0:
					why = "wage unaffordable"
				else:
					why = "possible"
					ok.append(p)
		counts[why] = counts.get(why, 0) + 1
	var d := DateUtil.to_dict(c.date)
	print("  %d-%02d-%02d %s rep %d pull %d | XI mean %.2f | budget %s room %s/wk | %s" % [d["year"], d["month"], d["day"], user.league, user.reputation, Transfers.pull(c, user), mean, Fmt.money(budget), Fmt.money(Transfers.wage_room(c, user)), str(counts)])
	# Sign the best few that look possible, paying the asking price.
	ok.sort_custom(func(a, b): return a.rating - worst_at[a.position] > b.rating - worst_at[b.position])
	var signed := 0
	var outcomes := {}
	for p in ok.slice(0, 12):
		if signed >= 3:
			break
		var fee := Transfers.asking_price(c, p)
		var r := Transfers.bid(c, p.id, mini(Transfers.budget(c, user), roundi(fee * 1.1)))
		var res: String = r["result"]
		if res == "accepted":
			var err := Transfers.accept_terms(c, r["bid"], true)
			res = "signed" if err == "" else "terms: " + err.left(30)
			if err == "":
				signed += 1
				LineupAI.auto_select(c, user)
			else:
				Transfers.walk_away(c, r["bid"])
		elif res == "refused":
			res = "refused: " + str(r["message"]).left(40)
		outcomes[res] = outcomes.get(res, 0) + 1
	if not outcomes.is_empty():
		print("    bids: ", outcomes)
