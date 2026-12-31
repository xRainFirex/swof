class_name LeagueTable
extends RefCounted
## Builds sorted league tables from played fixtures.
## Sort: Points > Goal Difference > Goals Scored > Head-to-Head > name.
## After a split (the Premiership's, or any league's LeagueSplit) each group keeps its band:
## the top six always occupy 1-6, and so on.


static func build(career: CareerState, comp: Competition) -> Array:
	var fixtures := career.comp_fixtures(comp.id)
	var rows := _rows(comp.club_ids, fixtures)
	var adj: Dictionary = comp.data.get("pts_adj", {})
	if not adj.is_empty():
		# Points halved at a split (Belgium, Austria, Romania).
		for r in rows:
			r["pts"] += int(adj.get(r["club"], 0))
	if comp.split_done and comp.groups.size() >= 2:
		var out := []
		for g in comp.groups:
			var sub := []
			for r in rows:
				if g.has(r["club"]):
					sub.append(r)
			out.append_array(_sort(sub, fixtures, career))
		return out
	return _sort(rows, fixtures, career)


static func _blank(club_id: String) -> Dictionary:
	return {"club": club_id, "pl": 0, "w": 0, "d": 0, "l": 0, "f": 0, "a": 0, "gd": 0, "pts": 0}


## League Cup group table: a won shootout after a draw is worth 2 points, a lost one 1.
static func build_group(career: CareerState, comp: Competition, ids: Array, max_round: int) -> Array:
	var fixtures := []
	for f in career.comp_fixtures(comp.id):
		if f.round <= max_round:
			fixtures.append(f)
	return _sort(_rows(ids, fixtures, {}, true), fixtures, career)


## Standard table of `ids` over one band of a competition's rounds (the
## European league phase is rounds 101-108 of its competition).
static func build_rounds(career: CareerState, comp: Competition, ids: Array, lo: int, hi: int) -> Array:
	var fixtures := []
	for f in career.comp_fixtures(comp.id):
		if f.round >= lo and f.round <= hi:
			fixtures.append(f)
	return _sort(_rows(ids, fixtures), fixtures, career)


## Standard table of `ids` over any set of fixtures (Jobs: the games since a
## manager arrived).
static func build_from(career: CareerState, ids: Array, fixtures: Array) -> Array:
	return _sort(_rows(ids, fixtures), fixtures, career)


static func _rows(club_ids: Array, fixtures: Array, only: Dictionary = {}, shootout_points: bool = false) -> Array:
	var by := {}
	for id in club_ids:
		by[id] = _blank(id)
	for f in fixtures:
		if not f.played or not by.has(f.home) or not by.has(f.away):
			continue
		if not only.is_empty() and not (only.has(f.home) and only.has(f.away)):
			continue
		_add(by[f.home], f.hg, f.ag)
		_add(by[f.away], f.ag, f.hg)
		if shootout_points and f.hg == f.ag and f.ph >= 0:
			# Draw point already given; the shootout winner gets one more.
			by[f.home if f.ph > f.pa else f.away]["pts"] += 1
	return by.values()


static func _add(r: Dictionary, gf: int, ga: int) -> void:
	r["pl"] += 1
	r["f"] += gf
	r["a"] += ga
	r["gd"] = r["f"] - r["a"]
	if gf > ga:
		r["w"] += 1
		r["pts"] += 3
	elif gf == ga:
		r["d"] += 1
		r["pts"] += 1
	else:
		r["l"] += 1


static func _key_less(a: Dictionary, b: Dictionary) -> bool:
	if a["pts"] != b["pts"]:
		return a["pts"] > b["pts"]
	if a["gd"] != b["gd"]:
		return a["gd"] > b["gd"]
	return a["f"] > b["f"]


static func _tied(a: Dictionary, b: Dictionary) -> bool:
	return a["pts"] == b["pts"] and a["gd"] == b["gd"] and a["f"] == b["f"]


static func _sort(rows: Array, fixtures: Array, career: CareerState) -> Array:
	rows.sort_custom(func(a, b):
		if not _tied(a, b):
			return _key_less(a, b)
		return career.club(a["club"]).name < career.club(b["club"]).name)
	# Resolve groups still level on pts/gd/gf with a head-to-head mini table.
	var out := []
	var i := 0
	while i < rows.size():
		var j := i + 1
		while j < rows.size() and _tied(rows[i], rows[j]):
			j += 1
		var group := rows.slice(i, j)
		if group.size() > 1:
			var ids := {}
			for r in group:
				ids[r["club"]] = true
			var h2h := {}
			for r in _rows(ids.keys(), fixtures, ids):
				h2h[r["club"]] = r
			group.sort_custom(func(a, b):
				var ha: Dictionary = h2h[a["club"]]
				var hb: Dictionary = h2h[b["club"]]
				if not _tied(ha, hb):
					return _key_less(ha, hb)
				return career.club(a["club"]).name < career.club(b["club"]).name)
		out.append_array(group)
		i = j
	return out


static func position_of(career: CareerState, comp: Competition, club_id: String) -> int:
	var t := build(career, comp)
	for i in t.size():
		if t[i]["club"] == club_id:
			return i + 1
	return 0
