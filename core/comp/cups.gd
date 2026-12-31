class_name Cups
extends RefCounted
## League Cup (Premier Sports Cup format) and Scottish Cup.
##
## League Cup: the previous season's top five Premiership clubs get byes to the
## round of 16. The other 37 SPFL clubs plus 3 non-league invitees play 8
## seeded groups of 5 in July (single round robin, 2H/2A each; win 3, drawn
## games go to penalties worth 2 / 1). The group winners and the 3 best
## runners-up join the byes in a single-leg knockout (ET + pens).
##
## Scottish Cup: single-leg knockout, no replays, staggered entry:
##   R2 League Two + non-league, R3 Championship + League One,
##   R4 Premiership, then R5, QF, SF, Final.
## R3 has more entrants than a clean bracket allows, so the draw hands out
## byes to reach 20 qualifiers (with Premiership sides that makes 32 in R4).
##
## Knockout rounds are drawn as soon as the previous round is complete. Every
## tie is played midweek (or on a Sunday / after the leagues end) so cup
## games never clash with league fixtures.

const LC := "LC"
const SC := "SC"
## 2024/25 Premiership top five: byes to the first season's League Cup round of 16.
## Later seasons use the previous final table (CareerState.lc_byes).
const PREV_TOP5 := ["CEL", "RAN", "HIB", "DUU", "ABE"]
const LC_INVITES := ["BRE", "BON", "BUC"]
const GROUP_ROUNDS := 5
const NEUTRAL_VENUE := "Mount Florida"
const NEUTRAL_CAPACITY := 51866
## Scotland's two cups (names and neutral venue a pack can change: Packs.cup).
const BUILT_IN := {
	LC: {"name": "SCOTTISH LEAGUE CUP", "short": "L.CUP", "venue": NEUTRAL_VENUE},
	SC: {"name": "SCOTTISH CUP", "short": "S.CUP", "venue": NEUTRAL_VENUE},
}

const SUN := 0
const TUE := 2
const SAT := 6


static func build(career: CareerState, rng: RandomNumberGenerator) -> void:
	_build_league_cup(career, rng)
	_build_scottish_cup(career)
	for country in World.countries():
		if country["bespoke"]:
			continue
		var used := {}
		for cup in country["cups"]:
			_build_domestic(career, country["code"], cup, used)


## A Scottish cup's name, short name and venue, with any pack's changes.
static func built_in(id: String) -> Dictionary:
	var out: Dictionary = BUILT_IN[id].duplicate()
	out.merge(Packs.cup(id), true)
	return out


static func is_cup(comp: Competition) -> bool:
	return comp.kind == "cup"


static func is_group_round(comp: Competition, round_no: int) -> bool:
	return comp.id == LC and round_no <= GROUP_ROUNDS


## The knockout round definition for a round number, or {} for group games.
static func round_def(comp: Competition, round_no: int) -> Dictionary:
	for rd in comp.data.get("rounds", []):
		if int(rd["round"]) == round_no:
			return rd
	return {}


static func match_opts(comp: Competition, round_no: int) -> Dictionary:
	if is_group_round(comp, round_no):
		return {"draw_pens": true}
	var o := {"need_winner": true}
	if round_def(comp, round_no).get("neutral", false):
		o["neutral"] = true
		o["venue"] = comp.data.get("venue", NEUTRAL_VENUE)
		o["capacity"] = int(comp.data.get("capacity", NEUTRAL_CAPACITY))
	return o


static func _ids(career: CareerState, tiers: Array) -> Array:
	var out := []
	for c in career.clubs.values():
		if c.country == World.HOME and tiers.has(c.tier):
			out.append(c.id)
	return out


# --- League Cup ----------------------------------------------------------------

static func _build_league_cup(career: CareerState, rng: RandomNumberGenerator) -> void:
	var s := career.season
	var comp := Competition.new()
	comp.id = LC
	var info := built_in(LC)
	comp.name = info["name"]
	comp.short_name = info["short"]
	comp.kind = "cup"
	var byes := []
	for id in (career.lc_byes if not career.lc_byes.is_empty() else PREV_TOP5):
		if career.clubs.has(id):
			byes.append(id)
	var entrants := []
	for id in _ids(career, [1, 2, 3, 4]) + LC_INVITES:
		if career.clubs.has(id) and not byes.has(id):
			entrants.append(id)
	comp.club_ids = entrants + byes

	# Seeded draw: five pots of eight by strength, one club from each pot per group.
	entrants.sort_custom(func(a, b):
		var ca: Club = career.clubs[a]
		var cb: Club = career.clubs[b]
		if ca.tier != cb.tier:
			return ca.tier < cb.tier
		return ca.reputation > cb.reputation)
	var n_groups := entrants.size() / 5
	var groups := []
	for g in n_groups:
		groups.append([])
	for pot in 5:
		var ids := RoundRobin.shuffled(entrants.slice(pot * n_groups, (pot + 1) * n_groups), rng)
		for g in n_groups:
			groups[g].append(ids[g])
	comp.groups = groups
	career.comps[LC] = comp

	var first := DateUtil.nth_weekday(s, 7, SAT, 2)
	var dates := [first, first + 3, first + 7, first + 10, first + 14]
	for g in groups.size():
		var rounds := _group_rounds(groups[g], rng)
		for r in rounds.size():
			for p in rounds[r]:
				career.add_fixture(comp, r + 1, "GROUP %s MD%d" % [char(65 + g), r + 1], dates[r], p[0], p[1])

	comp.data = {
		"drawn": 0, "winner": "", "carry": [],
		"rounds": [
			{"round": 6, "label": "ROUND OF 16", "date": DateUtil.nth_weekday(s, 8, TUE, 3), "enter": byes},
			{"round": 7, "label": "QUARTER-FINAL", "date": DateUtil.nth_weekday(s, 9, TUE, 4)},
			{"round": 8, "label": "SEMI-FINAL", "date": DateUtil.nth_weekday(s, 11, SUN, 1), "neutral": true},
			{"round": 9, "label": "FINAL", "date": DateUtil.nth_weekday(s, 12, SUN, 2), "neutral": true},
		],
		"venue": info["venue"],
	}


## Single round robin for 5 clubs: 5 matchdays, one club rests each time,
## every club gets exactly 2 home and 2 away games.
static func _group_rounds(ids: Array, rng: RandomNumberGenerator) -> Array:
	var rounds := RoundRobin.single(ids + ["-"], rng)
	for r in rounds:
		for i in range(r.size() - 1, -1, -1):
			if r[i][0] == "-" or r[i][1] == "-":
				r.remove_at(i)
	var targets := {}
	for id in ids:
		targets[id] = 2.0
	RoundRobin.balance(rounds, targets)
	return rounds


static func group_table(career: CareerState, comp: Competition, g: int) -> Array:
	return LeagueTable.build_group(career, comp, comp.groups[g], GROUP_ROUNDS)


static func _group_stage_done(career: CareerState, comp: Competition) -> bool:
	for f in career.comp_fixtures(comp.id):
		if f.round <= GROUP_ROUNDS and not f.played:
			return false
	return true


## Group winners plus the best runners-up to make the numbers up to 16.
static func lc_qualifiers(career: CareerState, comp: Competition) -> Array:
	var winners := []
	var runners := []
	for g in comp.groups.size():
		var t := group_table(career, comp, g)
		winners.append(t[0]["club"])
		runners.append(t[1])
	runners.sort_custom(func(a, b):
		if a["pts"] != b["pts"]:
			return a["pts"] > b["pts"]
		if a["gd"] != b["gd"]:
			return a["gd"] > b["gd"]
		return a["f"] > b["f"])
	var need := 16 - winners.size() - (comp.data["rounds"][0]["enter"] as Array).size()
	for i in need:
		winners.append(runners[i]["club"])
	return winners


# --- Scottish Cup --------------------------------------------------------------

static func _build_scottish_cup(career: CareerState) -> void:
	var s := career.season
	var comp := Competition.new()
	comp.id = SC
	var info := built_in(SC)
	comp.name = info["name"]
	comp.short_name = info["short"]
	comp.kind = "cup"
	comp.club_ids = _ids(career, [1, 2, 3, 4, 5])
	career.comps[SC] = comp
	comp.data = {
		"drawn": 0, "winner": "", "carry": [],
		"rounds": [
			{"round": 2, "label": "ROUND 2", "date": DateUtil.nth_weekday(s, 10, TUE, 4), "enter": _ids(career, [4, 5])},
			{"round": 3, "label": "ROUND 3", "date": DateUtil.nth_weekday(s, 11, TUE, 4), "enter": _ids(career, [2, 3]), "advance": 20},
			{"round": 4, "label": "ROUND 4", "date": DateUtil.nth_weekday(s + 1, 1, TUE, 3), "enter": _ids(career, [1])},
			{"round": 5, "label": "ROUND 5", "date": DateUtil.nth_weekday(s + 1, 2, TUE, 2)},
			{"round": 6, "label": "QUARTER-FINAL", "date": DateUtil.nth_weekday(s + 1, 3, TUE, 2)},
			{"round": 7, "label": "SEMI-FINAL", "date": DateUtil.nth_weekday(s + 1, 4, SUN, 3), "neutral": true},
			{"round": 8, "label": "FINAL", "date": DateUtil.nth_weekday(s + 1, 5, SAT, 4), "neutral": true},
		],
		"venue": info["venue"],
	}
	_draw(career, comp, [])


# --- knockout progression -------------------------------------------------------

## Draws the next round from `pool` (previous winners) plus that round's new
## entrants. If the round must produce a set number of qualifiers, some clubs
## are drawn out with byes.
static func _draw(career: CareerState, comp: Competition, pool: Array) -> void:
	var idx := int(comp.data["drawn"])
	var rd: Dictionary = comp.data["rounds"][idx]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, comp.id, idx])
	var ids := RoundRobin.shuffled(pool + rd.get("enter", []), rng)
	var n := ids.size()
	var advance := int(rd.get("advance", n / 2))
	var byes := clampi(2 * advance - n, 0, n)
	var carry := ids.slice(0, byes)
	var rest := ids.slice(byes)
	var user := career.user_club
	for i in range(0, rest.size() - 1, 2):
		var f := career.add_fixture(comp, int(rd["round"]), rd["label"], int(rd["date"]), rest[i], rest[i + 1])
		if f.involves(user):
			career.add_news("%s %s DRAW: %s V %s (%s)" % [comp.name, rd["label"], career.club(f.home).short_name,
				career.club(f.away).short_name, DateUtil.format_short(f.date)])
	if carry.has(user):
		career.add_news("%s %s: BYE INTO THE NEXT ROUND" % [comp.name, rd["label"]])
	comp.data["carry"] = carry
	comp.data["drawn"] = idx + 1


## Call after each matchday: completes group stages / rounds and draws the next.
static func after_day(career: CareerState) -> void:
	for comp in career.comps.values():
		if comp.kind != "cup" or comp.data.get("winner", "") != "":
			continue
		var id: String = comp.id
		var drawn := int(comp.data["drawn"])
		if drawn == 0:
			if id == LC and _group_stage_done(career, comp):
				var q := lc_qualifiers(career, comp)
				_news_group_exit(career, comp, q)
				_draw(career, comp, q)
			continue
		var rd: Dictionary = comp.data["rounds"][drawn - 1]
		var ties := []
		for f in career.comp_fixtures(comp.id):
			if f.round == int(rd["round"]):
				if not f.played:
					ties = []
					break
				ties.append(f)
		if ties.is_empty():
			continue
		var winners := []
		for f in ties:
			var w: String = f.winner()
			winners.append(w)
			var loser: String = f.opponent(w)
			if loser == career.user_club:
				career.add_news("KNOCKED OUT OF THE %s BY %s" % [comp.name, career.club(w).name])
		winners.append_array(comp.data["carry"])
		if drawn < comp.data["rounds"].size():
			_draw(career, comp, winners)
		else:
			comp.data["winner"] = winners[0]
			if comp.country == career.club(career.user_club).country or World.NEWS_NATIONS.has(comp.country):
				career.add_news("%s WIN THE %s!" % [career.club(winners[0]).name, comp.name], winners[0] != career.user_club)


static func _news_group_exit(career: CareerState, comp: Competition, qualified: Array) -> void:
	var user := career.user_club
	for g in comp.groups:
		if g.has(user):
			if qualified.has(user):
				career.add_news("THROUGH TO THE LEAGUE CUP LAST 16!")
			else:
				career.add_news("ELIMINATED AT THE LEAGUE CUP GROUP STAGE")


# --- other nations' cups ---------------------------------------------------------

## A national knockout cup: single legs, extra time and penalties, final at the
## national stadium. The weakest clubs play a first round so that exactly a
## power of two remain; everyone else enters in round 2.
static func _build_domestic(career: CareerState, code: String, cup: Dictionary, used: Dictionary) -> void:
	var s := career.season
	var comp := Competition.new()
	comp.id = cup["id"]
	comp.name = cup["name"]
	comp.short_name = cup.get("short", cup["name"])
	comp.kind = "cup"
	comp.country = code
	var ids := []
	for c in career.clubs.values():
		if c.country == code and not World.league(c.league).get("no_league", false):
			ids.append(c.id)
	if ids.size() < 2:
		return
	# Weakest first: lowest division, then smallest club.
	ids.sort_custom(func(a, b):
		var ca: Club = career.clubs[a]
		var cb: Club = career.clubs[b]
		if ca.tier != cb.tier:
			return ca.tier > cb.tier
		if ca.reputation != cb.reputation:
			return ca.reputation < cb.reputation
		return a < b)
	comp.club_ids = ids
	career.comps[comp.id] = comp
	var n := ids.size()
	var p2 := 1
	while p2 * 2 <= n:
		p2 *= 2
	var prelim := n - p2
	var sizes := []
	if prelim > 0:
		sizes.append(2 * prelim)
	var c := p2
	while c >= 2:
		sizes.append(c)
		c /= 2
	var early: bool = int(cup.get("week", 3)) == 1
	var final_day := DateUtil.nth_weekday(s + 1, 3, SUN, 3) if early else DateUtil.nth_weekday(s + 1, 5, SAT, 4)
	var sf_day := DateUtil.nth_weekday(s + 1, 2, TUE, 1) if early else DateUtil.nth_weekday(s + 1, 4, TUE, 3)
	var start := DateUtil.nth_weekday(s, 8, TUE, 4)
	var k := sizes.size()
	var rounds := []
	for i in k:
		var day: int
		if i == k - 1:
			day = final_day
		elif i == k - 2:
			day = sf_day
			while used.has(day):
				day += 7
		else:
			var t := 0.0 if k <= 3 else i / float(k - 3)
			day = roundi(lerpf(start, sf_day - 28, t))
			while DateUtil.weekday(day) != TUE:
				day += 1
			while used.has(day) or _winter_break(day):
				day += 7
		used[day] = true
		var def := {"round": i + 1, "label": _round_label(sizes[i], i == 0 and prelim > 0), "date": day}
		if i == 0:
			def["enter"] = ids.slice(0, 2 * prelim) if prelim > 0 else ids.duplicate()
		elif i == 1 and prelim > 0:
			def["enter"] = ids.slice(2 * prelim)
		if i == k - 1:
			def["neutral"] = true
		rounds.append(def)
	comp.data = {
		"drawn": 0, "winner": "", "carry": [], "rounds": rounds,
		"venue": cup.get("venue", ""), "capacity": int(cup.get("cap", 20000)), "euro": cup.get("euro", "UEL"),
	}
	_draw(career, comp, [])


static func _round_label(clubs: int, preliminary: bool) -> String:
	if preliminary:
		return "FIRST ROUND"
	match clubs:
		2:
			return "FINAL"
		4:
			return "SEMI-FINAL"
		8:
			return "QUARTER-FINAL"
		16:
			return "ROUND OF 16"
	return "ROUND OF %d" % clubs


static func _winter_break(day: int) -> bool:
	var d := DateUtil.to_dict(day)
	return (d["month"] == 12 and d["day"] >= 20) or (d["month"] == 1 and d["day"] <= 14)
