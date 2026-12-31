class_name ManagementRecord
extends RefCounted
## The manager's season summary, as on the SWOS "management record" screen:
## how far the club got in each competition, the all-matches record, the
## season's top scorer and the trophies won. Stored in CareerState.history at
## every rollover so past seasons can be browsed.

const CUP_LABEL := {"LC": "LEAGUE CUP", "SC": "SCOTTISH CUP"}


## Minutes an appearance is assumed to last in seasons saved before minutes
## were counted.
const EST_MINS := 75


## How a club got on in each competition: {comps: [{name, result, won}],
## trophies: a kind for each one won, in the same order}. Wins that aren't the
## manager's (`theirs`: Callable(name) -> bool) are marked "mine": false and
## bring no trophy.
static func _club_comps(career: CareerState, club: Club, theirs := Callable()) -> Dictionary:
	var comps := []
	var trophies := []

	var league := career.league_of(club.id)
	if league != null:
		var pos := LeagueTable.position_of(career, league, club.id)
		var champs := pos == 1 and Playoffs.league_done(career, league.id)
		comps.append({"name": league.name.trim_prefix("SCOTTISH "), "result": "CHAMPIONS" if champs else ordinal(pos), "won": champs})
		if champs:
			if theirs.is_valid() and theirs.call(comps[-1]["name"]):
				comps[-1]["mine"] = false
			else:
				trophies.append("league")

	var conf: String = World.country(club.country).get("conf", World.UEFA)
	var abroad: Array = career.country_comps(conf) + career.country_comps("FIFA") if conf != World.UEFA else career.country_comps("FIFA")
	for comp in career.country_comps(club.country) + career.country_comps("") + abroad:
		if comp.is_league():
			continue
		var id: String = comp.id
		var mine := []
		for f in career.comp_fixtures(id):
			if f.involves(club.id) and f.played:
				mine.append(f)
		if mine.is_empty():
			continue
		var name: String = CUP_LABEL.get(id, comp.name)
		var result := comp_result(career, comp, club.id, mine)
		comps.append({"name": name, "result": result, "won": result == "WINNERS"})
		if result == "WINNERS":
			if theirs.is_valid() and theirs.call(name):
				comps[-1]["mine"] = false
			else:
				trophies.append("cup" if comp.kind in ["cup", "euro", "cont"] else "star")
	return {"comps": comps, "trophies": trophies}


## The user's club this season, leaving out what it won without him: before he
## took over (manager["rec_start"]) or after he was sacked (manager["rec_end"]),
## each {season, club, won: [competition names won by then]}.
static func _my_comps(career: CareerState) -> Dictionary:
	var start: Dictionary = career.manager.get("rec_start", {})
	var end: Dictionary = career.manager.get("rec_end", {})
	var before := []
	if int(start.get("season", -1)) == career.season and start["club"] == career.user_club:
		before = start["won"]
	var out: bool = career.manager.get("unemployed", false) and not end.is_empty()
	var by_end: Array = end["won"] if out and int(end["season"]) == career.season else []
	return _club_comps(career, career.club(career.user_club), func(name: String) -> bool:
		return before.has(name) or (out and not by_end.has(name)))


## Names of the competitions won in a _club_comps result (only the manager's).
static func _won_names(res: Dictionary) -> Array:
	return res["comps"].filter(func(c): return c["won"] and c.get("mine", true)).map(func(c): return c["name"])


## Sacked: anything the club wins from here on isn't his.
static func mark_sacked(career: CareerState) -> void:
	career.manager["rec_end"] = {"season": career.season, "club": career.user_club, "won": _won_names(_my_comps(career))}


## Off to a new club, called before user_club changes. The season's record will
## be the new club's, so trophies already won this season are kept in
## manager["rec_left"], and those the new club has already won are noted.
static func mark_move(career: CareerState, to: Club) -> void:
	var left: Array = career.manager.get("rec_left", [])
	var old := career.club(career.user_club)
	var mine := _my_comps(career)
	left.append_array(_trophies_of({"season": career.season, "club": old.id, "club_name": old.name,
		"comps": mine["comps"], "trophies": mine["trophies"]}))
	career.manager["rec_left"] = left
	career.manager["rec_start"] = {"season": career.season, "club": to.id, "won": _won_names(_club_comps(career, to))}
	career.manager.erase("rec_end")


## The trophies in one season's record, as trophy room entries.
static func _trophies_of(rec: Dictionary) -> Array:
	var out := []
	var kinds: Array = rec.get("trophies", [])
	for c in rec.get("comps", []):
		if c["won"] and c.get("mine", true) and out.size() < kinds.size():
			out.append({"season": int(rec["season"]), "name": c["name"], "kind": kinds[out.size()],
				"club": rec["club"], "club_name": rec["club_name"], "national": rec.get("national", false)})
	return out


## Every trophy the manager has won, with all his clubs and national teams,
## oldest first: [{season, name, kind (league / cup / star, a play-off), club,
## club_name, national}].
static func trophy_list(career: CareerState) -> Array:
	var out: Array = (career.manager.get("rec_left", []) as Array).duplicate()
	for r in all_records(career) + national_records(career):
		out.append_array(_trophies_of(r))
	# Sorting isn't stable, so ties go by where they were.
	var idx := range(out.size())
	idx.sort_custom(func(a, b): return int(out[a]["season"]) < int(out[b]["season"]) if int(out[a]["season"]) != int(out[b]["season"]) else a < b)
	return idx.map(func(i): return out[i])


## The trophy room's shelves: one entry per competition, league titles first,
## then cups, national-team trophies and play-offs, most won first:
## [{name, kind, national, wins: [trophy_list entries, newest first]}].
static func trophy_groups(career: CareerState) -> Array:
	var by := {}
	for t in trophy_list(career):
		var key := "%s|%s|%s" % [t["name"], t["kind"], t["national"]]
		if not by.has(key):
			by[key] = {"name": t["name"], "kind": t["kind"], "national": t["national"], "wins": []}
		by[key]["wins"].push_front(t)
	var out: Array = by.values()
	var rank := func(g: Dictionary) -> int:
		return 2 if g["national"] else {"league": 0, "cup": 1}.get(g["kind"], 3)
	out.sort_custom(func(a, b):
		if rank.call(a) != rank.call(b):
			return rank.call(a) < rank.call(b)
		if a["wins"].size() != b["wins"].size():
			return a["wins"].size() > b["wins"].size()
		return a["name"] < b["name"])
	return out


static func compute(career: CareerState) -> Dictionary:
	var club := career.club(career.user_club)
	var res := _my_comps(career)
	var comps: Array = res["comps"]
	var trophies: Array = res["trophies"]
	var all := _tally(career.club_fixtures(club.id), club.id)

	var top := {}
	var players := []
	for p in career.club_players(club.id):
		var row := mine_row(career, p)
		var ap: int = row[PlayerSeasonStats.H_AP]
		if ap == 0:
			continue
		var g: int = row[PlayerSeasonStats.H_G]
		# Clean sheets are a goalkeeper's record.
		players.append({"pid": p.id, "name": ("%s %s" % [p.first_name, p.last_name]).to_upper(), "pos": p.position,
			"ap": ap, "g": g, "a": row[PlayerSeasonStats.H_A], "cs": row[PlayerSeasonStats.H_CS] if p.position == "GK" else 0,
			"mm": row[PlayerSeasonStats.H_MM], "mi": row[PlayerSeasonStats.H_MI] + (ap - row[PlayerSeasonStats.H_MN]) * EST_MINS})
		if g > 0 and (top.is_empty() or g > top["goals"]):
			top = {"name": players[-1]["name"], "goals": g}

	return {
		"season": career.season, "club": club.id, "club_name": club.name, "manager": career.manager.get("name", ""),
		"comps": comps, "all": all, "top": top, "trophies": trophies,
		"top_assists": _best(players, "a"), "top_cs": _best(players, "cs"), "top_mm": _best(players, "mm"),
		"runs": runs(career, club.id), "players": players,
	}


## How far a side went in a cup-style competition, from its played fixtures.
static func comp_result(career: CareerState, comp: Competition, side: String, mine: Array) -> String:
	var winner: String = comp.data.get("winner", "")
	var last: Fixture = mine[mine.size() - 1]
	if winner == side:
		return "WINNERS"
	if last.label.begins_with("FINAL") and winner != "":
		return "RUNNERS-UP"
	if comp.kind == "intl" and last.round < IntlComps.KO_BASE:
		return _group_result(career, comp, side)
	if Cups.is_group_round(comp, last.round):
		return "GROUP STAGE" if int(comp.data.get("drawn", 0)) > 0 else "IN PROGRESS"
	var result := last.label.replace(" 1ST LEG", "").replace(" 2ND LEG", "")
	if result.begins_with("LEAGUE PHASE"):
		result = "LEAGUE PHASE"
	elif result.begins_with("GROUP "):
		result = "GROUP STAGE"
	elif result.begins_with("LEAGUE STAGE"):
		result = "LEAGUE STAGE"
	if winner == "" and last.winner() == side:
		result = "IN PROGRESS"
	return result


## A national team's place in its group (qualifying or the finals), once the
## group has been played; "IN PROGRESS" until then.
static func _group_result(career: CareerState, comp: Competition, side: String) -> String:
	for g in comp.groups.size():
		if not (comp.groups[g] as Array).has(side):
			continue
		var t := LeagueTable.build_rounds(career, comp, comp.groups[g], 1, IntlComps.KO_BASE - 1)
		for f in career.comp_fixtures(comp.id):
			if f.round < IntlComps.KO_BASE and not f.played and (comp.groups[g] as Array).has(f.home):
				return "IN PROGRESS"
		for i in t.size():
			if t[i]["club"] == side:
				return "%s IN GROUP" % ordinal(i + 1)
	return "GROUP STAGE"


## Played / won / drawn / lost / for / against over some fixtures.
static func _tally(fixtures: Array, side: String) -> Dictionary:
	var all := {"pl": 0, "w": 0, "d": 0, "l": 0, "f": 0, "a": 0}
	for f in fixtures:
		if not f.played:
			continue
		var s: Vector2i = f.score_for(side)
		all["pl"] += 1
		all["f"] += s.x
		all["a"] += s.y
		if s.x > s.y:
			all["w"] += 1
		elif s.x == s.y:
			all["d"] += 1
		else:
			all["l"] += 1
	return all


## The season's national-team records, one per nation the manager ran this
## season (a new job mid-season makes two). Only the games the manager
## picked the team for count: the ones with a match report.
static func compute_national(career: CareerState) -> Array:
	# Both sides are nations: the manager's is the one in the report's
	# "user_side", or (older reports) the one in most of the national reports.
	var games := []
	var count := {}
	for key in career.reports:
		var fid := int(key)
		if fid < 0 or fid >= career.fixtures.size():
			continue
		var f: Fixture = career.fixtures[fid]
		if not f.played or not (Intl.is_nation(f.home) and Intl.is_nation(f.away)):
			continue
		games.append(f)
		for id in [f.home, f.away]:
			count[id] = int(count.get(id, 0)) + 1
	var mine := Intl.user_nation(career)
	var by_nation := {}
	for f in games:
		var side := str(career.reports[str(f.id)].get("user_side", ""))
		if side == "":
			var h := int(count[f.home]) * 2 + (1 if f.home == mine else 0)
			var a := int(count[f.away]) * 2 + (1 if f.away == mine else 0)
			side = f.home if h >= a else f.away
		if not by_nation.has(side):
			by_nation[side] = []
		by_nation[side].append(f)
	var out := []
	for side in by_nation:
		var played: Array = by_nation[side]
		played.sort_custom(func(a, b): return a.date < b.date if a.date != b.date else a.id < b.id)
		out.append(_national(career, side, played))
	out.sort_custom(func(a, b): return int(a["first"]) < int(b["first"]))
	return out


static func _national(career: CareerState, side: String, games: Array) -> Dictionary:
	var nat := career.club(side)
	var comps := []
	var trophies := []
	var by_comp := {}
	var order := []
	for f in games:
		if not by_comp.has(f.comp_id):
			by_comp[f.comp_id] = []
			order.append(f.comp_id)
		by_comp[f.comp_id].append(f)
	for id in order:
		var comp: Competition = career.comps.get(id)
		if comp == null:
			continue
		var mine: Array = by_comp[id]
		if id == Intl.COMP:
			comps.append({"name": "FRIENDLIES", "result": "%d PLAYED" % mine.size(), "won": false})
			continue
		var result := comp_result(career, comp, side, mine)
		if result == "WINNERS":
			trophies.append("cup")
		comps.append({"name": comp.name, "result": result, "won": result == "WINNERS"})
	# The players, from the match reports' lines.
	var by := {}
	for f in games:
		var rep: Dictionary = career.reports[str(f.id)]
		var t := 0 if f.home == side else 1
		for l in rep.get("lines", [[], []])[t]:
			if not (l.get("started", false) or l.get("sub_on", false)):
				continue
			var pid := int(l["pid"])
			if not by.has(pid):
				var p := career.player(pid)
				by[pid] = {"pid": pid, "name": ("%s %s" % [p.first_name, p.last_name]).to_upper() if p != null else str(l.get("name", "")),
					"pos": p.position if p != null else str(l.get("nat", "")), "ap": 0, "g": 0, "a": 0, "cs": 0, "mm": 0, "mi": 0}
			var e: Dictionary = by[pid]
			e["ap"] += 1
			e["g"] += int(l.get("g", 0))
			e["a"] += int(l.get("a", 0))
			e["mm"] += 1 if l.get("motm", false) else 0
			e["mi"] += int(l.get("minutes", 0))
			if e["pos"] == "GK" and l.get("cs", false) and l.get("started", false):
				e["cs"] += 1
	var players: Array = by.values()
	var top := {}
	var scorer := _best(players, "g")
	if not scorer.is_empty():
		top = {"name": scorer["name"], "goals": scorer["n"]}
	return {
		"season": career.season, "club": side, "club_name": nat.name if nat != null else side, "manager": career.manager.get("name", ""),
		"national": true, "first": games[0].date,
		"comps": comps, "all": _tally(games, side), "top": top, "trophies": trophies,
		"top_assists": _best(players, "a"), "top_cs": _best(players, "cs"), "top_mm": _best(players, "mm"),
		"runs": _runs(games, side), "players": players,
	}


## Counters the record takes from a player's season (BASE_KEYS), so games
## before he came under the manager can be left out.
const BASE_KEYS := [PlayerSeasonStats.H_AP, PlayerSeasonStats.H_G, PlayerSeasonStats.H_A, PlayerSeasonStats.H_CS,
	PlayerSeasonStats.H_MM, PlayerSeasonStats.H_MI, PlayerSeasonStats.H_MN]


## A player comes under the manager mid-season (a new job, a signing): note
## his season so far, which the record then leaves out. Kept in
## manager["rec_base"] = {season, rows: {pid: [BASE_KEYS values]}}.
static func mark_joined(career: CareerState, p: Player) -> void:
	var base: Dictionary = career.manager.get("rec_base", {})
	if int(base.get("season", -1)) != career.season:
		base = {"season": career.season, "rows": {}}
	var row := club_row(career, p)
	if row[PlayerSeasonStats.H_AP] == 0:
		(base["rows"] as Dictionary).erase(str(p.id))
	else:
		base["rows"][str(p.id)] = BASE_KEYS.map(func(k): return row[k])
	career.manager["rec_base"] = base


## The manager takes over a club: every player's season so far is someone else's.
static func mark_squad(career: CareerState, club: Club) -> void:
	for p in career.club_players(club.id):
		mark_joined(career, p)


## A player's club season: everything but his national team's games (caps
## and international goals aren't the club manager's).
static func club_row(career: CareerState, p: Player) -> Array:
	var skip := {}
	for comp_id in p.stats:
		var comp: Competition = career.comps.get(comp_id)
		if comp != null and comp.kind == "intl":
			skip[comp_id] = true
	return PlayerSeasonStats.season_row(p, career.season, skip)


## A player's season under the manager: his club season less anything from
## before he came under him (mark_joined).
static func mine_row(career: CareerState, p: Player) -> Array:
	var row := club_row(career, p)
	var base: Dictionary = career.manager.get("rec_base", {})
	if int(base.get("season", -1)) != career.season or not base["rows"].has(str(p.id)):
		return row
	var before: Array = base["rows"][str(p.id)]
	for i in BASE_KEYS.size():
		row[BASE_KEYS[i]] = maxi(0, int(row[BASE_KEYS[i]]) - int(before[i]))
	return row


## The player with most of `key` this season: {name, n}, or {} if nobody has any.
static func _best(players: Array, key: String) -> Dictionary:
	var best := {}
	for p in players:
		if int(p[key]) > 0 and (best.is_empty() or int(p[key]) > best["n"]):
			best = {"name": p["name"], "n": int(p[key])}
	return best


## Longest runs of wins, draws and defeats in all competitions this season.
static func runs(career: CareerState, club_id: String) -> Dictionary:
	return _runs(career.club_fixtures(club_id), club_id)


static func _runs(fixtures: Array, side: String) -> Dictionary:
	var out := {"w": 0, "d": 0, "l": 0}
	var cur := ""
	var n := 0
	for f in fixtures:
		if not f.played:
			continue
		var r: String = f.result_for(side).to_lower()
		n = n + 1 if r == cur else 1
		cur = r
		if out.has(r):
			out[r] = maxi(out[r], n)
	return out


## Everything across the manager's career: per-player totals (top 10 by each
## stat, with minutes for per-90 figures), best runs and trophies. Seasons
## stored before minutes were counted estimate them at EST_MINS an appearance.
static func all_time(records: Array) -> Dictionary:
	var by := {}
	var best_runs := {"w": 0, "d": 0, "l": 0}
	var trophies := 0
	for r in records:
		trophies += (r.get("trophies", []) as Array).size()
		var rr: Dictionary = r.get("runs", {})
		for k in best_runs:
			best_runs[k] = maxi(best_runs[k], int(rr.get(k, 0)))
		for p in r.get("players", []):
			var key := str(p["pid"])
			if not by.has(key):
				by[key] = {"name": p["name"], "club": r.get("club_name", ""), "pos": str(p.get("pos", "")), "ap": 0, "g": 0, "a": 0, "cs": 0, "mm": 0, "mi": 0}
			for k in ["ap", "g", "a", "mm"]:
				by[key][k] += int(p.get(k, 0))
			# Clean sheets are a goalkeeper's record (older seasons counted everyone).
			if str(p.get("pos", "GK")) == "GK":
				by[key]["cs"] += int(p.get("cs", 0))
			by[key]["mi"] += int(p["mi"]) if p.has("mi") else int(p.get("ap", 0)) * EST_MINS
	var tops := {}
	for k in ["g", "a", "cs", "mm", "ap"]:
		var list: Array = by.values().filter(func(e): return int(e[k]) > 0)
		list.sort_custom(func(x, y): return int(x[k]) > int(y[k]))
		tops[k] = list.slice(0, 10)
	return {"tops": tops, "runs": best_runs, "trophies": trophies, "seasons": records.size()}


## Every stored season plus the current one, oldest first.
## Goals, assists... per 90 minutes played.
static func per90(e: Dictionary, key: String) -> float:
	return float(e[key]) * 90.0 / float(e["mi"]) if int(e.get("mi", 0)) > 0 else 0.0


static func all_records(career: CareerState) -> Array:
	var out := []
	for h in career.history:
		if h.has("record"):
			out.append(h["record"])
	out.append(compute(career))
	return out


## Every stored national-team record plus this season's, oldest first.
static func national_records(career: CareerState) -> Array:
	var out := []
	for h in career.history:
		out.append_array(h.get("nat_records", []))
	out.append_array(compute_national(career))
	return out


static func career_total(records: Array) -> Dictionary:
	var t := {"pl": 0, "w": 0, "d": 0, "l": 0, "f": 0, "a": 0}
	for r in records:
		for k in t:
			t[k] += int(r["all"][k])
	return t


static func ordinal(n: int) -> String:
	var suffix := "TH"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1: suffix = "ST"
			2: suffix = "ND"
			3: suffix = "RD"
	return "%d%s" % [n, suffix]
