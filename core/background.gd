class_name Background
extends RefCounted
## Background leagues: clubs away from the manager's career (every nation the
## world data marks "bg") have no players until something needs them - like
## SWOS, which kept the rest of the world on disk. Until then a club is a
## name and a strength, and its matches are settled from that strength alone:
## Poisson goals from the two sides' level (club_mean + XI_UPLIFT), with the
## same tapered star gap as MatchEngine.edge and A fitted to the engine's
## measured win rates by XI gap (within 3 points from level to a full star),
## and home / away rates giving 44 / 25 / 31% and 2.7 goals between equals.
##
## A club gets its players (materialize, from a seed of its own, so it's the
## same squad whenever it happens) when the manager looks at it, works in its
## country, or it enters a continental competition. From then on it's a full
## club for good. Finances, transfers, squad cover and the summer top-up all
## leave background clubs alone.

const HOME_GOALS := 1.50
const AWAY_GOALS := 1.22
const A := 0.86
## A first XI sits this far above the squad's usual level (PlayerGenerator.make_squad).
const XI_UPLIFT := 0.3


static func is_bg(club: Club) -> bool:
	return club != null and club.bg


## Is this league played in the background this season? Everything except
## the manager's own country (every division) and Europe's top divisions,
## where national teams and the transfer market mostly live.
static func background_league(career: CareerState, league_id: String) -> bool:
	var l := World.league(league_id)
	if l.is_empty() or l.get("no_league", false):
		return false
	var user: Club = career.clubs.get(career.user_club)
	if user != null and l["country"] == user.country:
		return false
	return not (World.is_uefa(l["country"]) and int(l["tier"]) == 1)


## Take a club back into the background: its players leave the game (out of
## any national squad too, CareerState.drop_player). For clubs that drop into
## a background league and aren't needed (not the manager's, not in a
## continental competition), so squads don't pile up season after season.
static func dematerialize(career: CareerState, club: Club) -> void:
	if club == null or club.bg:
		return
	for pid in club.player_ids.duplicate():
		career.drop_player(pid)
	club.player_ids = []
	club.selection = Selection.new()
	club.bg = true


## After the summer's league moves: every club where this season says it
## belongs - players for those in full leagues, the background for the rest
## (keeping the manager's club and anyone in a European or continental cup).
static func settle_clubs(career: CareerState) -> void:
	var keep := {career.user_club: true}
	for comp in career.comps.values():
		if comp.kind in ["euro", "cont"]:
			for id in comp.club_ids:
				keep[id] = true
	for club in career.clubs.values():
		if World.league(club.league).get("no_league", false) and club.league != World.POOL:
			continue
		if club.league == World.POOL:
			continue
		if background_league(career, club.league):
			if not club.bg and not keep.has(club.id):
				dematerialize(career, club)
		elif club.bg:
			materialize(career, club)


## A side's level in stars: the usual level for a background club, the best
## eleven's average for one with players.
static func level(career: CareerState, club: Club) -> float:
	if club.bg:
		return PlayerGenerator.club_mean(club) + XI_UPLIFT
	var r := career.club_players(club.id).filter(func(p): return p.is_available()).map(func(p): return p.rating)
	if r.is_empty():
		return PlayerGenerator.club_mean(club)
	r.sort()
	r.reverse()
	var t := 0.0
	for x in r.slice(0, 11):
		t += x
	return t / mini(11, r.size())


## Give a background club its players (no-op for a full club).
static func materialize(career: CareerState, club: Club) -> void:
	if club == null or not club.bg:
		return
	club.bg = false
	var rng := RandomNumberGenerator.new()
	# Seeded by club and season: the same squad whenever it happens that
	# season, a fresh one if the club comes back from the background later.
	rng.seed = hash([career.seed, club.id, career.season, "squad"])
	PlayerGenerator.make_squad(career, club, rng)
	Finance.calibrate_club(career, club)
	club.balance = Finance.starting_balance(club)
	club.fin = Finance.blank_ledger()
	LineupAI.auto_select(career, club)


## Every club of a country (the manager's own, so all its opponents are real),
## and its compact league schedules turned into real fixtures, results so far
## kept (a job taken there mid-season).
static func materialize_country(career: CareerState, code: String) -> void:
	for club in career.clubs.values():
		if club.bg and club.country == code:
			materialize(career, club)
	for comp in career.compact_comps():
		if comp.country != code:
			continue
		var s := career.sched(comp)
		var stride := CareerState.SCHED_STRIDE
		comp.data.erase("sched")
		comp.data.erase("sched_at")
		for i in s.size() / stride:
			var b := i * stride
			var f := career.add_fixture(comp, s[b], "MATCHDAY %d" % s[b], s[b + 1], comp.club_ids[s[b + 2]], comp.club_ids[s[b + 3]])
			if s[b + 4] >= 0:
				f.played = true
				f.hg = s[b + 4]
				f.ag = s[b + 5]


## Does this fixture get settled in the background (either side has no players)?
static func settles(career: CareerState, f: Fixture) -> bool:
	return is_bg(career.club(f.home)) or is_bg(career.club(f.away))


## Play a background fixture: the score (with extra time and penalties when a
## knockout needs a winner, `agg` the first leg as [home goals, away goals]
## for the home side of this leg).
static func play(career: CareerState, f: Fixture, opts: Dictionary) -> void:
	if f.played:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, f.id, f.date, "bg"])
	var gap: float = MatchEngine._gap(level(career, career.club(f.home)) - level(career, career.club(f.away)))
	var neutral: bool = opts.get("neutral", false)
	var lh := (HOME_GOALS + AWAY_GOALS) / 2.0 if neutral else HOME_GOALS
	var la := (HOME_GOALS + AWAY_GOALS) / 2.0 if neutral else AWAY_GOALS
	lh *= exp(A * gap)
	la *= exp(-A * gap)
	f.hg = _poisson(lh, rng)
	f.ag = _poisson(la, rng)
	if opts.get("need_winner", false):
		var agg: Array = opts.get("agg", [0, 0])
		if f.hg + int(agg[0]) == f.ag + int(agg[1]):
			f.et = true
			f.hg += _poisson(lh / 3.0, rng)
			f.ag += _poisson(la / 3.0, rng)
			if f.hg + int(agg[0]) == f.ag + int(agg[1]):
				f.ph = 3 + rng.randi_range(0, 2)
				f.pa = f.ph + (1 if rng.randf() < 0.5 else -1)
				if f.pa < 0:
					f.pa = 0
	f.played = true


## A compact league's matches up to `day` (CareerState.sched).
static func play_due(career: CareerState, comp: Competition, day: int) -> void:
	var s := career.sched(comp)
	var at := int(comp.data.get("sched_at", 0))
	var stride := CareerState.SCHED_STRIDE
	var played := false
	while at * stride < s.size() and s[at * stride + 1] <= day:
		var b := at * stride
		var home: Club = career.club(comp.club_ids[s[b + 2]])
		var away: Club = career.club(comp.club_ids[s[b + 3]])
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([career.seed, comp.id, at, "bg"])
		var gap: float = MatchEngine._gap(level(career, home) - level(career, away))
		s[b + 4] = _poisson(HOME_GOALS * exp(A * gap), rng)
		s[b + 5] = _poisson(AWAY_GOALS * exp(-A * gap), rng)
		at += 1
		played = true
	if played:
		career.set_sched(comp, s, at)


static func _poisson(l: float, rng: RandomNumberGenerator) -> int:
	var limit := exp(-l)
	var k := 0
	var p := rng.randf()
	while p > limit and k < 12:
		k += 1
		p *= rng.randf()
	return k
