class_name HomePools
extends RefCounted
## The home-based players of every nation without a league in the game: a
## club of its own (id "<code>_LOC", league World.POOL) holding a squad at the
## nation's usual level (Nations.pool_level: Iran about 3.5 stars, Fiji 1.5,
## American Samoa 0.5), all of that nationality. It plays in nothing and has
## no money of its own (Finance.in_game is false), but its players are in the
## transfer market (Transfers.in_market) and its national team picks from it
## as well as from the nation's players abroad. Squads age, retire and are
## topped up each summer like everyone else's.

const SUFFIX := "_LOC"


static func pool_id(code: String) -> String:
	return code + SUFFIX


static func is_pool(club: Club) -> bool:
	return club != null and club.league == World.POOL


## Every nation without a league with players has its pool: no league in the
## game at all, or only background leagues (Background - their clubs have no
## players to call up). New careers, older saves, and each summer for a
## nation added since.
static func ensure(career: CareerState) -> void:
	for code in Nations.names():
		# Europe's top divisions always have players; everywhere else's
		# leagues are in the background (Background.background_league).
		var country := World.country(code)
		if (not country.is_empty() and World.is_uefa(code)) or Nations.pool_level(code) < 0.0:
			continue
		var id := pool_id(code)
		if career.clubs.has(id):
			continue
		var club := _make(code)
		career.clubs[id] = club
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([career.seed, code, "pool"])
		PlayerGenerator.make_squad(career, club, rng)


static func _make(code: String) -> Club:
	var c := Club.new()
	var info := Nations.info(code)
	var nation := Nations.name_of(code)
	c.id = pool_id(code)
	c.name = "%s Home-Based" % nation.capitalize()
	c.short_name = ("%s LOC" % Intl.SHORT.get(nation, nation).left(8)).strip_edges()
	c.country = code
	c.league = World.POOL
	c.tier = 99
	c.level = Nations.pool_level(code)
	# Low on purpose: anyone can sign them, and they come cheap.
	c.reputation = clampi(roundi((c.level - 0.6) / 0.037) - 15, 5, 50)
	var kit: Array = info.get("kit", Intl.KITS.get(code, Intl.EXTRA.get(code, ["", ["ffffff", "111111"]])[1]))
	c.kit1 = Color(kit[0])
	c.kit2 = Color(kit[1])
	var away := Kits.default_away(c.kit1, c.kit2)
	c.away1 = away[0]
	c.away2 = away[1]
	var ground: Array = info.get("stadium", Intl.EXTRA.get(code, ["", [], ["%s Stadium" % nation.capitalize(), 10000]])[2])
	c.stadium = ground[0]
	c.capacity = int(ground[1])
	c.fin = Finance.blank_ledger()
	return c
