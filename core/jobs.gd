class_name Jobs
extends RefCounted
## The manager's job: board confidence, the sack, and offers from other clubs.
## State lives in CareerState.manager:
##   rep         manager reputation 1-100 (starts at the first club's reputation)
##   conf        board confidence 0-100 (starts at START_CONF)
##   unemployed  true after a sacking, until a new job is taken
##   offers      [{club, exp}] open job offers
##   clubs       [{season, club, day}] every appointment
##   won         comps already rewarded this season (so trophies count once)
##   week        last weekly check, out_since: day the manager was sacked
##
## CPU clubs have no visible managers (as in SWOS), but they still change them:
## a club well below where its reputation says it should be may sack its
## manager in-season, and more go at the end of the season. Each vacancy is
## offered to the user if the club suits his reputation. In a job, offers come
## only from clubs at least as big as yours (abroad: top divisions only, and
## less often), mostly in the summer; in-season, none in your first
## SETTLE_DAYS at a club and at most one every OFFER_GAP days, likelier when
## the board rates you. Out of work, offers come far more often (and one is
## guaranteed within a few weeks).
##
## Confidence moves with every match (results against expectation), drifts
## towards where the league position says it should be, and jumps for
## trophies and promotion. Below SACK_CONF after SACK_AFTER league games, or a
## disastrous season, and the user is sacked - as they are if the club stays
## in the red for RED_SACK_WEEKS (warnings first: _red_check). All of it counts
## only the user's own games when he took over mid-season (record).
##   red_since   day the club went into the red, red_warned  warnings given

const START_CONF := 60.0
const SACK_CONF := 15.0
const SACK_AFTER := 10
const OFFER_DAYS := 14
const MAX_OFFERS := 3
## Weekly chance an underachieving CPU club sacks its manager.
const VACANCY_CHANCE := 0.04
## Days a CPU club's new manager is safe from another sacking.
const NEW_MANAGER_DAYS := 120
## Weeks out of work before an offer is guaranteed.
const GUARANTEE_WEEKS := 4
## While in a job, during the season: no offers in your first months at a
## club, then at most one every OFFER_GAP days. Most offers come in the summer.
const SETTLE_DAYS := 120
const OFFER_GAP := 56
## Chance a suitable vacancy is offered to you in-season while employed
## (scaled by how the board rates you), and the factor for a club abroad.
const IN_SEASON_OFFER := 0.2
const ABROAD := 0.25


static func init(career: CareerState) -> void:
	var m := career.manager
	var club := career.club(career.user_club)
	m["rep"] = club.reputation if club != null else 30
	m["conf"] = START_CONF
	m["unemployed"] = false
	m["offers"] = []
	m["clubs"] = [{"season": career.season, "club": career.user_club, "day": career.date}]
	m["won"] = []
	m["week"] = career.date
	m["out_since"] = 0


## Fill in anything missing (older saves).
static func ensure(career: CareerState) -> void:
	if not career.manager.has("rep"):
		var name: String = career.manager.get("name", "MANAGER")
		init(career)
		career.manager["name"] = name


static func managing(career: CareerState) -> bool:
	return not career.manager.get("unemployed", false)


static func rep(career: CareerState) -> int:
	return int(career.manager.get("rep", 30))


static func conf(career: CareerState) -> float:
	return float(career.manager.get("conf", START_CONF))


static func _set_conf(career: CareerState, v: float) -> void:
	career.manager["conf"] = snappedf(clampf(v, 0.0, 100.0), 0.1)


static func _set_rep(career: CareerState, v: float) -> void:
	career.manager["rep"] = clampi(roundi(v), 1, 100)


static func mood(career: CareerState) -> String:
	var c := conf(career)
	if c >= 45:
		return "SECURE"
	if c >= 25:
		return "UNDER PRESSURE"
	return "ON THE BRINK"


## Where a club "should" finish: its reputation rank within its league.
static func target_pos(career: CareerState, club: Club) -> int:
	var league := career.league_of(club.id)
	if league == null:
		return 1
	var better := 0
	for id in league.club_ids:
		if career.club(id).reputation > club.reputation:
			better += 1
	return better + 1


static func _played(career: CareerState, league: Competition, club_id: String) -> int:
	var n := 0
	for f in career.club_fixtures(club_id):
		if f.played and f.comp_id == league.id:
			n += 1
	return n


## How the user is doing in his league: {"played", "pos", "joined"}. A manager who
## took over mid-season ("joined") is judged on his own games: played counts
## only those, and pos is his place in a table of the games since he arrived,
## or the real one if that's better. Otherwise the slump that got the last man
## sacked would get him sacked too.
static func record(career: CareerState, league: Competition, club_id: String) -> Dictionary:
	var hist: Array = career.manager.get("clubs", [])
	var since: int = int(hist[-1]["day"]) if not hist.is_empty() else 0
	var own := []
	var played := 0
	var joined := false
	for f in career.comp_fixtures(league.id):
		if not f.played:
			continue
		if f.date >= since:
			own.append(f)
			if f.involves(club_id):
				played += 1
		elif f.involves(club_id):
			joined = true
	var pos := LeagueTable.position_of(career, league, club_id)
	if joined and played > 0:
		var table := LeagueTable.build_from(career, league.club_ids, own)
		for i in table.size():
			if table[i]["club"] == club_id:
				pos = mini(pos, i + 1)
	return {"played": played, "pos": pos, "joined": joined}


# --- during the season --------------------------------------------------------------

## After one of the user's matches.
static func after_match(career: CareerState, f: Fixture) -> void:
	if not managing(career) or not f.involves(career.user_club) or not f.played:
		return
	var user := career.club(career.user_club)
	var opp := career.club(f.opponent(user.id))
	var comp: Competition = career.comps[f.comp_id]
	var res: String = f.result_for(user.id)
	var score := 1.0 if res == "W" else (0.5 if res == "D" else 0.0)
	var expected := clampf(0.5 + (user.reputation - opp.reputation) * 0.012, 0.1, 0.9)
	var weight := 8.0 if comp.is_league() else 4.0
	var delta := (score - expected) * weight
	if not comp.is_league() and f.winner() != "" and f.winner() == opp.id and opp.tier > user.tier and opp.country == user.country:
		delta -= 5.0  # Knocked out by a lower-division side.
	_set_conf(career, conf(career) + delta)


## Weekly: confidence drift, the sack, vacancies and offers.
static func after_day(career: CareerState) -> void:
	var m := career.manager
	var offers: Array = m.get("offers", [])
	for i in range(offers.size() - 1, -1, -1):
		if int(offers[i]["exp"]) < career.date:
			offers.remove_at(i)
	_trophies(career)
	if career.date - int(m.get("week", 0)) < 7:
		return
	m["week"] = career.date
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.date, "jobs"])
	if managing(career):
		var user := career.club(career.user_club)
		var league := career.league_of(user.id)
		if league != null:
			var own := record(career, league, user.id)
			var played: int = own["played"]
			var gap: int = target_pos(career, user) - int(own["pos"])
			if played >= 8:
				var desired := clampf(60.0 + gap * 6.0, 0.0, 95.0)
				_set_conf(career, conf(career) + (desired - conf(career)) * 0.15)
			# Only a side clearly below where it should be gets its manager sacked.
			if played >= SACK_AFTER and conf(career) < SACK_CONF and gap <= -3:
				sack(career, "AFTER A RUN OF POOR RESULTS")
				return
		if _red_check(career, user):
			return
	_vacancies(career, rng, false)
	if not managing(career):
		_unemployed_offers(career, rng)


## Weeks in the red the board will stand before you're out of a job. The clock starts
## when the balance goes negative, stops the moment it's back in the black,
## and starts afresh at a new club.
const RED_WARN_WEEKS := 13
const RED_FINAL_WEEKS := 26
const RED_SACK_WEEKS := 39


## Weeks the club has been in the red (-1 if it isn't).
static func red_weeks(career: CareerState) -> int:
	if not career.manager.has("red_since"):
		return -1
	return (career.date - int(career.manager["red_since"])) / 7


## Weekly: the board's patience with debt. Returns true if you were sacked.
static func _red_check(career: CareerState, user: Club) -> bool:
	var m := career.manager
	if user.balance >= 0:
		if int(m.get("red_warned", 0)) > 0:
			career.add_news("THE BOARD ARE RELIEVED: THE CLUB IS BACK IN THE BLACK.")
		m.erase("red_since")
		m.erase("red_warned")
		return false
	if not m.has("red_since"):
		m["red_since"] = career.date
		return false
	var weeks := red_weeks(career)
	var warned := int(m.get("red_warned", 0))
	if weeks >= RED_SACK_WEEKS:
		sack(career, "FOR KEEPING THE CLUB IN THE RED")
		m.erase("red_since")
		m.erase("red_warned")
		return true
	if weeks >= RED_FINAL_WEEKS and warned < 2:
		m["red_warned"] = 2
		career.add_news("FINAL WARNING: THE BOARD WILL SACK YOU IF THE CLUB IS STILL IN THE RED IN %d WEEKS. SELL PLAYERS OR CUT THE WAGE BILL." % (RED_SACK_WEEKS - weeks))
	elif weeks >= RED_WARN_WEEKS and warned < 1:
		m["red_warned"] = 1
		career.add_news("THE BOARD WANT THE CLUB OUT OF THE RED. IT HAS BEEN %d WEEKS - SELL PLAYERS OR CUT THE WAGE BILL." % weeks)
	return false


## Cup, European and continental wins lift confidence and reputation (once per competition).
static func _trophies(career: CareerState) -> void:
	if not managing(career):
		return
	var won: Array = career.manager.get("won", [])
	for comp in career.comps.values():
		if comp.is_league() or won.has(comp.id):
			continue
		if comp.data.get("winner", "") == career.user_club:
			won.append(comp.id)
			career.manager["won"] = won
			_set_conf(career, conf(career) + 20.0)
			_set_rep(career, rep(career) + (8 if comp.kind in ["euro", "cont"] else 6))


## CPU clubs well below target may part company with their manager - but not
## again within NEW_MANAGER_DAYS of the last time (manager["cpu_sacked"]:
## club id -> day, pruned as the grace runs out).
static func _vacancies(career: CareerState, rng: RandomNumberGenerator, end_of_season: bool) -> void:
	var sacked: Dictionary = career.manager.get("cpu_sacked", {})
	for id in sacked.keys():
		if career.date - int(sacked[id]) >= NEW_MANAGER_DAYS:
			sacked.erase(id)
	career.manager["cpu_sacked"] = sacked
	for comp in career.comps.values():
		# Background leagues have no jobs to offer (and building their tables
		# every day was most of a day's work).
		if not comp.is_league() or comp.data.has("sched"):
			continue
		var n: int = comp.club_ids.size()
		if n < 4:
			continue
		var table := LeagueTable.build(career, comp)
		if table.is_empty() or (not end_of_season and int(table[0]["pl"]) < 8):
			continue
		for i in table.size():
			var club := career.club(table[i]["club"])
			if club.id == career.user_club and managing(career):
				continue
			var shortfall := (i + 1) - target_pos(career, club)
			if shortfall < (4 if end_of_season else 5) or i + 1 <= n / 2:
				continue
			# A new manager gets time before the board can act again.
			if career.date - int(sacked.get(club.id, -NEW_MANAGER_DAYS)) < NEW_MANAGER_DAYS:
				continue
			if rng.randf() < (0.3 if end_of_season else VACANCY_CHANCE):
				sacked[club.id] = career.date
				if Finance.in_game(club) and club.country == career.club(career.user_club).country:
					career.add_news("%s HAVE SACKED THEIR MANAGER" % club.name, true)
				_vacancy(career, club, rng, end_of_season)


## A job going: offer it to the user if he suits the club.
static func _vacancy(career: CareerState, club: Club, rng: RandomNumberGenerator, summer: bool) -> void:
	var offers: Array = career.manager.get("offers", [])
	if offers.size() >= MAX_OFFERS or club.id == career.user_club or not Finance.in_game(club):
		return
	for o in offers:
		if o["club"] == club.id:
			return
	var r := rep(career)
	var out := not managing(career)
	if not wanted(career, club):
		return
	var lo := r - (35 if out else 20)
	var hi := r + (2 if out else 8)
	if not out:
		# In a job you only hear from clubs at least as big as your own.
		lo = maxi(lo, career.club(career.user_club).reputation - 2)
	if club.reputation < lo or club.reputation > hi:
		return
	var chance := 1.0 if out else 0.6
	if not out and not summer:
		# Settled in a job, mid-season: offers are rare, and come to managers
		# the board rates.
		var m := career.manager
		var hist: Array = m.get("clubs", [])
		var since: int = int(hist[-1]["day"]) if not hist.is_empty() else 0
		if career.date - since < SETTLE_DAYS or career.date < int(m.get("next_offer", 0)):
			return
		chance = IN_SEASON_OFFER * clampf((conf(career) - 20.0) / 50.0, 0.2, 1.2)
	if not out and club.country != career.club(career.user_club).country:
		# Clubs abroad only come for you from their top division.
		if club.tier > 1:
			return
		chance *= ABROAD
	if rng.randf() > chance:
		return
	if not out and not summer:
		career.manager["next_offer"] = career.date + OFFER_GAP
	_offer(career, club, summer)


## Which offers the manager will hear about while in a job (JOBS screen):
## "all", "bigger" (only clubs with a higher reputation than yours) or "none".
## Out of work, every offer gets through.
const FILTERS := ["all", "bigger", "none"]
const FILTER_NAMES := {"all": "ALL CLUBS", "bigger": "BIGGER CLUBS ONLY", "none": "NONE - NOT INTERESTED"}


static func filter(career: CareerState) -> String:
	return career.manager.get("filter", "all")


## Cycle the filter, dropping open offers it now rules out.
static func next_filter(career: CareerState) -> void:
	var f: String = FILTERS[(FILTERS.find(filter(career)) + 1) % FILTERS.size()]
	career.manager["filter"] = f
	var offers: Array = career.manager.get("offers", [])
	for i in range(offers.size() - 1, -1, -1):
		if not wanted(career, career.club(offers[i]["club"])):
			offers.remove_at(i)


static func wanted(career: CareerState, club: Club) -> bool:
	if not managing(career):
		return true
	match filter(career):
		"none":
			return false
		"bigger":
			return club.reputation > career.club(career.user_club).reputation
	return true


static func _offer(career: CareerState, club: Club, summer: bool) -> void:
	var offers: Array = career.manager.get("offers", [])
	# Summer offers must survive the jump to the new season.
	offers.append({"club": club.id, "exp": career.date + (OFFER_DAYS + 60 if summer else OFFER_DAYS)})
	career.manager["offers"] = offers
	career.add_news("JOB OFFER: %s WANT YOU AS THEIR NEW MANAGER" % club.name)


## Out of work: clubs at or below your level come calling.
static func _unemployed_offers(career: CareerState, rng: RandomNumberGenerator) -> void:
	var offers: Array = career.manager.get("offers", [])
	var weeks := (career.date - int(career.manager.get("out_since", career.date))) / 7
	var chance := 0.35 + (1.0 if weeks >= GUARANTEE_WEEKS and offers.is_empty() else 0.0)
	if offers.size() >= MAX_OFFERS or rng.randf() >= chance:
		return
	var r := rep(career)
	var pool := []
	for c in career.clubs.values():
		if c.id != career.user_club and Finance.in_game(c) and c.reputation <= r + 2 and c.reputation >= r - 35:
			pool.append(c)
	if pool.is_empty():
		for c in career.clubs.values():
			if c.id != career.user_club and Finance.in_game(c) and c.reputation <= r + 10:
				pool.append(c)
	if not pool.is_empty():
		_offer(career, pool[rng.randi() % pool.size()], false)


# --- the sack and new jobs -----------------------------------------------------------

static func sack(career: CareerState, why: String) -> void:
	var club := career.club(career.user_club)
	ManagementRecord.mark_sacked(career)
	career.manager["unemployed"] = true
	career.manager["out_since"] = career.date
	_set_rep(career, rep(career) - 8)
	career.add_news("YOU HAVE BEEN SACKED BY %s %s" % [club.name, why])
	for b in career.transfers["bids"]:
		if b["status"] in ["pending", "countered", "terms"]:
			b["status"] = "failed"
			b["note"] = "YOU LEFT THE CLUB"
	for o in career.transfers["offers"]:
		if o["status"] == "open":
			o["status"] = "failed"
			o["note"] = "YOU LEFT THE CLUB"
	club.remove_meta("pick_day")


static func accept(career: CareerState, club_id: String) -> String:
	var offers: Array = career.manager.get("offers", [])
	var found := -1
	for i in offers.size():
		if offers[i]["club"] == club_id:
			found = i
	if found < 0:
		return "THAT OFFER HAS GONE"
	var old := career.club(career.user_club)
	if managing(career):
		sack_quietly(career)
	var club := career.club(club_id)
	ManagementRecord.mark_move(career, club)
	career.user_club = club_id
	# The manager's country is always in full: any background part of it
	# (lower divisions, or all of it) comes to life.
	Background.materialize_country(career, club.country)
	career.manager["unemployed"] = false
	career.manager["offers"] = []
	career.manager["won"] = []
	# A new club's debts start a fresh clock (_red_check).
	career.manager.erase("red_since")
	career.manager.erase("red_warned")
	_set_conf(career, START_CONF)
	var hist: Array = career.manager.get("clubs", [])
	hist.append({"season": career.season, "club": club_id, "day": career.date})
	career.manager["clubs"] = hist
	# Your old transfer business stays behind.
	for k in career.transfers["list"].keys():
		var p := career.player(int(k))
		if p != null and p.club_id == old.id:
			Transfers.unlist(career, p.id)
	LineupAI.fill_gaps(career, club)
	LineupAI.repair(career, club)
	# The record counts only games from here on.
	ManagementRecord.mark_squad(career, club)
	career.add_news("YOU ARE THE NEW MANAGER OF %s!" % club.name)
	return ""


## Walking out for a new job: old club's live transfer business is cancelled.
static func sack_quietly(career: CareerState) -> void:
	for b in career.transfers["bids"]:
		if b["status"] in ["pending", "countered", "terms"]:
			b["status"] = "failed"
			b["note"] = "YOU LEFT THE CLUB"
	for o in career.transfers["offers"]:
		if o["status"] == "open":
			o["status"] = "failed"
			o["note"] = "YOU LEFT THE CLUB"
	career.club(career.user_club).remove_meta("pick_day")


static func reject(career: CareerState, club_id: String) -> void:
	var offers: Array = career.manager.get("offers", [])
	for i in range(offers.size() - 1, -1, -1):
		if offers[i]["club"] == club_id:
			offers.remove_at(i)


# --- the end of the season ------------------------------------------------------------

## Judge the season (before the rollover): reputation, confidence, maybe the sack;
## then the summer wave of vacancies.
static func end_of_season(career: CareerState, rev: Dictionary) -> void:
	if managing(career):
		var user := career.club(career.user_club)
		var target := target_pos(career, user)
		var pos := int(rev.get("user_pos", target))
		var gap := target - pos
		var up: bool = rev["promoted"].has(user.id)
		var down: bool = rev["relegated"].has(user.id)
		var mine := career.league_of(user.id)
		if mine != null:
			var own := record(career, mine, user.id)
			if own["joined"]:
				# Took over mid-season: judged on his own games, and not at all
				# marked down on too few of them.
				gap = target - int(own["pos"]) if int(own["played"]) >= SACK_AFTER else maxi(target - pos, 0)
				down = down and gap <= -3
		var r := float(rep(career)) + clampi(gap, -5, 5)
		if up:
			r += 5
		if down:
			r -= 6
		_set_rep(career, r)
		var league := career.league_of(user.id)
		var n: int = league.club_ids.size() if league != null else 20
		if (down and target < n - 2) or gap <= -6:
			sack(career, "AFTER A DISAPPOINTING SEASON")
		else:
			_set_conf(career, clampf(START_CONF + gap * 4.0 + (25.0 if up else 0.0), 30.0, 95.0))
	career.manager["won"] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, "summer jobs"])
	_vacancies(career, rng, true)
