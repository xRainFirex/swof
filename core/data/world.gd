class_name World
extends RefCounted
## Static reference data for every nation: countries, their leagues (with a
## finance profile each) and clubs, loaded once from data/world/*.json.
##
## A country file:
##   {code, name, rank, coeff, conf?, flag {t, c}, bespoke?, cups [{id, name, short,
##    venue, cap, week?, euro?}], leagues [{id, name, short, tier, rounds?, up?,
##    po?, po_venue?, po_cap?, down?, no_league?, fin {...}, clubs [...]}]}
## A club row: [abbr, name, short, rep, kit1, kit2, capacity, stadium].
## Club ids are the abbreviation for Scotland (the original save format) and
## "<country>_<abbr>" everywhere else.
## Installed user packs (Packs) are merged over names, kits and venues on load.

const DIR := "res://data/world/"
const INDEX := "res://data/world/index.json"
const HOME := "SCO"
## Pseudo-country for the UEFA competitions in lists (their Competition.country is "").
const EUROPE := "EUR"
## Confederations (a country's "conf"; UEFA when the file doesn't say). Only
## UEFA nations have coefficients and play in the European competitions.
const UEFA := "UEFA"
const CONF_NAMES := {"UEFA": "EUROPE", "CONMEBOL": "SOUTH AMERICA", "CONCACAF": "NORTH AMERICA", "AFC": "ASIA", "CAF": "AFRICA", "OFC": "OCEANIA"}
## The league id of the home-based player pools (HomePools).
const POOL := "POOL"
## Besides the manager's own country, WORLD NEWS follows these nations' cups and titles.
const NEWS_NATIONS := ["ENG", "ESP", "GER", "ITA", "FRA"]

## Defaults for anything a league's finance profile leaves out.
const FIN_DEFAULTS := {
	"ticket": 10, "tv": 300000, "tv_spread": 0.0, "run": [1000, 0.4], "prize": [100000, 10000],
	"wage": 0.3, "value": 0.3, "com": 0.5, "crowd": 0.6,
}

static var _countries: Array = []
static var _by_code: Dictionary = {}
static var _leagues: Dictionary = {}
static var _league_order: Array = []


static func _ensure() -> void:
	if not _countries.is_empty():
		return
	var index = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	if typeof(index) != TYPE_ARRAY:
		push_error("data/world/index.json could not be parsed")
		return
	for code in index:
		var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + str(code) + ".json"))
		if typeof(d) != TYPE_DICTIONARY:
			push_error("data/world/%s.json could not be parsed" % code)
			continue
		_add_country(d)
	_countries.sort_custom(func(a, b): return int(a["rank"]) < int(b["rank"]))
	# The home-based players of nations without a league (HomePools): a
	# no_league "league" of its own, so they're outside every competition and
	# the club money, like the Scottish non-league clubs.
	var fin: Dictionary = FIN_DEFAULTS.duplicate(true)
	fin.merge({"wage": 0.12, "value": 0.12}, true)
	_leagues[POOL] = {"id": POOL, "name": "HOME-BASED PLAYERS", "short": "HOME-BASED", "country": "", "tier": 99,
		"rounds": 0, "up": 0, "po": 0, "down": 0, "no_league": true, "fin": fin, "defs": [], "clubs": []}


## Drop the loaded data so the next call re-reads it (after packs change).
static func reload() -> void:
	_countries = []
	_by_code = {}
	_leagues = {}
	_league_order = []


static func _add_country(d: Dictionary) -> void:
	var code: String = d["code"]
	d["rank"] = int(d.get("rank", 99))
	d["conf"] = str(d.get("conf", UEFA))
	d["bespoke"] = bool(d.get("bespoke", false))
	# Background leagues (Background): clubs without players until needed.
	d["bg"] = bool(d.get("bg", false))
	d["cups"] = d.get("cups", [])
	for cup in d["cups"]:
		cup.merge(Packs.cup(cup["id"]), true)
	for l in d["leagues"]:
		l.merge(Packs.league(l["id"]), true)
		l["country"] = code
		l["tier"] = int(l["tier"])
		l["rounds"] = int(l.get("rounds", 2))
		l["up"] = int(l.get("up", 0))
		l["po"] = int(l.get("po", 0))
		l["down"] = int(l.get("down", 0))
		l["no_league"] = bool(l.get("no_league", false))
		var fin: Dictionary = FIN_DEFAULTS.duplicate(true)
		fin.merge(l.get("fin", {}), true)
		l["fin"] = fin
		var defs := []
		for row in l["clubs"]:
			var cd := _club_def(code, l, row)
			if d["bg"]:
				cd["bg"] = true
			defs.append(cd)
		l["defs"] = defs
		_leagues[l["id"]] = l
		_league_order.append(l["id"])
	_countries.append(d)
	_by_code[code] = d


static func _club_def(code: String, league: Dictionary, row: Array) -> Dictionary:
	var d := {
		"id": row[0] if code == HOME else "%s_%s" % [code, row[0]],
		"name": row[1], "short": row[2], "rep": int(row[3]), "kit1": row[4], "kit2": row[5],
		"capacity": int(row[6]), "stadium": row[7],
		"tier": league["tier"], "country": code, "league": league["id"],
	}
	# Optional away kit (shirt, trim); otherwise Kits.default_away.
	if row.size() >= 10:
		d["away1"] = row[8]
		d["away2"] = row[9]
	d.merge(Packs.club(d["id"]), true)
	return d


## Countries in UEFA ranking order.
static func countries() -> Array:
	_ensure()
	return _countries


static func country(code: String) -> Dictionary:
	_ensure()
	return _by_code.get(code, {})


## A European nation (in the coefficients and European competitions)?
static func is_uefa(code: String) -> bool:
	return Intl.conf(code) == UEFA


## How the WORLD screen splits the world: region key (a confederation, or FIFA
## for world competitions) -> [name, the confederations it covers].
const REGIONS := {
	"UEFA": ["EUROPE", ["UEFA"]],
	"CONMEBOL": ["SOUTH AMERICA", ["CONMEBOL"]],
	"CONCACAF": ["NORTH & CENTRAL AMERICA", ["CONCACAF"]],
	"AFC": ["ASIA", ["AFC"]],
	"CAF": ["AFRICA", ["CAF"]],
	"OFC": ["OCEANIA", ["OFC"]],
	"FIFA": ["WORLD", []],
}


## The region (REGIONS key) of a confederation; FIFA for anything else.
static func region_of_conf(conf: String) -> String:
	for r in REGIONS:
		if REGIONS[r][1].has(conf):
			return r
	return "FIFA"


## The region a nation belongs to, league or not (Intl.conf).
static func region_of(code: String) -> String:
	var r := region_of_conf(Intl.conf(code))
	return r if r != "FIFA" else UEFA


## Nations with a league in the game, in a region.
static func region_nations(region: String) -> Array:
	return countries().filter(func(n): return region_of(n["code"]) == region)


## The continent a nation plays in, for display ("SOUTH AMERICA").
static func conf_name(code: String) -> String:
	return CONF_NAMES.get(country(code).get("conf", UEFA), "")


static func country_name(code: String) -> String:
	if code == "" or code == EUROPE:
		return "EUROPE"
	# Continental competitions' "country" is their confederation.
	if CONF_NAMES.has(code):
		return CONF_NAMES[code]
	if code == "FIFA":
		return "WORLD"
	return country(code).get("name", code)


static func league(id: String) -> Dictionary:
	_ensure()
	return _leagues.get(id, {})


## Every league definition, countries in ranking order, tiers top down.
static func leagues() -> Array:
	_ensure()
	var out := []
	for c in _countries:
		out.append_array(leagues_of(c["code"]))
	return out


static func leagues_of(code: String) -> Array:
	var c := country(code)
	if c.is_empty():
		return []
	var out: Array = c["leagues"].duplicate()
	out.sort_custom(func(a, b): return a["tier"] < b["tier"] if a["tier"] != b["tier"] else a["id"] < b["id"])
	return out


## Leagues of a country at one tier (several when the tier is split into groups).
static func leagues_at(code: String, tier: int) -> Array:
	var out := []
	for l in leagues_of(code):
		if l["tier"] == tier and not l["no_league"]:
			out.append(l)
	return out


static func league_name(id: String) -> String:
	return league(id).get("name", "")


static func fin(league_id: String) -> Dictionary:
	var l := league(league_id)
	return l["fin"] if not l.is_empty() else FIN_DEFAULTS


## Every club definition in the world.
static func club_defs() -> Array:
	var out := []
	for l in leagues():
		out.append_array(l["defs"])
	return out


static func club_defs_of(code: String) -> Array:
	var out := []
	for l in leagues_of(code):
		out.append_array(l["defs"])
	return out
