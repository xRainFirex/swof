class_name Continental
extends RefCounted
## Club competitions outside Europe, in their real formats, scaled to the
## nations in the game (the European ones are Europe):
##   SACL South American Champions Cup (the Libertadores): 4 groups of 4, home
##        and away; top two to two-legged quarter-finals and semi-finals, then a
##        one-off final at a neutral venue. Third in a group drops into the SAC.
##   SAC  South American Cup (the Sudamericana): the same groups; winners go
##        straight to the quarter-finals, runners-up play the SACL's thirds in a
##        two-legged knockout play-off.
##   NACC North American Champions Cup: a straight two-legged knockout from the
##        round of 16, one-off final at the better-seeded club's ground.
##   ASCC Asian Champions Cup (the Champions League Elite): a league stage, 8
##        games each against 8 different opponents, then the top 8 play a finals
##        tournament of single matches at one neutral host.
##   ICC  Intercontinental Cup: last season's winners in a ladder of one-off
##        matches at a neutral venue in December - Asia v North America, the
##        winner v South America, then that winner v the European champions.
## Places come from last season's tables and cups (cup winners first); the
## first season's ladder uses the real 2025 winners. Group and league-stage
## rounds are 1..8; knockout stage k (1-based, INFO stages) is round KO_BASE + k.
## Competition.country is the confederation (CONMEBOL, CONCACAF, AFC; FIFA for
## the ICC). State in comp.data: fmt, stage (knockout stages drawn), ties
## [{round, legs, neutral?}], seed (knockout seeding, best first), byes,
## drop_in (SAC: the SACL's thirds), lp (league stage), winner, venue, capacity.

const TUE := 2
const WED := 3
const THU := 4
const SAT := 6
const KO_BASE := 200
const GROUP_SIZE := 4

const IDS := ["SACL", "SAC", "NACC", "ASCC", "CAFCL", "ICC"]
const INFO := {
	"SACL": {"name": "SOUTH AMERICAN CHAMPIONS CUP", "short": "SA CHAMPS", "conf": "CONMEBOL", "fmt": "groups",
		"places": {"BRA": 3, "ARG": 3, "URU": 2, "COL": 2, "ECU": 1, "CHI": 1, "PAR": 1, "PER": 1, "BOL": 1, "VEN": 1}, "cup": true, "wd": TUE, "drop": "SAC",
		"stages": ["QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"venues": [["Lima Stadium", 50000], ["Asuncion Stadium", 45000], ["Montevideo Stadium", 60000]],
		"prize": {"group": 2400000, "win": 270000, "draw": 0, "ko": [1500000, 2000000, 5000000], "champ": 15000000}},
	"SAC": {"name": "SOUTH AMERICAN CUP", "short": "SA CUP", "conf": "CONMEBOL", "fmt": "groups",
		"places": {"BRA": 3, "ARG": 3, "URU": 2, "COL": 2, "ECU": 1, "CHI": 1, "PAR": 1, "PER": 1, "BOL": 1, "VEN": 1}, "cup": false, "wd": THU,
		"stages": ["KNOCKOUT PLAY-OFF", "QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"venues": [["Asuncion Stadium", 45000], ["Barranquilla Stadium", 46000], ["Santiago Stadium", 48000]],
		"prize": {"group": 800000, "win": 80000, "draw": 0, "ko": [300000, 500000, 800000, 2000000], "champ": 5000000}},
	"NACC": {"name": "NORTH AMERICAN CHAMPIONS CUP", "short": "NA CHAMPS", "conf": "CONCACAF", "fmt": "knockout",
		"places": {"USA": 5, "MEX": 5, "CRC": 1, "HON": 1, "PAN": 1, "GUA": 1, "JAM": 1, "CAN": 1}, "cup": true, "wd": TUE,
		"stages": ["ROUND OF 16", "QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"venues": [],
		"prize": {"group": 0, "win": 0, "draw": 0, "ko": [250000, 400000, 700000, 1500000], "champ": 4000000}},
	"ASCC": {"name": "ASIAN CHAMPIONS CUP", "short": "ASIA CHAMPS", "conf": "AFC", "fmt": "league",
		"places": {"JPN": 3, "KSA": 3, "KOR": 2, "AUS": 1, "IRN": 2, "QAT": 1, "UAE": 1, "CHN": 1, "UZB": 1, "THA": 1}, "cup": true, "wd": TUE,
		"stages": ["QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"venues": [["Jeddah Sports City", 62345]],
		"prize": {"group": 650000, "win": 80000, "draw": 40000, "ko": [800000, 1200000, 3000000], "champ": 8000000}},
	"CAFCL": {"name": "AFRICAN CHAMPIONS CUP", "short": "AFRICA CHAMPS", "conf": "CAF", "fmt": "groups",
		"places": {"EGY": 2, "MAR": 2, "TUN": 2, "ALG": 2, "RSA": 2, "NGA": 1, "GHA": 1, "SEN": 1, "CIV": 1, "CMR": 1, "COD": 1}, "cup": true, "wd": TUE,
		"stages": ["QUARTER-FINAL", "SEMI-FINAL", "FINAL"],
		"venues": [["Cairo Stadium", 75000], ["Casablanca Stadium", 67000], ["Johannesburg Stadium", 94000]],
		"prize": {"group": 600000, "win": 60000, "draw": 0, "ko": [400000, 700000, 1500000], "champ": 4000000}},
	"ICC": {"name": "INTERCONTINENTAL CUP", "short": "INTERCONT.", "conf": "FIFA", "fmt": "ladder",
		"stages": ["FIRST ROUND", "SECOND ROUND", "CHALLENGER CUP", "FINAL"],
		"venues": [["Doha Stadium", 80000]],
		"prize": {"group": 0, "win": 0, "draw": 0, "ko": [1000000, 1500000, 2500000, 3500000], "champ": 4000000}},
}
## League-stage games per club (ASCC).
const LEAGUE_GAMES := 8
## The first season's Intercontinental Cup: the real 2025 winners (Africa's:
## a Cairo club, as Pyramids were).
const FIRST_WINNERS := {"CAFCL": "EGY_CAI", "ASCC": "KSA_AHL", "NACC": "MEX_CAZ", "SACL": "BRA_FLA", "UCL": "FRA_PSG"}
## The ladder's order: who joins at each round.
const LADDER := ["CAFCL", "ASCC", "NACC", "SACL", "UCL"]


## A cup's INFO with any pack's name, short name and venues.
static func info(id: String) -> Dictionary:
	var out: Dictionary = INFO[id].duplicate()
	out.merge(Packs.cont(id), true)
	return out


static func is_cont(comp: Competition) -> bool:
	return comp.kind == "cont"


# --- places --------------------------------------------------------------------------

## Next season's entrants: {comp id: [club ids]}. `tables` maps league id ->
## final order, `cups` cup id -> winner, `winners` comp id -> last winner.
static func allocate(career: CareerState, tables: Dictionary, cups: Dictionary, winners: Dictionary) -> Dictionary:
	var out := {}
	var used := {}
	for id in ["SACL", "SAC", "NACC", "ASCC", "CAFCL"]:
		var ids := []
		var places: Dictionary = INFO[id]["places"]
		for code in places:
			var quota: int = places[code]
			var mine := []
			var cup: String = cups.get(code + "C", "")
			if INFO[id]["cup"] and cup != "" and not used.has(cup) and career.clubs.has(cup):
				mine.append(cup)
			# A league without a table yet (added to an older save): its
			# biggest clubs.
			var order: Array = tables.get(code + "1", [])
			if order.is_empty():
				order = career.clubs.values().filter(func(c): return c.league == code + "1").map(func(c): return c.id)
				order.sort_custom(func(a, b): return career.club(a).reputation > career.club(b).reputation)
			for club in order:
				if mine.size() >= quota:
					break
				if not used.has(club) and not mine.has(club):
					mine.append(club)
			for club in mine:
				used[club] = true
			ids.append_array(mine)
		out[id] = ids
	var ladder := []
	for key in LADDER:
		var w: String = winners.get(key, "")
		# A cup that wasn't played this season (added since the save began):
		# last year's real winner. A cup that was played but has no winner
		# leaves the ladder out, as before.
		if w == "" and not career.comps.has(key):
			w = FIRST_WINNERS.get(key, "")
		if w != "" and career.clubs.has(w) and not ladder.has(w):
			ladder.append(w)
	out["ICC"] = ladder if ladder.size() == LADDER.size() else []
	return out


## This season's winners, for next season's ladder.
static func winners(career: CareerState) -> Dictionary:
	var out := {}
	for key in LADDER:
		var comp: Competition = career.comps.get(key)
		if comp != null and comp.data.get("winner", "") != "":
			out[key] = comp.data["winner"]
	return out


# --- building a season -----------------------------------------------------------------

static func build(career: CareerState, entry: Dictionary) -> void:
	for id in IDS:
		var ids: Array = entry.get(id, [])
		var fmt: String = INFO[id]["fmt"]
		var need := LADDER.size() if fmt == "ladder" else 16
		if ids.size() < need:
			continue
		var inf := info(id)
		var comp := Competition.new()
		comp.id = id
		comp.name = inf["name"]
		comp.short_name = inf["short"]
		comp.kind = "cont"
		comp.country = INFO[id]["conf"]
		comp.club_ids = ids.slice(0, need)
		# Into a continental cup: background clubs get their players.
		for cid in comp.club_ids:
			Background.materialize(career, career.club(cid))
		var venues: Array = inf["venues"]
		var v: Array = venues[(career.season - 2025) % venues.size()] if not venues.is_empty() else ["", 0]
		comp.data = {"fmt": fmt, "stage": 0, "ties": [], "winner": "", "seed": [], "byes": [], "drop_in": [], "lp": [],
			"venue": v[0], "capacity": int(v[1])}
		career.comps[id] = comp
		match fmt:
			"groups":
				_build_groups(career, comp)
			"league":
				_build_league(career, comp)
			"knockout":
				_build_knockout(career, comp)
			"ladder":
				_build_ladder(career, comp)


static func _rng(career: CareerState, comp: Competition, key: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, comp.id, key])
	return rng


## Strongest first (reputation; there are no coefficients outside Europe).
static func _by_strength(career: CareerState, ids: Array) -> Array:
	var out := ids.duplicate()
	out.sort_custom(func(a, b):
		var ra: int = career.club(a).reputation
		var rb: int = career.club(b).reputation
		return ra > rb if ra != rb else a < b)
	return out


## Every fortnight from `first`.
static func _matchdays(first: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append(first + 14 * i)
	return out


static func _build_groups(career: CareerState, comp: Competition) -> void:
	var rng := _rng(career, comp, "groups")
	var ids := _by_strength(career, comp.club_ids)
	var n := ids.size() / GROUP_SIZE
	var groups := []
	for g in n:
		groups.append([])
	# One club from each pot of four in every group.
	for pot in GROUP_SIZE:
		var drawn := RoundRobin.shuffled(ids.slice(pot * n, (pot + 1) * n), rng)
		for g in n:
			groups[g].append(drawn[g])
	comp.groups = groups
	var s := career.season
	var days := _matchdays(DateUtil.nth_weekday(s, 9, INFO[comp.id]["wd"], 3), 6)
	var pattern := [[[0, 1], [2, 3]], [[0, 2], [1, 3]], [[0, 3], [1, 2]]]
	for g in n:
		var grp: Array = groups[g]
		for md in 6:
			var half: int = md / 3
			for p in pattern[md % 3]:
				var h: String = grp[p[0]] if half == 0 else grp[p[1]]
				var a: String = grp[p[1]] if half == 0 else grp[p[0]]
				career.add_fixture(comp, md + 1, "GROUP %s MD%d" % [char(65 + g), md + 1], days[md], h, a)
		if grp.has(career.user_club):
			var names := []
			for id in grp:
				names.append(career.club(id).short_name)
			career.add_news("%s GROUP %s: %s" % [comp.name, char(65 + g), ", ".join(names)])


static func _build_league(career: CareerState, comp: Competition) -> void:
	var rng := _rng(career, comp, "league")
	var ids := RoundRobin.shuffled(comp.club_ids, rng)
	comp.data["lp"] = ids.duplicate()
	var s := career.season
	var wd: int = INFO[comp.id]["wd"]
	var days := [DateUtil.nth_weekday(s, 9, wd, 3), DateUtil.nth_weekday(s, 10, wd, 1), DateUtil.nth_weekday(s, 10, wd, 3),
		DateUtil.nth_weekday(s, 11, wd, 1), DateUtil.nth_weekday(s, 11, wd, 3), DateUtil.nth_weekday(s, 12, wd, 1),
		DateUtil.nth_weekday(s + 1, 2, wd, 1), DateUtil.nth_weekday(s + 1, 2, wd, 3)]
	# The first LEAGUE_GAMES rounds of a round robin (circle method): 8
	# different opponents each. Home goes to whichever side has had fewer.
	var n := ids.size()
	var ring := ids.slice(1)
	var homes := {}
	for r in LEAGUE_GAMES:
		var order: Array = [ids[0]] + ring
		for i in n / 2:
			var a: String = order[i]
			var b: String = order[n - 1 - i]
			var a_home: bool = int(homes.get(a, 0)) <= int(homes.get(b, 0))
			var h: String = a if a_home else b
			homes[h] = int(homes.get(h, 0)) + 1
			career.add_fixture(comp, r + 1, "LEAGUE STAGE MD%d" % (r + 1), days[r], h, b if a_home else a)
		ring.push_front(ring.pop_back())
	if ids.has(career.user_club):
		career.add_news("%s: A LEAGUE STAGE OF %d GAMES. THE TOP 8 GO TO THE FINALS AT %s." % [comp.name, LEAGUE_GAMES, str(comp.data["venue"]).to_upper()])


static func _build_knockout(career: CareerState, comp: Competition) -> void:
	var rng := _rng(career, comp, "r16")
	var seed := _by_strength(career, comp.club_ids)
	comp.data["seed"] = seed
	var half := seed.size() / 2
	var unseeded := RoundRobin.shuffled(seed.slice(half), rng)
	var pairs := []
	for s in seed.slice(0, half):
		# Avoid a same-country tie where possible.
		var pick := 0
		for i in unseeded.size():
			if career.club(unseeded[i]).country != career.club(s).country:
				pick = i
				break
		pairs.append([s, unseeded[pick]])
		unseeded.remove_at(pick)
	# Drawn at the start; its money is paid with the participation money.
	_draw_stage(career, comp, 1, pairs, false)


static func _build_ladder(career: CareerState, comp: Competition) -> void:
	comp.data["seed"] = comp.club_ids.duplicate()
	_draw_stage(career, comp, 1, [[comp.club_ids[0], comp.club_ids[1]]], false)


# --- knockouts -------------------------------------------------------------------------

## Stage k's dates: [first leg, second leg] or [single match].
static func stage_dates(career: CareerState, comp: Competition, k: int) -> Array:
	var s := career.season
	var wd: int = INFO[comp.id]["wd"] if INFO[comp.id].has("wd") else WED
	var name: String = INFO[comp.id]["stages"][k - 1]
	match comp.id:
		"ASCC":
			var d := DateUtil.nth_weekday(s + 1, 4, TUE, 4)
			return [d + 4 * (k - 1)]
		"ICC":
			var d := DateUtil.nth_weekday(s, 12, WED, 2)
			return [d + 4 * (k - 1)]
	if name == "FINAL":
		return [DateUtil.nth_weekday(s + 1, 5, SAT, 3 if comp.id == "SAC" else 4)]
	var first := 0
	match name:
		"KNOCKOUT PLAY-OFF":
			first = DateUtil.nth_weekday(s + 1, 2, wd, 2)
		"ROUND OF 16":
			first = DateUtil.nth_weekday(s + 1, 2, wd, 2)
		"QUARTER-FINAL":
			first = DateUtil.nth_weekday(s + 1, 3, wd, 1 if comp.id != "NACC" else 2)
		"SEMI-FINAL":
			first = DateUtil.nth_weekday(s + 1, 4, wd, 2 if comp.id != "NACC" else 3)
	return [first, first + 7]


## Single matches everywhere in the ASCC finals and the ICC; elsewhere two
## legs until the final.
static func _single(comp: Competition, k: int) -> bool:
	return comp.data["fmt"] in ["league", "ladder"] or INFO[comp.id]["stages"][k - 1] == "FINAL"


## Draw stage k from [seeded, other] pairs (the seeded club hosts the second
## leg, or is "home" in a one-off match).
static func _draw_stage(career: CareerState, comp: Competition, k: int, pairs: Array, pay: bool = true) -> void:
	var name: String = INFO[comp.id]["stages"][k - 1]
	var dates := stage_dates(career, comp, k)
	var round_no := KO_BASE + k
	var neutral: bool = comp.data["venue"] != "" and _single(comp, k)
	for p in pairs:
		var seeded: String = p[0]
		var other: String = p[1]
		for id in [seeded, other]:
			if not comp.club_ids.has(id):
				comp.club_ids.append(id)
		if _single(comp, k):
			var f := career.add_fixture(comp, round_no, name, dates[0], seeded, other)
			comp.data["ties"].append({"round": round_no, "legs": [f.id], "neutral": neutral})
			if f.involves(career.user_club):
				var where := (" AT " + str(comp.data["venue"]).to_upper()) if neutral else ""
				career.add_news("%s %s: %s V %s (%s)%s" % [comp.name, name, career.club(seeded).short_name, career.club(other).short_name, DateUtil.format_short(dates[0]), where])
		else:
			var l1 := career.add_fixture(comp, round_no, name + " 1ST LEG", dates[0], other, seeded)
			var l2 := career.add_fixture(comp, round_no, name + " 2ND LEG", dates[1], seeded, other)
			comp.data["ties"].append({"round": round_no, "legs": [l1.id, l2.id]})
			if l1.involves(career.user_club):
				career.add_news("%s %s: %s V %s (%s & %s)" % [comp.name, name, career.club(other).short_name,
					career.club(seeded).short_name, DateUtil.format_short(dates[0]), DateUtil.format_short(dates[1])])
	var money: Array = INFO[comp.id]["prize"]["ko"]
	if pay and k - 1 < money.size():
		for p in pairs:
			for id in p:
				Finance.add(career.club(id), "europe", money[k - 1])
	comp.data["stage"] = k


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


## Winners and losers of a knockout round, or {} while it's being played.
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


static func match_opts(career: CareerState, comp: Competition, f: Fixture) -> Dictionary:
	if f.round < KO_BASE:
		return {}
	var t := tie_of(comp, f.id)
	if t.is_empty():
		return {}
	if (t["legs"] as Array).size() == 1:
		var o := {"need_winner": true}
		if t.get("neutral", false):
			o["neutral"] = true
			o["venue"] = comp.data.get("venue", "")
			o["capacity"] = int(comp.data.get("capacity", 40000))
		return o
	if int(t["legs"][1]) != f.id:
		return {}
	var first: Fixture = career.fixtures[int(t["legs"][0])]
	return {"need_winner": true, "agg": [first.ag, first.hg]}


## Group and league-stage money (from MatchResultApplier).
static func on_result(career: CareerState, comp: Competition, f: Fixture) -> void:
	if f.round >= KO_BASE:
		return
	var p: Dictionary = INFO[comp.id]["prize"]
	if f.hg == f.ag:
		if int(p["draw"]) > 0:
			Finance.add(career.club(f.home), "europe", p["draw"])
			Finance.add(career.club(f.away), "europe", p["draw"])
	elif int(p["win"]) > 0:
		Finance.add(career.club(f.home if f.hg > f.ag else f.away), "europe", p["win"])


static func _stage_played(career: CareerState, comp: Competition) -> bool:
	for f in career.comp_fixtures(comp.id):
		if f.round < KO_BASE and not f.played:
			return false
	return true


static func group_table(career: CareerState, comp: Competition, g: int) -> Array:
	return LeagueTable.build_rounds(career, comp, comp.groups[g], 1, 6)


static func league_table(career: CareerState, comp: Competition) -> Array:
	return LeagueTable.build_rounds(career, comp, comp.data["lp"], 1, LEAGUE_GAMES)


## After every matchday: finish stages that are done and draw the next.
static func after_day(career: CareerState) -> void:
	for id in IDS:
		var comp: Competition = career.comps.get(id)
		if comp == null or comp.data["winner"] != "":
			continue
		# Taking part pays once the season is under way (as in Europe).
		if not comp.data.get("paid", false):
			comp.data["paid"] = true
			var prize: int = INFO[id]["prize"]["group"]
			if prize > 0:
				for club in comp.club_ids:
					Finance.add(career.club(club), "europe", prize)
			# A knockout or ladder drawn at the start: its first round's money now too.
			if comp.data["fmt"] in ["knockout", "ladder"]:
				for t in ties(comp, KO_BASE + 1):
					var f: Fixture = career.fixtures[int(t["legs"][0])]
					for club in [f.home, f.away]:
						Finance.add(career.club(club), "europe", INFO[id]["prize"]["ko"][0])
		if int(comp.data["stage"]) == 0:
			_finish_first_stage(career, comp)
		else:
			_advance(career, comp)


static func _finish_first_stage(career: CareerState, comp: Competition) -> void:
	if not _stage_played(career, comp):
		return
	if comp.data["fmt"] == "league":
		var ids := []
		for r in league_table(career, comp):
			ids.append(r["club"])
		comp.data["seed"] = ids
		for i in ids.size():
			if ids[i] == career.user_club:
				career.add_news("%s LEAGUE STAGE: %s - %s" % [comp.name, Europe.ordinal(i + 1), "THROUGH TO THE FINALS" if i < 8 else "ELIMINATED"])
		_draw_stage(career, comp, 1, [[ids[0], ids[7]], [ids[1], ids[6]], [ids[2], ids[5]], [ids[3], ids[4]]])
		return
	# Groups: the SAC waits for the SACL's thirds.
	if comp.id == "SAC":
		var top: Competition = career.comps.get("SACL")
		if top != null and int(top.data["stage"]) == 0:
			return
	var firsts := []
	var seconds := []
	var thirds := []
	for g in comp.groups.size():
		var t := group_table(career, comp, g)
		firsts.append(t[0]["club"])
		seconds.append(t[1]["club"])
		thirds.append(t[2]["club"])
		for i in t.size():
			if t[i]["club"] == career.user_club:
				var fate := "THROUGH" if i < 2 else ("INTO THE %s" % info(INFO[comp.id]["drop"])["name"] if i == 2 and INFO[comp.id].has("drop") else "ELIMINATED")
				career.add_news("%s GROUP %s: %s - %s" % [comp.name, char(65 + g), Europe.ordinal(i + 1), fate])
	comp.data["seed"] = firsts + seconds
	var rng := _rng(career, comp, "ko1")
	if INFO[comp.id].has("drop"):
		var to: Competition = career.comps.get(INFO[comp.id]["drop"])
		if to != null:
			to.data["drop_in"] = thirds
	if comp.id == "SAC":
		# Runners-up play the SACL's thirds; group winners wait in the quarter-finals.
		comp.data["byes"] = firsts
		var others := RoundRobin.shuffled(comp.data["drop_in"], rng)
		var pairs := []
		for i in seconds.size():
			if i < others.size():
				pairs.append([seconds[i], others[i]])
		_draw_stage(career, comp, 1, pairs)
		return
	# Group winners meet another group's runners-up.
	var pairs := []
	for g in firsts.size():
		pairs.append([firsts[g], seconds[(g + 1) % seconds.size()]])
	_draw_stage(career, comp, 1, pairs)


static func _advance(career: CareerState, comp: Competition) -> void:
	var k := int(comp.data["stage"])
	var stages: Array = INFO[comp.id]["stages"]
	var res := _results(career, comp, KO_BASE + k)
	if res.is_empty():
		return
	for club in res["l"]:
		if club == career.user_club:
			career.add_news("BEATEN IN THE %s FINAL" % comp.name if stages[k - 1] == "FINAL" else "KNOCKED OUT OF THE %s IN THE %s" % [comp.name, stages[k - 1]])
	if stages[k - 1] == "FINAL":
		var w: String = res["w"][0]
		comp.data["winner"] = w
		Finance.add(career.club(w), "europe", INFO[comp.id]["prize"]["champ"])
		career.add_news("%s WIN THE %s!" % [career.club(w).name, comp.name], w != career.user_club)
		return
	var pool: Array = res["w"].duplicate()
	if comp.id == "SAC" and k == 1:
		pool = comp.data["byes"] + pool
	var seed: Array = comp.data["seed"]
	var rank := func(id: String) -> int:
		var i := seed.find(id)
		return i if i >= 0 else 999
	var pairs := []
	if comp.data["fmt"] == "ladder":
		# The winner meets the next continent's champion (listed "home").
		pairs = [[seed[k + 1], pool[0]]]
	elif comp.data["fmt"] == "league":
		# Finals tournament: winners in bracket order.
		for i in range(0, pool.size() - 1, 2):
			var a: String = pool[i]
			var b: String = pool[i + 1]
			pairs.append([a, b] if rank.call(a) < rank.call(b) else [b, a])
	else:
		var drawn := RoundRobin.shuffled(pool, _rng(career, comp, "ko%d" % (k + 1)))
		for i in range(0, drawn.size() - 1, 2):
			var a: String = drawn[i]
			var b: String = drawn[i + 1]
			pairs.append([a, b] if rank.call(a) < rank.call(b) else [b, a])
	_draw_stage(career, comp, k + 1, pairs)


static func all_done(career: CareerState) -> bool:
	for id in IDS:
		var comp: Competition = career.comps.get(id)
		if comp != null and comp.data.get("winner", "") == "":
			return false
	return true


## Coefficient-style points for club reputation (Standing.drift): 2 a win, 1 a
## draw, and 1 for each knockout stage reached.
static func season_points(career: CareerState) -> Dictionary:
	var pts := {}
	for id in IDS:
		var comp: Competition = career.comps.get(id)
		if comp == null:
			continue
		for club in comp.club_ids:
			pts[club] = pts.get(club, 0.0)
		for f in career.comp_fixtures(id):
			if not f.played:
				continue
			var w: String = f.winner() if f.round >= KO_BASE else ("" if f.hg == f.ag else (f.home if f.hg > f.ag else f.away))
			if w == "" and f.hg == f.ag and f.ph < 0:
				pts[f.home] += 1.0
				pts[f.away] += 1.0
			elif w != "":
				pts[w] += 2.0
		for t in comp.data.get("ties", []):
			var f: Fixture = career.fixtures[int(t["legs"][0])]
			pts[f.home] = pts.get(f.home, 0.0) + 1.0
			pts[f.away] = pts.get(f.away, 0.0) + 1.0
	return pts


## The format, for the competition screen.
static func describe(comp: Competition) -> String:
	match comp.id:
		"SACL":
			return "4 GROUPS OF 4, HOME AND AWAY. THE TOP TWO GO TO TWO-LEGGED QUARTER-FINALS AND SEMI-FINALS; THIRD DROPS INTO THE SOUTH AMERICAN CUP. ONE-OFF FINAL AT %s." % str(comp.data.get("venue", "")).to_upper()
		"SAC":
			return "4 GROUPS OF 4. WINNERS GO TO THE QUARTER-FINALS; RUNNERS-UP PLAY THE CHAMPIONS CUP'S THIRD-PLACED CLUBS IN A TWO-LEGGED PLAY-OFF. ONE-OFF FINAL AT %s." % str(comp.data.get("venue", "")).to_upper()
		"NACC":
			return "A TWO-LEGGED KNOCKOUT FROM THE ROUND OF 16. THE FINAL IS ONE MATCH AT THE BETTER-SEEDED CLUB'S GROUND."
		"ASCC":
			return "A LEAGUE STAGE: 8 GAMES EACH AGAINST 8 DIFFERENT OPPONENTS. THE TOP 8 PLAY A FINALS TOURNAMENT OF SINGLE MATCHES AT %s." % str(comp.data.get("venue", "")).to_upper()
		"CAFCL":
			return "4 GROUPS OF 4, HOME AND AWAY. THE TOP TWO GO TO TWO-LEGGED QUARTER-FINALS AND SEMI-FINALS, THEN A ONE-OFF FINAL AT %s." % str(comp.data.get("venue", "")).to_upper()
		"ICC":
			return "LAST SEASON'S CHAMPIONS: AFRICA V ASIA, THE WINNER V NORTH AMERICA, THEN SOUTH AMERICA, THEN THE EUROPEAN CHAMPIONS IN THE FINAL. ONE-OFF MATCHES AT %s IN DECEMBER." % str(comp.data.get("venue", "")).to_upper()
	return ""
