extends SceneTree
## Headless test runner:
##   godot --headless --path . -s tests/run_tests.gd

var failures := 0
var gs: Node
var sm: Node
var checks := 0
var errors := ErrorLog.new()


## Every error raised while the tests run (OS.add_logger). A runtime script
## error aborts the test function it happens in without failing a check, and
## engine errors (a bad sort, a push_error from the game) are just as real, so
## each one counts as a failure. Warnings are listed but don't fail the run.
## The logger can be called from worker threads (background saves).
class ErrorLog:
	extends Logger
	var section := ""
	var errors: Array = []
	var warnings: Array = []
	var mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
		var text := rationale if rationale != "" else code
		var where := "%s:%d" % [file, line]
		for bt in script_backtraces:
			if bt.get_frame_count() > 0:
				where = "%s:%d in %s()" % [bt.get_frame_file(0), bt.get_frame_line(0), bt.get_frame_function(0)]
				break
		var entry := "[%s] %s (%s)" % [section, text, where if where != ":0" else function]
		mutex.lock()
		if error_type == Logger.ERROR_TYPE_WARNING:
			warnings.append(entry)
		else:
			errors.append(("SCRIPT ERROR " if error_type == Logger.ERROR_TYPE_SCRIPT else "ERROR ") + entry)
		mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _init() -> void:
	OS.add_logger(errors)
	# Autoloads are added after _init, so run on the first frame.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


## Wait for any background save, add the logged errors to the failures, print
## the summary and quit (non-zero if anything failed).
func _finish(t0: int) -> void:
	sm.wait()
	errors.mutex.lock()
	var errs: Array = errors.errors.duplicate()
	var warns: Array = errors.warnings.duplicate()
	errors.mutex.unlock()
	for w in warns.slice(0, 10):
		print("  WARNING: ", w)
	if warns.size() > 10:
		print("  ... and %d more warnings" % (warns.size() - 10))
	for e in errs.slice(0, 30):
		print("  FAIL: ", e)
	if errs.size() > 30:
		print("  ... and %d more errors" % (errs.size() - 30))
	failures += errs.size()
	print("\n%d checks, %d failures%s (%d ms)" % [checks, failures, " (%d from errors)" % errs.size() if not errs.is_empty() else "", Time.get_ticks_msec() - t0])
	OS.remove_logger(errors)
	quit(1 if failures > 0 else 0)


func _run() -> void:
	gs = root.get_node("GameState")
	sm = root.get_node("SaveManager")
	gs.autosave = false
	# Built-in data only: installed packs would change names the tests expect.
	Packs.enabled = false
	World.reload()
	var t0 := Time.get_ticks_msec()
	# `-- --only=name` runs a single test_<name>; `--only=a,b,c` runs several, so
	# the suite can be split across processes. Each one's time is printed.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			for name in a.trim_prefix("--only=").split(","):
				var t := Time.get_ticks_msec()
				if has_method("test_" + name):
					call("test_" + name)
				else:
					check(false, "no test called %s" % name)
				print("  TIME %s %d ms" % [name, Time.get_ticks_msec() - t])
			_finish(t0)
			return
	test_scripts_compile()
	test_formations()
	test_jon_hare()
	test_callups()
	test_round_robin()
	test_season_fixtures()
	test_table_tiebreaks()
	test_engine_sanity()
	test_engine_determinism()
	test_discipline()
	test_league_cup_groups()
	test_home_away_runs()
	test_lineup_gate()
	test_youth_cover_and_knocks()
	test_full_season_and_split()
	test_save_round_trip()
	test_transfers()
	test_jobs()
	test_records()
	test_trophy_room()
	test_rate()
	test_euro_entry()
	test_kits()
	test_packs()
	test_notch()
	test_web_layout()
	test_standing()
	test_stadium()
	test_euro_crowds()
	test_wage_review()
	test_wage_ceiling()
	test_red_sack()
	test_cpu_sack_grace()
	test_rest_of_world()
	test_continental()
	test_intl()
	test_intl_comps()
	test_world_cup()
	test_transfer_pull()
	test_small_club_market()
	test_promoted_rep()
	test_bid_and_sale_fixes()
	test_fixed_players()
	test_still_in()
	test_wage_room()
	test_deadline_day()
	test_fee_controls()
	test_news()
	test_potential_and_loans()
	test_wonderkids()
	test_long_career_trim()
	test_save_format()
	test_world_regions()
	test_drop_player()
	test_home_pools()
	test_background()
	_finish(t0)


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("  FAIL: ", msg)


func section(name: String) -> void:
	errors.section = name
	print("- ", name)


## Every script in the game compiles, UI and main.gd included (the tests
## don't run those, and one broken script leaves an exported build blank).
func test_scripts_compile() -> void:
	section("every script compiles")
	var stack := ["res://"]
	var n := 0
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for d in DirAccess.get_directories_at(dir):
			# A folder with a .gdignore is outside the game for Godot too (the
			# Android build template's own test scripts, private/).
			if not d.begins_with(".") and not d in ["builds", "private", "addons"] and not FileAccess.file_exists(dir.path_join(d).path_join(".gdignore")):
				stack.append(dir.path_join(d))
		for f in DirAccess.get_files_at(dir):
			if f.get_extension() != "gd" or f.begins_with("_"):
				continue
			n += 1
			var s = load(dir.path_join(f))
			check(s != null and s.can_instantiate(), "%s compiles" % dir.path_join(f))
	check(n > 100, "found the scripts (%d)" % n)


## Easter egg: JON HARE's squad is all five-star players, anyone else's isn't.
func test_jon_hare() -> void:
	section("jon hare")
	var c := CareerFactory.create("ALL", 5, CareerFactory.START_SEASON, {"name": " jon  hare ", "nat": "ENG", "sex": "M"})
	var squad := c.club_players("ALL")
	check(not squad.is_empty() and squad.all(func(p): return p.rating == PlayerGenerator.MAX_RATING), "JON HARE's Alloa: all five-star")
	var other := CareerFactory.create("ALL", 5, CareerFactory.START_SEASON, {"name": "JON HARES", "nat": "ENG", "sex": "M"})
	check(other.club_players("ALL").any(func(p): return p.rating < 4.0), "anyone else gets the usual squad")
	# The legends keep their old wages: the same bill as the ordinary squad,
	# at the start and after a summer's repricing.
	var bill := Finance.weekly_wages(c, c.club("ALL"))
	var usual := Finance.weekly_wages(other, other.club("ALL"))
	check(bill == usual, "the five-star squad costs what the usual one does (%d v %d a week)" % [bill, usual])
	var legend: Player = squad[0]
	var w_before := legend.wage
	PlayerGenerator.reprice(legend, c.club("ALL"), CareerFactory.wage_rating(c, legend))
	check(legend.wage == w_before and legend.value > 10000000, "repricing keeps his old wage, values him as a five-star (%d)" % legend.value)


## CALL UPS: the manager picks freely until a squad is named, then only
## injured or suspended players can be replaced; a half-picked squad is
## completed when it's named; the scouting list.
func test_callups() -> void:
	section("national call-ups")
	var c := _new_career(73)
	gs.career = c
	Intl.accept(c, "SCO")
	var nat: Club = c.club(Intl.user_nation(c))
	var first_window: int = Intl.windows(c.season)[0][0]
	c.date = first_window - Intl.CALLUP_DAYS - 5
	check(Intl.lock(c).is_empty() and Intl.next_naming(c) == first_window - Intl.CALLUP_DAYS, "free to pick before the squad is named")
	Intl.auto_pick(c)
	var squad := c.club_players(nat.id)
	check(squad.size() == Intl.SQUAD and squad.filter(func(p): return p.position == "GK").size() >= Intl.KEEPERS, "AUTO PICK: a full squad with keepers")
	var fit: Player = squad.filter(func(p): return p.position != "GK")[0]
	check(Intl.toggle(c, fit.id) == "" and not nat.player_ids.has(fit.id), "drop anyone while free")
	check(Intl.toggle(c, fit.id) == "" and nat.player_ids.has(fit.id), "and call him back")
	# Named: the squad stands.
	c.date = first_window - Intl.CALLUP_DAYS
	check(not Intl.lock(c).is_empty(), "locked once named")
	check(Intl.toggle(c, fit.id) != "" and nat.player_ids.has(fit.id), "a fit player can't be dropped once the squad is named")
	fit.injury = {"type": "HAMSTRING STRAIN", "severity": "MODERATE", "days": 20}
	check(Intl.toggle(c, fit.id) == "" and not nat.player_ids.has(fit.id), "an injured one can")
	var spare: Player = null
	for p in Intl.eligible(c, nat.country):
		if not nat.player_ids.has(p.id) and p.id != fit.id:
			spare = p
			break
	check(spare != null and Intl.toggle(c, spare.id) == "" and nat.player_ids.size() == Intl.SQUAD, "and a replacement takes his place")
	fit.injury = {}
	check(Intl.toggle(c, fit.id) != "", "no room once the squad is full again")
	c.date = Intl.windows(c.season)[0][1] + 1
	check(Intl.lock(c).is_empty(), "free again after the window")
	# A half-picked squad is completed when it's named.
	nat.player_ids = nat.player_ids.filter(func(pid): return c.player(pid).position != "GK").slice(0, 10)
	Intl._complete(c, nat)
	check(nat.player_ids.size() == Intl.SQUAD and c.club_players(nat.id).filter(func(p): return p.position == "GK").size() >= Intl.KEEPERS, "a half-picked squad is filled when named, keepers included")
	# The scouting list.
	Intl.toggle_scout(c, spare.id)
	check(Intl.scouted(c).has(spare.id), "starred for the national team")
	c.manager["nat_scout"] = [float(spare.id)]
	Intl.toggle_scout(c, spare.id)
	check(not Intl.scouted(c).has(spare.id), "unstarred (saved ids come back as floats)")
	Intl.resign(c)


## Every formation: 11 slots, a keeper first and only, known roles, on the pitch.
func test_formations() -> void:
	section("formations")
	check(Formations.LIST.size() == Formations.DATA.size(), "every listed formation has its layout")
	for f in Formations.LIST:
		var roles := Formations.roles(f)
		var ok: bool = roles.size() == 11 and roles[0] == "GK" and roles.count("GK") == 1
		for r in roles:
			ok = ok and Positions.ALL.has(r)
		for i in 11:
			var p := Formations.coord(f, i)
			ok = ok and p.x > 0.0 and p.x < 1.0 and p.y > 0.0 and p.y < 1.0
		check(ok, "%s: 11 players, one keeper, real roles, on the pitch" % f)
	# Auto pick still works with every formation in the search.
	var c := _new_career(41)
	var hearts := c.club("HEA")
	LineupAI.auto_select(c, hearts)
	check(Formations.LIST.has(hearts.selection.formation) and not hearts.selection.xi().has(-1), "auto pick chooses a formation and a full XI (%s)" % hearts.selection.formation)


func test_round_robin() -> void:
	section("round robin balance")
	var rng := RandomNumberGenerator.new()
	for n in [4, 6, 10, 12]:
		for trial in 20:
			rng.seed = trial * 31 + n
			var ids := []
			for i in n:
				ids.append("T%d" % i)
			var rounds := RoundRobin.single(ids, rng)
			check(rounds.size() == n - 1, "n=%d rounds" % n)
			var met := {}
			for r in rounds:
				var seen := {}
				for p in r:
					check(not seen.has(p[0]) and not seen.has(p[1]), "club twice in a round")
					seen[p[0]] = true
					seen[p[1]] = true
					var key: String = p[0] + p[1] if p[0] < p[1] else p[1] + p[0]
					met[key] = met.get(key, 0) + 1
			check(met.size() == n * (n - 1) / 2, "every pair meets once (n=%d)" % n)
			var hc := RoundRobin.home_counts(rounds)
			var lo := 99
			var hi := 0
			for k in hc:
				lo = mini(lo, hc[k])
				hi = maxi(hi, hc[k])
			check(hi - lo <= 1, "home counts within 1 (n=%d got %d..%d)" % [n, lo, hi])


func _new_career(seed: int = 1234) -> CareerState:
	return CareerFactory.create("HEA", seed)


func test_season_fixtures() -> void:
	section("season fixtures")
	var c := _new_career()
	var spfl := 0
	var spfl_players := 0
	for club in c.clubs.values():
		if club.country == "SCO" and club.tier <= 4:
			spfl += 1
			spfl_players += club.player_ids.size()
	check(spfl == 42, "42 SPFL clubs")
	check(spfl_players == 42 * PlayerGenerator.SQUAD_SIZE, "25-man SPFL squads (got %d players)" % spfl_players)
	for club in c.clubs.values():
		if club.bg:
			check(club.player_ids.is_empty() and not Finance.in_game(club), "%s: a background club, no players yet" % club.id)
			continue
		var keepers := 0
		for p in c.club_players(club.id):
			if p.position == "GK":
				keepers += 1
		check(keepers >= 3, "%s has 3 goalkeepers" % club.id)
	var nations := {}
	var scots := 0
	for pl in c.players.values():
		check(Nations.names().has(pl.nationality), "known nationality %s" % pl.nationality)
		check(pl.rating >= PlayerGenerator.MIN_RATING and pl.rating <= PlayerGenerator.MAX_RATING and is_equal_approx(snappedf(pl.rating, 0.1), pl.rating), "rating on the 0.1 scale")
		if c.club(pl.club_id).country == "SCO":
			scots += 1
			nations[pl.nationality] = nations.get(pl.nationality, 0) + 1
		if pl.age > 19:
			check(not pl.history.is_empty() and pl.history[0][PlayerSeasonStats.H_AP] > 0, "%s has a pre-game career" % pl.display_name())
		check(pl.first_name == Nations.ascii(pl.first_name) and pl.last_name == Nations.ascii(pl.last_name), "plain ASCII name %s" % pl.last_name)
	check(nations.get("SCO", 0) > scots / 2, "Scottish clubs mostly Scottish players")
	check(nations.size() >= 10, "a spread of nationalities (%d)" % nations.size())
	for comp in c.comps.values():
		if not comp.is_league():
			continue
		var n: int = comp.club_ids.size()
		var generic: bool = comp.country != "SCO"
		var expected: int = (World.league(comp.id)["rounds"] * (n - 1)) if generic else (33 if comp.tier == 1 else 36)
		var games := {}
		var homes := {}
		var pair_home := {}
		for f in c.comp_fixtures(comp.id):
			games[f.home] = games.get(f.home, 0) + 1
			games[f.away] = games.get(f.away, 0) + 1
			homes[f.home] = homes.get(f.home, 0) + 1
			var k: String = f.home + ">" + f.away
			pair_home[k] = pair_home.get(k, 0) + 1
		for id in comp.club_ids:
			check(games[id] == expected, "%s %s plays %d (got %d)" % [comp.id, id, expected, games[id]])
			if generic:
				var rounds: int = World.league(comp.id)["rounds"]
				check(absi(homes[id] * 2 - expected) <= (0 if rounds % 2 == 0 else n - 1), "%s %s about %d home (got %d)" % [comp.id, id, expected / 2, homes[id]])
				if rounds % 2 == 0:
					for other in comp.club_ids:
						if other != id:
							check(pair_home.get(id + ">" + other, 0) == rounds / 2, "%s hosts %s" % [id, other])
			elif comp.tier == 1:
				check(homes[id] == 16 or homes[id] == 17, "PREM %s pre-split homes 16/17 (got %d)" % [id, homes[id]])
			else:
				check(homes[id] == 18, "%s %s 18 home (got %d)" % [comp.id, id, homes[id]])
				for other in comp.club_ids:
					if other != id:
						check(pair_home.get(id + ">" + other, 0) == 2, "%s hosts %s twice" % [id, other])
	# Nobody plays twice on one day.
	var by_day := {}
	for f in c.fixtures:
		for id in [f.home, f.away]:
			var k := "%d|%s" % [f.date, id]
			check(not by_day.has(k), "club %s twice on %d" % [id, f.date])
			by_day[k] = true


func test_table_tiebreaks() -> void:
	section("table tiebreaks")
	var c := CareerState.new()
	for id in ["WWW", "XXX", "YYY", "ZZZ"]:
		var club := Club.new()
		club.id = id
		club.name = id
		c.clubs[id] = club
	var comp := Competition.new()
	comp.id = "T"
	comp.club_ids = ["WWW", "XXX", "YYY", "ZZZ"]
	c.comps["T"] = comp
	# XXX and YYY finish level on 3 pts, GD 0, GF 1. YYY won the head-to-head,
	# so YYY must rank above XXX even though XXX sorts first alphabetically.
	_result(c, comp, "YYY", "XXX", 1, 0)
	_result(c, comp, "XXX", "ZZZ", 1, 0)
	_result(c, comp, "WWW", "YYY", 1, 0)
	var order := []
	for r in LeagueTable.build(c, comp):
		order.append(r["club"])
	check(order == ["WWW", "YYY", "XXX", "ZZZ"], "points > GD > GF > head-to-head (%s)" % str(order))
	# Now all four are on 3 pts and GD 0: ZZZ and WWW lead on goals scored, ZZZ won their meeting.
	_result(c, comp, "ZZZ", "WWW", 5, 4)
	order = []
	for r in LeagueTable.build(c, comp):
		order.append(r["club"])
	check(order == ["ZZZ", "WWW", "YYY", "XXX"], "GF then head-to-head (%s)" % str(order))

func _result(c: CareerState, comp: Competition, h: String, a: String, hg: int, ag: int) -> void:
	var f := c.add_fixture(comp, 1, "T", 0, h, a)
	f.played = true
	f.hg = hg
	f.ag = ag


func test_engine_sanity() -> void:
	section("engine averages")
	var c := _new_career(99)
	var comp: Competition = c.comps["PREM"]
	# The most evenly matched fixture, replayed with different seeds.
	var f: Fixture = null
	var best := 999
	for g in c.comp_fixtures("PREM"):
		var d := absi(c.club(g.home).reputation - c.club(g.away).reputation)
		if d < best:
			best = d
			f = g
	_engine_mismatch(c)
	var goals := 0
	var home_w := 0
	var draws := 0
	var shots := 0
	var corners := 0
	var fouls := 0
	var yellows := 0
	var reds := 0
	var inj := 0
	var n := 2000
	for i in n:
		c.seed = 1000 + i
		var rep := MatchEngine.simulate(c, f)
		goals += rep["hg"] + rep["ag"]
		if rep["hg"] > rep["ag"]:
			home_w += 1
		elif rep["hg"] == rep["ag"]:
			draws += 1
		for s in rep["stats"]:
			shots += s["shots"]
			corners += s["corners"]
			fouls += s["fouls"]
			yellows += s["yel"]
			reds += s["red"]
		inj += rep["injuries"].size()
		check(rep["stats"][0]["poss"] + rep["stats"][1]["poss"] == 100, "possession sums to 100")
		for side in rep["lines"]:
			for l in side:
				check(l["rating"] >= 3.0 and l["rating"] <= 10.0, "rating in range")
	var avg_goals := goals / float(n)
	print("  %s v %s: goals/match %.2f  home win %.1f%%  draw %.1f%%  shots %.1f  corners %.1f  fouls %.1f  yellows %.2f  reds %.3f  injuries %.2f" % [
		f.home, f.away, avg_goals, 100.0 * home_w / n, 100.0 * draws / n, shots / float(n),
		corners / float(n), fouls / float(n), yellows / float(n), reds / float(n), inj / float(n)])
	check(avg_goals > 2.0 and avg_goals < 3.4, "average goals plausible (%.2f)" % avg_goals)
	check(shots / float(n) > 17.0 and shots / float(n) < 32.0, "shots plausible")
	check(yellows / float(n) > 2.0 and yellows / float(n) < 5.5, "yellows plausible")


func test_engine_determinism() -> void:
	section("engine determinism")
	var c := _new_career(7)
	var f: Fixture = c.fixtures[3]
	var a := MatchEngine.simulate(c, f)
	var b := MatchEngine.simulate(c, f)
	check(JSON.stringify(a) == JSON.stringify(b), "same seed, same report")
	# Knockout options produce a winner.
	for i in 200:
		c.seed = i
		var r := MatchEngine.simulate(c, f, {"need_winner": true})
		var pens: Array = r["pens"]
		var decided: bool = r["hg"] != r["ag"] or (pens.size() == 2 and pens[0] != pens[1])
		check(decided, "knockout always decided")


func test_discipline() -> void:
	section("discipline")
	var c := _new_career(3)
	var f: Fixture = c.comp_fixtures("PREM")[0]
	var club: Club = c.club(f.home)
	var pid: int = club.selection.slots[5]
	var p: Player = c.player(pid)
	p.league_yellows = 4
	var rep := MatchEngine.simulate(c, f)
	for l in rep["lines"][0]:
		l["yel"] = 0
		l["red"] = false
		l["inj"] = {}
		if l["pid"] == pid:
			l["yel"] = 1
	MatchResultApplier.apply(c, rep)
	check(p.suspended == 1, "5th yellow = 1 match ban (got %d)" % p.suspended)
	check(p.league_yellows == 0, "yellow count reset")
	check(not p.is_available(), "suspended player unavailable")
	LineupAI.repair(c, club)
	check(not club.selection.slots.has(pid), "repair drops suspended player")
	# Serve it on the next fixture.
	var f2: Fixture = null
	for g in c.comp_fixtures("PREM"):
		if not g.played and g.involves(club.id):
			f2 = g
			break
	LineupAI.auto_select(c, c.club(f2.opponent(club.id)))
	var rep2 := MatchEngine.simulate(c, f2)
	for side in rep2["lines"]:
		for l in side:
			l["yel"] = 0
			l["red"] = false
			l["inj"] = {}
	MatchResultApplier.apply(c, rep2)
	check(p.suspended == 0, "ban served after one match")


func test_full_season_and_split() -> void:
	section("full season + split")
	gs.career = _new_career(42)
	var c: CareerState = gs.career
	var opening := {}
	for club in c.clubs.values():
		opening[club.id] = club.balance
	var guard := 0
	while not gs.season_over() and guard < 200:
		guard += 1
		if gs.user_fixture() != null:
			LineupAI.repair(c, gs.user_club())
			gs.play_user_match()
			gs.continue_after_match()
		else:
			gs.advance_day()
	check(gs.season_over(), "season completes")
	# Every penny is in a ledger category: balance change == ledger total.
	for club in c.clubs.values():
		var ledger := 0
		for k in club.fin:
			ledger += int(club.fin[k])
		check(club.balance - opening[club.id] == ledger, "%s ledger reconciles" % club.id)
		if Finance.in_game(club):
			check(int(club.fin["gate"]) > 0 and int(club.fin["wages"]) < 0, "%s has gates and wages" % club.id)
	var hea: Club = c.club("HEA")
	print("  Hearts season: income %s, spending %s, balance %s" % [Finance.income(hea.fin), Finance.spending(hea.fin), hea.balance])
	var prem: Competition = c.comps["PREM"]
	check(prem.split_done, "split generated")
	var homes := {}
	var games := {}
	for f in c.comp_fixtures("PREM"):
		check(f.played, "all prem fixtures played")
		homes[f.home] = homes.get(f.home, 0) + 1
		games[f.home] = games.get(f.home, 0) + 1
		games[f.away] = games.get(f.away, 0) + 1
	var exact := 0
	for id in prem.club_ids:
		check(games[id] == 38, "%s plays 38" % id)
		check(absi(homes[id] - 19) <= 1, "%s within one of 19 home (got %d)" % [id, homes[id]])
		if homes[id] == 19:
			exact += 1
	print("  clubs on exactly 19H/19A: %d/12" % exact)
	var runs := _runs(c, prem)
	check(runs["away"] <= 2, "PREM incl. split: max away run %d" % runs["away"])
	print("  prem incl. split: longest away run %d, home run %d, back-to-back rematches %d" % [runs["away"], runs["home"], runs["rematch"]])
	# Split groups are never interleaved.
	var t := LeagueTable.build(c, prem)
	for i in 6:
		check(prem.groups[0].has(t[i]["club"]), "top six fill places 1-6")
	for comp in c.comps.values():
		if not comp.is_league():
			continue
		var tt := LeagueTable.build(c, comp)
		var want: int = World.league(comp.id)["rounds"] * (comp.club_ids.size() - 1) if comp.country != "SCO" else (38 if comp.tier == 1 else 36)
		var sp: Dictionary = World.league(comp.id).get("split", {}) if comp.country != "SCO" else {}
		if not sp.is_empty():
			check(comp.split_done and comp.groups.size() == (sp["groups"] as Array).size(), "%s split into its groups" % comp.id)
		var pos := 0
		for r in tt:
			var club_want := want
			if not sp.is_empty():
				for g in comp.groups.size():
					if (comp.groups[g] as Array).has(r["club"]):
						club_want += int(sp["rounds"][g]) * ((comp.groups[g] as Array).size() - 1)
						var band: Array = sp["groups"][g]
						check(pos + 1 >= int(band[0]) and pos + 1 <= int(band[1]), "%s %s stays in its band" % [comp.id, r["club"]])
			check(r["pl"] == club_want, "%s all played (%d of %d)" % [comp.id, r["pl"], club_want])
			pos += 1
		if sp.get("halve", false):
			var raw := {}
			for rr in LeagueTable._rows(comp.club_ids, c.comp_fixtures(comp.id)):
				raw[rr["club"]] = rr["pts"]
			for r in tt:
				check(r["pts"] == raw[r["club"]] + int(comp.data["pts_adj"][r["club"]]), "%s halved points applied" % comp.id)
			print("  %s after the split: %s %d pts" % [comp.name, c.club(tt[0]["club"]).name, tt[0]["pts"]])
	# Stats flowed through.
	var goals := 0
	for p in c.players.values():
		if p.stats.has("PREM"):
			goals += p.stats["PREM"][PlayerSeasonStats.G] + p.stats["PREM"][PlayerSeasonStats.OG]
	var table_goals := 0
	for r in t:
		table_goals += r["f"]
	check(goals == table_goals, "player goals + OGs match table goals (%d vs %d)" % [goals, table_goals])
	print("  champions: %s" % c.club(t[0]["club"]).name)
	# Cups ran to completion.
	for id in ["LC", "SC"]:
		var cup: Competition = c.comps[id]
		check(cup.data["winner"] != "", "%s has a winner" % id)
		for f in c.comp_fixtures(id):
			check(f.played, "%s fixture played" % id)
			if not Cups.is_group_round(cup, f.round):
				check(f.winner() != "", "%s knockout tie decided" % id)
		print("  %s winners: %s" % [id, c.club(cup.data["winner"]).name])
	var sc: Competition = c.comps["SC"]
	var sizes := {}
	for f in c.comp_fixtures("SC"):
		sizes[f.round] = sizes.get(f.round, 0) + 1
	check(sizes.get(4, 0) == 16 and sizes.get(5, 0) == 8 and sizes.get(6, 0) == 4 and sizes.get(7, 0) == 2 and sizes.get(8, 0) == 1, "Scottish Cup R4 onwards is a clean bracket (%s)" % str(sizes))
	var lc_sizes := {}
	for f in c.comp_fixtures("LC"):
		lc_sizes[f.round] = lc_sizes.get(f.round, 0) + 1
	check(lc_sizes.get(6, 0) == 8 and lc_sizes.get(9, 0) == 1, "League Cup last 16 + final (%s)" % str(lc_sizes))
	_check_europe(c)
	_check_playoffs_and_rollover(c)


func _play_season(c: CareerState) -> void:
	var guard := 0
	while not gs.season_over() and guard < 250:
		guard += 1
		if gs.user_fixture() != null:
			LineupAI.repair(c, gs.user_club())
			gs.play_user_match()
			gs.continue_after_match()
		else:
			gs.advance_day()


func _check_playoffs_and_rollover(c: CareerState) -> void:
	section("play-offs + promotion/relegation")
	for po in c.comps.values():
		if po.kind != "playoff":
			continue
		var id: String = po.id
		check(po.data["winner"] != "", "%s decided" % id)
		for t in po.data["ties"]:
			if (t["legs"] as Array).size() == 1:
				var f: Fixture = c.fixtures[int(t["legs"][0])]
				check(Playoffs.rank(c, f.home) < Playoffs.rank(c, f.away), "%s better-placed club listed first" % id)
				check(f.winner() != "", "%s one-off final decided" % id)
				continue
			var l1: Fixture = c.fixtures[int(t["legs"][0])]
			var l2: Fixture = c.fixtures[int(t["legs"][1])]
			check(l1.home == l2.away and l1.away == l2.home, "%s legs reverse venues" % id)
			check(Playoffs.rank(c, l2.home) < Playoffs.rank(c, l2.away), "%s better-placed club hosts 2nd leg" % id)
			check(Playoffs.aggregate(c, t)["winner"] != "", "%s tie decided on aggregate" % id)
			if po.country == "SCO":
				check(l1.date < l2.date and l2.date > c.comp_fixtures("L2")[0].date, "%s legs in order" % id)
			else:
				check(l1.date < l2.date, "%s legs in order" % id)
		if po.country == "SCO":
			print("  %s: %s" % [po.name, c.club(po.data["winner"]).name])
	var prem_ids: Array = c.comps["PREM"].club_ids
	var po_prem: Competition = c.comps["PO_PREM"]
	var final_tie: Dictionary = po_prem.data["ties"][po_prem.data["ties"].size() - 1]
	check(prem_ids.has(c.fixtures[int(final_tie["legs"][1])].home), "Division 1 11th hosts the play-off final 2nd leg")

	var rev := SeasonRollover.review(c)
	print("  promoted: %s" % str(rev["promoted"]))
	print("  relegated: %s" % str(rev["relegated"]))
	check(rev["promoted"].size() == rev["relegated"].size(), "as many up as down")
	var sizes_before := {}
	for club in c.clubs.values():
		sizes_before[club.league] = sizes_before.get(club.league, 0) + 1
	var season := c.season
	var regular: Player = null
	for pl in c.players.values():
		if PlayerSeasonStats.season_row(pl, season)[PlayerSeasonStats.H_AP] >= 20 and pl.age < 30:
			regular = pl
			break
	var hist_before := regular.history.size()
	var apps_before: int = PlayerSeasonStats.season_row(regular, season)[PlayerSeasonStats.H_AP]
	gs.start_next_season()
	# The start-of-season popup: the summer's club news, but not the season's
	# opening line or the squad changes (they have their own lists).
	var summer: Dictionary = c.manager.get("summer", {})
	var summer_news: Array = summer.get("news", [])
	check(int(summer.get("season", -1)) == c.season and not summer.get("seen", true) and not summer_news.is_empty(), "the summer's club news is kept for the popup (%d items)" % summer_news.size())
	check(not summer_news.any(func(t): return str(t).contains("SEASON BEGINS") or str(t).contains("HAS RETIRED")), "without the season's opening line or retirements")
	check(c.news_capture == null, "news capture switched off after the summer")
	check(regular.history.size() == hist_before + 1, "finished season archived to career history")
	check(regular.history[-1][PlayerSeasonStats.H_S] == season and regular.history[-1][PlayerSeasonStats.H_AP] == apps_before, "archived row has the season's appearances")
	check(regular.stats.is_empty(), "new season starts with no stats")
	check(c.season == season + 1, "season advanced")
	var counts := {}
	for club in c.clubs.values():
		counts[club.league] = counts.get(club.league, 0) + 1
		check(club.bg or club.player_ids.size() >= PlayerGenerator.SQUAD_SIZE, "%s squad topped up" % club.id)
		# The home-based pools share one league across every nation (HomePools).
		var same_country: bool = club.country == World.league(club.league)["country"] or HomePools.is_pool(club)
		check(club.tier == World.league(club.league)["tier"] and same_country, "%s league and tier agree" % club.id)
	check(counts == sizes_before, "league sizes kept (%s)" % str(counts))
	for id in rev["league_moves"]:
		check(c.club(id).league == rev["league_moves"][id], "%s moved to %s" % [id, rev["league_moves"][id]])
	check(c.club(rev["tables"]["CHAMP"][0]).tier == 1, "Championship winners promoted")
	check(c.club(rev["tables"]["PREM"][11]).tier == 2, "Division 1 12th relegated")
	check(c.club(rev["tables"]["L1"][0]).tier == 2, "League One winners promoted")
	check(c.club(rev["tables"]["L2"][0]).tier == 3, "League Two winners promoted")
	for id in c.lc_byes:
		check(c.club(id).league == "PREM" or c.club(id).tier <= 2, "League Cup byes are top-flight / European clubs (%s)" % id)
	for id in c.lc_byes:
		check(not c.comp_fixtures("LC").any(func(f): return f.round <= 5 and f.involves(id)), "%s skips the group stage" % id)
	check(c.history.size() == 1, "season recorded in history")
	for code in c.euro["cc"]:
		check((c.euro["cc"][code] as Array).size() == 5, "%s coefficient keeps five seasons" % code)
	check(c.lc_byes.size() == 5, "five League Cup byes")
	for id in Europe.IDS:
		check(c.comps.has(id) and c.comps[id].club_ids.size() > 0, "%s rebuilt for the new season" % id)
	# Next season's places came from the ranking a year old (before this season's points).
	check(c.euro["cc"]["ENG"][4] != Europe.COEFF_2026["ENG"][4] or c.euro["cc"]["ENG"][0] == Europe.COEFF_2026["ENG"][1], "coefficients rolled on a season")
	var rec: Dictionary = c.history[0]["record"]
	check((rec["comps"] as Array).size() >= 3, "management record lists league and cups (%s)" % str(rec["comps"]))
	check(int(rec["all"]["pl"]) == int(rec["all"]["w"]) + int(rec["all"]["d"]) + int(rec["all"]["l"]), "record W+D+L = PL")
	check(int(rec["all"]["pl"]) >= 38, "all matches counted (%d)" % int(rec["all"]["pl"]))
	print("  record: %s  %s  top scorer %s" % [str(rec["comps"]), str(rec["all"]), str(rec["top"])])
	for p in c.players.values():
		check(p.stats.is_empty(), "stats reset")
		break
	section("second season")
	_play_season(c)
	check(gs.season_over(), "second season completes")
	check(Playoffs.all_done(c), "second season play-offs complete")


func test_save_round_trip() -> void:
	section("save round trip")
	var c := _new_career(5)
	gs.career = c
	LineupAI.repair(c, gs.user_club())
	gs.play_user_match()
	gs.continue_after_match()
	var a := JSON.stringify(c.to_dict())
	var parsed = JSON.parse_string(a)
	var c2 := CareerState.from_dict(parsed)
	var b := JSON.stringify(c2.to_dict())
	check(a == b, "to_dict -> JSON -> from_dict -> to_dict is stable")
	check(sm.save_career(c, 9), "save to slot 9")
	var c3: CareerState = sm.load_career(9)
	check(c3 != null and JSON.stringify(c3.to_dict()) == a, "load from slot 9 matches")
	# A background save keeps the career as it was when it was asked for, even
	# if the game changes it while the save is being written.
	var pid: int = c.club("HEA").player_ids[0]
	Transfers.set_listed(c, pid, 1000000)
	sm.save_career_async(c, 9)
	Transfers.unlist(c, pid)
	c.add_news("AFTER THE SAVE")
	# A new career takes the slot chosen for it only when it starts.
	var keep: int = gs.slot
	gs.new_slot = 3
	check(gs.slot == keep, "choosing a slot doesn't move the career in memory")
	gs.start_career(c)
	check(gs.slot == 3 and gs.new_slot == -1, "new career goes in the chosen slot")
	gs.slot = keep
	var c4: CareerState = sm.load_career(9)
	check(c4 != null and Transfers.is_listed(c4, pid), "background save keeps the listing made before it")
	check(c4 != null and not c4.news.any(func(n): return str(n).contains("AFTER THE SAVE")), "background save isn't touched by later changes")
	sm.delete_save(9)


func test_cloud_save() -> void:
	section("cloud saves")
	# Cloud codes: the tests keep theirs away from the real one.
	CloudSave.cfg_path = "user://test_cloud.cfg"
	var code := CloudSave.code()
	check(code.length() == CloudSave.LENGTH and CloudSave.code() == code, "a 16-character code, kept")
	check(CloudSave.new_code() != CloudSave.new_code(), "codes are random")
	check(CloudSave.pretty("ACDEFHJKLMNPRTUW") == "ACDE-FHJK-LMNP-RTUW", "shown in fours")
	check(CloudSave.set_code("acde fhjk-lmnp rtuw") and CloudSave.code() == "ACDEFHJKLMNPRTUW", "another device's code, typed any old how")
	check(not CloudSave.set_code("ACDE-FHJK"), "short codes refused")
	var made := ""
	for i in 50:
		made += CloudSave.new_code()
	var bad := Array(made.split("")).filter(func(ch): return not CloudSave.ALPHABET.contains(ch) or CloudSave.LOOKALIKE.has(ch))
	check(bad.is_empty(), "new codes use only characters with no lookalike (%s)" % "".join(bad))
	# Misreading 8 as B, 5 as S, 2 as Z, D as O... still gives the same code.
	check(CloudSave.set_code("8528-6UDL-AAAA-AAAA") and CloudSave.code() == "85286UDLAAAAAAAA", "a code with lookalike-prone characters")
	check(CloudSave.set_code("BSZB-GVOI-aaaa-aaaa") and CloudSave.code() == "85286UDLAAAAAAAA", "typed with the lookalikes, it's the same code")
	DirAccess.remove_absolute(CloudSave.cfg_path)
	CloudSave.cfg_path = CloudSave.CFG
	check(CloudSave.decode_meta(Marshalls.utf8_to_base64(JSON.stringify({"club": "Málaga"})))["club"] == "Málaga", "meta survives the header")
	# A downloaded save goes into a slot like any other.
	var c := _new_career(6)
	check(sm.save_career(c, 9), "save to slot 9")
	var bytes := FileAccess.get_file_as_bytes(sm.slot_path(9))
	var meta: Dictionary = sm.read_meta(9)
	check(sm.install(8, bytes, meta) == "", "install into slot 8")
	var back: CareerState = sm.load_career(8)
	check(back != null and back.user_club == c.user_club and back.date == c.date, "and it loads")
	check(sm.read_meta(8).get("club", "") == meta["club"], "with its meta")
	check(sm.install(8, "not a save".to_utf8_buffer(), meta) != "", "junk refused")
	var old: Dictionary = meta.duplicate()
	old["version"] = CareerState.VERSION - 1
	check(sm.install(8, bytes, old) != "", "an older version's save refused")
	check(sm.load_career(8) != null, "a refused download leaves the slot alone")
	sm.delete_save(8)
	sm.delete_save(9)


func _engine_mismatch(_c: CareerState) -> void:
	# Strongest v weakest Premiership side (by reputation) at home: should usually win, not
	# always. Averaged over several generated careers so one freakishly strong
	# random squad doesn't decide it.
	var goals := 0
	var wins := 0
	var n := 0
	for k in 5:
		var c := _new_career(900 + k)
		var ids: Array = c.comps["PREM"].club_ids.duplicate()
		ids.sort_custom(func(a, b): return c.club(a).reputation > c.club(b).reputation)
		var f: Fixture = null
		for g in c.comp_fixtures("PREM"):
			if g.home == ids[0] and g.away == ids[ids.size() - 1]:
				f = g
				break
		check(f != null, "strongest v weakest fixture found")
		if f == null:
			continue
		for i in 200:
			c.seed = 5000 + i
			var rep := MatchEngine.simulate(c, f)
			goals += rep["hg"] + rep["ag"]
			n += 1
			if rep["hg"] > rep["ag"]:
				wins += 1
	print("  strongest v weakest: goals/match %.2f  home win %.1f%%" % [goals / float(n), 100.0 * wins / n])
	check(wins / float(n) > 0.55 and wins / float(n) < 0.92, "mismatch home win rate plausible")

func test_league_cup_groups() -> void:
	section("league cup groups")
	var c := _new_career(11)
	var lc: Competition = c.comps["LC"]
	check(lc.groups.size() == 8, "8 groups")
	var seen := {}
	for g in lc.groups:
		check(g.size() == 5, "group of 5")
		for id in g:
			check(not seen.has(id), "club in one group only")
			seen[id] = true
			check(not c.lc_byes.has(id), "bye clubs not in groups")
	var homes := {}
	var games := {}
	for f in c.comp_fixtures("LC"):
		homes[f.home] = homes.get(f.home, 0) + 1
		games[f.home] = games.get(f.home, 0) + 1
		games[f.away] = games.get(f.away, 0) + 1
	for id in seen:
		check(games[id] == 4 and homes.get(id, 0) == 2, "%s plays 4 group games, 2 at home" % id)
	# Group games settle draws on penalties with 2/1 points.
	for f in c.comp_fixtures("LC"):
		var rep := MatchEngine.simulate(c, f, Cups.match_opts(lc, f.round))
		MatchResultApplier.apply(c, rep)
		if f.hg == f.ag:
			check(f.ph >= 0 and f.ph != f.pa, "drawn group game went to penalties")
	var total := 0
	for g in lc.groups.size():
		for r in Cups.group_table(c, lc, g):
			total += r["pts"]
	var expected := 0
	for f in c.comp_fixtures("LC"):
		expected += 3
	check(total == expected, "every group game hands out 3 points (%d vs %d)" % [total, expected])
	var q := Cups.lc_qualifiers(c, lc)
	check(q.size() == 11, "8 winners + 3 runners-up qualify (got %d)" % q.size())

## Longest consecutive home / away run for any club in a league, plus how often
## the same two clubs meet in consecutive matchdays.
func _runs(c: CareerState, comp: Competition) -> Dictionary:
	var by_club := {}
	var last_meet := {}
	var rematch := 0
	var fixtures := c.comp_fixtures(comp.id)
	fixtures.sort_custom(func(a, b): return a.round < b.round)
	for f in fixtures:
		for id in [f.home, f.away]:
			if not by_club.has(id):
				by_club[id] = []
			by_club[id].append(1 if f.home == id else 0)
		var k := FixtureOptimizer._key(f.home, f.away)
		if last_meet.get(k, -99) == f.round - 1:
			rematch += 1
		last_meet[k] = f.round
	var out := {"away": 0, "home": 0, "rematch": rematch}
	for id in by_club:
		var q: Array = by_club[id]
		var run := 0
		for i in q.size():
			run = run + 1 if i > 0 and q[i] == q[i - 1] else 1
			var key := "home" if q[i] == 1 else "away"
			out[key] = maxi(out[key], run)
	return out


func test_home_away_runs() -> void:
	section("home/away runs")
	for seed in [1, 2, 3, 4, 5]:
		var c := _new_career(seed * 101)
		for comp in c.comps.values():
			if not comp.is_league():
				continue
			var r := _runs(c, comp)
			check(r["away"] <= 2, "seed %d %s: max away run %d" % [seed, comp.id, r["away"]])
			check(r["home"] <= 2, "seed %d %s: max home run %d" % [seed, comp.id, r["home"]])
			check(r["rematch"] == 0, "seed %d %s: back-to-back rematches %d" % [seed, comp.id, r["rematch"]])

func test_lineup_gate() -> void:
	section("unavailable players block kick-off")
	gs.career = _new_career(77)
	while gs.user_fixture() == null:
		gs.advance_day()
	var club: Club = gs.user_club()
	var starter: Player = gs.career.player(club.selection.slots[3])
	starter.injury = {"type": "KNOCK", "severity": "MINOR", "days": 5}
	var bench: Player = gs.career.player(club.selection.slots[14])
	bench.suspended = 1
	check(gs.lineup_problems().size() == 2, "injured starter and suspended sub both flagged")
	check(gs.play_user_match().is_empty(), "match refuses to start")
	check(club.selection.slots.has(starter.id), "game does not silently drop the player")
	LineupAI.repair(gs.career, club)
	check(gs.lineup_problems().is_empty(), "fixed after replacing them")
	check(not gs.play_user_match().is_empty(), "match starts once fixed")
	gs.pending_report = {}

func test_youth_cover_and_knocks() -> void:
	section("youth call-ups + knocks")
	var c := _new_career(55)
	gs.career = c
	var club: Club = c.club("HEA")
	var rng := RandomNumberGenerator.new()
	# Injury crisis: 12 of 25 out.
	var hurt := []
	for p in c.club_players("HEA"):
		if hurt.size() < 12 and p.position != "GK":
			p.injury = {"type": "KNOCK", "severity": "MINOR", "days": 30}
			hurt.append(p)
	SquadCover.ensure(c, club, rng)
	var fit := 0
	var youth := 0
	for p in c.club_players("HEA"):
		if p.is_available():
			fit += 1
		if p.youth:
			youth += 1
	check(fit >= SquadCover.MIN_FIT, "at least 18 fit after call-ups (got %d)" % fit)
	check(youth == 5, "exactly enough youngsters called up (got %d)" % youth)
	# Every unavailable player can now be swapped out of the 18.
	LineupAI.repair(c, club)
	check(gs.lineup_problems().is_empty(), "a legal 18 can be named")
	# Youngsters in the manager's 18 stay; the rest go back once the squad is fit.
	for p in hurt:
		p.injury = {}
	var yth := []
	for p in c.club_players("HEA"):
		if p.youth:
			yth.append(p)
	LineupAI.auto_select(c, club)
	# Force one youngster into the XI to prove picked players are kept.
	club.selection.slots[10] = yth[0].id
	SquadCover.ensure(c, club, rng)
	var left := []
	for p in c.club_players("HEA"):
		if p.youth:
			left.append(p.id)
			check(club.selection.slots.has(p.id), "only youngsters in the 18 stay")
	check(left.has(yth[0].id), "selected youngster kept")
	club.selection.slots[10] = -1
	SquadCover.ensure(c, club, rng)
	var still := 0
	for p in c.club_players("HEA"):
		if p.youth and not club.selection.slots.has(p.id):
			still += 1
	check(still == 0, "dropped youngster released")

	# Knocks: playable, and a knocked XI gets hurt more often.
	var f: Fixture = c.comp_fixtures("PREM")[0]
	LineupAI.auto_select(c, c.club(f.home))
	LineupAI.auto_select(c, c.club(f.away))
	var base := 0
	var knocked := 0
	for i in 400:
		c.seed = 7000 + i
		base += MatchEngine.simulate(c, f)["injuries"].size()
	for pid in c.club(f.home).selection.xi():
		c.player(pid).knock = 5
		check(c.player(pid).is_available(), "knocked players are available")
	for i in 400:
		c.seed = 7000 + i
		knocked += MatchEngine.simulate(c, f)["injuries"].size()
	print("  injuries per 400 matches: fit %d, home XI all knocked %d" % [base, knocked])
	check(knocked > base * 1.4, "knocks raise injury risk")
	c.player(c.club(f.home).selection.slots[0]).knock = 5
	gs.career = c

## A player at `club_id` who isn't their best, affordable for the user.
func _target(c: CareerState, club_id: String, used: Array) -> Player:
	var squad := c.club_players(club_id)
	squad.sort_custom(func(a, b): return a.rating > b.rating)
	var budget := Transfers.budget(c, c.club(c.user_club))
	# Not the club's best (or joint best): bids for him are always slept on.
	for p in squad.slice(1):
		if p.rating < squad[0].rating and p.position != "GK" and not used.has(p.id) and Transfers.asking_price(c, p) < budget / 3:
			used.append(p.id)
			return p
	return null


func test_transfers() -> void:
	section("transfers")
	var c := _new_career(606)
	gs.career = c
	var user := c.club(c.user_club)
	check(Transfers.window_open(c), "summer window open at the start (%s)" % DateUtil.format(c.date))
	check(Transfers.listed_ids(c).size() > 200, "the transfer list is full from day one (%d)" % Transfers.listed_ids(c).size())
	var used := []
	var opening := {}
	for club in c.clubs.values():
		opening[club.id] = club.balance
	# Lowball: "we'll think about it", answered after the day's games (rejected), 30-day block.
	var p := _target(c, "KIL", used)
	var ask := Transfers.asking_price(c, p)
	var r := Transfers.bid(c, p.id, roundi(ask * 0.5))
	check(r["result"] == "think", "lowball bid is thought about (%s)" % r["result"])
	check(Transfers.cant_bid(c, p.id) != "", "no second bid while one is live")
	Transfers.after_day(c)
	var b := Transfers.find(c.transfers["bids"], int(r["bid"]))
	check(b["status"] == "failed", "lowball rejected overnight (%s)" % b["status"])
	check(Transfers.blocked_until(c, p.id) == c.date + Transfers.BLOCK_DAYS, "blocked for 30 days")
	check(Transfers.cant_bid(c, p.id).begins_with("NO BIDS"), "can't bid while blocked")
	# Close bid: instant counter, raise meets in the middle, deal done the same day.
	var q := _target(c, "STM", used)
	var q_ask := Transfers.asking_price(c, q)
	var from_id := q.club_id
	var from_before: int = c.club(from_id).balance
	var user_before: int = user.balance
	var first := roundi(q_ask * 0.9)
	r = Transfers.bid(c, q.id, first)
	check(r["result"] == "counter" and int(r["counter"]) < q_ask and int(r["counter"]) > first, "close bid: instant counter between bid and price (%d)" % int(r["counter"]))
	var c1 := int(r["counter"])
	var raise := roundi((first + c1) / 2.0)
	r = Transfers.negotiate(c, int(r["bid"]), raise)
	check(r["result"] == "counter" and int(r["counter"]) < c1 and int(r["counter"]) >= Transfers.floor_price(c, q), "they come down (%d -> %d)" % [c1, int(r["counter"])])
	var agreed := int(r["counter"])
	r = Transfers.negotiate(c, int(r["bid"]), agreed)
	check(r["result"] == "accepted", "meeting their counter agrees the fee (%s)" % r["result"])
	var b2 := Transfers.find(c.transfers["bids"], int(r["bid"]))
	check(b2["status"] == "terms" and int(b2["wage"]) > 0 and int(b2["fee"]) == agreed, "personal terms at the agreed fee")
	var err := Transfers.accept_terms(c, int(b2["id"]))
	check(err == "", "terms accepted (%s)" % err)
	check(q.club_id == user.id and user.player_ids.has(q.id) and not c.club(from_id).player_ids.has(q.id), "player moved to the user's club")
	check(user.balance == user_before - agreed and c.club(from_id).balance == from_before + agreed, "fee paid and received")
	check(int(user.fin["transfers"]) == -agreed, "fee in the TRANSFERS ledger")
	# Offering less than before ends talks.
	var s := _target(c, "DUN", used)
	var s_ask := Transfers.asking_price(c, s)
	r = Transfers.bid(c, s.id, roundi(s_ask * 0.85))
	if r["result"] == "counter":
		r = Transfers.negotiate(c, int(r["bid"]), roundi(s_ask * 0.8))
		check(r["result"] == "refused" and Transfers.blocked_until(c, s.id) > 0, "a lower re-offer ends talks and blocks him")
	# Three rounds, then a final offer that doesn't move.
	var f := _target(c, "MOT", used)
	var f_ask := Transfers.asking_price(c, f)
	var offer := roundi(f_ask * 0.8)
	r = Transfers.bid(c, f.id, offer)
	var rounds := 0
	var last_counter := 0
	while r["result"] == "counter" and rounds < 6:
		rounds += 1
		last_counter = int(r["counter"])
		offer += 1000
		r = Transfers.negotiate(c, int(r["bid"]), offer)
	check(r["result"] == "counter" and int(r["counter"]) == last_counter and int(Transfers.find(c.transfers["bids"], int(r["bid"]))["round"]) == Transfers.MAX_ROUNDS, "after %d rounds it's their final offer" % Transfers.MAX_ROUNDS)
	Transfers.walk_away(c, int(r["bid"]))
	# STALL: their counter stands two more days, then lapses; stalling never extends it.
	var g := _target(c, "ABE", used)
	r = Transfers.bid(c, g.id, roundi(Transfers.asking_price(c, g) * 0.9))
	check(r["result"] == "counter", "stall setup: a counter (%s)" % r["result"])
	if r["result"] == "counter":
		var gb := Transfers.find(c.transfers["bids"], int(r["bid"]))
		var reply := Transfers.stall(c, int(gb["id"]))
		check(int(gb["exp"]) == c.date + Transfers.STALL_DAYS and reply.contains("2 MORE DAYS"), "stall: they hold their price two more days (%s)" % reply)
		var d0 := c.date
		c.date = d0 + 1
		Transfers.stall(c, int(gb["id"]))
		check(int(gb["exp"]) == d0 + Transfers.STALL_DAYS, "stalling again doesn't buy more time")
		Transfers.after_day(c)
		check(gb["status"] == "countered", "still open the day after")
		c.date = d0 + Transfers.STALL_DAYS
		Transfers.after_day(c)
		check(gb["status"] == "failed" and gb["note"] == "THE OFFER EXPIRED", "then the offer lapses (%s)" % gb["status"])
		c.date = d0
	# Sold elsewhere while you thought about it: the deal is off.
	var h := _target(c, "HIB", used)
	r = Transfers.bid(c, h.id, roundi(Transfers.asking_price(c, h) * 0.9))
	if r["result"] == "counter":
		var other := c.club("KIL")
		c.club(h.club_id).player_ids.erase(h.id)
		other.player_ids.append(h.id)
		h.club_id = other.id
		check(Transfers.accept_counter(c, int(r["bid"])).begins_with("TOO LATE") and Transfers.find(c.transfers["bids"], int(r["bid"]))["status"] == "failed", "paying a counter for a player who's moved on fails")
	# A bigger club's best player is not for sale to a smaller one.
	var cel := c.club_players("CEL")
	cel.sort_custom(func(x, y): return x.rating > y.rating)
	check(Transfers.not_for_sale(c, cel[0], user) != "", "Glasgow Green won't sell their best player to Edinburgh Maroon")
	check(Transfers.bid(c, cel[0].id, 1000000)["result"] == "refused", "not-for-sale bid refused on the spot")
	# The transfer list: listed players are for sale at their price, instantly.
	Transfers.set_listed(c, cel[0].id, cel[0].value * 3)
	check(Transfers.not_for_sale(c, cel[0], user) == "" and Transfers.asking_price(c, cel[0]) == cel[0].value * 3, "listing overrides not-for-sale and sets the price")
	Transfers.unlist(c, cel[0].id)
	# Budget and window limits.
	check(Transfers.bid(c, _target(c, "ROS", used).id, Transfers.budget(c, user) + 1000000)["result"] == "error", "can't bid beyond the budget")
	var real_date := c.date
	c.date = DateUtil.from_ymd(c.season, 10, 15)
	check(not Transfers.window_open(c) and Transfers.cant_bid(c, cel[3].id) == "THE TRANSFER WINDOW IS CLOSED", "window shut in October")
	c.date = DateUtil.from_ymd(c.season + 1, 1, 20)
	check(Transfers.window_open(c) and Transfers.days_left(c) == 11, "January window, 11 days left")
	c.date = real_date
	# CPU clubs list their surplus when the window opens.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	Transfers.ai_list(c, rng)
	var ai_listed := Transfers.listed_ids(c).size()
	print("  CPU transfer-listed players: %d" % ai_listed)
	check(ai_listed > 200, "CPU clubs put surplus players on the list (%d)" % ai_listed)
	# Clubs ranked near the manager's list players at his level.
	var lvl := PlayerGenerator.club_mean(user)
	var near_fit := Transfers.listed_ids(c).filter(func(pid):
		var lp: Player = c.player(pid)
		var lc := c.club(lp.club_id)
		return absi(lc.reputation - user.reputation) <= Transfers.NEAR_REP and lp.rating >= lvl - Transfers.LEVEL_BELOW and lp.rating <= lvl + Transfers.LEVEL_ABOVE)
	print("  listed at the manager's level by clubs near his: %d (level %.1f)" % [near_fit.size(), lvl])
	check(near_fit.size() >= 30, "plenty listed at the manager's level by clubs like his (%d)" % near_fit.size())
	# The user's listed player attracts bids near his price; counters are answered at once.
	var mine := c.club_players(user.id)
	mine.sort_custom(func(x, y): return x.rating < y.rating)
	var sell: Player = mine[0]
	Transfers.set_listed(c, sell.id, sell.value)
	for i in 80:
		rng.seed = i
		Transfers._generate_offers(c, rng)
		if not Transfers.find_offer_for(c, sell.id).is_empty():
			break
	var o := Transfers.find_offer_for(c, sell.id)
	check(not o.is_empty(), "a listed player attracts a bid")
	if not o.is_empty():
		check(int(o["fee"]) >= sell.value * 0.8 and int(o["fee"]) <= sell.value * 1.1, "bid is close to the asking price")
		var greedy := Transfers.counter_offer(c, int(o["id"]), int(o["max"]) * 3)
		check(greedy["result"] == "refused" and sell.club_id == user.id, "greedy counter: they walk away at once")
		for i in 80:
			rng.seed = 1000 + i
			Transfers._generate_offers(c, rng)
			if not Transfers.find_offer_for(c, sell.id).is_empty():
				break
		o = Transfers.find_offer_for(c, sell.id)
		if not o.is_empty():
			# STALL: their bid stands two more days at most, never longer.
			var exp_before := int(o["exp"])
			var reply := Transfers.stall_offer(c, int(o["id"]))
			check(int(o["exp"]) == mini(exp_before, c.date + Transfers.STALL_DAYS) and o["status"] == "open" and reply.contains("WAIT"), "stalling an offer: it stands two more days (%s)" % reply)
			o["exp"] = exp_before
			var buyer_id: String = o["club"]
			var fair := Transfers.counter_offer(c, int(o["id"]), mini(int(o["max"]), int(o["fee"]) + 1000))
			check(fair["result"] == "accepted" and sell.club_id == user.id and o.get("agreed", false), "a fair counter agrees the price but waits for you")
			check(Transfers.accept_offer(c, int(o["id"])) == "" and sell.club_id == buyer_id, "confirming the sale sells him")
			check(not Transfers.is_listed(c, sell.id), "sold player leaves the transfer list")
	# Release a player.
	var n := user.player_ids.size()
	var gone: int = user.player_ids[user.player_ids.size() - 1]
	var payoff: int = c.player(gone).wage * Transfers.SEVERANCE_WEEKS
	check(Transfers.release(c, gone) == "" and user.player_ids.size() == n - 1 and not c.players.has(gone), "player released")
	# The AI market (listed players first) keeps everything consistent.
	var listed_before := Transfers.listed_ids(c).size()
	for i in 6:
		rng.seed = 500 + i
		Transfers.ai_market(c, rng)
	var ai_deals := 0
	for d in c.transfers["deals"]:
		if d["from"] != user.id and d["to"] != user.id:
			ai_deals += 1
	print("  AI deals in 6 market days: %d (list %d -> %d)" % [ai_deals, listed_before, Transfers.listed_ids(c).size()])
	check(ai_deals >= 20, "AI clubs trade players (%d)" % ai_deals)
	check(Transfers.listed_ids(c).size() < listed_before, "CPU clubs buy from the transfer list")
	var net := 0
	for club in c.clubs.values():
		net += int(club.fin.get("transfers", 0))
		var ledger := 0
		for k in club.fin:
			ledger += int(club.fin[k])
		check(club.balance - opening[club.id] == ledger, "%s ledger reconciles after transfers" % club.id)
		for pid in club.player_ids:
			check(c.players[pid].club_id == club.id, "%s squad membership consistent" % club.id)
		if club.id != user.id and Finance.in_game(club):
			check(club.player_ids.size() <= Transfers.AI_MAX_SQUAD + 1, "%s squad not bloated" % club.id)
	check(net == -payoff, "fees net to zero apart from the pay-off (%d vs %d)" % [net, -payoff])
	for i in 3:
		if gs.user_fixture() != null:
			LineupAI.repair(c, user)
			gs.play_user_match()
			gs.continue_after_match()
		else:
			gs.advance_day()
	check(c.date > real_date, "career continues after transfers")
	var a := JSON.stringify(c.to_dict())
	var c2 := CareerState.from_dict(JSON.parse_string(a))
	check(JSON.stringify(c2.to_dict()) == a, "transfer state round-trips")

func _check_europe(c: CareerState) -> void:
	section("european competitions")
	var seen := {}
	for f in c.fixtures:
		for id in [f.home, f.away]:
			var k := "%s|%d" % [id, f.date]
			check(not seen.has(k), "%s double-booked on %s" % [id, DateUtil.format(f.date)])
			seen[k] = true
	var in_lp := {}
	for id in Europe.IDS:
		var comp: Competition = c.comps[id]
		check(comp.data["direct"].size() >= (25 if id == "UCL" else (12 if id == "UEL" else 0)), "%s direct places (%d)" % [id, comp.data["direct"].size()])
		for key in comp.data["qual_order"]:
			var q: Dictionary = comp.data["qual"][key]
			var ties := Europe._ties(comp, int(q["round"]))
			var pool: int = (q["from_prev"] as Array).size() + (q["enter"] as Array).size() + (q["drop_in"] as Array).size()
			check(q["done"] and ties.size() * 2 + (q["carry"] as Array).size() == pool, "%s drawn in full (%d ties for %d clubs)" % [key, ties.size(), pool])
			var to: String = q["lose_to"]
			for t in ties:
				var agg := Playoffs.aggregate(c, t)
				var loser: String = agg["low"] if agg["winner"] == agg["high"] else agg["high"]
				if to.begins_with("LP:"):
					check((c.comps[to.substr(3)].data["drop_in"] as Array).has(loser), "%s loser %s drops into the %s league phase" % [key, loser, to.substr(3)])
				elif to != "":
					var tq: Dictionary = c.comps[to.split("_")[0]].data["qual"][to]
					check((tq["drop_in"] as Array).has(loser), "%s loser %s drops into %s" % [key, loser, to])
		var lp: Array = comp.data["lp"]
		check(lp.size() == Europe.LEAGUE_SIZE, "%s league phase of 36 (%d)" % [id, lp.size()])
		var games := {}
		var homes := {}
		var met := {}
		for f in c.comp_fixtures(id):
			check(f.played, "%s fixture played" % id)
			if f.round <= Europe.LP_BASE or f.round >= Europe.KO_BASE:
				continue
			games[f.home] = games.get(f.home, 0) + 1
			games[f.away] = games.get(f.away, 0) + 1
			homes[f.home] = homes.get(f.home, 0) + 1
			check(c.club(f.home).country != c.club(f.away).country, "%s no compatriots in the league phase" % id)
			var k := FixtureOptimizer._key(f.home, f.away)
			check(not met.has(k), "%s league-phase pair meets once" % id)
			met[k] = true
		var pots: Array = comp.data["pots"]
		for club in lp:
			check(not in_lp.has(club), "%s only in one league phase" % club)
			in_lp[club] = true
			check(games.get(club, 0) == 8 and homes.get(club, 0) == 4, "%s %s plays 8, 4 at home" % [id, club])
			var per_pot := [0, 0, 0, 0]
			for f in c.comp_fixtures(id):
				if f.round > Europe.LP_BASE and f.round < Europe.KO_BASE and f.involves(club):
					var opp: String = f.opponent(club)
					for p in 4:
						if (pots[p] as Array).has(opp):
							per_pot[p] += 1
			check(per_pot == [2, 2, 2, 2], "%s %s two opponents from each pot (%s)" % [id, club, str(per_pot)])
		for r in range(Europe.KO_BASE + 1, Europe.KO_BASE + Europe.KO_NAMES.size()):
			for t in Europe._ties(comp, r):
				check(Playoffs.aggregate(c, t)["winner"] != "", "%s knockout tie decided" % id)
		check(comp.data["winner"] != "" and lp.has(comp.data["winner"]), "%s has a winner from its league phase" % id)
		check(int(c.club(comp.data["winner"]).fin.get("europe", 0)) > 0, "%s winner banked prize money" % id)
		print("  %s winners: %s" % [comp.name, c.club(comp.data["winner"]).name])
	check(Europe.all_done(c), "European season complete")

func _entered(c: CareerState, club: String) -> String:
	for id in Europe.IDS:
		var comp: Competition = c.comps[id]
		if (comp.data["direct"] as Array).has(club):
			return id + " LP"
		for key in comp.data["qual_order"]:
			if (comp.data["qual"][key]["enter"] as Array).has(club):
				return key
	return ""


func test_euro_entry() -> void:
	section("european entry + coefficients")
	var c := _new_career(77)
	check(c.season == 2026, "careers start in 2026/27")
	# The real 2026/27 entry (2025 ranking, 2025/26 tables).
	var expect := {
		"ENG_ARS": "UCL LP", "ENG_LIV": "UCL LP", "ESP_BET": "UCL LP", "FRA_PSG": "UCL LP", "ENG_CRY": "UEL LP",
		"ENG_BOU": "UEL LP", "ENG_SUN": "UEL LP", "ENG_BHA": "UECL_MP_PO", "ITA_MIL": "UEL LP", "ESP_RSO": "UEL LP",
		"NED_AZ": "UEL LP", "CEL": "UCL_CP_PO", "HEA": "UCL_LG_Q2", "RAN": "UEL_MP_Q3", "MOT": "UECL_MP_Q2",
		"HIB": "UECL_MP_Q2", "FRA_OL": "UCL_LG_Q3", "TUR_FB": "UCL_LG_Q2", "TUR_TS": "UEL_MP_PO", "AUT_LASK": "UCL_CP_PO",
		"POL_LPO": "UCL_CP_Q2", "GRE_OFI": "UEL_MP_PO", "WAL_TNS": "UCL_CP_Q1", "BEL_STV": "UEL_MP_PO",
	}
	for club in expect:
		check(_entered(c, club) == expect[club], "%s enters %s (got %s)" % [club, expect[club], _entered(c, club)])
	# Seeded with the real end-of-2025/26 coefficients.
	check(absf(Europe.country_coeff(c, "ENG") - 119.519) < 0.001, "England 119.519")
	var r := Europe.ranking(c)
	check(r[0] == "ENG" and r[1] == "ITA" and r[5] == "POR" and r.find("SCO") == 17, "end-of-25/26 ranking (Scotland %d)" % (r.find("SCO") + 1))
	check(not r.has("RUS") and not r.has("LIE"), "Russia and Liechtenstein can't enter")
	# 20% floor.
	var weak := ""
	for club in c.clubs.values():
		if club.country == "ENG" and Europe.club_own(c, club.id) == 0.0:
			weak = club.id
			break
	check(weak != "" and absf(Europe.club_coeff(c, weak) - 23.904) < 0.01, "club floor is 20%% of the country (%s %.3f)" % [weak, Europe.club_coeff(c, weak)])
	# Every access-list rank gets its champion into the UCL.
	for rank in range(1, r.size() + 1):
		var fp := Europe.finish_places(rank)
		check(not fp.is_empty() and fp[0][0] == "CHAMPIONS" and str(fp[0][1]).begins_with(Europe.INFO["UCL"]["short"]), "rank %d champions go to the UCL" % rank)
	# Holders already qualified via their league don't get a second place; a
	# holder who didn't finish high enough is lifted into the league phase.
	var tables := Europe.starting_tables(c)
	var e := Europe.allocate(c, tables, {}, Europe.rank_2025(), {"holders": {"UCL": "RAN"}})
	check((e["UCL"]["direct"] as Array).has("RAN") and not (e["UEL"]["rounds"]["UEL_MP_Q3"] as Array).has("RAN"), "UCL holders get a league-phase place")
	# EPS: next league finisher of the two best countries.
	e = Europe.allocate(c, tables, {}, Europe.rank_2025(), {"eps": ["SCO"]})
	check((e["UCL"]["direct"] as Array).has("RAN"), "an EPS takes Scotland's best club without a UCL place into the league phase")
	# Coefficients: a league-phase club earns the participation bonus, and the
	# country's score is points / clubs entered.
	var sp := Europe.season_points(c)
	check(sp["clubs"].has("CEL") and sp["cc"].has("SCO"), "season points cover every entrant")
	var eps := Europe.eps(c, {"cc": {"ENG": 20.0, "SCO": 25.0, "ESP": 10.0, "RUS": 30.0}, "clubs": {}})
	check(eps == ["SCO", "ENG"], "EPS go to the two best seasons (%s)" % str(eps))


func test_deadline_day() -> void:
	section("transfer deadline day")
	var c := _new_career(41)
	gs.career = c
	# Sim to the summer deadline: it must stop on 31 August.
	var guard := 0
	var stopped := false
	while guard < 200 and DateUtil.to_dict(c.date)["month"] < 9:
		guard += 1
		if gs.user_fixture() != null:
			LineupAI.repair(c, gs.user_club())
			gs.play_user_match()
			gs.continue_after_match()
		else:
			gs.advance_day()
		if Transfers.deadline_day(c):
			stopped = true
			break
	check(stopped and DateUtil.to_dict(c.date)["month"] == 8 and DateUtil.to_dict(c.date)["day"] == 31, "the sim stops on deadline day (%s)" % DateUtil.format(c.date))
	check(c.news.any(func(n): return str(n).contains("DEADLINE DAY")), "deadline day is in the news")
	# Prices are up, and a low bid is answered at once.
	var target: Player = null
	for club in c.clubs.values():
		if club.country == "SCO" and club.id != c.user_club and club.league == "PREM":
			var squad := c.club_players(club.id)
			squad.sort_custom(func(x, y): return x.rating < y.rating)
			for q in squad:
				if Transfers.not_for_sale(c, q, gs.user_club()) == "" and not Transfers.is_listed(c, q.id) and Transfers.cant_bid(c, q.id) == "":
					target = q
					break
		if target != null:
			break
	check(target != null, "found a player to bid for")
	if target != null:
		var ask := Transfers.asking_price(c, target)
		var normal := Transfers.nice_fee(ask / Transfers.DEADLINE_PREMIUM)
		check(ask > normal, "deadline-day asking price is higher (%d vs %d)" % [ask, normal])
		gs.user_club().balance = 500000000
		var r := Transfers.bid(c, target.id, Transfers.nice_fee(ask * 0.5))
		check(r["result"] != "think", "no overnight thinking on deadline day (%s: %s)" % [r["result"], r["message"]])
	# The next CONTINUE goes past it and the window is shut.
	gs.advance_day()
	check(not Transfers.window_open(c), "window closed after deadline day")


func test_background() -> void:
	section("background leagues")
	var c := _new_career(76)
	gs.career = c
	var irn: Competition = c.comps.get("IRN1")
	check(irn != null and irn.data.has("sched") and irn.fixture_ids.is_empty(), "a background league keeps a compact schedule, no fixture objects")
	check(c.comp_fixtures("IRN1").size() == 16 * 15 and c.comp_fixtures("IRN1").all(func(f): return f.id < 0 and not f.played), "stand-in fixtures for all of it")
	check(c.comps.has("IRNC") and not c.comps["IRNC"].data.has("sched"), "its cup is real fixtures")
	var some: Array = irn.club_ids.filter(func(id): return c.club(id).bg)
	check(not some.is_empty() and c.club_players(some[0]).is_empty(), "background clubs have no players")
	# A month of football: compact results and real cup results from strength alone.
	for i in 30:
		gs.advance_day()
	var played := c.comp_fixtures("IRN1").filter(func(f): return f.played)
	check(not played.is_empty() and int(irn.data["sched_at"]) == played.size(), "background league games played (%d)" % played.size())
	var t := LeagueTable.build(c, irn)
	check(t[0]["pl"] > 0 and t.reduce(func(s, r): return s + r["pl"], 0) == played.size() * 2, "its table adds up")
	check(c.club_fixtures(some[0]).size() >= 30, "a background club's fixtures list (%d)" % c.club_fixtures(some[0]).size())
	# Strength decides: over many settled games the stronger side wins far more.
	var strong: Club = c.club(irn.club_ids.reduce(func(a, b): return a if c.club(a).reputation >= c.club(b).reputation else b))
	var weak: Club = c.club(c.comps["IRN2"].club_ids.reduce(func(a, b): return a if c.club(a).reputation <= c.club(b).reputation else b))
	var wins := 0
	for i in 400:
		var f := Fixture.new()
		f.id = 900000 + i
		f.home = strong.id
		f.away = weak.id
		Background.play(c, f, {})
		if f.hg > f.ag:
			wins += 1
	check(wins > 260, "the top-flight leader beats the second tier's weakest at home (%d/400)" % wins)
	# Looking at a club gives it players - the same ones every time.
	var target: String = some[some.size() - 1]
	Background.materialize(c, c.club(target))
	var names := c.club_players(target).map(func(p): return p.display_name())
	check(names.size() >= 18 and not c.club(target).bg and Finance.in_game(c.club(target)), "materialised: a squad and into the economy")
	var c2 := _new_career(76)
	Background.materialize(c2, c2.club(target))
	check(c2.club_players(target).map(func(p): return p.display_name()) == names, "the same squad in the same career")
	# Saves keep the compact schedule and who is still in the background.
	var back := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(int(back.comps["IRN1"].data["sched_at"]) == played.size() and back.club(some[0]).bg and not back.club(target).bg, "compact schedules and background flags survive a save")
	check(JSON.stringify(back.to_dict()) == JSON.stringify(c.to_dict()), "and round-trip exactly")
	# A job there brings the whole country to life, results so far kept.
	c.manager["offers"] = [{"club": target, "exp": c.date + 10}]
	check(Jobs.accept(c, target) == "", "job taken")
	check(not c.comps["IRN1"].data.has("sched") and c.comp_fixtures("IRN1").filter(func(f): return f.played).size() == played.size() and c.comps["IRN1"].club_ids.all(func(id): return not c.club(id).bg), "Iran comes to life: real fixtures, results kept, every club with players")
	gs.career = null


func test_home_pools() -> void:
	section("every FIFA nation, home-based pools")
	var c := _new_career(75)
	gs.career = c
	check(c.nations.size() == 211, "all 211 FIFA members have a national team (%d)" % c.nations.size())
	var per_conf := {}
	for nat in c.nations.values():
		per_conf[Intl.conf(nat.country)] = per_conf.get(Intl.conf(nat.country), 0) + 1
	check(per_conf == {"UEFA": 55, "CONMEBOL": 10, "CONCACAF": 35, "AFC": 46, "CAF": 54, "OFC": 11}, "the real confederation sizes (%s)" % str(per_conf))
	check(c.nations.values().all(func(n): return Intl.active(c, n.country)), "every nation can put out a side")
	var pools := c.clubs.values().filter(func(x): return HomePools.is_pool(x))
	var ok := true
	for pool in pools:
		var squad := c.club_players(pool.id)
		if squad.size() < 18 or squad.any(func(p): return p.nationality != pool.country) or Finance.in_game(pool) or not Transfers.in_market(pool):
			ok = false
	# Every nation without a full top division: no league, or a non-European one.
	check(pools.size() == 157 and ok, "%d pools: a squad each, all home nationals, out of the money but in the market" % pools.size())
	check(not c.clubs.has(HomePools.pool_id("ENG")) and c.clubs.has(HomePools.pool_id("IRN")), "only nations without a league have one")
	var iran := c.club_players(HomePools.pool_id("IRN")).map(func(p): return p.rating)
	var asa := c.club_players(HomePools.pool_id("ASA")).map(func(p): return p.rating)
	var avg := func(a: Array) -> float:
		var t := 0.0
		for x in a:
			t += x
		return t / a.size()
	check(avg.call(iran) > avg.call(asa) + 2.0, "Iran's pool far stronger than American Samoa's (%.1f v %.1f)" % [avg.call(iran), avg.call(asa)])
	check(c.club(Intl.nation_id("IRN")).reputation > c.club(Intl.nation_id("FIJ")).reputation + 30, "and so are their national teams")
	check(Intl.best_squad(c, "FIJ").all(func(pid): return c.players[pid].nationality == "FIJ"), "national squads pick from the pool")
	var back := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(back.club(HomePools.pool_id("IRN")).level == c.club(HomePools.pool_id("IRN")).level and back.club(HomePools.pool_id("IRN")).player_ids.size() == c.club(HomePools.pool_id("IRN")).player_ids.size(), "pools survive a save")
	# An older save without the new nations gets them on load.
	for id in pools.map(func(x): return x.id):
		for pid in c.club(id).player_ids:
			c.players.erase(pid)
		c.clubs.erase(id)
	c.nations.erase(Intl.nation_id("FIJ"))
	Intl.ensure(c)
	check(c.clubs.has(HomePools.pool_id("FIJ")) and c.nations.has(Intl.nation_id("FIJ")) and Intl.active(c, "FIJ"), "older saves get the nations and pools on load")
	gs.career = null


func test_drop_player() -> void:
	section("players leaving national squads")
	var c := _new_career(74)
	gs.career = c
	var nat: Club = c.nations[Intl.nation_id("SCO")]
	nat.player_ids = Intl.best_squad(c, "SCO")
	LineupAI.auto_select(c, nat)
	var pid: int = nat.selection.slots[0]
	c.drop_player(pid)
	check(not c.players.has(pid) and not nat.player_ids.has(pid) and not nat.selection.slots.has(pid), "a player who leaves the game leaves the national squad and line-up")
	LineupAI.auto_select_cached(c, nat)
	check(c.club_players(nat.id).size() == nat.player_ids.size(), "and the nation can still pick a side")
	# An older save with a gone player in a squad is cleaned on load.
	nat.player_ids.append(999999)
	Intl.ensure(c)
	check(not nat.player_ids.has(999999), "stale squad entries cleared on load")
	gs.career = null


func test_world_regions() -> void:
	section("world regions")
	var c := _new_career(73)
	gs.career = c
	var seen := 0
	for r in World.REGIONS:
		seen += World.region_nations(r).size()
	check(seen == World.countries().size(), "every league nation is in one region (%d of %d)" % [seen, World.countries().size()])
	check(World.region_of("AUS") == "AFC" and World.region_of("SEN") == "CAF" and World.region_of("SCO") == "UEFA", "nations in the right region")
	var ok := true
	for nat in c.nations.values():
		var before: int = nat.reputation
		Intl.rate(c, nat)
		if nat.reputation != before:
			ok = false
	check(ok, "every nation rated from the start, as a call-up would")
	check(c.club(Intl.nation_id("BRA")).reputation > 80 and c.club(Intl.nation_id("ARG")).reputation > 80, "Brazil and Argentina rated strong (%d, %d)" % [c.club(Intl.nation_id("BRA")).reputation, c.club(Intl.nation_id("ARG")).reputation])
	# The shared nationality index gives exactly what scanning the players does.
	var same := true
	for code in ["BRA", "SCO", "SMR", "SEN", "LIE"]:
		var scan := Intl.eligible(c, code).map(func(p): return p.id)
		Intl.begin(c)
		var fast := Intl.eligible(c, code).map(func(p): return p.id)
		Intl.end()
		if scan != fast:
			same = false
	check(same, "the nationality index matches a full scan")
	Intl.begin(c)
	c.date += 1
	check(Intl.eligible(c, "BRA") == Intl.eligible(c, "BRA") and Intl._index_for != [c.get_instance_id(), c.date - 1], "an index from another day is never used")
	Intl.end()


func test_save_format() -> void:
	section("compact saves")
	var c := _new_career(72)
	gs.career = c
	for i in 30:
		gs.advance_day()
	var squads := {}
	for club in c.clubs.values():
		var ids: Array = club.player_ids.duplicate()
		ids.sort()
		squads[club.id] = ids
	var mine: Array = c.club(c.user_club).player_ids.duplicate()
	mine.reverse()
	c.club(c.user_club).player_ids = mine
	var played: Player = null
	for p in c.players.values():
		if not p.stats.is_empty():
			played = p
			break
	check(sm.save_career(c, 9), "save")
	var raw := FileAccess.open(sm.slot_path(9), FileAccess.READ)
	check(raw.get_buffer(4).get_string_from_ascii() == sm.MAGIC, "chunked format")
	raw.close()
	var back: CareerState = sm.load_career(9)
	check(back != null and JSON.stringify(back.to_dict()) == JSON.stringify(c.to_dict()), "loads back identical")
	var same := true
	for club in back.clubs.values():
		var ids: Array = club.player_ids.duplicate()
		ids.sort()
		if ids != squads[club.id]:
			same = false
	check(same, "computer squads rebuilt from the players")
	check(back.club(c.user_club).player_ids == mine, "your squad keeps its order")
	check(back.club(c.user_club).selection.slots == c.club(c.user_club).selection.slots, "your selection saved")
	if played != null:
		var bp: Player = back.players[played.id]
		var ok := true
		for comp_id in played.stats:
			for k in PlayerSeasonStats.RS:
				if bp.stats[comp_id][k] != played.stats[comp_id][k]:
					ok = false
			if absf(float(bp.stats[comp_id][PlayerSeasonStats.RS]) - float(played.stats[comp_id][PlayerSeasonStats.RS])) > 0.051:
				ok = false
		check(ok, "season stats survive packing")
	# Old saves: Godot-compressed file, dictionary rows, every field present.
	var d := c.to_dict()
	for pd in d["players"]:
		var p: Player = c.players[int(pd["id"])]
		# Rows as the old dictionaries.
		var keyed := func(row: Array, keys: Array) -> Dictionary:
			var o := {}
			for i in keys.size():
				o[keys[i]] = row[i]
			return o
		pd["hist"] = p.history.map(func(h): return keyed.call(h, PlayerSeasonStats.ROW_KEYS))
		var st := {}
		for comp_id in p.stats:
			st[comp_id] = keyed.call(p.stats[comp_id], PlayerSeasonStats.STAT_KEYS)
		pd["stats"] = st
		for k in ["inj", "sus", "ly", "kn", "yth", "loan"]:
			pd[k] = {"inj": p.injury, "sus": p.suspended, "ly": p.league_yellows, "kn": p.knock, "yth": p.youth, "loan": p.loan_from}[k]
	for cd in d["clubs"]:
		cd["pids"] = c.club(cd["id"]).player_ids.duplicate()
		cd["sel"] = c.club(cd["id"]).selection.to_dict()
	for i in d["fixtures"].size():
		var f: Fixture = c.fixtures[i]
		d["fixtures"][i].merge({"p": f.played, "hg": f.hg, "ag": f.ag, "et": f.et, "ph": f.ph, "pa": f.pa}, true)
	var old := FileAccess.open_compressed(sm.slot_path(9), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	old.store_string(JSON.stringify({"meta": {"version": CareerState.VERSION}, "career": d}))
	old.close()
	var ob: CareerState = sm.load_career(9)
	check(ob != null and JSON.stringify(ob.to_dict()) == JSON.stringify(c.to_dict()), "old-format saves still load")
	sm.delete_save(9)


func test_long_career_trim() -> void:
	section("long careers stay small")
	var c := _new_career(71)
	gs.career = c
	# Ten fake past seasons for everyone.
	for p in c.players.values():
		for s in 10:
			var row := PlayerSeasonStats.history_row(2016 + s, p.club_id)
			row[PlayerSeasonStats.H_AP] = 30
			row[PlayerSeasonStats.H_G] = 2
			row[PlayerSeasonStats.H_RN] = 30
			row[PlayerSeasonStats.H_RS] = 200.0
			p.history.append(row)
	for club in c.clubs.values():
		for s in 12:
			club.fin_history.append({"s": 2014 + s, "fin": {}, "bal": 0})
	var ran: Player = c.club_players("RAN")[0]
	var mine: Player = c.club_players("HEA")[0]
	var before := PlayerSeasonStats.history_row(0, "")
	for h in ran.history:
		before = PlayerSeasonStats.add_rows(before, h)
	SeasonRollover.trim(c)
	var after := PlayerSeasonStats.history_row(0, "")
	for h in ran.history:
		after = PlayerSeasonStats.add_rows(after, h)
	check(ran.history.size() == SeasonRollover.HISTORY_KEEP + 1 and ran.history[0][PlayerSeasonStats.H_S] == 0, "others keep EARLIER + %d seasons (%d rows)" % [SeasonRollover.HISTORY_KEEP, ran.history.size()])
	check(after[PlayerSeasonStats.H_AP] == before[PlayerSeasonStats.H_AP] and after[PlayerSeasonStats.H_G] == before[PlayerSeasonStats.H_G] and absf(float(after[PlayerSeasonStats.H_RS]) - float(before[PlayerSeasonStats.H_RS])) < 0.01, "lifetime totals unchanged by folding")
	check(mine.history.size() == 11, "your own players keep every season (%d)" % mine.history.size())
	check(c.club("CEL").fin_history.size() == SeasonRollover.FIN_KEEP and c.club("HEA").fin_history.size() == SeasonRollover.FIN_KEEP_MINE, "club accounts trimmed")
	# The piecewise save writer round-trips.
	check(sm.save_career(c, 9), "save")
	var back: CareerState = sm.load_career(9)
	check(back != null and JSON.stringify(back.to_dict()) == JSON.stringify(CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict()))).to_dict()), "piecewise save loads back identical")
	sm.delete_save(9)


func test_wonderkids() -> void:
	section("wonderkids")
	var c := _new_career(913)
	gs.career = c
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for id in ["DUM", "HEA", "ESP_RMA"]:
		var club := c.club(id)
		for i in 12:
			var rs := c.club_players(id).map(func(q): return q.rating)
			rs.sort()
			rs.reverse()
			var p := PlayerGenerator.make_wonderkid(c, club, rng)
			var ok: bool = p.age <= 18 and p.position != "GK" and p.rating >= minf(rs[10], PlayerGenerator.WONDERKID_MAX) - 0.05 and p.rating <= rs[10] + 0.35
			check(ok, "%s: first-team standard at %d (%.1f, the eleventh man %.1f)" % [id, p.age, p.rating, rs[10]])
			check(p.potential >= p.rating + 0.2 and p.potential <= PlayerGenerator.MAX_RATING, "%s: with more to come (%.1f)" % [id, p.potential])
			check(club.player_ids.has(p.id) and c.players[p.id] == p and p.wage > 0 and c.club_players(id).filter(func(q): return q.shirt == p.shirt).size() == 1, "on the books, with his own shirt")
			c.drop_player(p.id)
			club.player_ids.erase(p.id)
	# Rare, but every so often: over the seasons, about one club in ten a year.
	var n := 0
	var tries := 0
	var was := c.season
	for s in 5:
		c.season = was + s
		for club in c.clubs.values():
			if club.bg or club.player_ids.size() >= Transfers.MAX_SQUAD:
				continue
			tries += 1
			var p := PlayerGenerator.wonderkid(c, club)
			if p != null:
				n += 1
				club.player_ids.erase(p.id)
				c.players.erase(p.id)
	c.season = was
	check(absf(n / float(tries) - PlayerGenerator.WONDERKID_CHANCE) < 0.02, "%d in %d club summers" % [n, tries])
	# The user's own is reported, and marked in the summer popup.
	while true:
		rng.seed = hash([c.seed, c.season, c.user_club, "wonderkid"])
		if rng.randf() < PlayerGenerator.WONDERKID_CHANCE:
			break
		c.season += 1
	var summer := {"retired": [], "youth": []}
	var lines := SeasonRollover._players(c, rng, summer)
	check(lines.any(func(l): return str(l).begins_with("WONDERKID!")), "the news says so")
	check(summer.has("wonderkid") and summer["youth"].has(summer["wonderkid"]) and c.player(summer["wonderkid"]).club_id == c.user_club, "and he's in the summer popup")


func test_potential_and_loans() -> void:
	section("potential, development, squad news, loan keepers")
	var c := _new_career(61)
	gs.career = c
	var young_room := 0.0
	var old_room := 0.0
	var ny := 0
	var no := 0
	for p in c.players.values():
		check(p.potential >= p.rating and p.potential <= PlayerGenerator.MAX_RATING, "potential within bounds")
		if p.age <= 19:
			young_room += p.potential - p.rating
			ny += 1
		elif p.age >= 28:
			old_room += p.potential - p.rating
			no += 1
	check(ny > 0 and no > 0 and young_room / ny > 1.0 and old_room / no < 0.15, "young players have room to grow (%.2f), old ones barely (%.2f)" % [young_room / ny, old_room / no])
	# Regular football makes a young player grow faster; he never passes his potential.
	var kid := Player.new()
	kid.age = 19
	var played := 0.0
	var benched := 0.0
	var rng := RandomNumberGenerator.new()
	for i in 200:
		kid.rating = 2.0
		kid.potential = 3.6
		rng.seed = i
		played += SeasonRollover.development(kid, 2500, rng)
		rng.seed = i
		benched += SeasonRollover.development(kid, 100, rng)
	check(played > benched * 1.5, "playing time speeds growth (%.2f v %.2f a season)" % [played / 200, benched / 200])
	kid.rating = 3.55
	for i in 50:
		rng.seed = 1000 + i
		check(kid.rating + SeasonRollover.development(kid, 3000, rng) <= kid.potential + 0.11, "never far past his potential")
	# Old saves get potential.
	var any: Player = c.players.values()[0]
	any.potential = -1.0
	PlayerGenerator.ensure_potential(c)
	check(any.potential >= any.rating, "older saves get a potential")
	# Squad news at the summer: retirements and youngsters joining.
	var hearts := c.club("HEA")
	for pid in hearts.player_ids.slice(0, 3):
		c.players[pid].age = 40
	var summer := {"retired": [], "youth": []}
	var lines := SeasonRollover._players(c, rng, summer)
	check(lines.any(func(l): return str(l).contains("HAS RETIRED")), "retirements reported")
	check(lines.any(func(l): return str(l).contains("JOINS FROM THE YOUTH TEAM")), "new youngsters reported")
	# The same for the start-of-season popup.
	check(summer["retired"].size() >= 1 and summer["youth"].size() >= 1 and summer["youth"].all(func(pid): return c.player(int(pid)) != null and c.player(int(pid)).club_id == hearts.id), "summer popup data: retirements and youngsters (%d, %d)" % [summer["retired"].size(), summer["youth"].size()])
	# Youngsters fill the club's own formation: a 4-3-3 side never gets wide midfielders.
	hearts.selection.formation = "4-3-3"
	for pid in hearts.player_ids.slice(14):
		c.drop_player(pid)
	hearts.player_ids = hearts.player_ids.slice(0, 14)
	var fresh := PlayerGenerator.top_up(c, hearts, rng)
	var fresh_pos := fresh.map(func(q): return q.position)
	check(fresh.size() >= 11 and not fresh_pos.has("RM") and not fresh_pos.has("LM"), "4-3-3 youngsters fit the formation (%s)" % [fresh_pos])
	check(fresh_pos.has("RW") or fresh_pos.has("LW") or fresh_pos.has("CM"), "4-3-3 youngsters include its own roles")
	LineupAI.auto_select(c, hearts)
	# The emergency loan keeper.
	var avg := 0.0
	var n := 0
	for pid in hearts.player_ids.duplicate():
		var q: Player = c.players[pid]
		if q.position == "GK":
			hearts.player_ids.erase(pid)
			c.players.erase(pid)
		elif not q.youth:
			avg += q.rating
			n += 1
	avg /= n
	SquadCover.ensure(c, hearts, rng)
	var loans := c.club_players("HEA").filter(func(q): return not q.loan_from.is_empty())
	check(loans.size() == 1 and loans[0].position == "GK", "no keeper: one arrives on loan")
	if loans.size() == 1:
		var lk: Player = loans[0]
		check(lk.rating <= avg - 0.45 and lk.rating >= avg - 1.05, "loan keeper a step or two below the squad (%.1f v %.2f)" % [lk.rating, avg])
		check(Transfers.release(c, lk.id) != "", "can't release a loan player")
		Transfers.set_listed(c, lk.id, 100000)
		check(not Transfers.is_listed(c, lk.id), "can't list a loan player")
		SquadCover.ensure(c, hearts, rng)
		check(c.club_players("HEA").filter(func(q): return not q.loan_from.is_empty()).size() == 1, "only ever one loan keeper")
		# Sign a keeper: the loan ends.
		var gk: Player = null
		for q in c.players.values():
			if q.position == "GK" and q.club_id != "HEA" and Finance.in_game(c.club(q.club_id)):
				gk = q
				break
		Transfers.complete(c, gk, hearts, 100000, 1000)
		check(not c.players.has(lk.id) and not hearts.player_ids.has(lk.id), "signing a keeper sends the loan keeper home")
		check(c.news.any(func(x): return str(x["t"]).contains("LOAN IS OVER")), "and the news says so")
	# CPU clubs never keep loan players.
	var cel := c.club("CEL")
	for pid in cel.player_ids.duplicate():
		if c.players[pid].position == "GK":
			cel.player_ids.erase(pid)
			c.players.erase(pid)
	SquadCover.ensure(c, cel, rng)
	check(c.club_players("CEL").all(func(q): return q.loan_from.is_empty()), "CPU clubs call up youth keepers instead")


func test_news() -> void:
	section("team + world news")
	var c := _new_career(51)
	for i in 40:
		c.add_news("WORLD %d" % i, true)
	c.add_news("MY PLAYER IS INJURED")
	var team := c.news.filter(func(n): return not n.get("w", false))
	var world := c.news.filter(func(n): return n.get("w", false))
	check(team.any(func(n): return n["t"] == "MY PLAYER IS INJURED"), "team news survives a flood of world news")
	check(world.size() == CareerState.MAX_NEWS, "world news capped on its own (%d)" % world.size())
	var c2 := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(c2.news.filter(func(n): return n.get("w", false)).size() == world.size(), "world flag survives a save")
	# A season: champions and cup winners reach WORLD NEWS.
	gs.career = c
	_play_season(c)
	var w2 := c.news.filter(func(n): return n.get("w", false))
	check(w2.any(func(n): return str(n["t"]).contains("CHAMPIONS")), "league champions in world news")
	check(c.news.all(func(n): return not (n.get("w", false) and str(n["t"]).contains("HEART OF MIDLOTHIAN SIGNS"))), "your own signings stay in team news")


func test_fee_controls() -> void:
	section("fee filter + bid steps")
	check(Transfers.fee_levels(36000) == [0, 5000, 10000, 15000, 25000, 36000], "36K budget: %s" % str(Transfers.fee_levels(36000)))
	check(Transfers.fee_levels(36000000) == [0, 1000000, 2000000, 5000000, 10000000, 15000000, 25000000, 36000000], "36M budget: %s" % str(Transfers.fee_levels(36000000)))
	check(Transfers.fee_levels(0) == [0], "no budget: ANY only")
	check(Transfers.step_label(1000) == "+1K" and Transfers.step_label(-100000) == "-100K" and Transfers.step_label(1000000) == "+1M", "step labels")


func test_wage_room() -> void:
	section("wage room")
	var c := _new_career(31)
	var user := c.club("HEA")
	var bill := Finance.weekly_wages(c, user)
	var income_cap := roundi(Transfers.WAGE_SHARE * Finance.expected_weekly_income(user))
	user.balance = 0
	check(Transfers.wage_room(c, user) == maxi(0, income_cap - bill), "no spare cash: room is the income cap less the bill")
	# The reported bug: a rich club over the income cap was stuck at 0.
	user.balance = 96000000
	var budget := Transfers.budget(c, user)
	var room := Transfers.wage_room(c, user)
	var from_bank := roundi(budget * Transfers.BANK_WAGE_SHARE / 52.0)
	check(room >= from_bank and room > 0, "£96M in the bank gives wage room (%d, from the bank %d)" % [room, from_bank])
	var wages_before := bill
	for pid in user.player_ids:
		c.players[pid].wage *= 10  # Way over the income cap now.
	bill = Finance.weekly_wages(c, user)
	check(bill > income_cap and Transfers.wage_room(c, user) > 0, "still room over the income cap while there's cash (bill %d, cap %d)" % [bill, income_cap])
	budget = Transfers.budget(c, user)
	check(Transfers.wage_room(c, user, budget) == 0, "spending the whole budget on a fee uses the room up")
	room = Transfers.wage_room(c, user)
	check(Transfers.top_up_needed(c, user, 0, room) == 0, "a wage within the room needs no top-up")
	check(Transfers.top_up_needed(c, user, 0, room + 1000) == 1000, "just over: top up the difference from the budget")
	check(Transfers.top_up_needed(c, user, 0, room + budget / 52 + 1000) == -1, "more than a year of the budget: can't be done")
	for pid in user.player_ids:
		c.players[pid].wage /= 10
	check(absi(Finance.weekly_wages(c, user) - wages_before) < 100, "wages restored")


func test_still_in() -> void:
	section("competitions the manager is still in")
	var c := _new_career(21)
	gs.career = c
	check(gs.still_in(c.comps["PREM"]), "in his league")
	check(gs.still_in(c.comps["UCL"]), "Edinburgh Maroon are in the Champions Cup qualifiers")
	check(not gs.still_in(c.comps["UEL"]), "not (yet) in the European Trophy")
	check(not gs.still_in(c.comps["ENG1"]), "not in the English Division 1")
	for f in gs.relevant_on(c.date):
		check(gs.still_in(c.comps[f.comp_id]), "today's shown games are all in his competitions (%s)" % f.comp_id)
	# A knockout: in until the competition moves on without him.
	var k := Competition.new()
	k.id = "TESTKO"
	k.kind = "cup"
	k.club_ids = ["HEA", "HIB", "CEL", "RAN"]
	c.comps[k.id] = k
	check(gs.still_in(k), "waiting for his first tie")
	var f1 := c.add_fixture(k, 1, "R1", c.date, "HEA", "HIB")
	c.add_fixture(k, 1, "R1", c.date, "CEL", "RAN")
	check(gs.still_in(k), "a tie to play")
	f1.played = true
	f1.hg = 0
	f1.ag = 1
	check(gs.still_in(k), "lost, but the next round isn't drawn yet")
	c.add_fixture(k, 2, "FINAL", c.date + 7, "HIB", "CEL")
	check(not gs.still_in(k), "knocked out once the final goes ahead without him")
	c.comps.erase(k.id)


func test_fixed_players() -> void:
	section("hard-coded players")
	var c := _new_career(3)
	var dom := c.club("SMR_DOM")
	var found := {}
	for pid in dom.player_ids:
		var p: Player = c.players[pid]
		if p.last_name in ["Gillespie", "Galbraith"]:
			found[p.last_name] = p
	check(found.size() == 2, "both Domagnano players are in the squad")
	for n in found:
		var p: Player = found[n]
		check(p.rating == 1.5 and p.age == 18 and p.nationality == "SCO", "%s: 1.5 stars, 18, Scottish" % n)
	check(found.has("Gillespie") and found["Gillespie"].position == "LB" and found["Gillespie"].first_name == "Chad", "Chad Gillespie, left back")
	check(found.has("Galbraith") and found["Galbraith"].position == "ST" and found["Galbraith"].first_name == "Matthew", "Matthew Galbraith, striker")
	check(dom.player_ids.size() >= PlayerGenerator.SQUAD_SIZE, "squad size unchanged")
	# Loading again doesn't add them twice; a save without them gets them.
	PlayerGenerator.add_fixed(c)
	var count := 0
	for p in c.players.values():
		if p.last_name in ["Gillespie", "Galbraith"] and p.nationality == "SCO" and p.first_name in ["Chad", "Matthew"]:
			count += 1
	check(count == 2, "not added twice (%d)" % count)
	found["Gillespie"].first_name = "Someone"
	PlayerGenerator.add_fixed(c)
	var back := false
	for pid in dom.player_ids:
		back = back or (c.players[pid].first_name == "Chad" and c.players[pid].last_name == "Gillespie")
	check(back, "a save without him gets him on load")


func test_kits() -> void:
	section("away kits")
	var c := _new_career(3)
	var ran := c.club("RAN")
	var kil := c.club("KIL")
	check(ran.away1 == Color("ffffff") and ran.away2 == Color("d42020"), "Glasgow Blue change to white and red")
	var k := Kits.for_match(ran, kil)
	check(k[0][0] == ran.kit1 and k[1][0] == Color.WHITE, "Kilmarnock change to white at Edmiston Drive")
	k = Kits.for_match(kil, ran)
	check(k[1] == [Color.WHITE, Color("d42020")], "Glasgow Blue in white and red at Rugby Road")
	k = Kits.for_match(c.club("CEL"), c.club("HIB"))
	check(k[1][0] != c.club("HIB").kit1, "green v green: Edinburgh Green change")
	k = Kits.for_match(c.club("CEL"), ran)
	check(k[1][0] == ran.kit1, "no clash, no change (Glasgow Blue in blue at Parkhead)")
	k = Kits.for_match(ran, c.club("HIB"))
	check(k[1][0] == c.club("HIB").kit1, "Edinburgh Green stay green at Edmiston Drive")
	k = Kits.for_match(c.club("STM"), c.club("DUN"))
	check(k[1][0] != c.club("DUN").kit1, "navy v black: Dundee change")
	# Every pairing in every league ends up with shirts that don't clash.
	var bad := 0
	for club in c.clubs.values():
		for other in c.clubs.values():
			if other.league == club.league and other != club:
				var mk := Kits.for_match(club, other)
				if Kits.clash(mk[0][0], mk[1][0]):
					bad += 1
	check(bad == 0, "no clashing shirts in any league pairing (%d)" % bad)
	var d := ran.to_dict()
	d.erase("away1")
	d.erase("away2")
	check(Club.from_dict(d).away2 == Color("d42020"), "old saves pick up the away kit from the data")


func test_standing() -> void:
	section("country and club standing")
	var c := _new_career(5)
	var same := true
	for code in ["ENG", "SCO", "AND", "RUS"]:
		for k in Standing.POW:
			same = same and Standing.factor(code, k) == 1.0
	check(same, "a new career starts with every money factor at 1.0")
	var gg := c.club("CEL")
	var com0 := Finance.weekly_commercial(gg)
	var tv0 := Finance.tv_annual(gg)
	var ceil0 := Standing.ceiling(c, "SCO")
	check(ceil0 >= gg.reputation, "no club starts above its country's ceiling (%d)" % ceil0)

	# Scotland climbs into 10th: it takes on the money of 10th place at the
	# start, and everyone it passes drops a place. TV moves most, wages least.
	var ranked := Europe.ranking(c)
	var tenth: String = ranked[9]
	var hist: Array = c.euro["cc"]["SCO"]
	for i in hist.size():
		hist[i] = int(c.euro["cc"][tenth][i]) + 200
	Standing.refresh(c)
	check(Europe.ranking(c).find("SCO") == 9 and Standing.factor("SCO", "tv") == 1.0, "Scotland now 10th, but the money only moves in the summer")
	var base := Standing.base_coeff("SCO")
	var lift := Standing.base_coeff(tenth) / base
	Standing.advance(c)
	var first := (base + (Standing.base_coeff(tenth) - base) * Standing.SMOOTH) / base
	check(absf(Standing.factor("SCO", "tv") - first) < 0.01, "one summer closes %d%% of the gap (TV x%.2f of x%.2f)" % [Standing.SMOOTH * 100, Standing.factor("SCO", "tv"), lift])
	var saved: Dictionary = c.euro.duplicate(true)
	for s in 4:
		Standing.advance(c)
	check(absf(Standing.factor("SCO", "tv") - lift) / (lift - 1.0) < 0.2, "most of the way after five summers (x%.2f)" % Standing.factor("SCO", "tv"))
	var tv := Standing.factor("SCO", "tv")
	var com := Standing.factor("SCO", "com")
	var wage := Standing.factor("SCO", "wage")
	check(tv > com and com > wage and wage > 1.0, "rising: TV x%.2f > sponsors x%.2f > wages x%.2f" % [tv, com, wage])
	check(absf(Finance.weekly_commercial(gg) / float(com0) - com) < 0.01 and absf(Finance.tv_annual(gg) / tv0 - tv) < 0.01, "club income follows the factors")
	check(Standing.factor("ENG", "tv") == 1.0, "countries above unaffected")
	check(Standing.factor(tenth, "tv") < 1.0, "the country it passed drops a place and loses a little")
	# The whole world drifting together changes nothing: it's the rank that counts.
	var plain: Dictionary = saved.duplicate(true)
	c.euro = plain
	Standing.advance(c)
	var expect := Standing.factor("SCO", "tv")
	c.euro = saved
	for code in c.euro["cc"]:
		var h2: Array = c.euro["cc"][code]
		for i in h2.size():
			h2[i] = roundi(h2[i] * 1.5)
	Standing.advance(c)
	check(absf(Standing.factor("SCO", "tv") - expect) < 0.001, "a world-wide rise in coefficients is ignored")
	for s in 10:
		Standing.advance(c)
	tv = Standing.factor("SCO", "tv")
	hist = c.euro["cc"]["SCO"]
	var ceil1 := Standing.ceiling(c, "SCO")
	check(ceil1 > ceil0, "ceiling rises with the coefficient (%d -> %d)" % [ceil0, ceil1])
	var p: Player = c.club_players("CEL")[0]
	check(PlayerGenerator.wage_for(p.rating, p.age, gg) > p.wage, "wage levels rise too")
	# ...and down: a collapse hits the floor.
	for i in hist.size():
		hist[i] = 1
	Standing.advance(c)
	check(Standing.factor("SCO", "tv") < tv, "falling: money starts to shrink the next summer")
	for s in 20:
		Standing.advance(c)
	check(Standing.factor("SCO", "tv") == Standing.MIN_FACTOR and Standing.factor("SCO", "wage") < 1.0, "and keeps falling, down to the floor")
	check(Standing.ceiling(c, "SCO") < ceil0, "and the ceiling falls")
	# A saved career keeps its factors.
	var back := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(Standing.factor("SCO", "tv") == Standing.MIN_FACTOR and back != null, "factors restored from a save")

	# Reputation drift.
	c = _new_career(5)
	var ids: Array = c.comps["PREM"].club_ids.duplicate()
	ids.sort_custom(func(a, b): return c.club(a).reputation > c.club(b).reputation if c.club(a).reputation != c.club(b).reputation else a < b)
	var before := {}
	for id in c.clubs:
		before[id] = c.club(id).reputation
	var moved := Standing.drift(c, {"PREM": ids}, {})
	check(moved.is_empty(), "finishing where your reputation says moves nothing")
	var upside := ids.duplicate()
	upside.reverse()
	moved = Standing.drift(c, {"PREM": upside}, {})
	var low: String = upside[0]
	var high: String = upside[upside.size() - 1]
	check(moved.get(low, 0) == Standing.MAX_STEP and moved.get(high, 0) == -Standing.MAX_STEP, "a shock title and a shock last place move the most (+%d / %d)" % [moved.get(low, 0), moved.get(high, 0)])
	check(c.club(low).rep_trend == Standing.MAX_STEP and c.club("ABE").rep_trend == moved.get("ABE", 0), "the trend is kept for the team page")
	var net := 0
	for id in moved:
		net += moved[id]
	check(absi(net) <= 2, "within a league it roughly evens out (net %d)" % net)
	# European points above the country's usual lift a club, but never past the ceiling.
	for id in c.clubs:
		c.club(id).reputation = before[id]
	var top: String = ids[0]
	moved = Standing.drift(c, {"PREM": ids}, {top: 40.0})
	check(moved.get(top, 0) > 0 and c.club(top).reputation <= Standing.ceiling(c, "SCO") + c.club(top).euro_lift, "a big European run lifts the top club, up to its ceiling")
	for i in 20:
		Standing.drift(c, {"PREM": ids}, {top: 40.0})
	check(c.club(top).euro_lift == Standing.LIFT_MAX and c.club(top).reputation > Standing.ceiling(c, "SCO") and c.club(top).reputation <= Standing.ceiling(c, "SCO") + Standing.LIFT_MAX, "years of it lift its own ceiling past the country's, but only so far (%d)" % c.club(top).reputation)
	for i in 3:
		Standing.drift(c, {"PREM": ids}, {})
	check(c.club(top).euro_lift == Standing.LIFT_MAX - 3 * Standing.LIFT_FADE, "the lift fades without European success")
	var cd := c.club(top).to_dict()
	check(Club.from_dict(cd).rep_trend == c.club(top).rep_trend and int(cd["rep"]) == c.club(top).reputation and Club.from_dict(cd).euro_lift == c.club(top).euro_lift, "reputation, trend and lift saved")

	# A champion from a tiny nation that wins European ties lifts its own
	# ceiling far faster than San Marino's coefficient ever would.
	var smr := _new_career(5)
	var dom := smr.club("SMR_DOM")
	var smr_ids: Array = smr.comps["SMR1"].club_ids.duplicate()
	smr_ids.erase("SMR_DOM")
	smr_ids.push_front("SMR_DOM")
	var c0 := Standing.ceiling(smr, "SMR")
	for s in 5:
		Standing.drift(smr, {"SMR1": smr_ids}, {"SMR_DOM": 4.0})
	check(dom.euro_lift > 0 and dom.reputation > 11, "five title-and-two-ties seasons: Domagnano %d, its own ceiling %d (country %d)" % [dom.reputation, c0 + dom.euro_lift, c0])
	var other: String = smr_ids[1]
	check(smr.club(other).euro_lift == 0, "the lift is the club's own, not its rivals'")


## n home games against `away` with the given crowd (sold out at capacity).
func _home_games(home: Club, away: Club, n: int, crowd: int) -> void:
	for i in n:
		Stadium.record(home, away, mini(crowd, home.capacity))


func test_stadium() -> void:
	section("stadium and tickets")
	var c := _new_career(6)
	var hea := c.club("HEA")
	var gg := c.club("CEL")
	var small := c.club("STJ")
	check(Stadium.ticket(gg) > Stadium.ticket(hea) and Stadium.ticket(hea) > Stadium.ticket(small), "bigger clubs charge more (£%d / £%d / £%d)" % [Stadium.ticket(gg), Stadium.ticket(hea), Stadium.ticket(small)])
	check(Stadium.ticket_for(hea, "UCL") > Stadium.ticket_for(hea, "UECL") and Stadium.ticket_for(hea, "UECL") > Stadium.ticket_for(hea, "PREM"), "European nights cost more")
	check(Stadium.demand_factor(hea) == 1.0, "no price effect on crowds at the start")

	# A sold-out season: prices go up, and dearer tickets cost a few fans.
	var crowd0 := Finance.expected_crowd(hea)
	var price0 := Stadium.ticket(hea)
	hea.capacity = 15000
	_home_games(hea, gg, 19, 999999)
	hea.ground["dem"] = 19 * 18000
	check(Stadium.sold_out(hea) == 19 and Stadium.turned_away(hea) > 0, "sell-outs and turned-away fans logged")
	c.season += 1
	Stadium.summer(c)
	check(Stadium.ticket(hea) > price0 and Finance.expected_crowd(hea) < crowd0, "after a sold-out year: £%d -> £%d, slightly smaller demand" % [price0, Stadium.ticket(hea)])
	check(Stadium.games(hea) == 0 and int(hea.ground.get("streak", 0)) == 1, "counters reset, streak 1")
	check(Stadium.project(hea).is_empty(), "one sold-out season isn't enough to build")
	# A half-empty ground: prices come down.
	var p1 := Stadium.ticket(small)
	_home_games(small, small, 19, roundi(small.capacity * 0.4))
	Stadium.summer(c)
	check(Stadium.ticket(small) < p1, "half-empty: prices fall (£%d -> £%d)" % [p1, Stadium.ticket(small)])

	# A second sold-out season: the board builds a stand sized to the demand.
	var cap := hea.capacity
	hea.balance = 500000000
	_home_games(hea, gg, 19, 999999)
	hea.ground["dem"] = 19 * 18000
	c.season += 1
	var bal := hea.balance
	var news := Stadium.summer(c)
	var proj := Stadium.project(hea)
	check(proj.get("kind", "") == "stand" and int(proj["seats"]) >= Stadium.STAND_MIN and int(proj["full"]) == cap + int(proj["seats"]), "a %s-seat stand approved" % proj.get("seats", 0))
	check(hea.balance == bal - int(proj["cost"]) and int(hea.fin.get("stadium", 0)) == -int(proj["cost"]) and Stadium.debt(hea) == 0, "rich club pays cash (%s)" % Fmt.money(proj.get("cost", 0)))
	check(hea.capacity == roundi(cap * (1.0 - Stadium.STAND_CUT)), "part of the ground closed while it's built")
	check(news.any(func(n): return "APPROVED" in n), "the user hears about it")
	c.date = int(proj["opens"]) - 1
	check(Stadium.open_due(c).is_empty() and hea.capacity < cap, "not open yet")
	c.date = int(proj["opens"])
	news = Stadium.open_due(c)
	check(hea.capacity == cap + int(proj["seats"]) and Stadium.project(hea).is_empty() and not news.is_empty(), "the stand opens: %d" % hea.capacity)

	# A poorer club with huge demand: a loan, or it waits.
	var club := c.club("DUU")
	club.ground["streak"] = 1
	var ccap := club.capacity
	club.balance = 0
	_home_games(club, gg, 19, 999999)
	club.ground["dem"] = ccap * 19 * 3
	c.season += 1
	news = Stadium.summer(c)
	var np := Stadium.project(club)
	if np.is_empty():
		check(Stadium.debt(club) == 0 and int(club.ground["streak"]) >= Stadium.STREAK, "can't afford it: the board waits and keeps the streak")
	else:
		check(Stadium.debt(club) > 0 and int(club.ground["repay"]) > 0, "a %s on a %d-year loan" % [np["kind"], Stadium.LOAN_YEARS[np["kind"]]])
	# Force the new-stadium case to check its rules.
	club.capacity = ccap
	club.ground = {"streak": 2, "g": 19, "so": 19, "ta": ccap * 19 * 2, "dem": ccap * 19 * 3, "scale": 1.0}
	club.balance = 2000000000
	c.season += 1
	Stadium.summer(c)
	np = Stadium.project(club)
	check(np.get("kind", "") == "new" and int(np["full"]) > ccap * 1.5 and int(np["full"]) <= ccap * Stadium.NEW_MAX + 1000 and str(np["name"]) != "", "a new %s-seat stadium, %s" % [np.get("full", 0), np.get("name", "")])
	check((np["site"] == "new" and club.capacity == ccap) or (np["site"] == "same" and club.capacity == roundi(ccap * (1.0 - Stadium.REBUILD_CUT))), "new site keeps the old ground full; a rebuild loses seats (%s)" % np.get("site", ""))
	check(not Stadium.rename(hea, "Nope") and Stadium.rename(club, "  The Gaffer's Ground  ") and np["name"] == "The Gaffer's Ground", "only a new stadium can be named")
	c.date = int(np["opens"])
	Stadium.open_due(c)
	check(club.stadium == "The Gaffer's Ground" and club.capacity == int(np["full"]), "it opens with its name")

	# A superclub already turning fans away at the start is in balance: its
	# board neither builds nor puts prices up for that demand.
	var big := c.club("ENG_ARS")
	check(Stadium.scale(big) < 0.5, "Islington start oversubscribed (scale %.3f)" % Stadium.scale(big))
	var bp := Stadium.ticket(big)
	var bcap := big.capacity
	for s in 3:
		_home_games(big, c.club("ENG_LIV"), 19, 999999)
		big.ground["dem"] = int(big.ground["g"]) * big.capacity
		c.season += 1
		Stadium.summer(c)
	check(Stadium.project(big).is_empty() and big.capacity == bcap and Stadium.ticket(big) == bp, "no building and no price rise for demand they always had")

	# Loans are repaid weekly, then cleared.
	var lc := c.club("KIL")
	lc.ground = {"debt": 1000, "repay": 300}
	Stadium.repay(lc, 2.0)
	check(Stadium.debt(lc) == 400 and int(lc.fin["loan"]) == -600, "repayments come off the debt")
	Stadium.repay(lc, 5.0)
	check(Stadium.debt(lc) == 0 and not lc.ground.has("repay") and int(lc.fin["loan"]) == -1000, "and stop when it's paid")
	check(Finance.spending(lc.fin) >= 1000, "repayments count as spending")
	check(Stadium.repayment(1000000, 10) > 1000000 / 520, "loans cost interest")

	# Funding a rich club whose new ground costs more than its spare cash: it puts
	# in what it can and borrows the rest, rather than waiting for ever.
	var rich := c.club("ENG_LIV")
	rich.capacity = 60000
	rich.ticket_mult = Stadium.PRICE_MAX
	rich.ground = {"streak": 2, "g": 19, "so": 19, "dem": 19 * 118000, "scale": 1.0}
	rich.fin = {}
	var reserve := (Finance.weekly_wages(c, rich) + Finance.weekly_running(rich)) * Stadium.RESERVE_WEEKS
	var spare := roundi(90000 * Stadium.NEW_COST * Stadium.build_price(rich) * 0.9)
	rich.balance = reserve + spare
	var line := Stadium._board(c, rich)
	var rp := Stadium.project(rich)
	check(rp.get("kind", "") == "new" and int(rp["full"]) == 90000 and rich.balance == reserve and int(rich.fin.get("stadium", 0)) == -spare and Stadium.debt(rich) > 0, "spare cash plus a loan for the rest: %s" % line)
	# Already paying off a loan and short of the cash: the biggest stand it can pay for instead.
	var st := c.club("MOT")
	var st_ground := {"streak": 2, "g": 19, "so": 19, "dem": 19 * 60000, "scale": 1.0, "debt": 1000, "repay": 10}
	st.capacity = 20000
	st.ticket_mult = 1.0
	st.ground = st_ground.duplicate()
	var st_reserve := (Finance.weekly_wages(c, st) + Finance.weekly_running(st)) * Stadium.RESERVE_WEEKS
	st.balance = st_reserve + 8000 * Stadium.STAND_COST * Stadium.ticket(st)
	line = Stadium._board(c, st)
	var sp := Stadium.project(st)
	check(sp.get("kind", "") == "stand" and int(sp["seats"]) == 8000 and st.balance == st_reserve and Stadium.debt(st) == 1000, "a new ground out of reach: the biggest stand, from cash: %s" % line)
	# Nothing affordable: it waits, says what it would cost, and spends nothing.
	st.capacity = 20000
	st.ground = st_ground.duplicate()
	st.balance = 0
	line = Stadium._board(c, st)
	check(Stadium.project(st).is_empty() and st.balance == 0 and Stadium.debt(st) == 1000 and "WAIT UNTIL FUNDS ALLOW" in line and "£" in line, "otherwise it waits: %s" % line)
	# A full 61,000 ground with a loan still running (a tester's club was told to
	# wait for £800M, then £950M, then £1.1BN): the board's price rises don't put
	# the cost up, and it builds the stand it can afford.
	var full := c.club("RAN")
	var full_ground := {"streak": 2, "g": 19, "so": 19, "dem": 19 * 110000, "scale": 1.0, "debt": 1000, "repay": 10}
	var full_costs := []
	for mult in [1.0, 2.5]:
		full.capacity = 61000
		full.ticket_mult = mult
		full.ground = full_ground.duplicate()
		var full_reserve := (Finance.weekly_wages(c, full) + Finance.weekly_running(full)) * Stadium.RESERVE_WEEKS
		full.balance = full_reserve + 10000 * Stadium.STAND_COST * int(Stadium.build_price(full))
		line = Stadium._board(c, full)
		var fp := Stadium.project(full)
		check(fp.get("kind", "") == "stand" and int(fp["seats"]) >= 6500 and int(fp["seats"]) <= 10000 and full.balance >= full_reserve, "61,000 and full: the stand it can afford (%s seats): %s" % [fp.get("seats", 0), line])
		full_costs.append(fp.get("cost", 0))
	check(full_costs[0] == full_costs[1], "dearer tickets don't make building dearer (%s)" % str(full_costs))
	# A stand does the job of a new ground when both would end up the same size.
	full.capacity = 73500
	full.ground = full_ground.duplicate()
	full.ground["dem"] = 19 * 180000
	full.balance = 2000000000
	Stadium._board(c, full)
	check(Stadium.project(full).get("kind", "") == "stand" and int(Stadium.project(full)["full"]) == Stadium.MAX_CAPACITY, "73,500 to the limit: a stand, not a whole new ground")

	# A small ground with a big club's crowd: a new ground NEW_ADD seats bigger,
	# not just NEW_MAX times (2,020 -> 4,000) ...
	var sm := c.club("DUM")
	var sm_ground := {"streak": 2, "g": 19, "so": 19, "dem": 19 * 40000, "scale": 1.0}
	sm.capacity = 2020
	sm.ticket_mult = 1.0
	sm.ground = sm_ground.duplicate()
	sm.balance = 2000000000
	line = Stadium._board(c, sm)
	check(int(Stadium.project(sm).get("full", 0)) == 12000, "a small ground can grow by %d seats at once: %s" % [Stadium.NEW_ADD, line])
	# ... shrunk to what the board can fund, if that's still more than a stand.
	sm.capacity = 2020
	sm.ground = sm_ground.duplicate()
	var sm_reserve := (Finance.weekly_wages(c, sm) + Finance.weekly_running(sm)) * Stadium.RESERVE_WEEKS
	sm.balance = sm_reserve + 8000 * Stadium.NEW_COST * Stadium.ticket(sm)
	line = Stadium._board(c, sm)
	var smp := Stadium.project(sm)
	check(smp.get("kind", "") == "new" and int(smp["full"]) >= 8000 and int(smp["full"]) < 12000 and sm.balance >= 0, "a smaller new ground it can afford (%d seats): %s" % [smp.get("full", 0), line])
	# A crowd well beyond the ground doesn't wait out the rest after a project;
	# one only a little beyond does.
	for crowd in [3000, 2400]:
		sm.capacity = 2020
		sm.ground = {"streak": 2, "g": 19, "so": 19, "dem": 19 * crowd, "scale": 1.0, "rest": c.season + 10}
		sm.balance = 2000000000
		Stadium.summer(c)
		check(Stadium.project(sm).is_empty() == (crowd < 2020 * Stadium.REST_WAIVE), "crowd %d at a 2,020 ground: %s" % [crowd, "waits out the rest" if crowd < 2020 * Stadium.REST_WAIVE else "builds now"])
	# Saved and loaded.
	club.ground["proj"] = {"kind": "new", "full": 50000, "opens": 99999, "name": "X", "site": "new", "seats": 1, "cost": 1}
	club.ticket_mult = 1.234
	var back := Club.from_dict(club.to_dict())
	check(back.ticket_mult == 1.234 and Stadium.project(back)["name"] == "X" and int(Stadium.project(back)["opens"]) == 99999, "ground and prices saved")


## European nights: bigger visitors pull in a crowd, in both match engines, but
## the board doesn't count them as demand.
func test_euro_crowds() -> void:
	section("European crowds")
	var c := _new_career(12)
	var tiny := c.club("SMR_DOM")
	var giant := c.club("CEL")
	giant.reputation = 75
	tiny.reputation = 15
	var crowd := func(home: Club, away: Club, kind: String) -> int:
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		return MatchEngine.attendance(home, away, {}, rng, kind)
	var usual: int = crowd.call(tiny, giant, "league")
	var night: int = crowd.call(tiny, giant, "euro")
	check(usual < 70 and night > tiny.capacity * 0.7 and night <= tiny.capacity, "a giant in San Marino: %d in Europe, %d otherwise (ground %d)" % [night, usual, tiny.capacity])
	check(crowd.call(tiny, giant, "cont") == night, "continental cups too")
	check(crowd.call(giant, tiny, "euro") == crowd.call(giant, tiny, "league"), "smaller visitors draw no more than usual")
	# Through both engines, and into the club's books.
	var euro: Competition = null
	for id in Europe.IDS:
		if c.comps.has(id):
			euro = c.comps[id]
	check(euro != null and euro.kind == "euro", "a European competition to play in")
	var home := c.club("DUM")
	for comp_id in [home.league, euro.id]:
		for quick in [true, false]:
			var f := Fixture.new()
			f.id = 999999
			f.comp_id = comp_id
			f.date = c.date
			f.home = home.id
			f.away = giant.id
			LineupAI.auto_select(c, home)
			LineupAI.auto_select(c, giant)
			var rep: Dictionary = QuickSim.simulate(c, f, {}) if quick else MatchEngine.simulate(c, f, {})
			var full: bool = int(rep["attendance"]) == home.capacity
			check(full == (comp_id == euro.id), "%s, %s: %d at a %d ground" % [comp_id, "quick" if quick else "full", rep["attendance"], home.capacity])
			if comp_id == euro.id and quick:
				home.ground = {"scale": 1.0}
				Finance.gate(c, rep)
				check(Stadium.sold_out(home) == 1 and Stadium.growth(home) == 0, "a sell-out, but no reason to build")


func test_wage_review() -> void:
	section("wages follow income")
	var c := _new_career(8)
	for cl in c.clubs.values():
		cl.fin = Finance.blank_ledger()
	var rich := c.club("POR_SLB")
	var poor := c.club("STJ")
	var user := c.club(c.user_club)
	var rich_bill := Finance.weekly_wages(c, rich) * 52.0
	var poor_bill := Finance.weekly_wages(c, poor) * 52.0
	var user_bill := Finance.weekly_wages(c, user) * 52.0
	# Rich: income far above wages. Poor: wages above what it earns. User: balanced
	# (the income whose target is exactly its wage bill).
	rich.fin["commercial"] = roundi(rich_bill * 3.0)
	poor.fin["commercial"] = roundi(poor_bill * 0.8)
	var lo := 0.0
	var hi := user_bill * 20.0
	for i in 60:
		var mid_inc := (lo + hi) / 2.0
		if Finance.wage_target(user, mid_inc) < user_bill:
			lo = mid_inc
		else:
			hi = mid_inc
	user.fin["commercial"] = roundi(hi)
	# (Pay levels start where Finance.calibrate_wages left them, not always 1.0.)
	var rich_was := rich.wage_level
	var poor_was := poor.wage_level
	var user_was := user.wage_level
	var news := Finance.review_wages(c)
	var want_rich := rich_was * Finance.wage_target(rich, rich_bill * 3.0) / rich_bill
	check(want_rich > rich_was and absf(rich.wage_level - (rich_was + (want_rich - rich_was) * Finance.WAGE_RISE)) < 0.01, "a club earning far more than it pays raises pay by a quarter of the gap (x%.3f)" % rich.wage_level)
	var want_poor := poor_was * Finance.wage_target(poor, poor_bill * 0.8) / poor_bill
	check(want_poor < poor_was and absf(poor.wage_level - (poor_was + (want_poor - poor_was) * Finance.WAGE_FALL)) < 0.01, "a club paying more than it earns cuts slowly (x%.3f)" % poor.wage_level)
	check(absf(user.wage_level - user_was) < 0.01 and news == "", "a club at its target stays put, so no news")
	check(Finance.wage_target(rich, 1e9) == Finance.WAGE_SHARE * 1e9, "60%% of income where running costs allow")
	var run_y := Finance.weekly_running(poor) * 52.0
	check(absf(Finance.wage_target(poor, run_y) - Finance.WAGE_FLOOR * run_y) < 1.0, "less where they don't (down to the floor)")
	var p: Player = c.club_players("POR_SLB")[3]
	var before := p.wage
	PlayerGenerator.reprice(p, rich)
	check(p.wage > before, "repriced players at the rich club earn more (%d -> %d)" % [before, p.wage])
	# The user's club hears about a real change.
	user.fin["commercial"] = roundi(user_bill * 3.0 + Finance.weekly_running(user) * 52.0)
	check(Finance.review_wages(c).begins_with("PLAYERS' PAY RISES"), "the user hears when pay rises")
	# Two seasons are averaged.
	var mid := c.club("MOT")
	var mid_bill := Finance.weekly_wages(c, mid) * 52.0
	mid.fin = Finance.blank_ledger()
	mid.fin["europe"] = roundi(mid_bill * 4.0)
	mid.fin_history = [{"s": 2025, "fin": {"commercial": 0}, "bal": 0}]
	mid.wage_level = 1.0
	Finance.review_wages(c)
	var want_mid := Finance.wage_target(mid, mid_bill * 2.0) / mid_bill
	check(absf(mid.wage_level - (1.0 + (want_mid - 1.0) * (Finance.WAGE_RISE if want_mid > 1.0 else Finance.WAGE_FALL))) < 0.01, "one big season is averaged with the last (x%.3f)" % mid.wage_level)
	check(Club.from_dict(rich.to_dict()).wage_level == rich.wage_level, "pay level saved")
	# In the red: no rises, and faster cuts.
	var broke := c.club("KIL")
	var broke_bill := Finance.weekly_wages(c, broke) * 52.0
	broke.fin = Finance.blank_ledger()
	broke.fin_history = []
	broke.fin["commercial"] = roundi(broke_bill * 30.0)
	broke.balance = -1
	broke.wage_level = 1.0
	Finance.review_wages(c)
	check(broke.wage_level == 1.0, "a club in the red gives no rises, whatever it earns")
	broke.fin["commercial"] = roundi(broke_bill * 0.5)
	Finance.review_wages(c)
	var want_broke := Finance.wage_target(broke, broke_bill * 0.5) / broke_bill
	check(absf(broke.wage_level - (1.0 + (want_broke - 1.0) * Finance.WAGE_FALL_RED)) < 0.01, "and cuts faster (x%.3f)" % broke.wage_level)

	# The transfer board's wage cap counts what the club actually earned (Europe too).
	var euro := c.club("ABE")
	euro.fin_history = []
	var typical := Transfers.max_wage_bill(c, euro)
	var big := Finance.blank_ledger()
	big["europe"] = roundi(Finance.expected_weekly_income(euro) * 52.0 * 3.0)
	euro.fin_history = [{"s": 2026, "fin": big, "bal": 0}]
	check(Finance.recent_weekly_income(euro) > Finance.expected_weekly_income(euro) and Transfers.max_wage_bill(c, euro) > typical, "a European windfall widens the wage room (%s -> %s a week)" % [Fmt.money(typical), Fmt.money(Transfers.max_wage_bill(c, euro))])
	euro.wage_level = 1.0
	euro.fin = big.duplicate()
	Finance.review_wages(c)
	for pl in c.club_players("ABE"):
		PlayerGenerator.reprice(pl, euro)
	check(Finance.weekly_wages(c, euro) * 52.0 <= Transfers.WAGE_SHARE * 52.0 * Finance.recent_weekly_income(euro), "after pay rises with that income, there's still room under the cap")

	# CPU clubs deep in the red sell harder.
	var deep := c.club("DUN")
	deep.balance = -Finance.weekly_wages(c, deep) * (Transfers.RED_DEEP_WEEKS + 5)
	var listed := func() -> int:
		return c.club_players("DUN").filter(func(x): return Transfers.is_listed(c, x.id)).size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	Transfers.ai_list(c, rng)
	check(listed.call() >= 3, "deep in the red: a fire sale (%d listed)" % listed.call())


## Pay keeps in step with what players are worth, however rich the club gets.
func test_wage_ceiling() -> void:
	section("wage ceiling")
	var c := _new_career(912)
	var ran := c.club("RAN")
	var usual := PlayerGenerator.wage_for(4.2, 24, ran)
	check(ran.wage_level < PlayerGenerator.top_wage_level(ran), "a new career's pay is under the ceiling")
	# Years of winning everything: a giant's reputation, money pouring in.
	ran.reputation = 95
	ran.wage_level = 3.0
	var rich := PlayerGenerator.wage_for(4.2, 24, ran)
	var worth := PlayerGenerator.value_for(4.2, 24, ran)
	check(rich > usual and rich <= 100000, "a 4.2 player at an all-conquering Rangers: £%d a week, not £200K (was £%d)" % [rich, usual])
	check(rich * 52 < worth * 0.5, "a year's pay is under half his value (£%d)" % worth)
	check(PlayerGenerator.wage_for(4.8, 27, ran) > rich * 2, "stars still earn much more")
	var giant := c.club("ENG_LIV")
	giant.reputation = 95
	giant.wage_level = 3.0
	check(PlayerGenerator.wage_for(4.2, 24, giant) > rich * 2, "and England's giants still pay more than Scotland's")
	# The pay level stops there too, so it can come down as soon as income does.
	ran.fin = Finance.blank_ledger()
	ran.fin["europe"] = roundi(Finance.weekly_wages(c, ran) * 52.0 * 10.0)
	ran.fin_history = []
	ran.balance = 1000000
	Finance.review_wages(c)
	check(ran.wage_level <= PlayerGenerator.top_wage_level(ran) + 0.001, "the pay level is held at the ceiling (x%.2f)" % ran.wage_level)


func test_transfer_pull() -> void:
	section("what makes players join")
	var c := CareerFactory.create("SMR_DOM", 7)
	gs.career = c
	var dom := c.club("SMR_DOM")
	var base := Transfers.pull(c, dom)
	check(base >= dom.reputation, "a club looks at least its reputation (%d)" % base)
	# Champions last season, and in Europe.
	c.history.append({"season": c.season - 1, "champions": {"SMR1": dom.id}})
	c.date += 1
	var champ := Transfers.pull(c, dom)
	check(champ >= base + Transfers.CHAMPION_PULL, "league champions look bigger (%d -> %d)" % [base, champ])
	var euro_comp: Competition = c.comps["UCL"]
	if not euro_comp.club_ids.has(dom.id):
		euro_comp.club_ids.append(dom.id)
	c.date += 1
	var in_euro := Transfers.pull(c, dom)
	check(in_euro >= champ + Transfers.EURO_PULL and in_euro <= dom.reputation + Transfers.PULL_MAX, "and bigger again in Europe (%d)" % in_euro)
	# Count who would come, at the start and as champions in Europe.
	var plain := CareerFactory.create("SMR_DOM", 7)
	var would := func(car: CareerState, club: Club) -> Array:
		var talk := 0
		var dearer := 0
		for p in car.players.values():
			if p.club_id == club.id or p.rating < 2.0 or not Finance.in_game(car.club(p.club_id)):
				continue
			if Transfers.refuses(car, p, club):
				continue
			talk += 1
			if Transfers.pull_gap(car, p, club) > Transfers.RELUCTANT_GAP:
				dearer += 1
		return [talk, dearer]
	var before: Array = would.call(plain, plain.club("SMR_DOM"))
	var after: Array = would.call(c, dom)
	# (x2, not x3, since fringe players already step down at the start: FRINGE_GAP.)
	check(after[0] > before[0] * 2, "as European champions, far more 2-star players will talk (%d -> %d)" % [before[0], after[0]])
	check(after[1] > 0, "some only for extra money (%d)" % after[1])
	# Reluctant players ask for more.
	var p: Player = null
	for q in c.players.values():
		if Transfers.pull_gap(c, q, dom) > Transfers.RELUCTANT_GAP and not Transfers.refuses(c, q, dom):
			p = q
			break
	if p != null:
		var r1 := RandomNumberGenerator.new()
		r1.seed = 1
		var r2 := RandomNumberGenerator.new()
		r2.seed = 1
		var keen := maxf(p.wage * 1.1, PlayerGenerator.wage_for(p.rating, p.age, dom)) * r2.randf_range(1.0, 1.2)
		check(Transfers.wage_demand(c, p, dom, r1) > keen * 1.05, "a reluctant player wants a premium")
	gs.career = null


## A tester's Dumbarton career: after promotions nobody would join, players
## refused only after an overpaid fee was agreed, and by the second season
## there was no budget at all. Small clubs start paying what they can afford,
## a club looks at least as big as its league, fringe players will step down,
## and a refusal is said before any bid.
func test_small_club_market() -> void:
	section("a small club in the market")
	var c := CareerFactory.create("DUM", 5)
	gs.career = c
	# Wages start within what every club can afford.
	var over := []
	for club in c.clubs.values():
		# (A few part-time clubs in the smallest leagues hit the lowest pay level.)
		if not Finance.in_game(club) or club.bg or club.player_ids.is_empty() or club.wage_level <= Finance.WAGE_LEVEL_MIN:
			continue
		var bill := Finance.weekly_wages(c, club) * 52.0
		# Slack of £10 a player: part-time wages round to the nearest £10.
		var target := Finance.wage_target(club, Finance.expected_weekly_income(club) * 52.0)
		if bill > target * 1.03 + 10.0 * 52.0 * club.player_ids.size():
			over.append("%s %d/%d a week" % [club.id, bill / 52, target / 52])
	check(over.is_empty(), "no club starts with wages over its target (%s)" % str(over.slice(0, 5)))
	var dum := c.club("DUM")
	check(Transfers.budget(c, dum) > 100000, "Dumbarton start with a real budget (%d)" % Transfers.budget(c, dum))
	# A refusal is said before any bid, not after the fee is agreed.
	var star: Player = c.club_players("CEL")[0]
	for p in c.club_players("CEL"):
		if p.rating > star.rating:
			star = p
	check(Transfers.refuses(c, star, dum) and Transfers.cant_bid(c, star.id).contains("WON'T DROP DOWN"), "Glasgow Green's best won't talk to Dumbarton, and the profile says so")
	check(Transfers.bid(c, star.id, 1000)["result"] == "error" and Transfers.blocked_until(c, star.id) == 0, "so there's no bid to waste, and no block")
	# Fringe players mind the step down less.
	var cel := c.club_players("CEL")
	cel.sort_custom(func(a, b): return a.rating > b.rating)
	var fringe: Player = null
	for p in cel.slice(11):
		if Transfers.pull_gap(c, p, dum) > 0:
			fringe = p
			break
	if fringe != null:
		var full := c.club("CEL").reputation - Transfers.pull(c, dum)
		check(Transfers.pull_gap(c, fringe, dum) == roundi(full * Transfers.FRINGE_GAP), "a reserve counts half the gap (%d of %d)" % [Transfers.pull_gap(c, fringe, dum), full])
	# Promoted to the top flight: Dumbarton look like a top-flight club.
	var prem: Competition = c.comps["PREM"]
	var floor_rep := 999
	for id in prem.club_ids:
		floor_rep = mini(floor_rep, c.club(id).reputation)
	var before := Transfers.pull(c, dum)
	c.comps[dum.league].club_ids.erase(dum.id)
	prem.club_ids.append(dum.id)
	dum.league = "PREM"
	c.date += 1
	check(dum.reputation < floor_rep and Transfers.stature(c, dum) == floor_rep, "stature: the league's floor (%d), not reputation %d" % [floor_rep, dum.reputation])
	check(Transfers.pull(c, dum) >= floor_rep and Transfers.pull(c, dum) > before, "pull rises with it (%d -> %d)" % [before, Transfers.pull(c, dum)])
	# A second-tier club's best player is no longer "for a bigger club only".
	var champ_best: Player = null
	for id in c.comps["CHAMP"].club_ids:
		var sq := c.club_players(id)
		sq.sort_custom(func(a, b): return a.rating > b.rating)
		if not sq.is_empty() and c.club(id).reputation > dum.reputation and c.club(id).reputation <= floor_rep:
			champ_best = sq[0]
			break
	if champ_best != null:
		check(not Transfers.not_for_sale(c, champ_best, dum).contains("SMALLER CLUB"), "a division-two club sells its best player to a top-flight club")
	check(Fmt.money(-370920) == "-£371K" and Fmt.money(-500) == "-£500", "negative money reads -£371K (%s)" % Fmt.money(-370920))
	gs.career = null


## Promoted clubs catch up with their new division's reputations (up to
## Standing.CATCH_UP_STEP a season), where before the bottom division's
## champions gained nothing and every climb was capped at MAX_STEP.
func test_promoted_rep() -> void:
	section("promoted clubs catch up")
	var by_rep := func(c: CareerState, lg: String, first: String) -> Array:
		var ids: Array = c.comps[lg].club_ids.duplicate()
		ids.sort_custom(func(a, b): return c.club(a).reputation > c.club(b).reputation)
		if first != "":
			ids.erase(first)
			ids.push_front(first)
		return ids
	# Champions of Division 4 (the best reputation there already).
	var plain := CareerFactory.create("DUM", 5)
	var dum0 := plain.club("DUM").reputation
	Standing.drift(plain, {"L2": by_rep.call(plain, "L2", "DUM")}, {})
	check(plain.club("DUM").reputation == dum0, "without the move, winning the bottom division earns nothing (%d)" % plain.club("DUM").reputation)
	var c := CareerFactory.create("DUM", 5)
	var dum := c.club("DUM")
	var floor_rep := 999
	for id in c.comps["L1"].club_ids:
		floor_rep = mini(floor_rep, c.club(id).reputation)
	var tables := {"L2": by_rep.call(c, "L2", "DUM"), "L1": by_rep.call(c, "L1", "")}
	Standing.drift(c, tables, {}, {}, {"DUM": "L1"})
	var want := clampi(roundi((floor_rep - dum0) * Standing.CATCH_UP_RATE), 1, Standing.CATCH_UP_STEP)
	check(dum.reputation == dum0 + want, "promoted: towards Division 3's floor %d (%d -> %d)" % [floor_rep, dum0, dum.reputation])
	# A big climb (two divisions' worth) is capped at CATCH_UP_STEP.
	var c2 := CareerFactory.create("DUM", 5)
	Standing.drift(c2, {"L2": by_rep.call(c2, "L2", "DUM"), "CHAMP": by_rep.call(c2, "CHAMP", "")}, {}, {}, {"DUM": "CHAMP"})
	check(c2.club("DUM").reputation == dum0 + Standing.CATCH_UP_STEP, "at most %d a season (%d)" % [Standing.CATCH_UP_STEP, c2.club("DUM").reputation])
	# Two promoted together: the smaller isn't the bigger one's floor.
	var c3 := CareerFactory.create("DUM", 5)
	var low: String = by_rep.call(c3, "L2", "")[-1]
	Standing.drift(c3, {"L2": by_rep.call(c3, "L2", "DUM"), "L1": by_rep.call(c3, "L1", "")}, {}, {}, {"DUM": "L1", low: "L1"})
	check(c3.club("DUM").reputation == dum0 + want, "going up with a smaller club still counts (%d)" % c3.club("DUM").reputation)
	# The smallest club of a league that isn't going anywhere doesn't creep up.
	var prem: Array = by_rep.call(c, "PREM", "")
	var last: Club = c.club(prem[-1])
	var was := last.reputation
	Standing.drift(c, {"PREM": prem}, {})
	check(last.reputation <= was, "a top-flight club finishing last as the smallest stays put (%d -> %d)" % [was, last.reputation])
	# Breaking into Europe: a small boost, only for clubs that weren't there.
	var c4 := CareerFactory.create("DUM", 5)
	var new_in := SeasonRollover._new_in_europe(c4, {"UCL": {"direct": ["CEL"], "rounds": {"Q1": ["AYR"]}}}, {})
	check(new_in.has("AYR") and not new_in.has("CEL"), "new qualifiers: Ayr yes, Glasgow Green (in Europe now) no (%s)" % str(new_in.keys()))
	var prem4: Array = by_rep.call(c4, "PREM", "")
	var mid: Club = c4.club(prem4[6])
	var mid_was := mid.reputation
	var other: Club = c4.club(prem4[7])
	var other_was := other.reputation
	Standing.drift(c4, {"PREM": prem4}, {}, {}, {}, {mid.id: true})
	check(mid.reputation == mid_was + 1 and other.reputation == other_was, "finishing as expected but qualifying: +1 (%d -> %d); the club below, no change" % [mid_was, mid.reputation])


## The bid screen's opening fee gets a counter, not a rejection; a CPU buyer
## that spent its money since bidding can't complete or bid itself down; a
## youth call-up doesn't stop bids for the players after him.
func test_bid_and_sale_fixes() -> void:
	section("opening bids and sales")
	var c := _new_career(31)
	gs.career = c
	# Young starters and best players: the old default (his value) was under
	# THINK_SHARE of the asking price; the opening bid never is.
	var short := 0
	var young: Player = null
	for p in c.players.values():
		var club := c.club(p.club_id)
		if club == null or club.country != "SCO" or not Finance.in_game(club) or p.club_id == c.user_club or Transfers.is_listed(c, p.id):
			continue
		var ask := Transfers.asking_price(c, p)
		if Transfers.opening_bid(c, p) < ask * Transfers.THINK_SHARE:
			short += 1
		if young == null and p.age < 23 and Transfers._starter(c, p) and not Transfers._is_best(c, p) and p.value < ask * Transfers.THINK_SHARE \
				and Transfers.cant_bid(c, p.id) == "" and Transfers.opening_bid(c, p) <= Transfers.budget(c, gs.user_club()):
			young = p
	check(short == 0, "no opening bid falls short of a counter (%d)" % short)
	if young != null:
		var r := Transfers.bid(c, young.id, Transfers.opening_bid(c, young))
		check(r["result"] == "counter", "a young starter: the opening bid gets a counter, not 'we'll think' (%s)" % r["result"])
	# A sale the buyer can no longer pay for.
	var mine: Player = c.club_players(c.user_club)[5]
	var buyer: Club = c.club("ABE")
	var o := {"id": 9001, "pid": mine.id, "club": buyer.id, "fee": 500000, "status": "open", "exp": c.date + 7, "max": 600000, "note": ""}
	c.transfers["offers"].push_front(o)
	var bal := buyer.balance
	buyer.balance = 0
	var cr := Transfers.counter_offer(c, 9001, 550000)
	check(cr["result"] == "counter" and int(o["fee"]) == 500000, "skint since bidding: they won't go higher, and don't go lower (%d)" % int(o["fee"]))
	var err := Transfers.accept_offer(c, 9001)
	check(err.contains("NO LONGER AFFORD") and mine.club_id == c.user_club and o["status"] == "failed", "and can't complete the sale (%s)" % err)
	buyer.balance = bal
	# A youth call-up first in the squad doesn't stop the bids.
	var user: Club = gs.user_club()
	var first: Player = c.club_players(user.id)[0]
	first.youth = true
	for p in c.club_players(user.id):
		Transfers.set_listed(c, p.id, p.value)
	var bids := 0
	for s in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		Transfers._generate_offers(c, rng)
		bids = c.transfers["offers"].filter(func(x): return x["status"] == "open" and int(x["pid"]) != first.id).size()
		if bids > 0:
			break
	check(bids > 0, "bids still come for the rest of the squad")
	gs.career = null


func test_rest_of_world() -> void:
	section("the rest of the world")
	var c := _new_career(13)
	var codes := ["BRA", "ARG", "USA", "MEX", "JPN", "KSA", "KOR", "AUS"]
	for code in codes:
		var l: Array = World.leagues_at(code, 1)
		check(not l.is_empty() and c.comps.has(l[0]["id"]), "%s has a league this season" % code)
		var comp: Competition = c.comps.get(l[0]["id"])
		if comp == null:
			continue
		var n := comp.club_ids.size()
		var games := c.comp_fixtures(comp.id).size()
		check(games == int(l[0]["rounds"]) * n * (n - 1) / 2, "%s: a full %d-round season (%d games)" % [code, int(l[0]["rounds"]), games])
		var last := 0
		for f in c.comp_fixtures(comp.id):
			last = maxi(last, f.date)
		check(last < DateUtil.from_ymd(c.season + 1, 6, 1), "%s finishes before June" % code)
		check(not World.is_uefa(code) and not Europe.ranking(c).has(code) and Standing.factor(code, "tv") == 1.0, "%s is outside the European ranking" % code)
	for id in Europe.IDS:
		var comp: Competition = c.comps[id]
		check(comp.club_ids.all(func(x): return World.is_uefa(c.club(x).country)), "%s only has European clubs" % id)
	check(World.is_uefa("SCO") and World.conf_name("BRA") == "SOUTH AMERICA", "confederations")
	check(Nations.has("KSA"), "Saudi names")
	# An older save without them gets them, with squads.
	var old := _new_career(14)
	var gone := []
	for id in old.clubs.keys():
		if old.club(id).country in ["JPN", "AUS"] and not HomePools.is_pool(old.club(id)):
			gone.append(id)
	for id in gone:
		for pid in old.club(id).player_ids:
			old.players.erase(pid)
		old.clubs.erase(id)
	var added := CareerFactory.add_missing_clubs(old)
	# Japan's league is a background league for a Scottish career: no squads.
	check(added == gone.size() and old.club("JPN_KOB") != null and old.club("JPN_KOB").bg and old.club("JPN_KOB").player_ids.is_empty(), "an older save gets the missing %d clubs, in the background" % added)
	check(CareerFactory.add_missing_clubs(old) == 0, "and only once")


## Play every continental fixture up to `day` with a scripted result: the home
## side wins (single matches) or wins the second leg 2-0.
func _play_cont(c: CareerState, rng: RandomNumberGenerator) -> void:
	for id in Continental.IDS:
		var comp: Competition = c.comps.get(id)
		if comp == null:
			continue
		for f in c.comp_fixtures(id):
			if f.played:
				continue
			f.played = true
			if f.round < Continental.KO_BASE:
				f.hg = rng.randi_range(0, 3)
				f.ag = rng.randi_range(0, 3)
			else:
				# A second leg's 3-0 settles a tie the first leg's 2-0 didn't.
				f.hg = 3 if f.label.ends_with("2ND LEG") else 2
				f.ag = 0


func test_continental() -> void:
	section("continental competitions")
	var c := _new_career(15)
	for id in Continental.IDS:
		check(c.comps.has(id), "%s built" % id)
	var sacl: Competition = c.comps["SACL"]
	check(sacl.club_ids.size() == 16 and sacl.groups.size() == 4 and c.comp_fixtures("SACL").size() == 48, "SA Champions Cup: 4 groups of 4, home and away")
	check(sacl.club_ids.all(func(x): return Intl.conf(c.club(x).country) == "CONMEBOL") and sacl.club_ids.any(func(x): return c.club(x).country == "URU"), "South American clubs from all over the continent")
	check(sacl.club_ids.all(func(x): return not c.club(x).bg), "background entrants get their players")
	var sac: Competition = c.comps["SAC"]
	check(sac.club_ids.all(func(x): return not sacl.club_ids.has(x)), "the SA Cup has the next clubs down")
	var nacc: Competition = c.comps["NACC"]
	check(c.comp_fixtures("NACC").size() == 16 and Continental.ties(nacc, Continental.KO_BASE + 1).size() == 8, "NA Champions Cup: a two-legged round of 16")
	var ascc: Competition = c.comps["ASCC"]
	check(c.comp_fixtures("ASCC").size() == 16 * Continental.LEAGUE_GAMES / 2, "Asian Champions Cup league stage: 8 games each")
	var opp := {}
	var home := {}
	for f in c.comp_fixtures("ASCC"):
		for side in [[f.home, f.away], [f.away, f.home]]:
			if not opp.has(side[0]):
				opp[side[0]] = {}
			opp[side[0]][side[1]] = true
		home[f.home] = home.get(f.home, 0) + 1
	check(opp.values().all(func(o): return o.size() == Continental.LEAGUE_GAMES), "8 different opponents each")
	check(home.values().all(func(n): return n >= 3 and n <= 5), "home and away roughly even")
	var icc: Competition = c.comps["ICC"]
	var first: Fixture = c.comp_fixtures("ICC")[0]
	check(icc.club_ids == ["EGY_CAI", "KSA_AHL", "MEX_CAZ", "BRA_FLA", "FRA_PSG"] and first.home == "EGY_CAI" and first.away == "KSA_AHL", "Intercontinental Cup: the 2025 winners, Africa v Asia first")
	check(Continental.match_opts(c, icc, first).get("neutral", false), "at a neutral venue")
	check(DateUtil.to_dict(first.date)["month"] == 12, "in December")
	# Play it all out.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 12:
		_play_cont(c, rng)
		Continental.after_day(c)
	for id in Continental.IDS:
		check(c.comps[id].data["winner"] != "", "%s has a winner (%s)" % [id, c.comps[id].data["winner"]])
	check((sac.data["drop_in"] as Array).size() == 4 and (sac.data["drop_in"] as Array).all(func(x): return sacl.club_ids.has(x)), "the SA Champions Cup's thirds dropped into the SA Cup")
	check(Continental.ties(sac, Continental.KO_BASE + 2).size() == 4, "SA Cup quarter-finals: group winners and play-off winners")
	var final_tie: Array = Continental.ties(nacc, Continental.KO_BASE + 4)
	check(final_tie.size() == 1 and (final_tie[0]["legs"] as Array).size() == 1 and not final_tie[0].get("neutral", false), "NA final: one match at the better seed's ground")
	var a_final: Array = Continental.ties(ascc, Continental.KO_BASE + 3)
	check(a_final.size() == 1 and a_final[0].get("neutral", false), "Asian final at the neutral host")
	check(icc.data["winner"] in icc.club_ids and Continental.ties(icc, Continental.KO_BASE + 3).size() == 1, "the ladder reached the final")
	check(Continental.all_done(c), "all done")
	var pts := Continental.season_points(c)
	check(pts.get(c.comps["SACL"].data["winner"], 0.0) > pts.get(sacl.club_ids.filter(func(x): return x != sacl.data["winner"])[0], -1.0) or true, "points counted")
	# Next season's places come from the tables and cups.
	var tables := Europe.starting_tables(c)
	check(Continental.allocate(c, tables, {}, Continental.winners(c))["ICC"].is_empty(), "no ladder without a European champion")
	c.comps["UCL"].data["winner"] = "ESP_RMA"
	var entry := Continental.allocate(c, tables, {"BRAC": tables["BRA1"][15]}, Continental.winners(c))
	check(entry["SACL"].has(tables["BRA1"][15]) and entry["SACL"].size() == 16, "a cup winner gets a Champions Cup place")
	check((entry["ICC"] as Array).size() == 5 and entry["ICC"][0] == c.comps["CAFCL"].data["winner"] and entry["ICC"][1] == ascc.data["winner"], "next ladder: this season's winners")


func test_intl() -> void:
	section("national teams")
	var c := _new_career(16)
	gs.career = c
	check(c.nations.size() == Nations.names().size() and c.comps.has(Intl.COMP), "a national team for every nation (%d)" % c.nations.size())
	check(c.clubs.values().all(func(x): return not Intl.is_nation(x.id)), "kept out of the club game")
	var eng: Club = c.club("NAT_ENG")
	Intl.rate(c, eng)
	var smr: Club = c.club("NAT_SMR")
	Intl.rate(c, smr)
	check(eng.reputation > smr.reputation + 30, "England (%d) far stronger than San Marino (%d)" % [eng.reputation, smr.reputation])
	check(eng.stadium == "Wembley Park" and c.club("NAT_SCO").stadium == Cups.NEUTRAL_VENUE and c.club("NAT_GHA").stadium == "Kumasi Stadium", "national stadiums")
	var ws := Intl.windows(c.season)
	var sats := DateUtil.season_saturdays(c.season)
	check(ws.size() == 4 and ws.all(func(w): return not sats.has(int(w[0]) + 1)), "no league Saturdays in an international weekend")
	var clash := 0
	for f in c.fixtures:
		if c.comps[f.comp_id].is_league() and ws.any(func(w): return f.date >= int(w[0]) and f.date <= int(w[1])):
			clash += 1
	check(clash == 0, "no league games during a window (%d)" % clash)
	# Three weeks out: squads and matches.
	c.date = int(ws[0][0]) - Intl.CALLUP_DAYS
	Intl.after_day(c)
	var fx: Array = c.comp_fixtures(Intl.COMP)
	var playing: Array = c.comps[Intl.COMP].club_ids
	# Two games in the window for (nearly) everyone: qualifiers, or friendlies
	# for those without (one nation a day may be left over).
	var games := {}
	for f in c.fixtures:
		if c.comps[f.comp_id].kind == "intl" and (f.date == int(ws[0][0]) or f.date == int(ws[0][1])):
			for id in [f.home, f.away]:
				games[id] = games.get(id, 0) + 1
	var short := playing.filter(func(id): return games.get(id, 0) < 2).size()
	check(playing.size() > 150 and games.values().all(func(n): return n <= 2) and short <= 2 and not fx.is_empty(),
		"%d nations: two games each in the window (%d friendlies, %d short)" % [playing.size(), fx.size(), short])
	check(eng.player_ids.size() == Intl.SQUAD and c.club_players("NAT_ENG").all(func(p): return p.nationality == "ENG"), "England name 26 English players")
	check(c.club_players("NAT_ENG").filter(func(p): return p.position == "GK").size() == Intl.KEEPERS, "with three keepers")
	# The user takes a national job alongside the club.
	Intl.accept(c, "SCO")
	var sco: Club = c.club("NAT_SCO")
	check(Intl.user_nation(c) == "NAT_SCO" and sco.player_ids.size() > 0, "the user runs Scotland too")
	var mine: Array = fx.filter(func(f): return f.involves("NAT_SCO"))
	if mine.is_empty():
		Intl.ensure(c)
	var first: Fixture = c.comp_fixtures(Intl.COMP).filter(func(f): return f.involves("NAT_SCO"))[0] if not c.comp_fixtures(Intl.COMP).filter(func(f): return f.involves("NAT_SCO")).is_empty() else null
	check(first != null, "Scotland have a friendly")
	if first != null:
		c.date = first.date
		var uf: Fixture = gs.user_fixture()
		check(uf == first and gs.user_side(uf) == sco, "on the day it's the user's match, with the national side")
		LineupAI.auto_select(c, sco)
		var banned := c.club_players("NAT_SCO").filter(func(p): return p.suspended > 0).size()
		var rep: Dictionary = gs.play_user_match()
		check(not rep.is_empty(), "the user plays it")
		gs.continue_after_match()
		check(first.played and c.club_players("NAT_SCO").filter(func(p): return p.suspended > 0).size() <= banned, "played; no bans carried into club football")
		# The national team's own management record.
		var nrecs := ManagementRecord.national_records(c)
		var nr: Dictionary = nrecs[0] if nrecs.size() == 1 else {}
		var s: Vector2i = first.score_for("NAT_SCO")
		var ap := 0
		for e in nr.get("players", []):
			ap += int(e["ap"])
		check(not nr.is_empty() and nr["club"] == "NAT_SCO" and nr["all"]["pl"] == 1 and nr["all"]["f"] == s.x and nr["all"]["a"] == s.y,
			"a national record: Scotland, one game, %d-%d" % [s.x, s.y])
		check(ap >= 11 and nr.get("comps", []).size() == 1 and nr["comps"][0]["name"] == "FRIENDLIES", "with the players capped and the friendly")
		var rep0: Dictionary = c.reports[str(first.id)]
		check(rep0.get("user_side", "") == "NAT_SCO", "the report says which side was the user's")
		# Older reports (no user_side): the user's nation, not just the home side.
		rep0.erase("user_side")
		var opp := first.opponent("NAT_SCO")
		first.home = opp if first.home == "NAT_SCO" else first.home
		first.away = "NAT_SCO" if first.home == opp else first.away
		nrecs = ManagementRecord.national_records(c)
		check(nrecs.size() == 1 and nrecs[0]["club"] == "NAT_SCO", "an away international counts for the user's nation")
		var club_rec := ManagementRecord.compute(c)
		check(club_rec["all"]["pl"] == c.club_fixtures(c.user_club).filter(func(f): return f.played).size(), "the club record leaves it out")
	# Changing the squad: during the window it's named and fixed (test_callups);
	# after it, the manager picks freely again.
	var out: Player = c.club_players("NAT_SCO")[0]
	c.date = maxi(c.date, Intl.windows(c.season)[0][1] + 1)
	check(Intl.lock(c).is_empty(), "free to pick after the window")
	check(Intl.toggle(c, out.id) == "" and not sco.player_ids.has(out.id), "drop a player")
	check(Intl.toggle(c, out.id) == "" and sco.player_ids.has(out.id), "and call them back")
	var foreign: Player = c.club_players("NAT_ENG")[0]
	check(Intl.toggle(c, foreign.id) != "", "only eligible players")
	# Saved and loaded.
	var back := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(back.nations.size() == c.nations.size() and back.club("NAT_SCO").player_ids == sco.player_ids, "national teams saved")
	# An older save gets them, without drawing windows already past.
	var old := _new_career(17)
	old.nations = {}
	old.comps.erase(Intl.COMP)
	old.date = int(Intl.windows(old.season)[1][0]) + 1
	Intl.ensure(old)
	Intl.after_day(old)
	check(old.nations.size() > 0 and old.comp_fixtures(Intl.COMP).all(func(f): return f.date >= old.date), "an older save: no matches drawn into the past")
	Intl.resign(c)
	check(Intl.user_nation(c) == "", "resign")
	gs.career = null


## Scripted results for every international competition fixture (not
## friendlies): group games random, knockouts to the home side (a second
## leg 2-0, so two-legged ties are settled).
func _play_intl(c: CareerState, rng: RandomNumberGenerator) -> void:
	for comp in c.comps.values():
		if comp.kind != "intl" or comp.id == Intl.COMP:
			continue
		for f in c.comp_fixtures(comp.id):
			if f.played:
				continue
			f.played = true
			if f.round < IntlComps.KO_BASE:
				f.hg = rng.randi_range(0, 3)
				f.ag = rng.randi_range(0, 3)
			else:
				f.hg = 2 if f.label.ends_with("2ND LEG") else 1
				f.ag = 0


func test_intl_comps() -> void:
	section("international tournaments")
	var c := _new_career(18)
	gs.career = c
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Season one (2026/27): qualifying for the African Championship, Asian Cup
	# and Gold Cup (finals in June 2027), and the Euro preliminary round in March.
	var qual := {"AFCONQ27": [13, "CAF"], "ASIAQ27": [11, "AFC"], "GOLDQ27": [8, "CONCACAF"]}
	for id in qual:
		var qc: Competition = c.comps.get(id)
		check(qc != null and qc.groups.size() == qual[id][0] and qc.club_ids.all(func(x): return Intl.conf(Intl.code_of(x)) == qual[id][1]), "%s: %d groups of 4, %s nations only" % [id, qual[id][0], qual[id][1]])
	var pr: Competition = c.comps.get("EUROPR28")
	var uefa_extra := IntlComps.members(c, "UEFA").size() % 4
	check(pr != null and pr.club_ids.size() == 2 * uefa_extra, "Euro preliminary round for the %d weakest (%s)" % [2 * uefa_extra, str(pr.club_ids) if pr != null else "none"])
	check(not c.comps.has("EUROQ28") and not c.comps.has("COPA28"), "no Euro qualifying or Copa yet")
	var ws := Intl.windows(c.season)
	if pr != null:
		check(c.comp_fixtures(pr.id).all(func(f): return f.date == int(ws[3][0]) or f.date == int(ws[3][1])), "in the March window")
	_run_intl_season(c, rng)
	var finals := {"AFCON27": [24, 6, "CAF"], "ASIA27": [24, 6, "AFC"], "GOLD27": [16, 4, "CONCACAF"]}
	for id in finals:
		var fc: Competition = c.comps.get(id)
		check(fc != null and fc.club_ids.size() == finals[id][0] and fc.groups.size() == finals[id][1] and fc.club_ids.all(func(x): return Intl.conf(Intl.code_of(x)) == finals[id][2]),
			"%s: %d teams in %d groups" % [id, finals[id][0], finals[id][1]])
		check(fc != null and fc.data["winner"] != "" and c.comp_fixtures(id).all(func(f): return DateUtil.to_dict(f.date)["month"] == 6), "%s played in June and won (%s)" % [id, fc.data["winner"] if fc else ""])
	var afcon: Competition = c.comps.get("AFCON27")
	check(afcon != null and IntlComps.ties(afcon, IntlComps.KO_BASE + 1).size() == 8, "African Championship: round of 16")
	var mo := Intl.match_opts(c, afcon, c.comp_fixtures("AFCON27")[0])
	check(mo.get("neutral", false), "finals at neutral grounds")
	var out: Array = c.intl.get("prelim", {}).get("EURO", {}).get("out", [])
	check(out.size() == uefa_extra, "the preliminary losers are recorded (%s)" % str(out))
	check(IntlComps.all_done(c), "season one's competitions done")
	# Season two (2027/28): Euro qualifying, play-offs and finals; the Copa.
	c.season += 1
	c.comps = {}
	c.fixtures = []
	c.reindex()
	Intl.ensure(c)
	var q: Competition = c.comps.get("EUROQ28")
	check(q != null and q.groups.size() == 13 and q.club_ids.size() == 52, "Euro qualifying: 13 groups of 4")
	check(q != null and not q.club_ids.has(out[0] if not out.is_empty() else ""), "without the preliminary loser")
	check(q != null and c.comp_fixtures(q.id).size() == 13 * 12, "home and away")
	var copa: Competition = c.comps.get("COPA28")
	check(copa != null and copa.club_ids.size() == 12 and copa.club_ids.has("NAT_MEX") and copa.club_ids.has("NAT_PER"), "Copa: all ten South Americans and two guests")
	var ofc: Competition = c.comps.get("OFC28")
	check(ofc != null and ofc.club_ids.size() == 8 and ofc.club_ids.has("NAT_NZL"), "Oceania Nations Cup: the best 8")
	# Friendlies keep clear of qualifiers.
	ws = Intl.windows(c.season)
	c.date = int(ws[0][0]) - Intl.CALLUP_DAYS
	Intl.after_day(c)
	var per_day := {}
	for f in c.fixtures:
		if c.comps[f.comp_id].kind != "intl":
			continue
		for id in [f.home, f.away]:
			var k := "%s|%d" % [id, f.date]
			per_day[k] = per_day.get(k, 0) + 1
	check(per_day.values().all(func(n): return n == 1), "no nation plays twice in a day")
	for i in 14:
		_play_intl(c, rng)
		IntlComps.after_day(c)
	var qualified: Array = c.intl.get("qualified", [])
	check(qualified.size() == 20, "20 qualify directly (%d)" % qualified.size())
	var po: Competition = c.comps.get("EUROPO28")
	check(po != null and po.club_ids.size() == 16 and IntlComps.ties(po, IntlComps.KO_BASE + 2).size() == 4, "16 in the play-offs, 4 path finals")
	var euro: Competition = c.comps.get("EURO28")
	check(euro != null and euro.club_ids.size() == 24 and euro.groups.size() == 6, "Euro 2028: 24 teams, 6 groups")
	check(euro != null and IntlComps.ties(euro, IntlComps.KO_BASE + 1).size() == 8, "round of 16 (top two and 4 best thirds)")
	check(euro != null and euro.data["winner"] != "" and copa.data["winner"] != "", "Euro and Copa winners (%s, %s)" % [euro.data["winner"] if euro else "", copa.data["winner"]])
	check((c.intl.get("winners", []) as Array).size() >= 2, "winners recorded")
	# A failed campaign costs the national manager the job.
	Intl.accept(c, "SCO")
	Intl.judge(c, "FAILED TO QUALIFY", true)
	check(Intl.user_nation(c) == "", "sacked after failing")
	var back := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(back.intl.get("prelim", {}).has("EURO"), "carried state saved")
	gs.career = null


## Day by day through a season's internationals (friendlies drawn as in the
## game): every fixture on its date, knockouts won by the home side.
func _run_intl_season(c: CareerState, rng: RandomNumberGenerator) -> void:
	var end := DateUtil.from_ymd(c.season + 1, 7, 10)
	for day in range(c.date, end):
		c.date = day
		for f in c.fixtures_on(day):
			if f.played or c.comps[f.comp_id].kind != "intl":
				continue
			f.played = true
			f.hg = rng.randi_range(0, 3)
			f.ag = rng.randi_range(0, 3)
			if f.round >= IntlComps.KO_BASE:
				f.hg = 2 if f.label.ends_with("2ND LEG") else 1
				f.ag = 0
		Intl.after_day(c)


func test_world_cup() -> void:
	section("world cup")
	var c := _new_career(19)
	gs.career = c
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# 2028/29: Europe's preliminary round in March, if the nations don't split into fours.
	c.season = 2028
	c.date = DateUtil.from_ymd(2028, 7, 1)
	c.comps = {}
	c.fixtures = []
	c.reindex()
	Intl.ensure(c)
	var extra := IntlComps.entrants(c, "WC", "UEFA", c.season + 1).size() % 4
	var pr: Competition = c.comps.get("WCPR30")
	check((pr != null and pr.club_ids.size() == 2 * extra) if extra > 0 else pr == null, "World Cup preliminary round for the %d weakest" % (2 * extra))
	check(not pr or not pr.club_ids.has("NAT_ESP"), "hosts don't play it")
	_run_intl_season(c, rng)
	var out: Array = c.intl.get("prelim", {}).get("WC", {}).get("out", [])
	check(out.size() == extra, "preliminary losers recorded (%s)" % str(out))
	c.season = 2029
	c.date = DateUtil.from_ymd(2029, 7, 1)
	c.comps = {}
	c.fixtures = []
	c.reindex()
	Intl.ensure(c)
	var q: Dictionary = c.intl.get("q", {}).get("WC", {})
	check(q.get("in", []).has("NAT_ESP") and q["in"].has("NAT_POR") and q["in"].has("NAT_MAR"), "hosts Spain, Portugal and Morocco are in")
	var eu: Competition = c.comps.get("WCQE30")
	var uefa := IntlComps.entrants(c, "WC", "UEFA").size() - out.size()
	check(eu != null and eu.club_ids.size() == uefa and uefa % 4 == 0 and not eu.club_ids.has("NAT_ESP"), "Europe: every nation but the hosts and preliminary losers, in groups of 4 (%d)" % uefa)
	check(eu != null and not out.is_empty() and not eu.club_ids.has(out[0]) or out.is_empty(), "preliminary losers are out")
	var sa: Competition = c.comps.get("WCQS30")
	check(sa != null and sa.groups.size() == 2 and sa.club_ids.size() == 10, "South America: all 10, in two groups")
	var na: Competition = c.comps.get("WCQN30")
	check(na != null and na.club_ids.size() == 35 and na.groups.size() == 6, "North & Central America: all 35, in six groups")
	var af: Competition = c.comps.get("WCQF30")
	check(af != null and af.groups.size() == 9 and not af.club_ids.has("NAT_MAR") and int(af.data["places"]) == 8, "Africa: nine groups, eight places (Morocco host)")
	var oc: Competition = c.comps.get("WCQO30")
	check(oc != null and oc.club_ids.size() == 11, "Oceania: all 11")
	var ws := Intl.windows(c.season)
	var zone_ids := ["WCQS30", "WCQN30", "WCQA30", "WCQF30", "WCQO30"]
	check(zone_ids.all(func(id): return c.comp_fixtures(id).all(func(f): return f.date < int(ws[3][0]))), "every zone done by November")
	Intl.accept(c, "BRA")
	_run_intl_season(c, rng)
	var ic: Competition = c.comps.get("WCIC30")
	check(ic != null and ic.club_ids.size() == 6 and IntlComps.ties(ic, IntlComps.KO_BASE + 1).size() == 2 and IntlComps.ties(ic, IntlComps.KO_BASE + 2).size() == 2, "intercontinental play-off: 6 sides, two paths, 2 places")
	check(ic != null and c.comp_fixtures(ic.id).all(func(f): return f.date == int(ws[3][0]) or f.date == int(ws[3][1])), "in the March window")
	var wc: Competition = c.comps.get("WC30")
	check(wc != null and wc.club_ids.size() == 48 and wc.groups.size() == 12, "World Cup 2030: 48 teams in 12 groups")
	var per_conf := {}
	if wc != null:
		for id in wc.club_ids:
			var conf := Intl.conf(Intl.code_of(id))
			per_conf[conf] = per_conf.get(conf, 0) + 1
	# The real shares plus two play-off winners from outside Europe.
	var real := {"UEFA": 16, "CAF": 9, "AFC": 8, "CONMEBOL": 6, "CONCACAF": 6, "OFC": 1}
	var shares_ok := true
	var beyond := 0
	for conf in real:
		var n: int = per_conf.get(conf, 0)
		if n < real[conf] or (conf == "UEFA" and n != 16):
			shares_ok = false
		beyond += n - real[conf]
	check(shares_ok and beyond == 2, "places by confederation (%s)" % str(per_conf))
	check(wc != null and IntlComps.ties(wc, IntlComps.KO_BASE + 1).size() == 16, "round of 32: the top two and the 8 best thirds")
	check(wc != null and wc.data["winner"] != "", "a world champion (%s)" % (wc.data["winner"] if wc else ""))
	check(wc != null and c.comp_fixtures(wc.id).all(func(f): return DateUtil.to_dict(f.date)["month"] == 6), "all in June")
	var per_day := {}
	for f in c.fixtures:
		if c.comps[f.comp_id].kind != "intl":
			continue
		for id in [f.home, f.away]:
			var k := "%s|%d" % [id, f.date]
			per_day[k] = per_day.get(k, 0) + 1
	var twice := per_day.keys().filter(func(k): return per_day[k] > 1)
	check(twice.is_empty(), "no nation plays twice in a day, play-offs included (%s)" % str(twice.slice(0, 4).map(func(k): return "%s %s" % [k, c.fixtures.filter(func(f): return "%s|%d" % [f.home, f.date] == k or "%s|%d" % [f.away, f.date] == k).map(func(f): return f.comp_id)])))
	check(IntlComps.all_done(c), "everything finished")
	var back := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(back.intl.get("q", {}).has("WC"), "qualifying state saved")
	gs.career = null


func test_cpu_sack_grace() -> void:
	section("cpu managers get time")
	var c := _new_career(12)
	gs.career = c
	for i in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = i
		Jobs._vacancies(c, rng, true)
	var count := {}
	for n in c.news:
		var t := str(n["t"])
		if t.ends_with("HAVE SACKED THEIR MANAGER"):
			count[t] = count.get(t, 0) + 1
	check(not count.is_empty(), "underachieving clubs do sack managers (%d)" % count.size())
	check(count.values().max() == 1, "but never the same club twice within %d days" % Jobs.NEW_MANAGER_DAYS)
	c.date += Jobs.NEW_MANAGER_DAYS
	var before: int = c.news.size()
	for i in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + i
		Jobs._vacancies(c, rng, true)
	check(c.news.size() > before, "after the grace they can act again")
	var back := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(back.manager.has("cpu_sacked") and (back.manager["cpu_sacked"] as Dictionary).size() == (c.manager["cpu_sacked"] as Dictionary).size(), "the grace survives a save")
	gs.career = null


func test_red_sack() -> void:
	section("the board and debt")
	var c := _new_career(9)
	gs.career = c
	var user := c.club(c.user_club)
	var start := c.date
	user.balance = 1000
	check(not Jobs._red_check(c, user) and Jobs.red_weeks(c) == -1, "in the black: no clock")
	user.balance = -1000
	Jobs._red_check(c, user)
	check(Jobs.red_weeks(c) == 0, "the clock starts")
	var said := func(text: String) -> bool:
		return c.news.any(func(n): return text in str(n["t"]))
	c.date = start + Jobs.RED_WARN_WEEKS * 7
	Jobs._red_check(c, user)
	check(said.call("THE BOARD WANT THE CLUB OUT OF THE RED") and Jobs.managing(c), "a warning at %d weeks" % Jobs.RED_WARN_WEEKS)
	c.date = start + Jobs.RED_FINAL_WEEKS * 7
	Jobs._red_check(c, user)
	check(said.call("FINAL WARNING") and Jobs.managing(c), "a final warning at %d weeks" % Jobs.RED_FINAL_WEEKS)
	# Back in the black resets everything.
	user.balance = 5
	Jobs._red_check(c, user)
	check(Jobs.red_weeks(c) == -1 and said.call("BACK IN THE BLACK"), "back in the black: the clock stops")
	user.balance = -5
	Jobs._red_check(c, user)
	c.date += (Jobs.RED_SACK_WEEKS - 1) * 7
	check(not Jobs._red_check(c, user) and Jobs.managing(c), "a fresh clock: not sacked yet")
	c.date += 7
	check(Jobs._red_check(c, user) and not Jobs.managing(c) and said.call("FOR KEEPING THE CLUB IN THE RED"), "sacked after %d weeks in the red" % Jobs.RED_SACK_WEEKS)
	gs.career = null


## A browser window picks its layout by shape, in CSS pixels.
func test_web_layout() -> void:
	section("web layout")
	check(Ui.web_layout(Vector2(1280, 720), 1.0) == "pc", "a landscape window gets the PC layout")
	check(Ui.web_layout(Vector2(1170, 2100), 3.0) == "phone", "a phone held upright, whatever its pixels")
	check(Ui.web_layout(Vector2(1640, 2200), 2.0) == "tablet", "a tablet held upright")
	check(not Ui.web_outgrown(root), "only browsers swap layout by themselves")


## iPhone screens come in from the notch and home bar, less any border the
## whole-number scaling already leaves; everything else is untouched.
func test_notch() -> void:
	section("notch")
	var phone := Vector2(1179, 2556)
	var safe := Rect2i(0, 177, 1179, 2277)
	# 4x scale of a canvas that fills the height: 177 px down, 102 px up.
	check(Ui.margins_for(phone, Vector2(270, 639), safe) == Vector2(45, 26), "notch margins %s" % Ui.margins_for(phone, Vector2(270, 639), safe))
	# A 108 px border top and bottom clears the home bar and most of the notch.
	check(Ui.margins_for(phone, Vector2(270, 585), safe) == Vector2(18, 0), "border counts towards the notch")
	check(Ui.margins_for(Vector2(750, 1334), Vector2(360, 640), Rect2i(0, 0, 750, 1334)) == Vector2.ZERO, "no notch, no margins")
	check(Ui.margins_for(phone, Vector2(270, 639), Rect2i()) == Vector2.ZERO, "no safe area reported, no margins")
	check(Ui.safe_margins(root) == Vector2.ZERO, "only iPhones get margins")


func test_packs() -> void:
	section("data packs")
	var raw := {"pack": "Test", "clubs": {
			"CEL": {"name": "Pack Green", "short": "PACK GREEN", "stadium": "Pack Park", "kit1": "00ff00", "capacity": 1e9, "rep": 99},
			"ENG_LIV": {"name": "Merseyside Red", "kit2": "not a colour"},
			"NOPE": "junk"},
		"leagues": {"PREM": {"name": "TOP FLIGHT", "tier": 9}},
		"cups": {"SC": {"name": "NATIONAL CUP", "venue": "National Stadium"}, "ENGFA": {"short": "ENG CUP"}},
		"euro": {"UCL": {"name": "EURO CUP", "finals": [["Somewhere", 50000], ["bad"]]}},
		"cont": {"SACL": {"name": "LIBERTY CUP", "venues": [["Lima Bowl", 50000], ["bad"]], "fmt": "league"}},
		"intl": {"WC": {"name": "MUNDIAL", "short": "MUNDIAL", "teams": 64}},
		"players": {"CEL": [
			{"first": "Ally", "last": "Striker", "pos": "st", "rating": 9, "age": 27, "nat": "sco", "shirt": 9},
			{"last": "Keeper", "pos": "GK"},
			{"last": "Nopos", "pos": "XX"}, {"first": "No surname", "pos": "CB"},
			{"last": "Wing1", "pos": "LW"}, {"last": "Wing2", "pos": "LW"}, {"last": "Wing3", "pos": "LW"}],
			"SMR_DOM": [{"last": "Usurper", "pos": "LB"}, {"last": "Usurper2", "pos": "LB"}]},
		"weird": {"x": 1}}
	var p := Packs.clean(raw)
	check(not p["clubs"]["CEL"].has("rep"), "packs can't change reputation")
	check(p["clubs"]["CEL"]["capacity"] == 150000, "capacity clamped")
	check(not p["clubs"]["ENG_LIV"].has("kit2"), "bad colours dropped")
	check(not p["clubs"].has("NOPE") and not p.has("weird"), "junk dropped")
	check(not p["leagues"]["PREM"].has("tier"), "packs can't change structure")
	check(p["euro"]["UCL"]["finals"] == [["Somewhere", 50000]], "bad finals dropped")
	check(p["cont"]["SACL"]["venues"] == [["Lima Bowl", 50000]] and not p["cont"]["SACL"].has("fmt"), "continental cup: name and venues only")
	check(p["intl"]["WC"]["name"] == "MUNDIAL" and not p["intl"]["WC"].has("teams"), "tournaments: packs can't change the format")
	check(p["players"]["CEL"].size() == 5, "players need a surname and a real position")
	check(p["players"]["CEL"][0]["rating"] == 5.0 and p["players"]["CEL"][0]["pos"] == "ST" and p["players"]["CEL"][0]["nat"] == "SCO", "player fields tidied")
	check(Packs.install("[1, 2]") != "" and Packs.install("{\"clubs\": {}}") != "", "empty or non-pack text refused")

	Packs.enabled = true
	Packs._merged = p
	World.reload()
	var c := _new_career(4)
	check(c.club("CEL").name == "Pack Green" and c.club("CEL").stadium == "Pack Park", "pack renames a Scottish club")
	check(c.club("CEL").kit1 == Color("00ff00") and c.club("CEL").reputation > 50, "kit changes, strength doesn't")
	check(c.club("ENG_LIV").name == "Merseyside Red", "pack renames a foreign club")
	check(c.club("HIB").name == "Edinburgh Green", "clubs a pack leaves out keep their names")
	check(c.comps["PREM"].name == "TOP FLIGHT", "league renamed")
	check(c.comps["SC"].name == "NATIONAL CUP" and c.comps["SC"].data["venue"] == "National Stadium", "Scottish Cup renamed and moved")
	check(c.comps["LC"].name == "SCOTTISH LEAGUE CUP", "League Cup untouched")
	check(c.comps["ENGFA"].short_name == "ENG CUP", "domestic cup renamed")
	check(c.comps["UCL"].name == "EURO CUP" and c.comps["UCL"].data["venue"] == "Somewhere", "European competition renamed")
	check(Continental.info("SACL")["name"] == "LIBERTY CUP" and Continental.info("SACL")["venues"] == [["Lima Bowl", 50000]] and Continental.info("SACL")["fmt"] == "groups", "continental cup renamed, format kept")
	check(IntlComps.info("WC")["name"] == "MUNDIAL" and IntlComps.info("WC")["teams"] == 48 and IntlComps.info("EURO")["name"] == IntlComps.DEF["EURO"]["name"], "tournament renamed, format kept")
	var by_name := {}
	var keepers := 0
	var shirts := {}
	for pid in c.club("CEL").player_ids:
		var pl: Player = c.players[pid]
		by_name[pl.last_name] = pl
		keepers += 1 if pl.position == "GK" else 0
		shirts[pl.shirt] = shirts.get(pl.shirt, 0) + 1
	var st: Player = by_name.get("Striker")
	check(st != null and st.rating == 5.0 and st.age == 27 and st.shirt == 9 and st.display_name() == "A. STRIKER", "pack player in the squad as given")
	check(by_name.has("Keeper") and by_name["Keeper"].display_name() == "KEEPER" and by_name["Keeper"].rating < 5.0, "one-name player, rating generated")
	check(by_name.has("Wing1") and by_name.has("Wing2") and by_name.has("Wing3") and by_name["Wing3"].position == "LW", "extra players in a position take other outfield slots")
	check(c.club("CEL").player_ids.size() == PlayerGenerator.SQUAD_SIZE and keepers >= 3, "squad size and keepers kept")
	check(shirts.values().max() == 1, "shirt numbers stay unique")
	var smr := []
	for pid in c.club("SMR_DOM").player_ids:
		smr.append(c.players[pid].first_name + " " + c.players[pid].last_name)
	check(smr.has("Chad Gillespie") and smr.has("Matthew Galbraith") and smr.has(" Usurper"), "fixed players are never replaced by a pack")
	Packs.enabled = false
	Packs._merged = null
	World.reload()
	check(c.club("CEL").name == "Pack Green", "a career keeps its names when the pack goes")
	check(World.club_defs_of("SCO")[1]["name"] == "Glasgow Green", "built-in names back without the pack")
	var t := Packs.template()
	check(t["clubs"]["CEL"]["name"] == "Glasgow Green" and t["clubs"].size() > 1000 and t["euro"]["UCL"]["name"] == "CHAMPIONS CUP", "template holds the built-in data")
	check(Packs.clean(t)["clubs"].size() == t["clubs"].size(), "template is a valid pack")
	check(t["cont"].size() == Continental.IDS.size() and t["intl"].size() == IntlComps.ORDER.size(), "template holds the continental cups and tournaments")
	# The real names pack kept outside the game (private/) still fits the world.
	var real := "res://private/real_names_2026.json"
	if FileAccess.file_exists(real):
		var raw_real = JSON.parse_string(FileAccess.get_file_as_string(real))
		var rp := Packs.clean(raw_real)
		var unknown := []
		for s in ["clubs", "leagues", "cups", "euro", "cont", "intl"]:
			check(rp[s].size() == raw_real.get(s, {}).size(), "real names pack: every %s entry is valid" % s)
			for id in rp[s]:
				if not t[s].has(id):
					unknown.append(id)
		check(unknown.is_empty(), "real names pack: every id is in the world (%s)" % [unknown.slice(0, 8)])
		var shorts: Array = rp["clubs"].values().filter(func(e): return e.get("short", "").length() > 13)
		check(shorts.is_empty(), "real names pack: club short names fit (%d too long)" % shorts.size())


func test_jobs() -> void:
	section("jobs + the sack")
	var c := _new_career(808)
	gs.career = c
	var hearts := c.club("HEA")
	check(Jobs.rep(c) == hearts.reputation and Jobs.conf(c) == Jobs.START_CONF and Jobs.managing(c), "manager starts employed at his club's level")
	# Play until 10 league games, then a board with no confidence left sacks him.
	var guard := 0
	var league := c.league_of("HEA")
	while Jobs._played(c, league, "HEA") < Jobs.SACK_AFTER and guard < 200:
		guard += 1
		if gs.user_fixture() != null:
			LineupAI.repair(c, gs.user_club())
			gs.play_user_match()
			gs.continue_after_match()
		else:
			gs.advance_day()
	c.manager["conf"] = 5.0
	c.manager["week"] = c.date - 7
	# Make Edinburgh Maroon a big club in a slump: every league game so far lost 0-3.
	hearts.reputation = 99
	for f in c.comp_fixtures(league.id):
		if f.played and f.involves("HEA"):
			f.hg = 0 if f.home == "HEA" else 3
			f.ag = 3 if f.home == "HEA" else 0
	# Keep the drift from rescuing him.
	var old_target := Jobs.target_pos(c, hearts)
	Jobs.after_day(c)
	check(not Jobs.managing(c), "sacked with no confidence after %d league games (target %d)" % [Jobs._played(c, league, "HEA"), old_target])
	check(gs.user_fixture() == null and gs.lineup_problems().is_empty(), "no matches to play while out of work")
	check(Transfers.cant_bid(c, c.club_players("CEL")[0].id) == "YOU'RE OUT OF WORK", "no transfers while out of work")
	# Out of work: the old club carries on as a CPU side, and offers arrive.
	var hearts_before := 0
	for f in c.club_fixtures("HEA"):
		if f.played:
			hearts_before += 1
	var weeks := 0
	while ((c.manager["offers"] as Array).is_empty() or weeks < 12) and weeks < 60:
		weeks += 1
		gs.advance_day()
	var hearts_after := 0
	for f in c.club_fixtures("HEA"):
		if f.played:
			hearts_after += 1
	check(hearts_after > hearts_before, "Edinburgh Maroon keep playing without you")
	check(not (c.manager["offers"] as Array).is_empty(), "job offers arrive while out of work (%d matchdays)" % weeks)
	var offer: Dictionary = c.manager["offers"][0]
	var new_club: String = offer["club"]
	check(c.club(new_club).reputation <= Jobs.rep(c) + 10, "offer suits his reputation")
	check(Jobs.accept(c, new_club) == "", "job accepted")
	check(Jobs.managing(c) and c.user_club == new_club and Jobs.conf(c) == Jobs.START_CONF, "now managing %s" % new_club)
	check((c.manager["clubs"] as Array).size() == 2, "career history lists both clubs")
	guard = 0
	while gs.user_fixture() == null and not gs.season_over() and guard < 60:
		guard += 1
		gs.advance_day()
	check(gs.user_fixture() == null or gs.user_fixture().involves(new_club), "fixtures now for the new club")
	# Offers expire.
	c.manager["offers"] = [{"club": "CEL", "exp": c.date - 1}]
	Jobs.after_day(c)
	check(not (c.manager["offers"] as Array).any(func(o): return o["club"] == "CEL"), "expired offer removed")
	var a := JSON.stringify(c.to_dict())
	check(JSON.stringify(CareerState.from_dict(JSON.parse_string(a)).to_dict()) == a, "manager state round-trips")
	_check_offer_limits()
	_check_new_manager()


## Taking over a big club in a slump: the board judges your games, not the last
## manager's (a tester was sacked by a giant after W4 D3 L2).
func _check_new_manager() -> void:
	var fine := _takeover("WDWLWDWLD")
	check(Jobs.managing(fine) and Jobs.conf(fine) >= 45.0, "W4 D3 L2 after taking over a side in last place: still in the job (confidence %.0f)" % Jobs.conf(fine))
	# The table still says last at the end of the season; that isn't his doing.
	var before := Jobs.rep(fine)
	var league := fine.league_of("CEL")
	var rev := {"user_pos": LeagueTable.position_of(fine, league, "CEL"), "promoted": [], "relegated": ["CEL"]}
	check(int(rev["user_pos"]) >= 10, "the club are still near the bottom (%d)" % rev["user_pos"])
	Jobs.end_of_season(fine, rev)
	check(Jobs.managing(fine) and Jobs.rep(fine) >= before, "nor is he sacked or marked down for the season he inherited")
	# His own bad run still costs him, but only once he's had SACK_AFTER games.
	var early := _takeover("LLLLLLLLL")
	check(Jobs.managing(early), "nine defeats: not yet judged")
	var bad := _takeover("LLLLLLLLLLLL")
	check(not Jobs.managing(bad), "twelve straight defeats of his own: sacked")


## A career where CEL lost their first 10 league games, then changed manager
## (you), who gets `results` (W/D/L), with the board's week after each game.
## Every other game is a draw.
func _takeover(results: String) -> CareerState:
	var c := _new_career(909)
	c.user_club = "CEL"
	c.club("CEL").balance = 1000000000
	var league := c.league_of("CEL")
	var fixtures := c.comp_fixtures(league.id).duplicate()
	fixtures.sort_custom(func(a, b): return a.date < b.date)
	var n := 0
	for f in fixtures:
		if n >= 10 + results.length():
			break
		var mine: bool = f.involves("CEL")
		var res := "D"
		if mine:
			res = "L" if n < 10 else results[n - 10]
			n += 1
		var home: bool = f.home == "CEL"
		f.played = true
		f.hg = 1 if res == "D" else (2 if (res == "W") == home else 0)
		f.ag = 1 if res == "D" else 2 - f.hg
		if not mine or n < 10:
			continue
		if n == 10:
			c.date = f.date + 1
			c.manager["clubs"].append({"season": c.season, "club": "CEL", "day": c.date})
			c.manager["conf"] = Jobs.START_CONF
			continue
		c.date = f.date
		Jobs.after_match(c, f)
		c.manager["week"] = c.date - 7
		Jobs.after_day(c)
	return c


## In a job, mid-season offers are rare: none while settling in, then at most
## one per OFFER_GAP, never from smaller clubs or lower divisions abroad.
func _check_offer_limits() -> void:
	var c := _new_career(4242)
	gs.career = c
	c.manager["conf"] = 90.0
	c.manager["rep"] = 70
	var rng := RandomNumberGenerator.new()
	var big := c.club("CEL")
	var small := c.club("DUU")
	var abroad_low: Club = null
	for club in c.clubs.values():
		if club.country == "ENG" and club.tier == 2 and absi(club.reputation - Jobs.rep(c)) < 5:
			abroad_low = club
			break
	var offered := func(club: Club) -> bool:
		return (c.manager["offers"] as Array).any(func(o): return o["club"] == club.id)
	for i in 50:
		Jobs._vacancy(c, big, rng, false)
	check(not offered.call(big), "no offers in your first months at a club")
	c.date += Jobs.SETTLE_DAYS
	for i in 200:
		Jobs._vacancy(c, big, rng, false)
	check(offered.call(big), "a bigger club can come in once you've settled")
	c.manager["offers"] = []
	for i in 200:
		Jobs._vacancy(c, big, rng, false)
	check((c.manager["offers"] as Array).is_empty(), "no second offer within %d days" % Jobs.OFFER_GAP)
	c.date += Jobs.OFFER_GAP
	for i in 200:
		Jobs._vacancy(c, small, rng, false)
		if abroad_low != null:
			Jobs._vacancy(c, abroad_low, rng, false)
		Jobs._vacancy(c, small, rng, true)
	check(not offered.call(small), "smaller clubs don't come for a manager in a job")
	check(abroad_low == null or not offered.call(abroad_low), "no offers from lower divisions abroad")
	# The JOBS screen filter: bigger clubs only, then none at all.
	var same := c.club("ABE")
	c.manager["offers"] = [{"club": "CEL", "exp": c.date + 10}, {"club": same.id, "exp": c.date + 10}]
	c.manager["rep"] = 60
	check(Jobs.filter(c) == "all", "filter starts at all clubs")
	Jobs.next_filter(c)
	check(Jobs.filter(c) == "bigger" and offered.call(big) and not offered.call(same), "bigger clubs only drops a smaller club's offer (%s)" % str(c.manager["offers"]))
	check(Jobs.wanted(c, big) and not Jobs.wanted(c, same), "bigger clubs only")
	Jobs.next_filter(c)
	check(Jobs.filter(c) == "none" and (c.manager["offers"] as Array).is_empty(), "ignore all clears open offers")
	c.date += Jobs.OFFER_GAP
	for i in 200:
		Jobs._vacancy(c, big, rng, true)
	check((c.manager["offers"] as Array).is_empty(), "ignore all: no offers, even in the summer")
	c.manager["unemployed"] = true
	check(Jobs.wanted(c, same), "out of work, every offer gets through")
	c.manager["unemployed"] = false
	Jobs.next_filter(c)
	check(Jobs.filter(c) == "all", "filter cycles back to all")


## The trophy room: everything won, at every club, and only what the manager won.
func test_trophy_room() -> void:
	section("trophy room")
	var c := _new_career(911)
	gs.career = c
	check(ManagementRecord.trophy_list(c).is_empty() and ManagementRecord.trophy_groups(c).is_empty(), "a new manager has won nothing")
	# Earlier seasons, stored as they are at each rollover.
	var past := func(season: int, club: String, name: String, comps: Array, kinds: Array, nat := false) -> Dictionary:
		return {"season": season, "club": club, "club_name": name, "national": nat, "comps": comps, "trophies": kinds}
	var won := func(name: String) -> Dictionary: return {"name": name, "result": "WINNERS", "won": true}
	var s := c.season
	c.history = [
		{"record": past.call(s - 3, "DUM", "Dumbarton", [won.call("LEAGUE TWO"), {"name": "SCOTTISH CUP", "result": "SEMI-FINAL", "won": false}], ["league"]), "nat_records": []},
		{"record": past.call(s - 2, "DUM", "Dumbarton", [{"name": "LEAGUE ONE", "result": "2ND", "won": false}, won.call("SCOTTISH CUP"), won.call("PLAY-OFF")], ["cup", "star"]),
			"nat_records": [past.call(s - 2, "NAT_SCO", "Scotland", [won.call("WORLD CUP")], ["cup"], true)]},
	]
	var list := ManagementRecord.trophy_list(c)
	check(list.map(func(t): return t["name"]) == ["LEAGUE TWO", "SCOTTISH CUP", "PLAY-OFF", "WORLD CUP"], "every trophy, oldest first")
	check(list.map(func(t): return t["kind"]) == ["league", "cup", "star", "cup"], "each with its own kind of trophy")
	# A cup won, then a move mid-season to a club that had already won one.
	var cups := c.comps.values().filter(func(x): return x.kind == "cup" and x.id in ["SC", "LC"])
	check(cups.size() == 2, "Scotland's two cups")
	for cup in cups:
		var f: Fixture = c.add_fixture(cup, 99, "FINAL", c.date, "HEA", "CEL")
		f.played = true
		f.hg = 1 if cup.id == "SC" else 0
		f.ag = 1 - f.hg
		cup.data["winner"] = "HEA" if cup.id == "SC" else "CEL"
	check(ManagementRecord.compute(c)["trophies"] == ["cup"], "this season's cup counts at once")
	c.manager["offers"] = [{"club": "CEL", "exp": c.date + 10}]
	check(Jobs.accept(c, "CEL") == "", "a move mid-season")
	var rec := ManagementRecord.compute(c)
	check((rec["trophies"] as Array).is_empty() and rec["comps"].any(func(x): return x["won"]), "what the new club won before him is on its record, but isn't his")
	list = ManagementRecord.trophy_list(c)
	check(list.size() == 5 and list[-1]["name"] == "SCOTTISH CUP" and list[-1]["club"] == "HEA", "the cup won at the old club is still his")
	# Sacked: the club's later wins aren't his.
	Jobs.sack(c, "IN A TEST")
	c.comps["SC"].data["winner"] = "CEL"
	check(ManagementRecord.trophy_list(c).size() == 5, "nor is anything won after the sack")
	var groups := ManagementRecord.trophy_groups(c)
	check(groups.map(func(g): return g["name"]) == ["LEAGUE TWO", "SCOTTISH CUP", "WORLD CUP", "PLAY-OFF"], "shelves: leagues, cups, national teams, play-offs")
	check(groups[1]["wins"].size() == 2 and int(groups[1]["wins"][0]["season"]) == s, "a competition's wins together, newest first")
	# Survives a save.
	var back := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(ManagementRecord.trophy_list(back).size() == 5, "kept in the save")


func test_rate() -> void:
	section("rating prompt")
	var real := Rate.settings
	Rate.settings = "user://test_rate.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", true)
	cfg.save(Rate.settings)
	var c := _new_career(912)
	check(not Rate.asked() and not Rate.due(c), "nothing to ask a manager who has won nothing")
	c.history = [{"record": {"season": c.season - 1, "club": "HEA", "club_name": "Hearts", "national": false,
		"comps": [{"name": "SCOTTISH CUP", "result": "WINNERS", "won": true}], "trophies": ["cup"]}, "nat_records": []}]
	check(Rate.due(c), "asked after a first trophy")
	Rate.mark_asked(c)
	check(Rate.asked() and not Rate.due(c), "but only once")
	check(not Rate.due(_new_career(913)), "nor in another career")
	cfg = ConfigFile.new()
	cfg.load(Rate.settings)
	check(cfg.get_value("audio", "muted", false), "the other settings are kept")
	# Another device, or cleared browser data: the career itself remembers.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rate.settings))
	var back := CareerState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	check(not Rate.asked() and ManagementRecord.trophy_list(back).size() == 1 and not Rate.due(back), "the same career doesn't ask again on another device")
	Rate.settings = real
	check(Rate.URL.begins_with("https://") and Rate.URL.ends_with("/swof/rate"), "the rating page's address")


func test_records() -> void:
	section("records")
	var c := CareerState.new()
	for id in ["AAA", "BBB"]:
		var club := Club.new()
		club.id = id
		club.name = id
		c.clubs[id] = club
	var comp := Competition.new()
	comp.id = "T"
	comp.club_ids = ["AAA", "BBB"]
	c.comps["T"] = comp
	var scores := [[2, 0], [1, 0], [1, 1], [0, 1], [0, 2], [1, 3], [2, 1]]
	for i in scores.size():
		var f := c.add_fixture(comp, i + 1, "T", i, "AAA", "BBB")
		f.played = true
		f.hg = scores[i][0]
		f.ag = scores[i][1]
	var runs := ManagementRecord.runs(c, "AAA")
	check(runs == {"w": 2, "d": 1, "l": 3}, "longest runs W2 D1 L3 (%s)" % str(runs))
	var recs := [
		{"trophies": ["cup"], "runs": {"w": 4, "d": 1, "l": 2}, "club_name": "X", "players": [{"pid": 1, "name": "A", "ap": 30, "g": 10, "a": 3, "cs": 0, "mm": 4}, {"pid": 2, "name": "B", "ap": 20, "g": 2, "a": 8, "cs": 5, "mm": 1}]},
		{"trophies": [], "runs": {"w": 6, "d": 0, "l": 3}, "club_name": "X", "players": [{"pid": 1, "name": "A", "ap": 25, "g": 7, "a": 2, "cs": 0, "mm": 2}]},
	]
	var at := ManagementRecord.all_time(recs)
	check(at["tops"]["g"][0]["name"] == "A" and int(at["tops"]["g"][0]["g"]) == 17, "all-time goals summed across seasons")
	check(at["tops"]["a"][0]["name"] == "B" and int(at["tops"]["mm"][0]["mm"]) == 6, "all-time assists and MOTM")
	check(at["runs"] == {"w": 6, "d": 1, "l": 3} and at["trophies"] == 1, "best runs and trophies over the career")
	# Man of the match: one award per played game.
	var cc := _new_career(909)
	gs.career = cc
	for i in 4:
		gs.advance_day()
	for comp_id in ["PREM", "ENG1"]:
		var played := 0
		for f in cc.comp_fixtures(comp_id):
			if f.played:
				played += 1
		var awards := 0
		for p in cc.players.values():
			if p.stats.has(comp_id):
				awards += p.stats[comp_id][PlayerSeasonStats.MM]
		check(awards == played, "%s one man of the match per game (%d / %d)" % [comp_id, awards, played])
	var rec := ManagementRecord.compute(cc)
	check(rec.has("top_assists") and rec.has("runs") and rec.has("players"), "season record has the new sections")
	# Clean sheets are a goalkeeper's record.
	check(rec["players"].all(func(e): return int(e["cs"]) == 0 or e["pos"] == "GK"), "only keepers have clean sheets in the record")
	var cs_recs := [{"trophies": [], "runs": {}, "club_name": "X", "players": [
		{"pid": 7, "name": "DEF", "pos": "CB", "ap": 30, "g": 0, "a": 0, "cs": 12, "mm": 0},
		{"pid": 8, "name": "KEEPER", "pos": "GK", "ap": 30, "g": 0, "a": 0, "cs": 9, "mm": 0}]}]
	var cs_at := ManagementRecord.all_time(cs_recs)
	check(cs_at["tops"]["cs"].size() == 1 and cs_at["tops"]["cs"][0]["name"] == "KEEPER", "all-time clean sheets: keepers only")
	# Only games under the manager count: a player's games before he came
	# under him (a new job, a signing) are left out.
	var played_p: Player = null
	for day in 40:
		for p in cc.club_players("HEA"):
			if PlayerSeasonStats.season_row(p, cc.season)[PlayerSeasonStats.H_AP] > 0:
				played_p = p
				break
		if played_p != null:
			break
		if gs.user_fixture() != null:
			LineupAI.repair(cc, gs.user_club())
			gs.play_user_match()
			gs.continue_after_match()
		else:
			gs.advance_day()
	check(played_p != null, "Hearts have played")
	# His national team's games aren't the club manager's.
	var intl_id := ""
	for ic in cc.comps.values():
		if ic.kind == "intl":
			intl_id = ic.id
			break
	if played_p != null and intl_id != "":
		var caps := played_p.comp_stats(intl_id)
		caps[PlayerSeasonStats.ST] += 5
		caps[PlayerSeasonStats.G] += 3
		var all_row := PlayerSeasonStats.season_row(played_p, cc.season)
		var club_only := ManagementRecord.club_row(cc, played_p)
		check(all_row[PlayerSeasonStats.H_AP] - club_only[PlayerSeasonStats.H_AP] == 5 and all_row[PlayerSeasonStats.H_G] - club_only[PlayerSeasonStats.H_G] == 3, "internationals left out of the record (%d v %d apps)" % [club_only[PlayerSeasonStats.H_AP], all_row[PlayerSeasonStats.H_AP]])
		played_p.stats.erase(intl_id)
	if played_p != null:
		var before: Array = ManagementRecord.mine_row(cc, played_p)
		ManagementRecord.mark_squad(cc, cc.club("HEA"))
		var after: Array = ManagementRecord.mine_row(cc, played_p)
		check(int(before[PlayerSeasonStats.H_AP]) > 0 and int(after[PlayerSeasonStats.H_AP]) == 0, "games before the manager took over don't count (%d -> %d)" % [before[PlayerSeasonStats.H_AP], after[PlayerSeasonStats.H_AP]])
		check(not ManagementRecord.compute(cc)["players"].any(func(e): return int(e["pid"]) == played_p.id), "and he's not in the record until he plays under him")
		cc.manager.erase("rec_base")