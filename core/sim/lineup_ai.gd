class_name LineupAI
extends RefCounted
## Picks and repairs matchday squads.

## Roles filled in this order so scarce positions get first pick.
const FILL_ORDER := ["GK", "CB", "RB", "LB", "ST", "CM", "AMC", "RM", "LM", "RW", "LW"]


static func eff(p: Player, role: String) -> float:
	return p.rating * PositionFit.fit(p.position, role) * (MatchEngine.KNOCK_PENALTY if p.knock > 0 else 1.0)


static func available(career: CareerState, club: Club) -> Array:
	var out := []
	for p in career.club_players(club.id):
		if p.is_available():
			out.append(p)
	return out


## Effective rating of every pool player in every role (or just `roles`): {pid: {role: eff}}.
static func eff_table(pool: Array, roles: Array = FILL_ORDER) -> Dictionary:
	var t := {}
	for p in pool:
		var fits := PositionFit.row(p.position)
		var k: float = p.rating * (MatchEngine.KNOCK_PENALTY if p.knock > 0 else 1.0)
		var row := {}
		for role in roles:
			row[role] = k * fits[role]
		t[p.id] = row
	return t


## Greedy best XI for a formation. Returns 11 player ids (-1 where nobody is left).
static func best_xi(pool: Array, formation: String, table: Dictionary = {}) -> Array:
	if table.is_empty():
		table = eff_table(pool)
	var roles := Formations.roles(formation)
	var xi := []
	xi.resize(11)
	xi.fill(-1)
	var used := {}
	for role in FILL_ORDER:
		for slot in 11:
			if roles[slot] != role:
				continue
			var best: Player = null
			var best_e := -1.0
			for p in pool:
				if used.has(p.id):
					continue
				var e: float = table[p.id][role]
				if best == null or e > best_e or (e == best_e and p.rating > best.rating):
					best = p
					best_e = e
			if best != null:
				xi[slot] = best.id
				used[best.id] = true
	return xi


static func xi_strength(career: CareerState, xi: Array, formation: String, table: Dictionary = {}) -> float:
	var roles := Formations.roles(formation)
	var total := 0.0
	for i in xi.size():
		if xi[i] >= 0:
			total += table[xi[i]][roles[i]] if table.has(xi[i]) else eff(career.players[xi[i]], roles[i])
	return total


## Days a CPU side sticks with its formation before searching them all again.
const FORMATION_DAYS := 28
## Days a CPU side keeps an intact matchday 18 before re-picking anyway
## (so players back from injury or suspension win their places back).
const PICK_DAYS := 21


## Keeps a CPU side's selection while all 18 are still at the club and fit and
## it was picked in the last PICK_DAYS; otherwise re-picks the players. The
## formation itself is only reconsidered every FORMATION_DAYS.
static func auto_select_cached(career: CareerState, club: Club) -> void:
	var intact := club.has_meta("pick_day") and career.date - int(club.get_meta("pick_day")) < PICK_DAYS
	if intact:
		for pid in club.selection.slots:
			if pid < 0:
				continue
			var p: Player = career.players.get(pid)
			if p == null or p.club_id != club.id or not p.is_available():
				intact = false
				break
	if intact:
		return
	if club.has_meta("form_until") and int(club.get_meta("form_until")) > career.date:
		auto_select(career, club, club.selection.formation)
	else:
		auto_select(career, club)
		club.set_meta("form_until", career.date + FORMATION_DAYS)
	# Staggered so the whole world doesn't re-pick on the same weekend.
	club.set_meta("pick_day", career.date - absi(hash(club.id)) % 7)


## Full auto-pick: best formation, XI and bench from available players.
static func auto_select(career: CareerState, club: Club, formation: String = "") -> void:
	var pool := available(career, club)
	var table := eff_table(pool) if formation == "" else eff_table(pool, _distinct(Formations.roles(formation)))
	if formation == "":
		var best_score := -1.0
		for f in Formations.LIST:
			# Small bias towards the classic 4-4-2 so CPU sides aren't all identical.
			var s := xi_strength(career, best_xi(pool, f, table), f, table) + (0.3 if f == "4-4-2" else 0.0)
			if s > best_score:
				best_score = s
				formation = f
	var sel := Selection.new()
	sel.formation = formation
	var xi := best_xi(pool, formation, table)
	for i in 11:
		sel.slots[i] = xi[i]
	_fill_bench(sel, pool)
	club.selection = sel


static func _distinct(roles: Array) -> Array:
	var out := []
	for r in roles:
		if not out.has(r):
			out.append(r)
	return out


static func _fill_bench(sel: Selection, pool: Array) -> void:
	var rest := []
	for p in pool:
		if not sel.slots.has(p.id):
			rest.append(p)
	rest.sort_custom(func(a, b): return a.rating > b.rating)
	var bench := []
	var has_gk := false
	var by_id := {}
	for p in pool:
		by_id[p.id] = p
	for s in range(11, 18):
		var pid: int = sel.slots[s]
		if pid >= 0:
			bench.append(pid)
			if by_id.has(pid) and by_id[pid].position == "GK":
				has_gk = true
	for p in rest:
		if p.position == "GK" and not has_gk and bench.size() < 7:
			bench.append(p.id)
			has_gk = true
			break
	for p in rest:
		if bench.size() >= 7:
			break
		if not bench.has(p.id):
			bench.append(p.id)
	for i in 7:
		sel.slots[11 + i] = bench[i] if i < bench.size() else -1


## Removes players who have left the club (retired, released) and fills only
## the empty slots with fit players. Injured / suspended players the manager
## picked are left alone for him to sort out.
static func fill_gaps(career: CareerState, club: Club) -> void:
	var sel := club.selection
	for s in Selection.SIZE:
		var pid: int = sel.slots[s]
		if pid >= 0 and (not career.players.has(pid) or career.players[pid].club_id != club.id):
			sel.slots[s] = -1
	var pool := []
	for p in available(career, club):
		if not sel.slots.has(p.id):
			pool.append(p)
	var roles := Formations.roles(sel.formation)
	for s in Selection.SIZE:
		if sel.slots[s] >= 0 or pool.is_empty():
			continue
		var best: Player = pool[0]
		for p in pool:
			var better: bool = eff(p, roles[s]) > eff(best, roles[s]) if s < Selection.XI else p.rating > best.rating
			if better:
				best = p
		sel.slots[s] = best.id
		pool.erase(best)


## Removes unavailable / departed players from a selection and fills the gaps.
## Returns human-readable notes about what changed.
static func repair(career: CareerState, club: Club) -> Array:
	var notes := []
	var sel := club.selection
	for slot in Selection.SIZE:
		var pid: int = sel.slots[slot]
		if pid < 0:
			continue
		var p: Player = career.player(pid)
		if p == null or p.club_id != club.id or not p.is_available():
			sel.slots[slot] = -1
			if p != null and slot < 11:
				notes.append("%s (%s) DROPPED FROM XI" % [p.display_name(), p.status_text()])
	var pool := available(career, club)
	var roles := Formations.roles(sel.formation)
	for slot in 11:
		if sel.slots[slot] >= 0:
			continue
		var best: Player = null
		for p in pool:
			var s: int = sel.slots.find(p.id)
			if s >= 0 and s < 11:
				continue
			if best == null or eff(p, roles[slot]) > eff(best, roles[slot]):
				best = p
		if best != null:
			var old: int = sel.slots.find(best.id)
			if old >= 0:
				sel.slots[old] = -1
			sel.slots[slot] = best.id
	var bench_ids := []
	for s in range(11, 18):
		if sel.slots[s] >= 0:
			bench_ids.append(sel.slots[s])
	for s in range(11, 18):
		sel.slots[s] = -1
	for i in bench_ids.size():
		sel.slots[11 + i] = bench_ids[i]
	_fill_bench(sel, pool)
	return notes
