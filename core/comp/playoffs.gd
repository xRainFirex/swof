class_name Playoffs
extends RefCounted
## Promotion (and relegation) play-offs. Ties are two legs: the lower-ranked
## club hosts the first, the higher-ranked club the second, where a level
## aggregate goes to extra time and penalties. A stage marked "single" is one
## match at a neutral venue (the English play-off finals).
##
## SPFL ladders (bespoke):
##   Premiership:   QF Champ 4th v 3rd -> SF v Champ 2nd -> Final v Prem 11th
##   Championship:  SF L1 4th v Champ 9th, L1 3rd v L1 2nd -> Final
##   League One:    SF L2 4th v L1 9th,    L2 3rd v L2 2nd -> Final
##   League Two:    L2 10th v the non-league (Highland/Lowland) champion
## Every other league with "po" places gets a promotion ladder: the "po" clubs
## after the automatic places play semi-finals (1st v 4th, 2nd v 3rd of them)
## and a final, or just a final for two.
##
## Each stage is drawn as soon as the tables / earlier ties it depends on are
## final. Entrants are written as [league id, position] or ["W", tie index in
## the previous stage] or ["NL", 0]. The ladder lives in comp.data["ladder"].

const LADDERS := {
	"PO_PREM": {
		"name": "", "for": "PREM",
		"stages": [
			{"name": "QUARTER-FINAL", "days": [3, 7], "ties": [[["CHAMP", 3], ["CHAMP", 4]]]},
			{"name": "SEMI-FINAL", "days": [10, 14], "ties": [[["W", 0], ["CHAMP", 2]]]},
			{"name": "FINAL", "days": [19, 22], "ties": [[["W", 0], ["PREM", 11]]]},
		],
	},
	"PO_CHAMP": {
		"name": "", "for": "CHAMP",
		"stages": [
			{"name": "SEMI-FINAL", "days": [3, 7], "ties": [[["CHAMP", 9], ["L1", 4]], [["L1", 2], ["L1", 3]]]},
			{"name": "FINAL", "days": [10, 14], "ties": [[["W", 0], ["W", 1]]]},
		],
	},
	"PO_L1": {
		"name": "", "for": "L1",
		"stages": [
			{"name": "SEMI-FINAL", "days": [3, 7], "ties": [[["L1", 9], ["L2", 4]], [["L2", 2], ["L2", 3]]]},
			{"name": "FINAL", "days": [10, 14], "ties": [[["W", 0], ["W", 1]]]},
		],
	},
	"PO_L2": {
		"name": "PYRAMID PLAY-OFF", "for": "L2",
		"stages": [
			{"name": "FINAL", "days": [3, 7], "ties": [[["L2", 10], ["NL", 0]]]},
		],
	},
}


static func build(career: CareerState) -> void:
	for id in LADDERS:
		_add(career, id, LADDERS[id], World.HOME)
	for l in World.leagues():
		if l["country"] == World.HOME or l["po"] < 2 or l["no_league"] or not career.comps.has(l["id"]):
			continue
		var above := World.leagues_at(l["country"], l["tier"] - 1)
		if above.is_empty():
			continue
		_add(career, l["id"] + "_PO", generic_ladder(l, above[0]["id"]), l["country"])


static func _add(career: CareerState, id: String, ladder: Dictionary, country: String) -> void:
	var comp := Competition.new()
	comp.id = id
	# The SPFL ladders are named after the league they promote into.
	comp.name = ladder["name"] if ladder["name"] != "" else World.league_name(ladder["for"]).trim_prefix("SCOTTISH ") + " PLAY-OFF"
	comp.short_name = "P/O"
	comp.kind = "playoff"
	comp.country = country
	comp.data = {"drawn": 0, "ties": [], "winner": "", "nl_champion": "", "ladder": ladder}
	career.comps[id] = comp


## Promotion ladder for a league's play-off places (after the automatic ones).
static func generic_ladder(l: Dictionary, target: String) -> Dictionary:
	var id: String = l["id"]
	var first: int = l["up"] + 1
	var final := {"name": "FINAL", "days": [10, 14], "ties": [[["W", 0], ["W", 1]]]}
	if l.has("po_venue"):
		final = {"name": "FINAL", "days": [14], "single": true, "venue": l["po_venue"], "cap": int(l.get("po_cap", 40000)), "ties": [[["W", 0], ["W", 1]]]}
	var stages := []
	if l["po"] >= 4:
		stages.append({"name": "SEMI-FINAL", "days": [3, 7], "ties": [[[id, first], [id, first + 3]], [[id, first + 1], [id, first + 2]]]})
	else:
		final["ties"] = [[[id, first], [id, first + 1]]]
		final["days"] = [3, 7] if not final.get("single", false) else [7]
	stages.append(final)
	return {"name": "%s PLAY-OFF" % l["name"], "for": target, "stages": stages}


static func is_playoff(comp: Competition) -> bool:
	return comp.kind == "playoff"


static func ladder(comp: Competition) -> Dictionary:
	return comp.data.get("ladder", LADDERS.get(comp.id, {}))


## True once every ladder has a winner (or there are no ladders at all).
static func all_done(career: CareerState) -> bool:
	for comp in career.comps.values():
		if comp.kind == "playoff" and comp.data.get("winner", "") == "":
			return false
	return true


static func tie_of(comp: Competition, fid: int) -> Dictionary:
	for t in comp.data.get("ties", []):
		if (t["legs"] as Array).has(fid):
			return t
	return {}


static func match_opts(career: CareerState, comp: Competition, f: Fixture) -> Dictionary:
	var t := tie_of(comp, f.id)
	if t.is_empty():
		return {}
	if (t["legs"] as Array).size() == 1:
		return {"need_winner": true, "neutral": true, "venue": t.get("venue", ""), "capacity": int(t.get("cap", 40000))}
	if int(t["legs"][1]) != f.id:
		return {}
	var first: Fixture = career.fixtures[int(t["legs"][0])]
	# Earlier goals seen from this (second-leg) fixture's home side.
	return {"need_winner": true, "agg": [first.ag, first.hg]}


## Aggregate [home-of-2nd-leg goals, away goals] and the tie winner ("" until decided).
static func aggregate(career: CareerState, t: Dictionary) -> Dictionary:
	if (t["legs"] as Array).size() == 1:
		var f: Fixture = career.fixtures[int(t["legs"][0])]
		return {"high": f.home, "low": f.away, "high_goals": f.hg, "low_goals": f.ag, "winner": f.winner() if f.played else ""}
	var l1: Fixture = career.fixtures[int(t["legs"][0])]
	var l2: Fixture = career.fixtures[int(t["legs"][1])]
	var a := l2.hg + l1.ag
	var b := l2.ag + l1.hg
	var w := ""
	if l1.played and l2.played:
		if a != b:
			w = l2.home if a > b else l2.away
		elif l2.ph >= 0:
			w = l2.home if l2.ph > l2.pa else l2.away
	return {"high": l2.home, "low": l2.away, "high_goals": a, "low_goals": b, "winner": w}


static func league_done(career: CareerState, league_id: String) -> bool:
	var comp: Competition = career.comps.get(league_id)
	if comp == null:
		return false
	if comp.split_round > 0 and not comp.split_done:
		return false
	for f in career.comp_fixtures(league_id):
		if not f.played:
			return false
	return true


## Club at a 1-based final league position.
static func at_position(career: CareerState, league_id: String, pos: int) -> String:
	var t := LeagueTable.build(career, career.comps[league_id])
	return t[pos - 1]["club"] if pos <= t.size() else ""


## Lower number = stronger claim to host the second leg.
static func rank(career: CareerState, club_id: String) -> int:
	var club := career.club(club_id)
	if World.league(club.league).get("no_league", false):
		return 999
	var league := career.league_of(club_id)
	return club.tier * 100 + LeagueTable.position_of(career, league, club_id)


## The non-league champion: the strongest Scottish non-league club, with a little luck.
static func non_league_champion(career: CareerState) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, "pyramid"])
	var best := ""
	var best_score := -1.0
	for c in career.clubs.values():
		if c.league == ClubData.NON_LEAGUE:
			var s: float = c.reputation + rng.randf() * 6.0
			if s > best_score:
				best_score = s
				best = c.id
	return best


static func after_day(career: CareerState) -> void:
	for comp in career.comps.values():
		if comp.kind != "playoff" or comp.data["winner"] != "":
			continue
		var stages: Array = ladder(comp)["stages"]
		var drawn := int(comp.data["drawn"])
		var winners := []
		if drawn > 0:
			# The previous stage must be fully decided before anything else happens.
			var decided := true
			for t in _stage_ties(comp, drawn - 1):
				var w: String = aggregate(career, t)["winner"]
				if w == "":
					decided = false
					break
				winners.append(w)
			if not decided:
				continue
			if drawn >= stages.size():
				comp.data["winner"] = winners[0]
				_news_winner(career, comp, winners[0])
				continue
		var stage: Dictionary = stages[drawn]
		if not _ready(career, stage):
			continue
		_draw_stage(career, comp, drawn, stage, winners)


static func _stage_ties(comp: Competition, stage: int) -> Array:
	var out := []
	for t in comp.data["ties"]:
		if int(t["stage"]) == stage:
			out.append(t)
	return out


static func _is_league_ref(career: CareerState, ref: Array) -> bool:
	return ref[0] != "W" and ref[0] != "NL"


static func _ready(career: CareerState, stage: Dictionary) -> bool:
	for tie in stage["ties"]:
		for ref in tie:
			if _is_league_ref(career, ref) and not league_done(career, ref[0]):
				return false
	return true


static func _resolve(career: CareerState, comp: Competition, ref: Array, winners: Array) -> String:
	match ref[0]:
		"W":
			return winners[int(ref[1])]
		"NL":
			if comp.data["nl_champion"] == "":
				comp.data["nl_champion"] = non_league_champion(career)
			return comp.data["nl_champion"]
		_:
			return at_position(career, ref[0], int(ref[1]))


static func _draw_stage(career: CareerState, comp: Competition, idx: int, stage: Dictionary, winners: Array) -> void:
	var base := _base_date(career, comp)
	var single: bool = stage.get("single", false)
	for spec in stage["ties"]:
		var a := _resolve(career, comp, spec[0], winners)
		var b := _resolve(career, comp, spec[1], winners)
		# The better-ranked club hosts the second leg.
		var high := a if rank(career, a) < rank(career, b) else b
		var low := b if high == a else a
		for id in [a, b]:
			if not comp.club_ids.has(id):
				comp.club_ids.append(id)
		var tie := {"stage": idx}
		var first: Fixture
		if single:
			first = career.add_fixture(comp, idx + 1, stage["name"], base + int(stage["days"][0]), high, low)
			tie["legs"] = [first.id]
			tie["venue"] = stage.get("venue", "")
			tie["cap"] = int(stage.get("cap", 40000))
		else:
			first = career.add_fixture(comp, idx + 1, stage["name"] + " 1ST LEG", base + int(stage["days"][0]), low, high)
			var l2 := career.add_fixture(comp, idx + 1, stage["name"] + " 2ND LEG", base + int(stage["days"][1]), high, low)
			tie["legs"] = [first.id, l2.id]
		comp.data["ties"].append(tie)
		if first.involves(career.user_club):
			var when := DateUtil.format_short(first.date)
			if not single:
				when += " & " + DateUtil.format_short(career.fixtures[int(tie["legs"][1])].date)
			career.add_news("%s %s: %s V %s (%s)" % [comp.name, stage["name"], career.club(low).short_name,
				career.club(high).short_name, when])
	comp.data["drawn"] = idx + 1


## Play-offs start the Tuesday after the last matchday of the leagues they draw from.
static func _base_date(career: CareerState, comp: Competition) -> int:
	var ids := {}
	for stage in ladder(comp)["stages"]:
		for tie in stage["ties"]:
			for ref in tie:
				if _is_league_ref(career, ref):
					ids[ref[0]] = true
	if comp.country == World.HOME:
		# The SPFL ladders all start together, after the lower leagues finish.
		ids = {"CHAMP": true, "L1": true, "L2": true}
	var last := 0
	for id in ids:
		if career.comps.has(id):
			for f in career.comp_fixtures(id):
				last = maxi(last, f.date)
	return last


static func _news_winner(career: CareerState, comp: Competition, winner: String) -> void:
	if comp.country != career.club(career.user_club).country:
		return
	var target: String = ladder(comp)["for"]
	var club := career.club(winner)
	var stays: bool = club.league == target
	var msg := "%s WIN THE %s AND %s" % [club.name, comp.name, "STAY UP" if stays else "ARE PROMOTED"]
	career.add_news(msg, winner != career.user_club)
