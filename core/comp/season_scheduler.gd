class_name SeasonScheduler
extends RefCounted
## Creates the season's league competitions and fixture lists for every nation.
##   Scotland keeps its bespoke formats:
##     Premiership: triple round robin (33 rounds, 16/17 home each) then the split (5 rounds).
##     Championship / League One / League Two: quadruple round robin (36 rounds,
##     exactly 2 home + 2 away against every opponent, 18H/18A).
##   Every other league is a `rounds`-fold round robin (usually home and away).
## FixtureOptimizer orders each so nobody plays 3 home or 3 away in a row.
## League games are on Saturdays; leagues with more rounds than that add
## Wednesday rounds spread through the season.

const PREM_SPLIT_ROUND := 33
const PREM_ROUNDS := 38
const LOWER_ROUNDS := 36
## Saturdays used before midweek rounds are added.
const MAX_SATURDAYS := 38
const WED := 3


static func build_leagues(career: CareerState, rng: RandomNumberGenerator) -> void:
	var sats := DateUtil.season_saturdays(career.season)
	var user: Club = career.clubs.get(career.user_club)
	var user_country: String = user.country if user != null else ""
	var members := {}
	for club in career.clubs.values():
		if not members.has(club.league):
			members[club.league] = []
		members[club.league].append(club.id)
	for l in World.leagues():
		if l["no_league"]:
			continue
		var comp := Competition.new()
		comp.id = l["id"]
		comp.name = l["name"]
		comp.short_name = l["short"]
		comp.tier = l["tier"]
		comp.country = l["country"]
		comp.club_ids = members.get(comp.id, [])
		comp.club_ids.sort()
		if comp.club_ids.size() < 2:
			continue
		career.comps[comp.id] = comp
		var rounds: Array
		if comp.country == World.HOME:
			if comp.tier == 1:
				comp.split_round = PREM_SPLIT_ROUND
				rounds = premiership_rounds(comp.club_ids, rng)
			else:
				rounds = lower_league_rounds(comp.club_ids, rng)
		else:
			rounds = league_rounds(comp.club_ids, l["rounds"], rng)
		var extra := 0
		if comp.country != World.HOME and l.has("split"):
			# Reserve dates for the post-split rounds (see LeagueSplit).
			extra = LeagueSplit.extra_rounds(l)
			comp.split_round = rounds.size()
		var dates := league_dates(career.season, sats, rounds.size() + extra)
		if extra > 0:
			comp.data["split_dates"] = dates.slice(rounds.size())
		# A background league away from the manager: a compact schedule
		# (CareerState.sched), not Fixture objects.
		if Background.background_league(career, comp.id) and not l.has("split"):
			var s := PackedInt32Array()
			for r in rounds.size():
				for p in rounds[r]:
					s.append_array([r + 1, dates[r], comp.club_ids.find(p[0]), comp.club_ids.find(p[1]), -1, -1])
			career.set_sched(comp, s, 0)
			continue
		for r in rounds.size():
			for p in rounds[r]:
				career.add_fixture(comp, r + 1, "MATCHDAY %d" % (r + 1), dates[r], p[0], p[1])


## 33 rounds: S, mirror(S), S -> every club 16 or 17 at home.
static func premiership_rounds(ids: Array, rng: RandomNumberGenerator) -> Array:
	return FixtureOptimizer.season(ids, 3, rng)


## 36 rounds: S, mirror(S), S, mirror(S) => 2H + 2A per opponent, 18H/18A.
static func lower_league_rounds(ids: Array, rng: RandomNumberGenerator) -> Array:
	return FixtureOptimizer.season(ids, 4, rng)


## `blocks` round robins. An odd-sized league gets a rest ("-") each round.
static func league_rounds(ids: Array, blocks: int, rng: RandomNumberGenerator) -> Array:
	if ids.size() % 2 == 0:
		return FixtureOptimizer.season(ids, blocks, rng)
	var rounds := FixtureOptimizer.season(ids + ["-"], blocks, rng)
	for r in rounds:
		for i in range(r.size() - 1, -1, -1):
			if r[i][0] == "-" or r[i][1] == "-":
				r.remove_at(i)
	return rounds


## Matchday dates: Saturdays, plus evenly spread Wednesdays (September to
## April, away from the winter break) when a league has more rounds than that.
static func league_dates(season: int, sats: Array, n: int) -> Array:
	if n <= mini(sats.size(), MAX_SATURDAYS):
		return sats.slice(0, n)
	var use := mini(sats.size(), MAX_SATURDAYS)
	var out: Array = sats.slice(0, use)
	var weds := []
	var day := DateUtil.nth_weekday(season, 9, WED, 1)
	var end := DateUtil.from_ymd(season + 1, 4, 30)
	while day <= end:
		var d := DateUtil.to_dict(day)
		if not (d["month"] == 1 and d["day"] <= 14) and not (d["month"] == 12 and d["day"] >= 20):
			weds.append(day)
		day += 7
	var extra := n - use
	for i in extra:
		out.append(weds[int((i + 0.5) * weds.size() / float(extra))])
	out.sort()
	return out
