class_name LeagueSplit
extends RefCounted
## Split-season formats outside Scotland (Belgium, Austria, Denmark, Greece...).
## A league's data file carries
##   "split": {"groups": [[1, 6], [7, 12], ...], "rounds": [2, 2, ...], "halve": bool}
## After the base round robin (comp.split_round matchdays), the table splits
## into position bands. Each band plays its own round robin(s) on the dates
## reserved for it (comp.data["split_dates"]); with "halve" everyone's points
## are halved at the split, rounded up. Bands never mix in the final table.
## Scotland keeps PremiershipSplit and its 19/19 home balancing.


## Extra matchdays the split needs: the longest band's schedule.
static func extra_rounds(league: Dictionary) -> int:
	var sp: Dictionary = league.get("split", {})
	var most := 0
	for i in (sp.get("groups", []) as Array).size():
		var band: Array = sp["groups"][i]
		var size: int = int(band[1]) - int(band[0]) + 1
		var per := size - 1 if size % 2 == 0 else size
		most = maxi(most, per * int(sp["rounds"][i]))
	return most


static func generate(career: CareerState, comp: Competition) -> void:
	var sp: Dictionary = World.league(comp.id).get("split", {})
	var table := LeagueTable.build(career, comp)
	var groups := []
	for band in sp["groups"]:
		var ids := []
		for pos in range(int(band[0]), int(band[1]) + 1):
			if pos <= table.size():
				ids.append(table[pos - 1]["club"])
		groups.append(ids)
	comp.groups = groups
	if sp.get("halve", false):
		var adj := {}
		for r in table:
			adj[r["club"]] = ceili(r["pts"] / 2.0) - int(r["pts"])
		comp.data["pts_adj"] = adj
	comp.split_done = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, comp.id, "split"])
	var dates: Array = comp.data.get("split_dates", [])
	for g in groups.size():
		var ids: Array = groups[g]
		if ids.size() < 2:
			continue
		var k := int(sp["rounds"][g])
		var rounds := SeasonScheduler.league_rounds(ids, k, rng)
		if k % 2 == 1:
			var targets := {}
			for id in ids:
				targets[id] = (ids.size() - 1) * k / 2.0
			RoundRobin.balance(rounds, targets)
		for r in rounds.size():
			var day: int = dates[r] if r < dates.size() else (dates[dates.size() - 1] + 7 * (r - dates.size() + 1) if not dates.is_empty() else career.date + 7 * (r + 1))
			var round_no := comp.split_round + r + 1
			for p in rounds[r]:
				career.add_fixture(comp, round_no, "MATCHDAY %d" % round_no, day, p[0], p[1])
	if comp.club_ids.has(career.user_club):
		for g in groups.size():
			if groups[g].has(career.user_club):
				var band: Array = sp["groups"][g]
				var note := " - POINTS HALVED" if sp.get("halve", false) else ""
				career.add_news("%s HAS SPLIT: YOU ARE IN THE %s-%s GROUP%s" % [comp.name, Europe.ordinal(int(band[0])), Europe.ordinal(int(band[1])), note])
