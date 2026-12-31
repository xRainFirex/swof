class_name Finance
extends RefCounted
## Club money. Every movement goes through add() so each club keeps a
## season ledger by category as well as its running balance.
##
## Income:   gate receipts (home games; neutral-venue gates are split),
##           TV / league distributions and sponsorship (weekly),
##           prize money (end of season: league position, cup runs, play-offs).
## Spending: player wages and running costs (weekly, including the summer).
## All figures are tuning values, kept together here.

## "transfers" (fees in and out, pay-offs) and "stadium" (building paid in cash)
## are kept apart from operating profit; "loan" (Stadium repayments) is spending.
const CATEGORIES := ["gate", "tv", "commercial", "prize", "europe", "wages", "running", "loan", "transfers", "stadium"]
const LABELS := {
	"gate": "GATE RECEIPTS", "tv": "TV & DISTRIBUTIONS", "commercial": "SPONSORSHIP",
	"prize": "PRIZE MONEY", "europe": "EUROPEAN / CONTINENTAL", "wages": "PLAYER WAGES", "running": "STAFF & RUNNING", "loan": "LOAN REPAYMENTS", "transfers": "TRANSFERS (NET)",
	"stadium": "STADIUM BUILDING",
}

## Per-league tuning (ticket price, TV money, running costs, league prize
## band, crowd and sponsorship multipliers) lives in each league's "fin"
## profile in data/world (World.fin).

## Home games a club typically plays in a season (league plus cups), for budgeting.
const HOME_GAMES := 22
## Typical home crowd = CROWD_BASE * e^(CROWD_GROWTH * reputation) * league crowd
## factor, capped by capacity (Glasgow Green ~60K, Edinburgh Maroon ~17K, League Two ~800).
const CROWD_BASE := 193.0
const CROWD_GROWTH := 0.08
## Weekly sponsorship = COM_BASE * e^(COM_GROWTH * (reputation - 72)) * league
## factor, growing twice as fast again above COM_STAR_REP (the global superclubs):
## Glasgow Green ~£250K a week, Brentford ~£700K, Liverpool / Madrid White ~£6-8M.
const COM_BASE := 250000.0
const COM_GROWTH := 0.07
const COM_STAR_REP := 80
## A new career's opening bank balance, in weeks of typical income.
const OPENING_WEEKS := 12
## End-of-season prize money. League: the profile's [1st, last], linearly between.
## Cup prize by the furthest round label reached ("WINNERS" / "RUNNERS-UP" beyond the final).
const CUP_PRIZE := {
	"LC": {"WINNERS": 800000, "RUNNERS-UP": 400000, "SEMI-FINAL": 200000, "QUARTER-FINAL": 100000, "ROUND OF 16": 50000, "GROUP": 20000},
	"SC": {"WINNERS": 1200000, "RUNNERS-UP": 600000, "SEMI-FINAL": 300000, "QUARTER-FINAL": 150000, "ROUND 5": 80000, "ROUND 4": 50000, "ROUND 3": 25000, "ROUND 2": 15000},
}
const PLAYOFF_WIN := 100000
## Other nations' cups: share of the country's top-division title prize.
const GENERIC_CUP := {"WINNERS": 0.1, "RUNNERS-UP": 0.05, "SEMI-FINAL": 0.025, "QUARTER-FINAL": 0.012}

static var _league_rep: Dictionary = {}


static func blank_ledger() -> Dictionary:
	var d := {}
	for k in CATEGORIES:
		d[k] = 0
	return d


static func add(club: Club, category: String, amount: int) -> void:
	if not club.fin.has(category):
		club.fin[category] = 0
	club.fin[category] += amount
	club.balance += amount


static func income(ledger: Dictionary) -> int:
	return int(ledger.get("gate", 0)) + int(ledger.get("tv", 0)) + int(ledger.get("commercial", 0)) + int(ledger.get("prize", 0)) + int(ledger.get("europe", 0))


static func spending(ledger: Dictionary) -> int:
	return -(int(ledger.get("wages", 0)) + int(ledger.get("running", 0)) + int(ledger.get("loan", 0)))


static func weekly_wages(career: CareerState, club: Club) -> int:
	var t := 0
	for pid in club.player_ids:
		t += career.players[pid].wage
	return t


## Sponsorship, crowds and TV money also follow the country's European
## standing (Standing.factor).
static func weekly_commercial(club: Club) -> int:
	var g := COM_GROWTH * (club.reputation - 72) + COM_GROWTH * maxi(0, club.reputation - COM_STAR_REP)
	return roundi(COM_BASE * exp(g) * float(World.fin(club.league)["com"]) * Standing.factor(club.country, "com"))


static func expected_crowd(club: Club) -> float:
	return CROWD_BASE * exp(CROWD_GROWTH * club.reputation) * float(World.fin(club.league)["crowd"]) * Standing.factor(club.country, "crowd") * Stadium.demand_factor(club)


## Crowd multiplier for a European or continental night (comp kind) against
## bigger visitors: a giant in a tiny town fills the ground, where the away
## side's usual pull (MatchEngine.attendance) adds a few per cent. Only for the
## gate: Stadium.record leaves it out of demand, so boards don't build for it.
const EURO_DRAW := 0.05
const EURO_DRAW_MAX := 20.0


static func euro_draw(home: Club, away: Club, kind: String) -> float:
	if not kind in ["euro", "cont"]:
		return 1.0
	return clampf(exp(EURO_DRAW * (away.reputation - home.reputation)), 1.0, EURO_DRAW_MAX)


## Annual central TV / league money: bigger clubs take a bigger share where the
## league's "tv_spread" says so.
static func tv_annual(club: Club) -> float:
	var f := World.fin(club.league)
	var share := clampf(1.0 + float(f["tv_spread"]) * (club.reputation - _avg_rep(club.league)) / 20.0, 0.4, 2.5)
	return float(f["tv"]) * share * Standing.factor(club.country, "tv")


## A league's average reputation at the start (from the world data).
static func avg_rep(league_id: String) -> float:
	return _avg_rep(league_id)


static func _avg_rep(league_id: String) -> float:
	if not _league_rep.has(league_id):
		var defs: Array = World.league(league_id).get("defs", [])
		var t := 0.0
		for d in defs:
			t += d["rep"]
		_league_rep[league_id] = t / maxi(defs.size(), 1)
	return _league_rep[league_id]


## Average weekly income over the last two completed seasons (everything:
## prize and European money too), or 0 before there are any.
static func recent_weekly_income(club: Club) -> float:
	var hist := club.fin_history.slice(maxi(0, club.fin_history.size() - 2))
	if hist.is_empty():
		return 0.0
	var t := 0.0
	for h in hist:
		t += income(h["fin"])
	return t / hist.size() / 52.0


## A club's typical weekly income (gates, sponsorship, TV), used to size its running costs.
static func expected_weekly_income(club: Club) -> float:
	var gate := minf(expected_crowd(club) * 1.15, club.capacity) * ticket_price(club) * HOME_GAMES / 52.0
	return gate + weekly_commercial(club) + tv_annual(club) / 52.0


static func weekly_running(club: Club) -> int:
	var run: Array = World.fin(club.league)["run"]
	return roundi(float(run[0]) + float(run[1]) * expected_weekly_income(club))


## The club's current home ticket price (set by its board: Stadium).
static func ticket_price(club: Club) -> int:
	return Stadium.ticket(club)


static func starting_balance(club: Club) -> int:
	return snappedi(roundi(expected_weekly_income(club) * OPENING_WEEKS), 10000)


## A club with books, a market and a manager: not non-league, and not a
## background club (Background) until it gets its players.
static func in_game(club: Club) -> bool:
	return not club.bg and not World.league(club.league).get("no_league", false)


## Wages, running costs, TV money and sponsorship for `days` days.
static func pass_days(career: CareerState, days: int) -> void:
	if days <= 0:
		return
	var weeks := days / 7.0
	for club in career.clubs.values():
		if not in_game(club):
			continue  # Non-league books are outside the game.
		var was_positive: bool = club.balance >= 0
		var wages: int = weekly_wages(career, club)
		add(club, "wages", -roundi(wages * weeks))
		add(club, "running", -roundi(weekly_running(club) * weeks))
		add(club, "tv", roundi(tv_annual(club) / 52.0 * weeks))
		add(club, "commercial", roundi(weekly_commercial(club) * weeks))
		Stadium.repay(club, weeks)
		if club.id == career.user_club and was_positive and club.balance < 0:
			career.add_news("THE BOARD ARE CONCERNED: THE CLUB IS NOW IN THE RED (%s)" % _money(club.balance))


## Gate money for a played match (called from MatchResultApplier).
static func gate(career: CareerState, rep: Dictionary) -> void:
	var home := career.club(rep["home"])
	var away := career.club(rep["away"])
	var takings := int(rep["attendance"]) * Stadium.ticket_for(home, str(rep.get("comp_id", "")))
	if rep.get("neutral", false):
		# Mount Florida: the two clubs share the gate after the governing body's cut.
		var share := roundi(takings * 0.4)
		add(home, "gate", share)
		add(away, "gate", share)
	else:
		add(home, "gate", takings)
		Stadium.record(home, away, int(rep["attendance"]))


## League, cup and play-off prize money. Call before the season is rolled over.
static func season_prizes(career: CareerState) -> void:
	for comp in career.comps.values():
		if comp.is_league():
			var table := LeagueTable.build(career, comp)
			var band: Array = World.fin(comp.id)["prize"]
			for i in table.size():
				var t := i / float(maxi(table.size() - 1, 1))
				add(career.club(table[i]["club"]), "prize", roundi(lerpf(band[0], band[1], t)))
		elif comp.kind == "playoff":
			var w: String = comp.data.get("winner", "")
			if w != "":
				add(career.club(w), "prize", PLAYOFF_WIN)
		elif CUP_PRIZE.has(comp.id):
			var prizes: Dictionary = CUP_PRIZE[comp.id]
			for club_id in comp.club_ids:
				var reached := _furthest(career, comp, club_id)
				if prizes.has(reached):
					add(career.club(club_id), "prize", prizes[reached])
		elif comp.kind == "cup":
			var top := World.leagues_at(comp.country, 1)
			var pot: float = top[0]["fin"]["prize"][0] if not top.is_empty() else 0.0
			for club_id in comp.club_ids:
				var reached := _furthest(career, comp, club_id)
				if GENERIC_CUP.has(reached):
					add(career.club(club_id), "prize", roundi(pot * GENERIC_CUP[reached]))


## "WINNERS", "RUNNERS-UP", the last round label played, or "GROUP".
static func _furthest(career: CareerState, comp: Competition, club_id: String) -> String:
	var last: Fixture = null
	for f in career.comp_fixtures(comp.id):
		if f.played and f.involves(club_id) and (last == null or f.round > last.round):
			last = f
	if last == null:
		return ""
	if comp.data.get("winner", "") == club_id:
		return "WINNERS"
	if last.label == "FINAL":
		return "RUNNERS-UP"
	if Cups.is_group_round(comp, last.round):
		return "GROUP"
	return last.label


## Wages follow revenue, as in real football: each summer, before the players
## are repriced, every club's pay level (Club.wage_level, the user's included)
## moves toward the level that makes its wage bill WAGE_SHARE of its income
## (this season and last, averaged, so one cup run doesn't swing it) - or less,
## where running costs would leave less than WAGE_MARGIN of income spare. Rises
## close WAGE_RISE of the gap, cuts only WAGE_FALL (contracts are sticky) -
## unless the club is in the red: then no rises, and cuts of WAGE_FALL_RED.
## This is what stops surpluses piling up in the bank year after year.
const WAGE_SHARE := 0.6
const WAGE_RISE := 0.25
const WAGE_FALL := 0.1
## A club in the red gives no rises and cuts this much faster.
const WAGE_FALL_RED := 0.3
## The target never leaves less than this share of income after running costs...
const WAGE_MARGIN := 0.05
## ...nor goes below this share of income.
const WAGE_FLOOR := 0.3
const WAGE_LEVEL_MIN := 0.3
const WAGE_LEVEL_MAX := 4.0


## The annual wage bill a club should run on `inc` a year: WAGE_SHARE of it,
## but never more than what's left after running costs and a WAGE_MARGIN (in
## a costly league 60% would mean a loss every year), nor under WAGE_FLOOR.
static func wage_target(club: Club, inc: float) -> float:
	var target := minf(WAGE_SHARE * inc, inc - weekly_running(club) * 52.0 - WAGE_MARGIN * inc)
	return maxf(target, WAGE_FLOOR * inc)


## A new career's clubs start paying what they can afford. Generated wages
## follow rating and club size, which left lower-league sides paying 85-100%
## of their income from day one; with running costs on top they lost money
## every week, and review_wages' slow cuts (WAGE_FALL) took about five summers
## to catch up - five seasons with no transfer budget and the board counting
## weeks in the red. A club over its wage_target starts at the pay level that
## meets it; clubs under it are left alone (their surplus is review_wages'
## business, and the top clubs' early profits are by design).
static func calibrate_wages(career: CareerState) -> void:
	for club in career.clubs.values():
		calibrate_club(career, club)


## One club (also a background club given its squad: Background.materialize).
static func calibrate_club(career: CareerState, club: Club) -> void:
	if not in_game(club) or club.bg or club.player_ids.is_empty():
		return
	var target := wage_target(club, expected_weekly_income(club) * 52.0)
	# A few passes: wages at PlayerGenerator.WAGE_CAP don't fall with the
	# level until it takes them under the cap.
	for _pass in 4:
		var bill := weekly_wages(career, club) * 52.0
		if bill <= target * 1.01 or bill <= 0.0 or club.wage_level <= WAGE_LEVEL_MIN:
			return
		club.wage_level = clampf(snappedf(club.wage_level * target / bill, 0.001), WAGE_LEVEL_MIN, WAGE_LEVEL_MAX)
		for p in career.club_players(club.id):
			PlayerGenerator.reprice(p, club)


## Returns the user's club's change in pay level ("" if none worth a line).
static func review_wages(career: CareerState) -> String:
	var line := ""
	for club in career.clubs.values():
		if not in_game(club):
			continue
		var inc := float(income(club.fin))
		var seasons := 1
		if not club.fin_history.is_empty():
			inc += income(club.fin_history[club.fin_history.size() - 1]["fin"])
			seasons = 2
		inc /= seasons
		var bill := weekly_wages(career, club) * 52.0
		if inc <= 0.0 or bill <= 0.0:
			continue
		# Wages scale with the level, so this level hits the target.
		var want: float = club.wage_level * wage_target(club, inc) / bill
		var rate := WAGE_RISE if want > club.wage_level else WAGE_FALL
		if club.balance < 0:
			rate = 0.0 if want > club.wage_level else WAGE_FALL_RED
		var was: float = club.wage_level
		# Pay stops at the league's top rate, and so does the level: left to climb
		# out of sight, it would take years to come down when the money dries up.
		var top := maxf(PlayerGenerator.top_wage_level(club), WAGE_LEVEL_MIN)
		var level := clampf(snappedf(was + (want - was) * rate, 0.001), WAGE_LEVEL_MIN, WAGE_LEVEL_MAX)
		club.wage_level = minf(level, top)
		var pct := roundi((club.wage_level / was - 1.0) * 100.0)
		if club.id == career.user_club and absi(pct) >= 3:
			line = "PLAYERS' PAY %s %d%% IN LINE WITH %s." % ["RISES" if pct > 0 else "FALLS", absi(pct),
				"THE LEAGUE'S TOP RATE" if level > top else "THE CLUB'S INCOME"]
	return line


## Archive this season's ledger and start a fresh one.
static func close_season(career: CareerState) -> void:
	for club in career.clubs.values():
		if club.bg:
			continue  # No books in the background.
		club.fin_history.append({"s": career.season, "fin": club.fin.duplicate(), "bal": club.balance})
		club.fin = blank_ledger()


static func _money(v: int) -> String:
	var sign := "-" if v < 0 else ""
	var a := absi(v)
	if a >= 1000000:
		return "%s£%.2fM" % [sign, a / 1000000.0]
	return "%s£%dK" % [sign, roundi(a / 1000.0)]
