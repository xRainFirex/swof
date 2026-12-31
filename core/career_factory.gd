class_name CareerFactory
extends RefCounted
## Builds a brand-new career: clubs, generated squads, fixtures and lineups.
## add_missing_clubs brings an older save up to date when the world grows.

## New careers start in the real current season, 2026/27.
const START_SEASON := 2026


static func create(user_club: String, seed: int, season: int = START_SEASON, manager: Dictionary = {}) -> CareerState:
	var c := CareerState.new()
	c.seed = seed
	c.season = season
	c.user_club = user_club
	# Draw headlines written while building are dated at the start of the season.
	c.date = DateUtil.from_ymd(season, 7, 1)
	if not manager.is_empty():
		c.manager = manager.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	# Every career starts with the world's money as it is (Standing at 1.0).
	Standing.reset()
	for d in ClubData.load_defs():
		var club := Club.from_def(d)
		club.balance = Finance.starting_balance(club)
		# Full players only where the career is: the manager's country and
		# Europe's top divisions (Background.background_league).
		club.bg = Background.background_league(c, club.league)
		c.clubs[club.id] = club
	PlayerGenerator.populate(c, rng)
	# Managing in a background country: all of it gets players.
	if c.clubs.has(user_club) and c.club(user_club).bg:
		Background.materialize_country(c, c.club(user_club).country)
	SeasonScheduler.build_leagues(c, rng)
	Europe.init_coeffs(c)
	Standing.refresh(c)
	Stadium.init(c)
	# (After the stadiums: ticket prices are part of the income it works from.)
	Finance.calibrate_wages(c)
	var tables := Europe.starting_tables(c)
	var entry := Europe.starting_entry(c, tables)
	c.lc_byes = Europe.lc_byes(c, entry, tables["PREM"])
	Cups.build(c, rng)
	Playoffs.build(c)
	Europe.build(c, entry, rng)
	Continental.build(c, Continental.allocate(c, tables, {}, Continental.FIRST_WINNERS))
	Intl.ensure(c)
	Europe.resolve_clashes(c, 0)
	for club in c.clubs.values():
		if not club.bg:
			LineupAI.auto_select_cached(c, club)
	c.date = c.next_matchday()
	Jobs.init(c)
	var club: Club = c.club(user_club)
	if club != null and is_jon_hare(c.manager):
		jon_hare(c, club)
	# The summer window is open from day one: the transfer list too.
	var list_rng := RandomNumberGenerator.new()
	list_rng.seed = hash([seed, "first list"])
	Transfers.open_window(c, list_rng)
	if club != null:
		c.add_news("WELCOME TO %s! THE %d/%02d SEASON STARTS ON %s." % [club.name, season, (season + 1) % 100, DateUtil.format(c.club_fixtures(user_club)[0].date if not c.club_fixtures(user_club).is_empty() else c.date)])
	return c


## Easter egg: a manager called JON HARE (SWOS's designer) starts with a
## squad of five-star players, whatever the club. They keep the wages of the
## players they were (manager["jon_hare"]: pid -> his real rating), so a small
## club can still pay them; their value is a five-star player's.
static func is_jon_hare(manager: Dictionary) -> bool:
	return " ".join(str(manager.get("name", "")).to_upper().split(" ", false)) == "JON HARE"


static func jon_hare(c: CareerState, club: Club) -> void:
	var real := {}
	for p in c.club_players(club.id):
		real[str(p.id)] = p.rating
		p.rating = PlayerGenerator.MAX_RATING
		p.potential = PlayerGenerator.MAX_RATING
		p.value = PlayerGenerator.value_for(p.rating, p.age, club)
	c.manager["jon_hare"] = real
	c.add_news("JON HARE IS IN THE BUILDING. EVERY PLAYER AT %s IS A FIVE-STAR LEGEND." % club.name.to_upper())


## The rating a player's wage is set by: his real one for a Jon Hare legend
## still at the manager's club, else his rating.
static func wage_rating(c: CareerState, p: Player) -> float:
	var real: Dictionary = c.manager.get("jon_hare", {})
	if real.has(str(p.id)) and p.club_id == c.user_club:
		return float(real[str(p.id)])
	return p.rating


## Clubs in the world data that a save doesn't have yet (the world grew since
## it began): created with generated squads, at their starting balance. Their
## leagues and cups start with the next season. Returns how many were added.
static func add_missing_clubs(career: CareerState) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, "new clubs"])
	var added := []
	for d in ClubData.load_defs():
		if career.clubs.has(d["id"]):
			continue
		var club := Club.from_def(d)
		club.balance = Finance.starting_balance(club)
		club.bg = Background.background_league(career, club.league)
		career.clubs[club.id] = club
		if not club.bg:
			PlayerGenerator.make_squad(career, club, rng)
		added.append(club)
	for club in added:
		if not club.bg:
			LineupAI.auto_select_cached(career, club)
	if not added.is_empty():
		career.add_news("NEW LEAGUES AROUND THE WORLD: %d CLUBS JOIN THE GAME AND START PLAYING NEXT SEASON." % added.size())
	return added.size()
