class_name Standing
extends RefCounted
## How a club's and a country's standing grows or shrinks over a career.
##
## Country: as it moves up or down the European ranking, its clubs' money
## follows, like TV deals renegotiated over a few years. Each summer its
## standing (kept in career.euro["st"]) closes SMOOTH of the gap to the
## starting coefficient of whichever country held its new rank when the
## career began. Rank rather than the raw coefficient, so the simulated
## seasons' overall drift can't inflate or starve everyone (one nation rising
## pushes another down); smoothed, so a big climb takes 3-5 seasons to pay.
##   factor = (standing / its own starting coefficient) ^ POW[kind],
## clamped to [MIN_FACTOR, MAX_FACTOR]. TV money moves most, then sponsorship;
## crowds and wages least, so a rising nation's clubs come out genuinely
## better off (and a falling one's worse). Every career starts at 1.0, and
## nothing changes between rollovers.
##
## Club: every summer each club's reputation moves towards the level its
## season earned: the reputation of the club that "should" finish where it
## did (the league's reputations, best first, by position), plus a bonus for
## European points above its country's usual (EURO_REP a point). It closes RATE of the gap (at
## least a point once the gap is a point), at most MAX_STEP a season. A club can't climb above its country's ceiling:
## the best reputation in its country at the start plus CEILING_MARGIN, which
## rises and falls with the coefficient on the world's own reputation-vs-
## coefficient curve (CEILING_SLOPE per e-fold, fitted to the data). A club
## that does clearly better in Europe than it usually does also lifts its
## own ceiling (Club.euro_lift, see LIFT_*), so a giant-killer from
## a tiny nation can outgrow it without waiting for the whole country.

const POW := {"tv": 1.0, "com": 0.5, "crowd": 0.25, "wage": 0.25}
const MIN_FACTOR := 0.5
const MAX_FACTOR := 2.5
## Share of the gap to its new rank's level a country's standing closes each summer.
const SMOOTH := 0.35
const RATE := 0.3
const MAX_STEP := 2
const MIN_REP := 5
const MAX_REP := 99
const CEILING_MARGIN := 3
## Reputation per European coefficient point above the country's per-club average.
const EURO_REP := 0.4
## A club's own ceiling lift (Club.euro_lift) from European points more than
## LIFT_MARGIN above its own usual (its previous four seasons' average):
## LIFT_PER_POINT a point, at most LIFT_STEP a season and LIFT_MAX in all;
## any other season fades it by LIFT_FADE.
const LIFT_MARGIN := 2.0
const LIFT_PER_POINT := 1.0
const LIFT_STEP := 4
const LIFT_MAX := 15
const LIFT_FADE := 1

## Country code -> its standing (the starting coefficient at its current rank)
## over its own starting coefficient, refreshed from the career.
static var _ratio: Dictionary = {}
## Country code -> its standing, as a coefficient.
static var _standing: Dictionary = {}
static var _slope := -1.0


## Back to neutral (a new career, before its coefficients exist).
static func reset() -> void:
	_ratio = {}
	_standing = {}


## Read the countries' standings from the career (new career, loaded save).
static func refresh(career: CareerState) -> void:
	reset()
	var st: Dictionary = career.euro.get("st", {})
	for code in Europe.ranking(career):
		var base := base_coeff(code)
		if base <= 0.0:
			continue
		_standing[code] = float(st.get(code, base))
		_ratio[code] = _standing[code] / base


## The summer move (after Europe.update_coeffs): every ranked country's
## standing closes SMOOTH of the gap to its new rank's starting coefficient.
static func advance(career: CareerState) -> void:
	var ranked := Europe.ranking(career)
	var by_rank := []
	for code in ranked:
		by_rank.append(base_coeff(code))
	by_rank.sort()
	by_rank.reverse()
	var st: Dictionary = career.euro.get("st", {})
	for i in ranked.size():
		var code: String = ranked[i]
		var now := float(st.get(code, base_coeff(code)))
		st[code] = snappedf(now + (by_rank[i] - now) * SMOOTH, 0.001)
	career.euro["st"] = st
	refresh(career)


## A country's coefficient when every career starts (Europe.init_coeffs).
static func base_coeff(code: String) -> float:
	if Europe.COEFF_2026.has(code):
		var t := 0
		for v in Europe.COEFF_2026[code]:
			t += int(v)
		return t / 1000.0
	var per := roundi(float(World.country(code).get("coeff", 1.0)) / 5.0 * 1000.0)
	return per * 5 / 1000.0


## Money factor for a country: kind is "tv", "com", "crowd" or "wage".
static func factor(code: String, kind: String) -> float:
	var r: float = _ratio.get(code, 1.0)
	if r == 1.0:
		return 1.0
	return clampf(pow(r, POW[kind]), MIN_FACTOR, MAX_FACTOR)


## The highest reputation a club in this country can grow to now.
static func ceiling(_career: CareerState, code: String) -> int:
	var top := 0
	for l in World.leagues_at(code, 1):
		for d in l["defs"]:
			top = maxi(top, int(d["rep"]))
	var lift := 0.0
	var base := base_coeff(code)
	if _standing.has(code):
		lift = slope() * (log(maxf(_standing[code], 1.0)) - log(maxf(base, 1.0)))
	return clampi(top + CEILING_MARGIN + roundi(lift), MIN_REP, MAX_REP)


## Reputation gained per e-fold of coefficient: least squares over every
## country's best top-division reputation against log(coefficient).
static func slope() -> float:
	if _slope >= 0.0:
		return _slope
	var xs := []
	var ys := []
	for n in World.countries():
		var top := World.leagues_at(n["code"], 1)
		if n.get("banned", false) or top.is_empty() or not World.is_uefa(n["code"]):
			continue
		var best := 0
		for d in top[0]["defs"]:
			best = maxi(best, int(d["rep"]))
		xs.append(log(maxf(float(n.get("coeff", 1.0)), 1.0)))
		ys.append(float(best))
	var mx := 0.0
	var my := 0.0
	for i in xs.size():
		mx += xs[i]
		my += ys[i]
	mx /= xs.size()
	my /= xs.size()
	var num := 0.0
	var den := 0.0
	for i in xs.size():
		num += (xs[i] - mx) * (ys[i] - my)
		den += (xs[i] - mx) * (xs[i] - mx)
	_slope = maxf(num / den, 0.0) if den > 0.0 else 0.0
	return _slope


## Catching up: a club below the reputation floor of the league it will play
## in next season (the lowest of the others there) - promoted, or still
## smaller than its division after going up - aims at least for that floor
## and closes CATCH_UP_RATE of the gap, up to CATCH_UP_STEP a season. Without
## it a club promoted three times in a row (MAX_STEP a season, and nothing at
## all for winning the bottom division) kept a fourth-tier reputation, with
## the crowds, income and transfer pull to match, for the best part of a
## decade. Relegated clubs fall at the usual rate. Only a club just promoted,
## or still CATCH_UP_GAP or more below the floor: the smallest club of any
## league would otherwise creep up to the next-smallest every year.
const CATCH_UP_RATE := 0.5
const CATCH_UP_STEP := 4
const CATCH_UP_GAP := 3
## Breaking into Europe (or the continental cups): a club that qualified for
## next season without playing in it this season aims QUALIFY_REP higher -
## usually one point. Not every qualifier, every year: clubs that are always
## there would creep up a point a summer all the way to the ceiling.
const QUALIFY_REP := 2.0


## Move every club's reputation for the season just played. Call after
## Europe.update_coeffs and before the league moves and the comps are reset.
## `euro_points` includes continental points outside Europe; `country_avg`
## gives those countries' usual (their entrants' average this season).
## `moves` (club id -> next season's league, from SeasonRollover.review) is
## for catching up; `qualified` (club id -> true) the clubs breaking into
## Europe (QUALIFY_REP). Returns {club id: change} for clubs that moved.
static func drift(career: CareerState, tables: Dictionary, euro_points: Dictionary, country_avg: Dictionary = {}, moves: Dictionary = {}, qualified: Dictionary = {}) -> Dictionary:
	var ceilings := {}
	var changes := {}
	for club in career.clubs.values():
		club.rep_trend = 0
	# Next season's leagues, and the two lowest reputations in each (before
	# anything moves) among clubs staying or coming down: a club's floor is
	# the lowest of the others. (Not other promoted clubs: going up together,
	# the smaller one would be the bigger one's floor.)
	var lowest := {}
	for league_id in tables:
		for id in tables[league_id]:
			var nxt: String = moves.get(id, career.club(id).league)
			if moves.has(id) and int(World.league(nxt)["tier"]) < career.club(id).tier:
				continue
			var two: Array = lowest.get(nxt, [])
			two.append(career.club(id).reputation)
			two.sort()
			lowest[nxt] = two.slice(0, 2)
	for league_id in tables:
		var ids: Array = tables[league_id]
		var reps := []
		for id in ids:
			reps.append(career.club(id).reputation)
		reps.sort()
		reps.reverse()
		for pos in ids.size():
			var club: Club = career.club(ids[pos])
			var code := club.country
			if not ceilings.has(code):
				ceilings[code] = ceiling(career, code)
			var pts := float(euro_points.get(club.id, 0.0))
			# Measured against the club's own record (its previous four
			# seasons' average): only doing better than usual counts, so a
			# club that always wins its weak league and plays in Europe
			# doesn't grow for ever just for being itself.
			var usual := maxf(0.0, (Europe.club_own(career, club.id) - pts) / 4.0)
			# Doing clearly better lifts this club's own ceiling; any other
			# season fades it (no ratchet: it lasts only while the club keeps
			# beating its own record).
			var over := pts - usual - LIFT_MARGIN
			if over > 0.0:
				club.euro_lift = mini(LIFT_MAX, club.euro_lift + mini(LIFT_STEP, maxi(1, roundi(over * LIFT_PER_POINT))))
			else:
				club.euro_lift = maxi(0, club.euro_lift - LIFT_FADE)
			# Sustained European success (against the country's usual entrant)
			# keeps the reputation up, within the ceiling.
			# Europe: the coefficient's per-club average; elsewhere, this
			# season's average continental points of the country's entrants.
			var avg: float = float(country_avg[code]) if country_avg.has(code) else Europe.country_coeff(career, code) / 5.0
			var target := float(reps[pos]) + maxf(0.0, pts - avg) * EURO_REP
			if qualified.has(club.id):
				target += QUALIFY_REP
			var up := moves.has(club.id) and int(World.league(moves[club.id])["tier"]) < club.tier
			var two: Array = lowest.get(moves.get(club.id, club.league), [])
			var floor_rep := 0
			if not two.is_empty():
				# A club staying is in its own list: skip it.
				floor_rep = two[1] if not up and two[0] == club.reputation and two.size() > 1 else two[0]
			var catching_up := club.reputation < floor_rep and (up or club.reputation <= floor_rep - CATCH_UP_GAP)
			if catching_up:
				target = maxf(target, floor_rep)
			target = minf(target, mini(MAX_REP, ceilings[code] + club.euro_lift))
			# RATE of the gap, but at least a point once it's a point or more.
			var gap := target - club.reputation
			var step := 0
			if absf(gap) >= 1.0:
				if catching_up and gap > 0.0:
					step = clampi(roundi(gap * CATCH_UP_RATE), 1, CATCH_UP_STEP)
				else:
					step = signi(roundi(gap)) * clampi(maxi(1, roundi(absf(gap) * RATE)), 1, MAX_STEP)
			var rep := clampi(club.reputation + step, MIN_REP, MAX_REP)
			club.rep_trend = rep - club.reputation
			if rep != club.reputation:
				changes[club.id] = rep - club.reputation
				club.reputation = rep
	return changes
