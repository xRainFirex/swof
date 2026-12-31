class_name IntlComps
extends RefCounted
## International tournaments and their qualifying, in the international
## windows (Intl.windows) and the June after the club season.
##
##   EURO   European Championship (Euro 2028, every 4 years): qualifying groups
##          of 4 in the September-November windows; the group winners and the
##          best runners-up go straight through, the rest of the runners-up and
##          the best thirds play single-match play-off paths in March for the
##          last places. If the nations don't split into fours, the weakest play
##          a two-legged preliminary round in the previous season's March
##          window. Finals: 24 teams, 6 groups, top two and the 4 best thirds to
##          the round of 16, then single-match knockouts.
##   COPA   South American Championship (2028, every 4 years): South America's
##          nations and invited guests, no qualifying; 12 teams, 3 groups, top
##          two and the 2 best thirds to the quarter-finals.
##   AFCON  African Championship (2027, every 2 years): the African nations;
##          12 teams as the COPA.
## Finals are in June at the host's grounds (neutral venues); knockouts need a
## winner. A tournament in June Y belongs to season Y - 1.
##
## Comps (kind "intl", country "FIFA" or the confederation) hold the same data
## shape as Continental: groups (nation ids), ties [{round, legs, neutral?}],
## stage, winner. Group rounds are 1..6, knockout stage k is KO_BASE + k.
## What carries between seasons (a preliminary round's winners) lives in
## career.intl.

const KO_BASE := 200
const DEF := {
	"EURO": {"name": "EUROPEAN CHAMPIONSHIP", "short": "EUROS", "conf": "UEFA", "first": 2028, "every": 4,
		"teams": 24, "groups": 6, "thirds": 4, "stages": ["ROUND OF 16", "QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"qual": true, "direct_seconds": 7,
		"venues": [["Wembley Park", 90000], ["Mount Florida", 51866], ["Lansdowne Road", 51700], ["Cardiff National Stadium", 74500]]},
	"COPA": {"name": "SOUTH AMERICAN CHAMPIONSHIP", "short": "COPA", "conf": "CONMEBOL", "first": 2028, "every": 4,
		"teams": 12, "groups": 3, "thirds": 2, "stages": ["QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"guests": ["MEX", "USA", "CAN", "JAM", "JPN"],
		"venues": [["Figueroa Alcorta", 85018], ["Chateau Carreras", 57000], ["Rosario Stadium", 41654], ["La Plata Stadium", 53000]]},
	"AFCON": {"name": "AFRICAN CHAMPIONSHIP", "short": "AFRICA CUP", "conf": "CAF", "first": 2027, "every": 2,
		"teams": 24, "groups": 6, "thirds": 4, "stages": ["ROUND OF 16", "QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"qual": true, "direct_seconds": 7,
		"venues": [["Nairobi Stadium", 60000], ["Kampala Stadium", 45000], ["Dar es Salaam Stadium", 60000]]},
	"ASIA": {"name": "ASIAN CUP", "short": "ASIAN CUP", "conf": "AFC", "first": 2027, "every": 4,
		"teams": 24, "groups": 6, "thirds": 4, "stages": ["ROUND OF 16", "QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"qual": true, "direct_seconds": 10,
		"venues": [["Riyadh Stadium", 68000], ["Jeddah Stadium", 62000], ["Dammam Stadium", 35000], ["Abha Stadium", 20000]]},
	"GOLD": {"name": "GOLD CUP", "short": "GOLD CUP", "conf": "CONCACAF", "first": 2027, "every": 2,
		"teams": 16, "groups": 4, "thirds": 0, "stages": ["QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"qual": true, "direct_seconds": 6,
		"venues": [["Pasadena Stadium", 89000], ["Arlington Stadium", 80000], ["Houston Stadium", 72000], ["Miami Stadium", 65000]]},
	"OFC": {"name": "OCEANIA NATIONS CUP", "short": "OCEANIA CUP", "conf": "OFC", "first": 2028, "every": 4,
		"teams": 8, "groups": 2, "thirds": 0, "stages": ["SEMI-FINAL", "FINAL"],
		"venues": [["Auckland Stadium", 50000], ["Suva Stadium", 15000]]},
	# 48 teams, the real shares: the hosts (in their confederation's count),
	# each confederation's places and two from a six-team intercontinental
	# play-off.
	"WC": {"name": "WORLD CUP", "short": "WORLD CUP", "conf": "FIFA", "first": 2030, "every": 4, "start": 1,
		"teams": 48, "groups": 12, "thirds": 8, "stages": ["ROUND OF 32", "ROUND OF 16", "QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"qual": true, "prelim_conf": "UEFA", "ic_places": 2,
		"zones": {
			"UEFA": {"fmt": "groups", "places": 16, "direct": 0, "name": "EUROPE", "short": "WCQ EUROPE", "tag": "E"},
			"CONMEBOL": {"fmt": "zone", "places": 6, "ic": 1, "name": "SOUTH AMERICA", "short": "WCQ S.AMER", "tag": "S"},
			"CONCACAF": {"fmt": "zone", "places": 6, "ic": 2, "name": "NORTH & CENTRAL AMERICA", "short": "WCQ N.AMER", "tag": "N"},
			"AFC": {"fmt": "zone", "places": 8, "ic": 1, "name": "ASIA", "short": "WCQ ASIA", "tag": "A"},
			"CAF": {"fmt": "zone", "places": 9, "ic": 1, "name": "AFRICA", "short": "WCQ AFRICA", "tag": "F"},
			"OFC": {"fmt": "zone", "places": 1, "ic": 1, "name": "OCEANIA", "short": "WCQ OCEANIA", "tag": "O"},
		},
		"venues": [["Madrid Stadium", 83000], ["Casablanca Stadium", 115000], ["Lisbon Stadium", 65000], ["Barcelona Stadium", 99000],
			["Seville Stadium", 70000], ["Rabat Stadium", 69500], ["Porto Stadium", 50000], ["Bilbao Stadium", 53000]]},
}
const ORDER := ["AFCON", "ASIA", "GOLD", "EURO", "COPA", "OFC", "WC"]
## Biggest qualifying league: a single round robin of 6 fits the six dates
## from September to November, so every zone is done before the March
## play-offs are drawn.
const ZONE_MAX := 6
## World Cup hosts by year (their confederation's places include them);
## later editions rotate through HOST_ROTATION.
const WC_HOSTS := {2030: ["ESP", "POR", "MAR"], 2034: ["KSA"]}
const HOST_ROTATION := [["USA", "MEX"], ["GER"], ["BRA"], ["JPN", "KOR"], ["ENG"], ["ARG", "URU", "PAR"], ["AUS", "NZL"], ["FRA"], ["EGY"], ["ITA"]]


## A tournament's DEF with any pack's name, short name and venues.
static func info(key: String) -> Dictionary:
	var out: Dictionary = DEF[key].duplicate()
	out.merge(Packs.intl(key), true)
	return out


## Is there a final tournament in June of this season?
static func finals_season(key: String, season: int) -> bool:
	var d := info(key)
	return season + 1 >= int(d["first"]) and (season + 1 - int(d["first"])) % int(d["every"]) == 0


static func _year(season: int) -> String:
	return "%02d" % ((season + 1) % 100)


static func finals_id(key: String, season: int) -> String:
	return "%s%s" % [key, _year(season)]


## Members of a confederation able to play (UEFA: not suspended).
static func members(career: CareerState, conf: String) -> Array:
	var out := []
	for nat in career.nations.values():
		if Intl.conf(nat.country) == conf and Intl.active(career, nat.country) and not World.country(nat.country).get("banned", false):
			Intl.rate(career, nat)
			out.append(nat.id)
	out.sort_custom(func(a, b): return career.club(a).reputation > career.club(b).reputation if career.club(a).reputation != career.club(b).reputation else a < b)
	return out


# --- a season's competitions -----------------------------------------------------------

## Called with each new season (after Intl.build_season).
static func build_season(career: CareerState) -> void:
	var ws := Intl.windows(career.season)
	career.intl.erase("hold")
	for key in ORDER:
		var d := info(key)
		if finals_season(key, career.season):
			if d.has("zones"):
				_build_world_qualifying(career, key, ws)
			elif d.get("qual", false):
				_build_qualifying(career, key, ws)
			else:
				var entrants := members(career, d["conf"])
				for g in d.get("guests", []):
					if career.nations.has(Intl.nation_id(g)) and Intl.active(career, g):
						entrants.append(Intl.nation_id(g))
				_build_finals(career, key, entrants.slice(0, int(d["teams"])))
		elif d.get("qual", false) and finals_season(key, career.season + 1):
			_build_prelim(career, key, ws)


static func _comp(career: CareerState, id: String, name: String, short: String, conf: String, fmt: String) -> Competition:
	var comp := Competition.new()
	comp.id = id
	comp.name = name
	comp.short_name = short
	comp.kind = "intl"
	comp.country = conf
	comp.data = {"fmt": fmt, "stage": 0, "ties": [], "winner": "", "seed": []}
	career.comps[id] = comp
	return comp


static func _rng(career: CareerState, key: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, key])
	return rng


## The weakest nations that don't fit into groups of four play off for the
## last places, two legs in the March window, the season before.
static func _build_prelim(career: CareerState, key: String, ws: Array) -> void:
	var conf: String = DEF[key].get("prelim_conf", DEF[key]["conf"])
	var all := entrants(career, key, conf, career.season + 1)
	var extra := all.size() % 4
	if extra == 0:
		return
	var weakest := all.slice(all.size() - 2 * extra)
	var comp := _comp(career, key + "PR" + _year(career.season + 1), "%s PRELIMINARY ROUND" % info(key)["name"], "PRELIM", conf, "prelim")
	comp.data["key"] = key
	comp.club_ids = weakest.duplicate()
	var mar: Array = ws[3]
	for i in extra:
		var a: String = weakest[i]
		var b: String = weakest[weakest.size() - 1 - i]
		var l1 := career.add_fixture(comp, KO_BASE + 1, "PRELIMINARY 1ST LEG", mar[0], b, a)
		var l2 := career.add_fixture(comp, KO_BASE + 1, "PRELIMINARY 2ND LEG", mar[1], a, b)
		comp.data["ties"].append({"round": KO_BASE + 1, "legs": [l1.id, l2.id]})
	comp.data["stage"] = 1


## A confederation's nations able to play, minus the hosts of the finals in
## June of `season` (default this one) - they're already in.
static func entrants(career: CareerState, key: String, conf: String, season: int = -1) -> Array:
	var out := members(career, conf)
	for h in hosts(key, career.season if season < 0 else season):
		out.erase(Intl.nation_id(h))
	return out


## The hosts (nation codes) of the finals in June of `season`: the World
## Cup's change each time (WC_HOSTS, then HOST_ROTATION); the rest have none.
static func hosts(key: String, season: int) -> Array:
	if key != "WC":
		return []
	var year := season + 1
	if WC_HOSTS.has(year):
		return WC_HOSTS[year]
	var later: int = (year - 2038) / 4
	return HOST_ROTATION[posmod(later, HOST_ROTATION.size())]


## A World Cup zone's places still to be won (its hosts are already in).
static func zone_places(key: String, zone: String, season: int) -> int:
	var n := int(DEF[key]["zones"][zone]["places"])
	for h in hosts(key, season):
		if Intl.conf(h) == zone:
			n -= 1
	return maxi(0, n)


## Groups of four (European style). `zone` is the World Cup zone, if any:
## its places and direct runners-up instead of the tournament's own.
static func _build_qualifying(career: CareerState, key: String, ws: Array, zone := "") -> void:
	var d := info(key)
	var conf: String = zone if zone != "" else d["conf"]
	var all := entrants(career, key, conf)
	# Last season's preliminary losers are out.
	var prelim: Dictionary = career.intl.get("prelim", {}).get(key, {})
	if int(prelim.get("season", -1)) == career.season - 1:
		for id in prelim.get("out", []):
			all.erase(id)
	var n := all.size() / 4
	all = all.slice(0, n * 4)
	var cid := key + "Q" + _year(career.season)
	var name := "%s QUALIFYING" % d["name"]
	var short := "%s QUAL" % d["short"]
	if zone != "":
		var z: Dictionary = d["zones"][zone]
		cid = key + "Q" + z["tag"] + _year(career.season)
		name = "%s QUALIFYING - %s" % [d["name"], z["name"]]
		short = z["short"]
	var comp := _comp(career, cid, name, short, conf, "qual")
	comp.data["key"] = key
	if zone != "":
		comp.data["zone"] = zone
		comp.data["places"] = zone_places(key, zone, career.season)
		comp.data["direct"] = int(d["zones"][zone]["direct"])
	comp.club_ids = all.duplicate()
	var rng := _rng(career, comp.id)
	var groups := []
	for g in n:
		groups.append([])
	for pot in 4:
		var drawn := RoundRobin.shuffled(all.slice(pot * n, (pot + 1) * n), rng)
		for g in n:
			groups[g].append(drawn[g])
	comp.groups = groups
	# Six matchdays: the September, October and November windows.
	var days := [ws[0][0], ws[0][1], ws[1][0], ws[1][1], ws[2][0], ws[2][1]]
	_group_fixtures(career, comp, days, "GROUP %s MD%d")
	var mine := Intl.user_nation(career)
	for g in n:
		if groups[g].has(mine):
			var names := []
			for id in groups[g]:
				names.append(career.club(id).short_name)
			career.add_news("%s DRAW - GROUP %s: %s" % [comp.name, char(65 + g), ", ".join(names)])


## Double round robin of four over six dates (single for 3 dates: tournaments).
static func _group_fixtures(career: CareerState, comp: Competition, days: Array, label: String) -> void:
	var pattern := [[[0, 1], [2, 3]], [[0, 2], [1, 3]], [[0, 3], [1, 2]]]
	for g in comp.groups.size():
		var grp: Array = comp.groups[g]
		for md in days.size():
			var half: int = md / 3
			for p in pattern[md % 3]:
				var h: String = grp[p[0]] if half == 0 else grp[p[1]]
				var a: String = grp[p[1]] if half == 0 else grp[p[0]]
				career.add_fixture(comp, md + 1, label % [char(65 + g), md + 1], days[md], h, a)


# --- World Cup qualifying ----------------------------------------------------------------
# Each zone qualifies on its own; when one finishes it hands over its
# qualifiers (and its intercontinental play-off side). career.intl["q"][key]
# tracks the season: {season, in (qualified so far, hosts first), ic, parts
# (zones still going, then "IC")}. The finals are drawn when nothing is left.

static func _build_world_qualifying(career: CareerState, key: String, ws: Array) -> void:
	var d := info(key)
	var host_ids := []
	for h in hosts(key, career.season):
		if career.nations.has(Intl.nation_id(h)) and Intl.active(career, h):
			host_ids.append(Intl.nation_id(h))
	var all_q: Dictionary = career.intl.get("q", {})
	all_q[key] = {"season": career.season, "in": host_ids, "ic": [], "parts": d["zones"].keys() + ["IC"]}
	career.intl["q"] = all_q
	var mine := Intl.user_nation(career)
	if host_ids.has(mine):
		career.add_news("AS HOSTS, %s ARE IN THE %d %s" % [career.club(mine).name.to_upper(), career.season + 1, d["name"]])
	for zone in d["zones"]:
		if d["zones"][zone]["fmt"] == "groups":
			_build_qualifying(career, key, ws, zone)
		else:
			_build_zone(career, key, zone, ws)


## A qualifying league (or leagues of up to ZONE_MAX): a double round robin if
## it fits six dates, otherwise single, from September to the March Friday.
static func _build_zone(career: CareerState, key: String, zone: String, ws: Array) -> void:
	var d := info(key)
	var z: Dictionary = d["zones"][zone]
	var all := entrants(career, key, zone)
	var places := zone_places(key, zone, career.season)
	if all.size() <= places or all.size() < 2:
		_zone_done(career, key, zone, all)
		return
	var comp := _comp(career, key + "Q" + z["tag"] + _year(career.season), "%s QUALIFYING - %s" % [d["name"], z["name"]], z["short"], zone, "zone")
	comp.data["key"] = key
	comp.data["zone"] = zone
	comp.data["places"] = places
	comp.club_ids = all.duplicate()
	var n := ceili(all.size() / float(ZONE_MAX))
	var groups := []
	for g in n:
		groups.append([])
	# Seeded snake: strongest spread across the groups.
	for i in all.size():
		var row := i / n
		var g := i % n if row % 2 == 0 else n - 1 - i % n
		groups[g].append(all[i])
	comp.groups = groups
	var days := [ws[0][0], ws[0][1], ws[1][0], ws[1][1], ws[2][0], ws[2][1], ws[3][0]]
	var rng := _rng(career, comp.id)
	var most := 0
	for g in n:
		var ids: Array = groups[g].duplicate()
		if ids.size() % 2 == 1:
			ids.append("")
		var rounds := RoundRobin.single(ids, rng)
		if rounds.size() * 2 <= 6:
			rounds = rounds + RoundRobin.mirror(rounds)
		most = maxi(most, rounds.size())
		for r in rounds.size():
			for p in rounds[r]:
				if p[0] != "" and p[1] != "":
					career.add_fixture(comp, r + 1, "%sMATCHDAY %d" % ["GROUP %s " % char(65 + g) if n > 1 else "", r + 1], days[r], p[0], p[1])
	comp.data["rounds"] = most
	# Still playing on the March Friday: keep the Monday free for the play-off.
	if most == days.size() and int(z.get("ic", 0)) > 0:
		hold(career, all, [ws[3][1]])
	var mine := Intl.user_nation(career)
	if all.has(mine):
		career.add_news("%s: %d PLACES AT THE %s" % [comp.name, places, d["name"]])


static func zone_table(career: CareerState, comp: Competition, g: int) -> Array:
	return LeagueTable.build_rounds(career, comp, comp.groups[g], 1, int(comp.data.get("rounds", 7)))


static func _finish_zone(career: CareerState, comp: Competition) -> void:
	if not _played(career, comp, KO_BASE):
		return
	comp.data["done"] = true
	var key: String = comp.data["key"]
	var zone: String = comp.data["zone"]
	var z: Dictionary = DEF[key]["zones"][zone]
	# Group winners first, then runners-up and so on, each by points a game.
	var tables := []
	var deepest := 0
	for g in comp.groups.size():
		tables.append(zone_table(career, comp, g))
		deepest = maxi(deepest, tables[g].size())
	var order := []
	for pos in deepest:
		var tier := []
		for t in tables:
			if pos < t.size():
				tier.append(t[pos])
		tier.sort_custom(func(a, b):
			var pa := float(a["pts"]) / maxf(a["pl"], 1)
			var pb := float(b["pts"]) / maxf(b["pl"], 1)
			if pa != pb:
				return pa > pb
			return float(a["gd"]) / maxf(a["pl"], 1) > float(b["gd"]) / maxf(b["pl"], 1))
		for r in tier:
			order.append(r["club"])
	var places := int(comp.data.get("places", z["places"]))
	var qualified := order.slice(0, places)
	# The next best to the play-off - unless already booked in the March window
	# (another tournament's preliminary round): then the one after.
	var mar: Array = Intl.windows(career.season)[3]
	var ic := []
	for id in order.slice(places):
		if ic.size() >= int(z.get("ic", 0)):
			break
		if not busy(career, id, int(mar[0])) and not busy(career, id, int(mar[1])):
			ic.append(id)
	var mine := Intl.user_nation(career)
	var name: String = info(key)["name"]
	if qualified.has(mine):
		career.add_news("QUALIFIED FOR THE %s!" % name)
	elif ic.has(mine):
		career.add_news("INTO THE %s INTERCONTINENTAL PLAY-OFF IN MARCH" % name)
	elif comp.club_ids.has(mine):
		career.add_news("FAILED TO QUALIFY FOR THE %s" % name)
		Intl.judge(career, "FAILED TO QUALIFY", true)
	if not ic.is_empty():
		hold(career, ic, Intl.windows(career.season)[3])
	_zone_done(career, key, zone, qualified, ic)


## A zone (or the play-off) has finished: collect its qualifiers; draw the
## intercontinental play-off once only it is left, and the finals at the end.
static func _zone_done(career: CareerState, key: String, zone: String, qualified: Array, ic := []) -> void:
	var q: Dictionary = career.intl.get("q", {}).get(key, {})
	if not DEF[key].has("zones") or q.is_empty() or int(q["season"]) != career.season:
		_build_finals(career, key, _fill(career, key, qualified))
		return
	q["in"] = q["in"] + qualified
	q["ic"] = q["ic"] + ic
	(q["parts"] as Array).erase(zone)
	# The play-off once every zone feeding it is done (Europe's own play-offs
	# are the same Monday).
	var zones: Dictionary = DEF[key]["zones"]
	var feeding := (q["parts"] as Array).filter(func(p): return p != "IC" and int(zones[p].get("ic", 0)) > 0)
	if feeding.is_empty() and not q.get("ic_built", false) and (q["parts"] as Array).has("IC"):
		q["ic_built"] = true
		_build_ic(career, key, q)
	if (q["parts"] as Array).is_empty():
		_build_finals(career, key, _fill(career, key, q["in"]))


## The intercontinental play-off for `ic_places` places, in the March window
## at the hosts' grounds. The sides are seeded and snaked into that many
## paths of up to three: in a path of three the top seed waits for the winner
## of the other two (Friday) and the path final is on the Monday; a path of
## two is just the Monday final; a path of one goes straight through. (`q` is
## updated; the caller draws the finals if this leaves nothing to play.)
static func _build_ic(career: CareerState, key: String, q: Dictionary) -> void:
	var d := info(key)
	var k: int = int(d.get("ic_places", 2))
	var ids: Array = q["ic"].duplicate()
	ids.sort_custom(func(a, b): return career.club(a).reputation > career.club(b).reputation)
	ids = ids.slice(0, 3 * k)
	if ids.size() <= k:
		q["in"] = q["in"] + ids
		(q["parts"] as Array).erase("IC")
		return
	var paths := []
	for i in k:
		paths.append([])
	for i in ids.size():
		var row := i / k
		paths[i % k if row % 2 == 0 else k - 1 - i % k].append(ids[i])
	var comp := _comp(career, key + "IC" + _year(career.season), "%s INTERCONTINENTAL PLAY-OFF" % d["name"], "WC PLAY-OFF", "FIFA", "ic")
	comp.data["key"] = key
	comp.data["venues"] = venues(career, key, career.season)
	comp.data["paths"] = paths
	comp.club_ids = ids.duplicate()
	var mar: Array = Intl.windows(career.season)[3]
	var fri: int = maxi(int(mar[0]), career.date + 1)
	var mon: int = maxi(int(mar[1]), fri + 1)
	comp.data["mon"] = mon
	var mine := Intl.user_nation(career)
	for p in paths.size():
		var path: Array = paths[p]
		match path.size():
			1:
				q["in"] = q["in"] + [path[0]]
			2:
				_ic_tie(career, comp, KO_BASE + 2, "PATH %s FINAL" % char(65 + p), mon, path[0], path[1], p)
			3:
				_ic_tie(career, comp, KO_BASE + 1, "PATH %s SEMI-FINAL" % char(65 + p), fri, path[1], path[2], p)
	comp.data["stage"] = 1
	for t in comp.data["ties"]:
		var f: Fixture = career.fixtures[int(t["legs"][0])]
		if f.involves(mine):
			career.add_news("%s: %s V %s (%s)" % [comp.name, career.club(f.home).name.to_upper(), career.club(f.away).name.to_upper(), DateUtil.format_short(f.date)])


static func _ic_tie(career: CareerState, comp: Competition, round_no: int, label: String, day: int, a: String, b: String, path: int) -> void:
	var f := career.add_fixture(comp, round_no, label, day, a, b)
	comp.data["ties"].append({"round": round_no, "legs": [f.id], "neutral": true, "path": path})


static func _finish_ic(career: CareerState, comp: Competition) -> void:
	var key: String = comp.data["key"]
	var mine := Intl.user_nation(career)
	if int(comp.data["stage"]) == 1:
		# Semi-finals (paths of three) done: their winners meet the top seeds.
		var semis := _results(career, comp, KO_BASE + 1)
		if semis.is_empty():
			return
		if semis["l"].has(mine):
			career.add_news("BEATEN IN THE %s PLAY-OFF" % info(key)["name"])
			Intl.judge(career, "BEATEN IN THE PLAY-OFFS", true)
		var paths: Array = comp.data["paths"]
		for t in ties(comp, KO_BASE + 1):
			var p := int(t["path"])
			var w: String = Playoffs.aggregate(career, t)["winner"]
			_ic_tie(career, comp, KO_BASE + 2, "PATH %s FINAL" % char(65 + p), int(comp.data["mon"]), paths[p][0], w, p)
			var f: Fixture = career.fixtures[career.fixtures.size() - 1]
			if f.involves(mine):
				career.add_news("%s: %s V %s (%s)" % [comp.name, career.club(f.home).name.to_upper(), career.club(f.away).name.to_upper(), DateUtil.format_short(f.date)])
		comp.data["stage"] = 2
		return
	var res := _results(career, comp, KO_BASE + 2)
	if res.is_empty():
		return
	comp.data["done"] = true
	if res["w"].has(mine):
		career.add_news("QUALIFIED FOR THE %s THROUGH THE PLAY-OFF!" % info(key)["name"])
	elif res["l"].has(mine):
		career.add_news("BEATEN IN THE %s PLAY-OFF" % info(key)["name"])
		Intl.judge(career, "BEATEN IN THE PLAY-OFFS", true)
	_zone_done(career, key, "IC", res["w"])


## Where the finals are played: the World Cup at its hosts' grounds (the 2030
## list, or each host's national stadium and its biggest club grounds), the
## rest at their fixed venues.
static func venues(career: CareerState, key: String, season: int) -> Array:
	var d := info(key)
	if key != "WC" or season + 1 == 2030:
		return d["venues"]
	var out := []
	for h in hosts(key, season):
		var nat: Club = career.nations.get(Intl.nation_id(h))
		if nat != null:
			out.append([nat.stadium, nat.capacity])
		var grounds := career.clubs.values().filter(func(c): return c.country == h and Finance.in_game(c))
		grounds.sort_custom(func(a, b): return a.capacity > b.capacity)
		for c in grounds.slice(0, 3):
			if not out.any(func(v): return v[0] == c.stadium):
				out.append([c.stadium, c.capacity])
	return out if not out.is_empty() else d["venues"]


## Exactly the finals' size: short (a zone with too few nations, play-offs
## that couldn't fill every path) is made up with the best of the rest - of
## the tournament's own confederation, or anyone for the World Cup - and long
## is trimmed from the weakest (never a host).
static func _fill(career: CareerState, key: String, ids: Array) -> Array:
	var d := info(key)
	var teams: int = d["teams"]
	var out := []
	for id in ids:
		if not out.has(id):
			out.append(id)
	if out.size() < teams:
		var rest := []
		for nat in career.nations.values():
			if d["conf"] != "FIFA" and Intl.conf(nat.country) != d["conf"]:
				continue
			if not out.has(nat.id) and Intl.active(career, nat.country) and not World.country(nat.country).get("banned", false):
				rest.append(nat.id)
		rest.sort_custom(func(a, b): return career.club(a).reputation > career.club(b).reputation)
		out += rest.slice(0, teams - out.size())
	var host_ids: Array = hosts(key, career.season).map(func(h): return Intl.nation_id(h))
	while out.size() > teams:
		var weakest := ""
		for id in out:
			if not host_ids.has(id) and (weakest == "" or career.club(id).reputation < career.club(weakest).reputation):
				weakest = id
		out.erase(weakest)
	return out


## Group-stage and knockout dates in June.
static func finals_dates(key: String, season: int) -> Dictionary:
	var y := season + 1
	var first := DateUtil.from_ymd(y, 6, int(DEF[key].get("start", 3)))
	var groups := [first, first + 4, first + 8]
	var ko := []
	var d := first + 12
	for s in DEF[key]["stages"]:
		ko.append(d)
		d += 4
	return {"groups": groups, "ko": ko}


static func _build_finals(career: CareerState, key: String, entrants: Array) -> void:
	var d := info(key)
	var comp := _comp(career, finals_id(key, career.season), "%s %d" % [d["name"], career.season + 1], d["short"], d["conf"], "finals")
	comp.data["venues"] = venues(career, key, career.season)
	comp.club_ids = entrants.duplicate()
	var sorted := entrants.duplicate()
	sorted.sort_custom(func(a, b): return career.club(a).reputation > career.club(b).reputation if career.club(a).reputation != career.club(b).reputation else a < b)
	# Hosts are top seeds.
	for h in hosts(key, career.season):
		var hid := Intl.nation_id(h)
		if sorted.has(hid):
			sorted.erase(hid)
			sorted.push_front(hid)
	comp.data["seed"] = sorted
	var n: int = d["groups"]
	var groups := []
	for g in n:
		groups.append([])
	var rng := _rng(career, comp.id)
	for pot in 4:
		var drawn := RoundRobin.shuffled(sorted.slice(pot * n, (pot + 1) * n), rng)
		for g in mini(n, drawn.size()):
			groups[g].append(drawn[g])
	comp.groups = groups
	_group_fixtures(career, comp, finals_dates(key, career.season)["groups"], "GROUP %s MD%d")
	if entrants.has(Intl.user_nation(career)):
		career.add_news("%s IS DRAWN: YOU ARE IN THE FINALS" % comp.name)


# --- progress --------------------------------------------------------------------------

static func ties(comp: Competition, round_no: int) -> Array:
	var out := []
	for t in comp.data.get("ties", []):
		if int(t["round"]) == round_no:
			out.append(t)
	return out


static func tie_of(comp: Competition, fid: int) -> Dictionary:
	for t in comp.data.get("ties", []):
		if (t["legs"] as Array).has(fid):
			return t
	return {}


static func group_table(career: CareerState, comp: Competition, g: int) -> Array:
	return LeagueTable.build_rounds(career, comp, comp.groups[g], 1, 6)


static func match_opts(career: CareerState, comp: Competition, f: Fixture) -> Dictionary:
	var o := {}
	var fmt: String = comp.data.get("fmt", "")
	if fmt == "finals" or fmt == "ic":
		var venues: Array = comp.data.get("venues", [])
		if not venues.is_empty():
			var v: Array = venues[f.id % venues.size()]
			o = {"neutral": true, "venue": v[0], "capacity": int(v[1])}
	if f.round < KO_BASE:
		return o
	o["need_winner"] = true
	var t := tie_of(comp, f.id)
	if (t.get("legs", []) as Array).size() == 2:
		if int(t["legs"][1]) != f.id:
			return {}
		var first: Fixture = career.fixtures[int(t["legs"][0])]
		o["agg"] = [first.ag, first.hg]
	return o


static func _results(career: CareerState, comp: Competition, round_no: int) -> Dictionary:
	var w := []
	var l := []
	for t in ties(comp, round_no):
		var r := Playoffs.aggregate(career, t)
		if r["winner"] == "":
			return {}
		w.append(r["winner"])
		l.append(r["low"] if r["winner"] == r["high"] else r["high"])
	return {"w": w, "l": l}


static func _played(career: CareerState, comp: Competition, below: int) -> bool:
	for f in career.comp_fixtures(comp.id):
		if f.round < below and not f.played:
			return false
	return true


## Daily: finish whatever is done and set up what comes next.
static func after_day(career: CareerState) -> void:
	for comp in career.comps.values():
		if comp.kind != "intl" or comp.data.get("fmt", "") in ["", "friendly"] or comp.data.get("done", false):
			continue
		match comp.data["fmt"]:
			"prelim":
				_finish_prelim(career, comp)
			"qual":
				_finish_qualifying(career, comp)
			"playoff":
				_advance_playoff(career, comp)
			"zone":
				_finish_zone(career, comp)
			"ic":
				_finish_ic(career, comp)
			"finals":
				_advance_finals(career, comp)


static func _finish_prelim(career: CareerState, comp: Competition) -> void:
	var res := _results(career, comp, KO_BASE + 1)
	if res.is_empty():
		return
	comp.data["done"] = true
	var key: String = comp.data.get("key", comp.id.left(comp.id.find("PR")))
	var prelim: Dictionary = career.intl.get("prelim", {})
	prelim[key] = {"season": career.season, "out": res["l"]}
	career.intl["prelim"] = prelim
	for id in res["l"]:
		if id == Intl.user_nation(career):
			career.add_news("OUT OF THE %s IN THE PRELIMINARY ROUND" % info(key)["name"])
			Intl.judge(career, "OUT IN THE PRELIMINARY ROUND", true)


static func _finish_qualifying(career: CareerState, comp: Competition) -> void:
	if not _played(career, comp, KO_BASE):
		return
	comp.data["done"] = true
	var key: String = comp.data.get("key", comp.id.left(comp.id.length() - 3))
	var d := info(key)
	var zone: String = comp.data.get("zone", "")
	var firsts := []
	var seconds := []
	var thirds := []
	for g in comp.groups.size():
		var t := group_table(career, comp, g)
		firsts.append(t[0])
		seconds.append(t[1])
		thirds.append(t[2])
	var by_record := func(a, b) -> bool:
		if a["pts"] != b["pts"]:
			return a["pts"] > b["pts"]
		if a["gd"] != b["gd"]:
			return a["gd"] > b["gd"]
		return a["f"] > b["f"]
	seconds.sort_custom(by_record)
	thirds.sort_custom(by_record)
	var qualified := []
	for r in firsts:
		qualified.append(r["club"])
	var direct: int = comp.data.get("direct", d.get("direct_seconds", 0))
	for r in seconds.slice(0, direct):
		qualified.append(r["club"])
	var places_left: int = int(comp.data.get("places", d["teams"])) - qualified.size()
	# Four play-off sides a place left: the best of the other runners-up, then
	# of the thirds.
	var playoff := []
	for r in seconds.slice(direct) + thirds:
		if playoff.size() >= places_left * 4:
			break
		playoff.append(r["club"])
	career.intl["qualified"] = qualified
	var mine := Intl.user_nation(career)
	if qualified.has(mine):
		career.add_news("QUALIFIED FOR THE %s!" % d["name"])
	elif playoff.has(mine):
		career.add_news("INTO THE %s PLAY-OFFS IN MARCH" % d["name"])
	elif comp.club_ids.has(mine):
		career.add_news("FAILED TO QUALIFY FOR THE %s" % d["name"])
		Intl.judge(career, "FAILED TO QUALIFY", true)
	# Play-off paths of four: single-match semi-finals (Friday, at the better
	# side's ground) and finals (Monday).
	var po_name := "%s PLAY-OFFS" % d["name"]
	if zone != "":
		po_name = "%s PLAY-OFFS - %s" % [d["name"], d["zones"][zone]["name"]]
	var po := _comp(career, key + "PO" + _year(career.season), po_name, "PLAY-OFFS", comp.country, "playoff")
	po.club_ids = playoff.duplicate()
	po.data["key"] = key
	po.data["zone"] = zone
	po.data["qualified"] = qualified
	# The path finals are drawn after the semi-finals: keep the Monday free.
	hold(career, playoff, Intl.windows(career.season)[3])
	var sorted := playoff.duplicate()
	sorted.sort_custom(func(a, b): return career.club(a).reputation > career.club(b).reputation)
	po.data["seed"] = sorted
	var mar: Array = Intl.windows(career.season)[3]
	var paths := sorted.size() / 4
	for p in paths:
		var path: Array = [sorted[p], sorted[sorted.size() - 1 - p], sorted[paths + p], sorted[sorted.size() - 1 - paths - p]]
		for pair in [[path[0], path[1]], [path[2], path[3]]]:
			var f := career.add_fixture(po, KO_BASE + 1, "PATH %s SEMI-FINAL" % char(65 + p), mar[0], pair[0], pair[1])
			po.data["ties"].append({"round": KO_BASE + 1, "legs": [f.id], "path": p})
	po.data["stage"] = 1
	if paths == 0:
		po.data["done"] = true
		_zone_done(career, key, zone, qualified)


static func _advance_playoff(career: CareerState, comp: Competition) -> void:
	var k := int(comp.data["stage"])
	var res := _results(career, comp, KO_BASE + k)
	if res.is_empty():
		return
	var key: String = comp.data["key"]
	var mine := Intl.user_nation(career)
	for id in res["l"]:
		if id == mine:
			career.add_news("BEATEN IN THE %s PLAY-OFFS" % info(key)["name"])
			Intl.judge(career, "BEATEN IN THE PLAY-OFFS", true)
	if k == 2:
		comp.data["done"] = true
		var qualified: Array = comp.data["qualified"] + res["w"]
		for id in res["w"]:
			if id == mine:
				career.add_news("QUALIFIED FOR THE %s THROUGH THE PLAY-OFFS!" % info(key)["name"])
		_zone_done(career, key, comp.data.get("zone", ""), qualified)
		return
	# Path finals: the two semi-final winners of each path.
	var mar: Array = Intl.windows(career.season)[3]
	var by_path := {}
	for t in ties(comp, KO_BASE + 1):
		var r := Playoffs.aggregate(career, t)
		if not by_path.has(t["path"]):
			by_path[t["path"]] = []
		by_path[t["path"]].append(r["winner"])
	for p in by_path:
		var pair: Array = by_path[p]
		var f := career.add_fixture(comp, KO_BASE + 2, "PATH %s FINAL" % char(65 + int(p)), mar[1], pair[0], pair[1])
		comp.data["ties"].append({"round": KO_BASE + 2, "legs": [f.id], "path": p})
	comp.data["stage"] = 2


static func _advance_finals(career: CareerState, comp: Competition) -> void:
	var key := comp.id.left(comp.id.length() - 2)
	var d := info(key)
	var stages: Array = d["stages"]
	var dates: Array = finals_dates(key, career.season)["ko"]
	var k := int(comp.data["stage"])
	var mine := Intl.user_nation(career)
	if k == 0:
		if not _played(career, comp, KO_BASE):
			return
		var firsts := []
		var seconds := []
		var thirds := []
		for g in comp.groups.size():
			var t := LeagueTable.build_rounds(career, comp, comp.groups[g], 1, 3)
			firsts.append(t[0]["club"])
			seconds.append(t[1]["club"])
			if t.size() > 2:
				thirds.append(t[2])
		thirds.sort_custom(func(a, b):
			if a["pts"] != b["pts"]:
				return a["pts"] > b["pts"]
			if a["gd"] != b["gd"]:
				return a["gd"] > b["gd"]
			return a["f"] > b["f"])
		var best_thirds := []
		for r in thirds.slice(0, int(d["thirds"])):
			best_thirds.append(r["club"])
		var through: Array = firsts + seconds + best_thirds
		comp.data["seed"] = through
		if comp.club_ids.has(mine) and not through.has(mine):
			career.add_news("OUT OF THE %s AT THE GROUP STAGE" % comp.name)
			_judge_finals(career, comp, -1)
		# Winners meet the lowest qualifiers; seeds keep apart until late.
		var pairs := []
		var n := through.size()
		for i in n / 2:
			pairs.append([through[i], through[n - 1 - i]])
		_draw_ko(career, comp, 1, pairs, dates[0], stages[0])
		return
	var res := _results(career, comp, KO_BASE + k)
	if res.is_empty():
		return
	for id in res["l"]:
		if id == mine:
			career.add_news("BEATEN IN THE %s FINAL" % comp.name if stages[k - 1] == "FINAL" else "KNOCKED OUT OF THE %s IN THE %s" % [comp.name, stages[k - 1]])
			_judge_finals(career, comp, k)
	if stages[k - 1] == "FINAL":
		var w: String = res["w"][0]
		comp.data["winner"] = w
		comp.data["done"] = true
		career.add_news("%s WIN THE %s!" % [career.club(w).name.to_upper(), comp.name], w != mine)
		if w == mine:
			_judge_finals(career, comp, stages.size() + 1)
		var won: Array = career.intl.get("winners", [])
		won.append({"comp": comp.name, "season": career.season, "winner": w})
		career.intl["winners"] = won
		return
	var seed: Array = comp.data["seed"]
	var pool: Array = res["w"]
	var pairs := []
	for i in range(0, pool.size() - 1, 2):
		var a: String = pool[i]
		var b: String = pool[i + 1]
		pairs.append([a, b] if seed.find(a) < seed.find(b) else [b, a])
	_draw_ko(career, comp, k + 1, pairs, dates[k], stages[k])


static func _draw_ko(career: CareerState, comp: Competition, k: int, pairs: Array, day: int, name: String) -> void:
	var mine := Intl.user_nation(career)
	for p in pairs:
		var f := career.add_fixture(comp, KO_BASE + k, name, day, p[0], p[1])
		comp.data["ties"].append({"round": KO_BASE + k, "legs": [f.id], "neutral": true})
		if f.involves(mine):
			career.add_news("%s %s: %s V %s (%s)" % [comp.name, name, career.club(p[0]).name.to_upper(), career.club(p[1]).name.to_upper(), DateUtil.format_short(day)])
	comp.data["stage"] = k


## The user's side went out at knockout stage k (0 = group, the number of
## stages + 1 = won it): judged against where its strength says it should go.
static func _judge_finals(career: CareerState, comp: Competition, k: int) -> void:
	var seed: Array = comp.club_ids.duplicate()
	seed.sort_custom(func(a, b): return career.club(a).reputation > career.club(b).reputation)
	var rank := seed.find(Intl.user_nation(career)) + 1
	var stages: Array = DEF[comp.id.left(comp.id.length() - 2)]["stages"]
	# Expected to reach: the stage with as many teams as the rank (16, 8, 4, 2).
	var expect := 0
	var teams := 2 * int(pow(2, stages.size() - 1))
	for s in stages.size():
		if rank <= teams:
			expect = s + 1
		teams /= 2
	var reached := maxi(k, 0)
	if k > stages.size():
		Intl.judge(career, "WON THE %s" % comp.name, false)
	elif reached <= expect - 2:
		Intl.judge(career, "A POOR %s" % comp.name, true)


static func all_done(career: CareerState) -> bool:
	for comp in career.comps.values():
		if comp.kind == "intl" and comp.data.get("fmt", "") in ["prelim", "qual", "playoff", "zone", "ic", "finals"] and not comp.data.get("done", false):
			return false
	return true


## International fixture this nation has on `day`, or a day kept free for a
## knockout tie not drawn yet (so friendlies avoid it).
static func busy(career: CareerState, id: String, day: int) -> bool:
	if (career.intl.get("hold", {}).get(str(day), []) as Array).has(id):
		return true
	for f in career.fixtures_on(day):
		if f.involves(id):
			return true
	return false


## Keep these nations free on these days (play-off ties drawn later).
static func hold(career: CareerState, ids: Array, days: Array) -> void:
	var h: Dictionary = career.intl.get("hold", {})
	for d in days:
		var have: Array = h.get(str(d), [])
		for id in ids:
			if not have.has(id):
				have.append(id)
		h[str(d)] = have
	career.intl["hold"] = h
