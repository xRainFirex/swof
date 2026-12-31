class_name QuickSim
extends RefCounted
## Fast match simulation for games the user isn't involved in. It works out
## each side's attack / control / defence lines exactly as MatchEngine does,
## turns them into expected goals with the engine's own shot, accuracy and
## finishing formulas, then samples the result and hands out scorers, assists,
## cards, injuries, knocks, substitutions and ratings. No minute-by-minute
## event log is kept. The report has the same shape as MatchEngine's, so
## MatchResultApplier commits it the same way. Calibrated against the full
## engine in the tests (goals, home wins, cards, upsets).

## Playing time including typical stoppage time.
const MINUTES := 94.0
## Scales expected goals to match the full engine's scoring rate.
const GOAL_K := 1.03
const INJURIES_PER_SIDE := 0.14
const OWN_GOALS_PER_SIDE := 0.028

var career: CareerState
var fx: Fixture
var rng := RandomNumberGenerator.new()
## Effective-rating cache: pid -> {role: eff}.
var _ec := {}


class QTeam:
	extends RefCounted
	var idx := 0
	var club: Club
	var formation := "4-4-2"
	var xi: Array = []      # [{pid, role}]
	var bench: Array = []   # pids
	var lines: Dictionary = {}
	var order: Array = []
	var mult := 1.0
	var att := 3.0
	var ctrl := 3.0
	var dfn := 3.0
	var gk := 1.0
	var goals := 0
	var goal_mins: Array = []  # minutes this side conceded
	var st := {"poss": 50, "shots": 0, "on": 0, "corners": 0, "fouls": 0, "offsides": 0, "yel": 0, "red": 0, "saves": 0}


static func simulate(c: CareerState, f: Fixture, opts: Dictionary = {}) -> Dictionary:
	var q := QuickSim.new()
	return q._run(c, f, opts)


func _run(c: CareerState, f: Fixture, opts: Dictionary) -> Dictionary:
	career = c
	fx = f
	rng.seed = hash([c.seed, c.season, f.id, f.home, f.away, "quick"])
	var sides := [_side(0, c.club(f.home)), _side(1, c.club(f.away))]
	var neutral: bool = opts.get("neutral", false)
	sides[0].mult = 1.0 if neutral else MatchEngine.HOME_BOOST
	for s in sides:
		_strengths(s)
	var h: QTeam = sides[0]
	var a: QTeam = sides[1]
	var ph := MatchEngine.home_share(h.ctrl, h.mult, a.ctrl, a.mult)
	h.st["poss"] = roundi(ph * 100.0)
	a.st["poss"] = 100 - h.st["poss"]
	var xg := [_xg(h, a, ph), _xg(a, h, 1.0 - ph)]

	for s in sides:
		_plan_subs(s, sides[1 - s.idx])
	for s in sides:
		var other: QTeam = sides[1 - s.idx]
		_cards(s, 1.0 - (ph if s.idx == 0 else 1.0 - ph))
		_score(s, other, _poisson(xg[s.idx] * GOAL_K), 1, 90)
		_own_goals(s, other)
		_shots(s, other, xg[s.idx])

	var went_et := false
	var pens := []
	var agg: Array = opts.get("agg", [0, 0])
	var end_min := 90
	if opts.get("need_winner", false):
		if _level(sides, agg):
			went_et = true
			end_min = 120
			for s in sides:
				_score(s, sides[1 - s.idx], _poisson(xg[s.idx] * GOAL_K * 30.0 / MINUTES * 0.85), 91, 120)
			if _level(sides, agg):
				pens = _shootout(sides)
	elif opts.get("draw_pens", false) and _level(sides, [0, 0]):
		pens = _shootout(sides)
	return _report(sides, end_min, went_et, pens, opts)


func _level(sides: Array, agg: Array) -> bool:
	return sides[0].goals + int(agg[0]) == sides[1].goals + int(agg[1])


# --- setup -----------------------------------------------------------------

func _side(idx: int, club: Club) -> QTeam:
	var s := QTeam.new()
	s.idx = idx
	s.club = club
	s.formation = club.selection.formation
	var roles := Formations.roles(s.formation)
	for i in 11:
		var pid: int = club.selection.slots[i]
		if pid >= 0 and career.players.has(pid):
			s.xi.append({"pid": pid, "role": roles[i]})
			_new_line(s, pid, roles[i], true, 0)
	for i in range(11, 18):
		var pid: int = club.selection.slots[i]
		if pid >= 0 and career.players.has(pid):
			s.bench.append(pid)
	return s


func _new_line(s: QTeam, pid: int, role: String, started: bool, on_min: int) -> void:
	s.lines[pid] = {
		"pid": pid, "role": role,
		"started": started, "sub_on": not started, "sub_off": false,
		"on_min": on_min, "off_min": -1, "minutes": 0, "g": 0, "a": 0, "og": 0, "shots": 0, "on": 0,
		"pen_miss": 0, "fouls": 0, "saves": 0, "yel": 0, "red": false, "ban": 0, "inj": {}, "knock": 0,
		"conc": 0, "cs": false, "gkdef": false, "rating": 6.0, "motm": false,
	}
	s.order.append(pid)


func _eff(pid: int, role: String) -> float:
	var row: Dictionary = _ec.get(pid, {})
	if row.has(role):
		return row[role]
	var p: Player = career.players[pid]
	var e := p.rating * PositionFit.fit(p.position, role) * (MatchEngine.KNOCK_PENALTY if p.knock > 0 else 1.0)
	row[role] = e
	_ec[pid] = row
	return e


func _strengths(s: QTeam) -> void:
	var a := 0.0
	var c := 0.0
	var d := 0.0
	var g := 0.4
	for o in s.xi:
		var role: String = o["role"]
		var e := _eff(o["pid"], role)
		a += e * MatchEngine.ATT_W[role]
		c += e * MatchEngine.CTRL_W[role]
		d += e * MatchEngine.DEF_W[role]
		if role == "GK":
			g = e
	s.att = a / MatchEngine.ATT_NORM * s.mult
	s.ctrl = c / MatchEngine.CTRL_NORM * s.mult
	s.dfn = d / MatchEngine.DEF_NORM * s.mult
	s.gk = g


## Expected goals for `att` against `dfn` with `poss` share of the ball,
## using MatchEngine's per-minute shot, accuracy and conversion formulas.
func _xg(att: QTeam, dfn: QTeam, poss: float) -> float:
	var q := MatchEngine.edge(att.att, att.mult, dfn.dfn, dfn.mult)
	var shot_p := clampf(MatchEngine.SHOT_RATE * pow(q, 0.6), 0.08, 0.5)
	var e := _shooter_eff(att, MatchEngine.SHOOT_W)
	var eh := _shooter_eff(att, MatchEngine.HEAD_W)
	var goal := shot_p * MatchEngine.on_target(e, dfn.dfn / dfn.mult) * MatchEngine.conversion(e, dfn.gk, q)
	goal += MatchEngine.CORNER_RATE * 0.14 * MatchEngine.on_target(eh, dfn.dfn / dfn.mult) * MatchEngine.conversion(eh, dfn.gk, q)
	goal += MatchEngine.PENALTY_RATE * q * 0.76
	return MINUTES * poss * goal


## Average effective rating of whoever takes the shot, weighted as MatchEngine picks shooters.
func _shooter_eff(s: QTeam, weights: Dictionary) -> float:
	var tw := 0.0
	var te := 0.0
	for o in s.xi:
		var e := _eff(o["pid"], o["role"])
		var w: float = weights[o["role"]] * (e + 0.5)
		tw += w
		te += w * e
	return te / tw if tw > 0.0 else 1.0


# --- the match ---------------------------------------------------------------

## Who's on the pitch at a given minute (by line on/off minutes).
func _on_at(s: QTeam, minute: int) -> Array:
	var out := []
	for pid in s.order:
		var l: Dictionary = s.lines[pid]
		var off: int = l["off_min"] if l["off_min"] >= 0 else 999
		if l["on_min"] < minute and minute <= off:
			out.append(pid)
	return out


func _pick(s: QTeam, pids: Array, weights: Dictionary, exclude: int = -1) -> int:
	var total := 0.0
	var ws := []
	for pid in pids:
		var w := 0.0
		if pid != exclude:
			var role: String = s.lines[pid]["role"]
			w = weights[role] * (_eff(pid, role) + 0.5) + 0.001
		ws.append(w)
		total += w
	if total <= 0.0:
		return -1
	var r := rng.randf() * total
	for i in ws.size():
		r -= ws[i]
		if r <= 0.0 and ws[i] > 0.0:
			return pids[i]
	return pids[pids.size() - 1]


func _score(s: QTeam, other: QTeam, goals: int, from_min: int, to_min: int) -> void:
	for _i in goals:
		var m := rng.randi_range(from_min, to_min)
		var on := _on_at(s, m)
		if on.is_empty():
			continue
		var scorer := _pick(s, on, MatchEngine.SHOOT_W)
		if scorer < 0:
			continue
		s.goals += 1
		s.lines[scorer]["g"] += 1
		s.lines[scorer]["shots"] += 1
		s.lines[scorer]["on"] += 1
		other.goal_mins.append(m)
		if rng.randf() < 0.76:
			var assist := _pick(s, on, MatchEngine.CREATE_W, scorer)
			if assist >= 0:
				s.lines[assist]["a"] += 1


func _own_goals(s: QTeam, other: QTeam) -> void:
	for _i in _poisson(OWN_GOALS_PER_SIDE):
		var m := rng.randi_range(1, 90)
		var on := _on_at(other, m)
		if on.is_empty():
			continue
		var pid := _pick(other, on, MatchEngine.DEF_W)
		s.goals += 1
		other.lines[pid]["og"] += 1
		other.goal_mins.append(m)


## Team shot counts and the keeper's saves, for the ratings.
func _shots(s: QTeam, other: QTeam, xg: float) -> void:
	var shots := maxi(s.goals, _poisson(xg * 9.0))
	var on := clampi(roundi(shots * 0.34), s.goals, shots)
	s.st["shots"] = shots
	s.st["on"] = on
	s.st["corners"] = _poisson(5.5 * shots / 13.0)
	s.st["offsides"] = _poisson(2.1)
	var saves := maxi(0, on - s.goals)
	other.st["saves"] = saves
	for pid in other.order:
		if other.lines[pid]["role"] == "GK":
			other.lines[pid]["saves"] = saves
			break
	# Missed chances shared out by shooting weight (expected share, randomly rounded).
	var misses := maxi(0, shots - s.goals)
	if misses == 0:
		return
	var ws := []
	var total := 0.0
	for o in s.xi:
		var w: float = MatchEngine.SHOOT_W[o["role"]] * (_eff(o["pid"], o["role"]) + 0.5)
		ws.append(w)
		total += w
	if total <= 0.0:
		return
	for i in s.xi.size():
		var share: float = misses * ws[i] / total
		var n := int(share) + (1 if rng.randf() < share - int(share) else 0)
		if n > 0:
			s.lines[s.xi[i]["pid"]]["shots"] += n


## Fouls and cards for a side defending for `share` of the game.
func _cards(s: QTeam, share: float) -> void:
	var fouls := _poisson(MINUTES * MatchEngine.FOUL_RATE * share)
	s.st["fouls"] = fouls
	for _i in fouls:
		# Only fouls that bring a card need a culprit.
		var r := rng.randf()
		if r >= MatchEngine.RED_PER_FOUL + MatchEngine.YELLOW_PER_FOUL:
			continue
		var m := rng.randi_range(1, 90)
		var on := _on_at(s, m)
		if on.is_empty():
			continue
		var pid := _pick(s, on, MatchEngine.FOUL_W)
		var line: Dictionary = s.lines[pid]
		line["fouls"] += 1
		if r < MatchEngine.RED_PER_FOUL:
			_send_off(s, pid, m, _red_ban())
		elif line["yel"] == 0:
			line["yel"] = 1
			s.st["yel"] += 1
		elif rng.randf() < 0.6:
			line["yel"] = 2
			s.st["yel"] += 1
			_send_off(s, pid, m, 1)


func _send_off(s: QTeam, pid: int, minute: int, ban: int) -> void:
	var line: Dictionary = s.lines[pid]
	line["red"] = true
	line["ban"] = ban
	s.st["red"] += 1
	if line["off_min"] < 0 or line["off_min"] > minute:
		# A planned substitution of this player can no longer happen.
		for other_pid in s.order:
			var l: Dictionary = s.lines[other_pid]
			if l["sub_on"] and l["on_min"] >= minute and l.get("for", -1) == pid:
				s.order.erase(other_pid)
				s.lines.erase(other_pid)
				s.bench.append(other_pid)
				break
		line["off_min"] = minute
		line["sub_off"] = false


func _red_ban() -> int:
	var r := rng.randf()
	if r < 0.5:
		return 1
	if r < 0.85:
		return 2
	return 3


## Injuries (forced substitutions) and tactical changes, decided up front.
func _plan_subs(s: QTeam, _other: QTeam) -> void:
	var used := 0
	for _i in _poisson(INJURIES_PER_SIDE):
		var total := 0.0
		for o in s.xi:
			total += MatchEngine.KNOCK_RISK if career.players[o["pid"]].knock > 0 else 1.0
		var r := rng.randf() * total
		var victim := -1
		for o in s.xi:
			r -= MatchEngine.KNOCK_RISK if career.players[o["pid"]].knock > 0 else 1.0
			if r <= 0.0:
				victim = o["pid"]
				break
		if victim < 0 or not (s.lines[victim]["inj"] as Dictionary).is_empty():
			continue
		var inj := Injuries.roll(rng)
		if inj["severity"] == "MINOR" and rng.randf() < 0.5:
			s.lines[victim]["knock"] = int(inj["days"])
			continue
		s.lines[victim]["inj"] = inj
		var m := rng.randi_range(1, 89)
		if used < MatchEngine.MAX_SUBS and _sub(s, victim, m):
			used += 1
		else:
			s.lines[victim]["off_min"] = m
	var planned := clampi(roundi(rng.randfn(2.4, 1.0)), 0, MatchEngine.MAX_SUBS - used)
	var cands := []
	for o in s.xi:
		if o["role"] == "GK" or s.lines[o["pid"]]["off_min"] >= 0:
			continue
		cands.append([_eff(o["pid"], o["role"]) + rng.randf() * 0.8, o["pid"]])
	cands.sort_custom(func(x, y): return x[0] < y[0])
	for c in cands.slice(0, planned):
		_sub(s, c[1], rng.randi_range(58, 85))


func _sub(s: QTeam, off_pid: int, minute: int) -> bool:
	var role: String = s.lines[off_pid]["role"]
	var best := -1
	var best_e := -1.0
	for b in s.bench:
		var e := _eff(b, role)
		if e > best_e:
			best_e = e
			best = b
	if best < 0:
		return false
	s.bench.erase(best)
	s.lines[off_pid]["off_min"] = minute
	s.lines[off_pid]["sub_off"] = true
	_new_line(s, best, role, false, minute)
	s.lines[best]["for"] = off_pid
	return true


func _shootout(sides: Array) -> Array:
	var takers := []
	for s in sides:
		var list := _on_at(s, 120)
		list.sort_custom(func(x, y):
			var rx: String = s.lines[x]["role"]
			var ry: String = s.lines[y]["role"]
			var ex: float = _eff(x, rx) * (MatchEngine.SHOOT_W[rx] + 0.3) - (10.0 if rx == "GK" else 0.0)
			var ey: float = _eff(y, ry) * (MatchEngine.SHOOT_W[ry] + 0.3) - (10.0 if ry == "GK" else 0.0)
			return ex > ey)
		takers.append(list)
	var score := [0, 0]
	var kicks := [0, 0]
	while true:
		for side in 2:
			var list: Array = takers[side]
			var ok := false
			if not list.is_empty():
				var pid: int = list[kicks[side] % list.size()]
				var p := clampf(0.75 + 0.05 * (_eff(pid, sides[side].lines[pid]["role"]) - sides[1 - side].gk), 0.55, 0.92)
				ok = rng.randf() < p
			kicks[side] += 1
			if ok:
				score[side] += 1
			if kicks[0] <= 5 and kicks[1] <= 5:
				if score[0] + (5 - kicks[0]) < score[1] or score[1] + (5 - kicks[1]) < score[0]:
					return score
		if kicks[0] >= 5 and score[0] != score[1]:
			return score
	return score


func _poisson(lambda: float) -> int:
	if lambda <= 0.0:
		return 0
	var l := exp(-lambda)
	var k := 0
	var p := 1.0
	while true:
		p *= rng.randf()
		if p <= l:
			return k
		k += 1
	return k


# --- report --------------------------------------------------------------------

func _report(sides: Array, end_min: int, went_et: bool, pens: Array, opts: Dictionary) -> Dictionary:
	var level := 0.0
	var n := 0
	for s in sides:
		for o in s.xi:
			level += _eff(o["pid"], o["role"])
			n += 1
	level = level / maxi(n, 1)
	var lines := [[], []]
	var injuries := []
	var bans := []
	for s in sides:
		var gd: int = s.goals - sides[1 - s.idx].goals
		for pid in s.order:
			var l: Dictionary = s.lines[pid]
			l.erase("for")
			var off: int = l["off_min"] if l["off_min"] >= 0 else end_min
			var conc := 0
			for m in s.goal_mins:
				if m > int(l["on_min"]) and m <= off:
					conc += 1
			l["conc"] = conc
			l["minutes"] = maxi(off - int(l["on_min"]), 1)
			var role: String = l["role"]
			l["gkdef"] = role == "GK" or Positions.is_def(role)
			l["cs"] = l["gkdef"] and conc == 0 and l["minutes"] >= 60
			l["rating"] = RatingCalculator.rate(l, gd, _eff(pid, role) - level + RatingCalculator.PAR, rng)
			if l["minutes"] >= 60 and (l["inj"] as Dictionary).is_empty() and rng.randf() < MatchEngine.KNOCK_AFTER_MATCH:
				l["knock"] = maxi(int(l["knock"]), rng.randi_range(2, 6))
			if not (l["inj"] as Dictionary).is_empty():
				var inj: Dictionary = l["inj"]
				injuries.append({"pid": pid, "team": s.idx, "type": inj["type"], "severity": inj["severity"], "days": inj["days"]})
			if l["red"]:
				bans.append({"pid": pid, "team": s.idx, "matches": l["ban"]})
			lines[s.idx].append(l)
	var motm: Dictionary = {}
	for side_lines in lines:
		for l in side_lines:
			if motm.is_empty() or l["rating"] > motm["rating"]:
				motm = l
	if not motm.is_empty():
		motm["motm"] = true
	var home: Club = sides[0].club
	var away: Club = sides[1].club
	var comp: Competition = career.comps[fx.comp_id]
	return {
		"fixture_id": fx.id, "comp_id": fx.comp_id, "comp_name": comp.name, "round_label": fx.label,
		"date": fx.date, "home": home.id, "away": away.id, "home_name": home.name, "away_name": away.name,
		"agg": [sides[0].goals + int(opts["agg"][0]), sides[1].goals + int(opts["agg"][1])] if opts.has("agg") else [],
		"venue": opts.get("venue", home.stadium), "neutral": opts.get("neutral", false),
		"attendance": MatchEngine.attendance(home, away, opts, rng, comp.kind),
		"hg": sides[0].goals, "ag": sides[1].goals, "et": went_et, "pens": pens, "shootout": [],
		"formations": [sides[0].formation, sides[1].formation],
		"stats": [sides[0].st, sides[1].st], "events": [], "lines": lines, "injuries": injuries, "bans": bans,
		"quick": true,
	}
