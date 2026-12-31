class_name MatchEngine
extends RefCounted
## Instant minute-by-minute match simulation. Deterministic for a given career
## seed and fixture. Returns a plain-Dictionary report (see _build_report) that
## the post-match screen renders and MatchResultApplier commits.
##
## Each side's strength is split into attack / control (midfield) / defence
## lines, built from effective star ratings weighted by the role each player
## occupies. Control decides possession; attack vs defence decides chance rate
## and quality. Home side gets a flat multiplier.

const MAX_SUBS := 5
const HOME_BOOST := 1.08

# Role weights per line. Norms are the weight sums of a balanced 4-4-2 so a side
# of all-3-star players scores ~3.0 on each line.
const ATT_W := {"GK": 0.0, "CB": 0.05, "RB": 0.15, "LB": 0.15, "CM": 0.35, "AMC": 0.65, "RM": 0.5, "LM": 0.5, "RW": 0.85, "LW": 0.85, "ST": 1.0}
const CTRL_W := {"GK": 0.0, "CB": 0.2, "RB": 0.35, "LB": 0.35, "CM": 1.0, "AMC": 0.75, "RM": 0.8, "LM": 0.8, "RW": 0.4, "LW": 0.4, "ST": 0.25}
const DEF_W := {"GK": 0.0, "CB": 1.0, "RB": 0.85, "LB": 0.85, "CM": 0.4, "AMC": 0.2, "RM": 0.3, "LM": 0.3, "RW": 0.15, "LW": 0.15, "ST": 0.05}
const ATT_NORM := 4.1
const CTRL_NORM := 5.2
const DEF_NORM := 5.2

# Who ends up doing things.
const SHOOT_W := {"GK": 0.0, "CB": 0.12, "RB": 0.12, "LB": 0.12, "CM": 0.35, "AMC": 0.6, "RM": 0.45, "LM": 0.45, "RW": 0.7, "LW": 0.7, "ST": 1.0}
const HEAD_W := {"GK": 0.0, "CB": 1.0, "RB": 0.3, "LB": 0.3, "CM": 0.5, "AMC": 0.35, "RM": 0.3, "LM": 0.3, "RW": 0.3, "LW": 0.3, "ST": 1.0}
const CREATE_W := {"GK": 0.02, "CB": 0.2, "RB": 0.5, "LB": 0.5, "CM": 1.0, "AMC": 1.3, "RM": 1.0, "LM": 1.0, "RW": 1.2, "LW": 1.2, "ST": 0.8}
const FOUL_W := {"GK": 0.1, "CB": 1.0, "RB": 1.0, "LB": 1.0, "CM": 1.2, "AMC": 0.7, "RM": 0.7, "LM": 0.7, "RW": 0.5, "LW": 0.5, "ST": 0.6}

# Per-minute event rates (tuned to ~12 shots, ~5 corners, ~11 fouls, ~2 offsides per side).
const SHOT_RATE := 0.27
const OFFSIDE_RATE := 0.045
const CORNER_RATE := 0.04
const PENALTY_RATE := 0.0028
const FOUL_RATE := 0.24
const YELLOW_PER_FOUL := 0.155
const RED_PER_FOUL := 0.0025
const OWN_GOAL_RATE := 0.0006
const INJURY_RATE := 0.0008
## Knocked players play at a slight discount and are this much likelier to get hurt.
const KNOCK_PENALTY := 0.93
const KNOCK_RISK := 3.0
## Chance per player who plays 60+ minutes of picking up a knock through general wear.
const KNOCK_AFTER_MATCH := 0.015


class Team:
	extends RefCounted
	var idx := 0
	var club: Club
	var formation := "4-4-2"
	var on: Array = []          # [{pid, role}]
	var bench: Array = []       # pids
	var subs_used := 0
	var lines: Dictionary = {}  # pid -> line dict
	var order: Array = []       # pids in report order
	var goals := 0
	var conceded_t: Array = []  # ticks at which this side conceded
	var st := {"poss": 0, "shots": 0, "on": 0, "corners": 0, "fouls": 0, "offsides": 0, "yel": 0, "red": 0, "saves": 0}
	var mult := 1.0
	var att := 3.0
	var ctrl := 3.0
	var dfn := 3.0
	var gk := 1.0


var career: CareerState
var fx: Fixture
var rng := RandomNumberGenerator.new()
var sides: Array = []
var events: Array = []
var injuries: Array = []
var bans: Array = []
var shootout: Array = []
var minute := 0
var extra := 0
var t := 0
var dirty := true
## Players who picked up a knock during this match (risk applies immediately).
var knocked_in_match := {}


## opts: need_winner (bool) - play extra time + penalties if level;
##       draw_pens (bool) - straight to penalties if level after 90 (League Cup groups);
##       neutral (bool), venue, capacity - neutral ground, no home advantage;
##       agg ([h, a]) - goals from earlier legs, from this fixture's home side's view.
static func simulate(c: CareerState, f: Fixture, opts: Dictionary = {}) -> Dictionary:
	var e := MatchEngine.new()
	return e._run(c, f, opts)


func _run(c: CareerState, f: Fixture, opts: Dictionary) -> Dictionary:
	career = c
	fx = f
	rng.seed = hash([c.seed, c.season, f.id, f.home, f.away])
	sides = [_make_side(0, c.club(f.home)), _make_side(1, c.club(f.away))]
	sides[0].mult = 1.0 if opts.get("neutral", false) else HOME_BOOST
	_play_period(1, 45, rng.randi_range(0, 3), false)
	_marker("HT")
	_play_period(46, 90, rng.randi_range(1, 6), false)
	var end_min := 90
	var went_et := false
	var pens := []
	if opts.get("need_winner", false):
		var agg: Array = opts.get("agg", [0, 0])
		if _level(agg):
			went_et = true
			_marker("FT90")
			_play_period(91, 105, rng.randi_range(0, 2), true)
			_play_period(106, 120, rng.randi_range(0, 3), true)
			end_min = 120
			if _level(agg):
				pens = _shootout()
	elif opts.get("draw_pens", false) and _level([0, 0]):
		pens = _shootout()
	_marker("FT")
	return _build_report(end_min, went_et, pens, opts)


## Chance a shot is on target: the shooter's effective rating against the
## level of the defence he's facing (so it works at any standard of football).
static func on_target(e: float, def_level: float) -> float:
	return clampf(0.33 + 0.04 * (e - def_level), 0.2, 0.55)


## How much one side's line outclasses the other's (the attack's "q" in the
## shot, conversion and penalty formulas; 1 = level). It goes by the star
## difference, so a 0.5-star gap counts the same between top sides as between
## part-timers (a plain ratio of lines made gaps at the top count for half as
## much as gaps lower down). `am` / `dm` are the sides' home multipliers:
## home advantage stays a fixed HOME_BOOST factor at every level. Big gaps
## taper off (EDGE_TAPER stars): a mismatch is still a mismatch, but the
## minnows nick the odd point as they do in real, low-scoring football.
const EDGE_K := 0.55
const CTRL_K := 0.55
const EDGE_TAPER := 0.85


## A star difference with the big ones tapered.
static func _gap(d: float) -> float:
	return EDGE_TAPER * tanh(d / EDGE_TAPER)


static func edge(att: float, am: float, dfn: float, dm: float) -> float:
	return exp(EDGE_K * _gap(att / am - dfn / dm)) * am / dm


## The home side's share of possession from the two control lines (as edge).
static func home_share(ch: float, hm: float, ca: float, am: float) -> float:
	return clampf(1.0 / (1.0 + exp(-CTRL_K * _gap(ch / hm - ca / am)) * am / hm), 0.3, 0.7)


## Chance a shot on target goes in.
static func conversion(e: float, gk: float, q: float) -> float:
	return clampf(0.28 * pow((e + 1.0) / (gk + 1.0), 0.5) * pow(q, 0.15), 0.08, 0.65)


## `kind` is the competition's (Competition.kind): European nights draw more.
static func attendance(home: Club, away: Club, opts: Dictionary, rng: RandomNumberGenerator, kind: String = "") -> int:
	var crowd := Finance.expected_crowd(home) * (1.0 + away.reputation / 300.0) * Finance.euro_draw(home, away, kind)
	if opts.get("neutral", false):
		crowd = (Finance.expected_crowd(home) + Finance.expected_crowd(away)) * 0.7
	var capacity: int = opts.get("capacity", home.capacity)
	return mini(capacity, roundi(crowd * rng.randf_range(0.85, 1.1)))


func _level(agg: Array) -> bool:
	return sides[0].goals + int(agg[0]) == sides[1].goals + int(agg[1])


# --- setup -------------------------------------------------------------------

func _make_side(idx: int, club: Club) -> Team:
	var s := Team.new()
	s.idx = idx
	s.club = club
	s.formation = club.selection.formation
	var roles := Formations.roles(s.formation)
	for i in 11:
		var pid: int = club.selection.slots[i]
		if pid >= 0 and career.players.has(pid):
			s.on.append({"pid": pid, "role": roles[i]})
			_new_line(s, pid, roles[i], true)
	for i in range(11, 18):
		var pid: int = club.selection.slots[i]
		if pid >= 0 and career.players.has(pid):
			s.bench.append(pid)
	return s


func _new_line(s: Team, pid: int, role: String, started: bool) -> void:
	var p: Player = career.players[pid]
	s.lines[pid] = {
		"pid": pid, "name": p.display_name(), "shirt": p.shirt, "nat": p.position, "role": role,
		"started": started, "sub_on": not started, "sub_off": false,
		"on_min": 0 if started else minute, "off_min": -1, "on_t": 0 if started else t, "off_t": -1,
		"minutes": 0, "g": 0, "a": 0, "og": 0, "shots": 0, "on": 0, "pen_miss": 0, "fouls": 0,
		"saves": 0, "yel": 0, "red": false, "ban": 0, "inj": {}, "knock": 0, "conc": 0, "cs": false,
		"gkdef": false, "rating": 6.0, "motm": false,
	}
	s.order.append(pid)


# --- helpers -----------------------------------------------------------------

func _eff(pid: int, role: String) -> float:
	var p: Player = career.players[pid]
	return p.rating * PositionFit.fit(p.position, role) * (KNOCK_PENALTY if p.knock > 0 else 1.0)


func _injury_weight(pid: int) -> float:
	return KNOCK_RISK if career.players[pid].knock > 0 or knocked_in_match.has(pid) else 1.0


func _role(s: Team, pid: int) -> String:
	for o in s.on:
		if o["pid"] == pid:
			return o["role"]
	return s.lines[pid]["role"]


func _name(pid: int) -> String:
	if pid < 0:
		return ""
	return career.players[pid].display_name()


func _recompute() -> void:
	for s in sides:
		var a := 0.0
		var c := 0.0
		var d := 0.0
		var g := 0.4
		for o in s.on:
			var role: String = o["role"]
			var e := _eff(o["pid"], role)
			a += e * ATT_W[role]
			c += e * CTRL_W[role]
			d += e * DEF_W[role]
			if role == "GK":
				g = e
		s.att = a / ATT_NORM * s.mult
		s.ctrl = c / CTRL_NORM * s.mult
		s.dfn = d / DEF_NORM * s.mult
		s.gk = g
	dirty = false


## Weighted random on-pitch player. Returns -1 if nobody qualifies.
func _pick(s: Team, weights: Dictionary, exclude: int = -1, power: float = 1.0) -> int:
	var total := 0.0
	var ws := []
	for o in s.on:
		var w := 0.0
		if o["pid"] != exclude:
			w = weights[o["role"]] * pow(_eff(o["pid"], o["role"]) + 0.5, power) + 0.001
		ws.append(w)
		total += w
	if total <= 0.0:
		return -1
	var r := rng.randf() * total
	for i in ws.size():
		r -= ws[i]
		if r <= 0.0 and ws[i] > 0.0:
			return s.on[i]["pid"]
	for i in range(s.on.size() - 1, -1, -1):
		if ws[i] > 0.0:
			return s.on[i]["pid"]
	return -1


func _keeper(s: Team) -> int:
	for o in s.on:
		if o["role"] == "GK":
			return o["pid"]
	return -1


func _event(type: String, team: int, pid: int = -1, pid2: int = -1, info: String = "") -> void:
	events.append({
		"min": minute, "x": extra, "type": type, "team": team, "pid": pid, "pid2": pid2,
		"name": _name(pid), "name2": _name(pid2), "info": info,
		"score": [sides[0].goals, sides[1].goals],
	})


func _marker(type: String) -> void:
	_event(type, -1)


# --- the clock ---------------------------------------------------------------

func _play_period(start: int, end: int, stoppage: int, et: bool) -> void:
	for m in range(start, end + 1):
		minute = m
		extra = 0
		_tick(et)
		if not et and (m == 60 or m == 70 or m == 80):
			for s in sides:
				_ai_subs(s, m)
	for x in range(1, stoppage + 1):
		minute = end
		extra = x
		_tick(et)


func _tick(et: bool) -> void:
	t += 1
	if dirty:
		_recompute()
	var h: Team = sides[0]
	var a: Team = sides[1]
	var ph := home_share(h.ctrl, h.mult, a.ctrl, a.mult)
	var att: Team = h if rng.randf() < ph else a
	var dfn: Team = a if att == h else h
	att.st["poss"] += 1
	var rate := 0.85 if et else 1.0

	if rng.randf() < FOUL_RATE * rate:
		_foul(dfn, att)

	var q := edge(att.att, att.mult, dfn.dfn, dfn.mult)
	var shot_p := clampf(SHOT_RATE * pow(q, 0.6), 0.08, 0.5) * rate
	var roll := rng.randf()
	if roll < shot_p:
		_shot(att, dfn, "open")
	elif roll < shot_p + OFFSIDE_RATE:
		att.st["offsides"] += 1
	elif roll < shot_p + OFFSIDE_RATE + CORNER_RATE:
		_corner(att, dfn)
	elif roll < shot_p + OFFSIDE_RATE + CORNER_RATE + PENALTY_RATE * q:
		_penalty(att, dfn)

	if rng.randf() < OWN_GOAL_RATE:
		_own_goal(dfn, att)

	for s in sides:
		if s.on.is_empty():
			continue
		# Base rate per side, scaled up by any knocked players, then a weighted pick.
		var total := 0.0
		for o in s.on:
			total += _injury_weight(o["pid"])
		if rng.randf() < INJURY_RATE * total / s.on.size():
			var r := rng.randf() * total
			for o in s.on:
				r -= _injury_weight(o["pid"])
				if r <= 0.0:
					_injure(s, o["pid"])
					break


# --- attacking events --------------------------------------------------------

func _shot(att: Team, dfn: Team, kind: String) -> void:
	var shooter := _pick(att, HEAD_W if kind == "header" else SHOOT_W, -1, 1.0)
	if shooter < 0:
		return
	var line: Dictionary = att.lines[shooter]
	var e := _eff(shooter, _role(att, shooter))
	att.st["shots"] += 1
	line["shots"] += 1
	if rng.randf() < on_target(e, dfn.dfn / dfn.mult):
		att.st["on"] += 1
		line["on"] += 1
		var q := edge(att.att, att.mult, dfn.dfn, dfn.mult)
		if rng.randf() < conversion(e, dfn.gk, q):
			_goal(att, dfn, shooter, "GOAL", kind)
		else:
			_save(dfn)
			if rng.randf() < 0.3:
				att.st["corners"] += 1
	elif rng.randf() < 0.3:
		att.st["corners"] += 1


func _save(dfn: Team) -> void:
	dfn.st["saves"] += 1
	var gk := _keeper(dfn)
	if gk >= 0:
		dfn.lines[gk]["saves"] += 1


func _corner(att: Team, dfn: Team) -> void:
	att.st["corners"] += 1
	if rng.randf() < 0.14:
		_shot(att, dfn, "header")


func _goal(att: Team, dfn: Team, scorer: int, type: String, kind: String) -> void:
	att.goals += 1
	att.lines[scorer]["g"] += 1
	dfn.conceded_t.append(t)
	var assist := -1
	var ap := 0.0
	if type == "GOAL":
		ap = 0.85 if kind == "header" else 0.75
	if rng.randf() < ap:
		assist = _pick(att, CREATE_W, scorer)
		if assist >= 0:
			att.lines[assist]["a"] += 1
	_event(type, att.idx, scorer, assist)


func _own_goal(dfn: Team, att: Team) -> void:
	var pid := _pick(dfn, DEF_W)
	if pid < 0:
		return
	att.goals += 1
	dfn.lines[pid]["og"] += 1
	dfn.conceded_t.append(t)
	# Event team is the side that benefits; pid is the unlucky defender.
	_event("OWN_GOAL", att.idx, pid)


func _penalty(att: Team, dfn: Team) -> void:
	var taker := -1
	var best := -1.0
	for o in att.on:
		var v: float = _eff(o["pid"], o["role"]) * (SHOOT_W[o["role"]] + 0.3)
		if v > best:
			best = v
			taker = o["pid"]
	if taker < 0:
		return
	var line: Dictionary = att.lines[taker]
	att.st["shots"] += 1
	line["shots"] += 1
	var p := clampf(0.76 + 0.04 * (_eff(taker, _role(att, taker)) - dfn.gk), 0.55, 0.9)
	if rng.randf() < p:
		att.st["on"] += 1
		line["on"] += 1
		_goal(att, dfn, taker, "PEN_GOAL", "pen")
	else:
		line["pen_miss"] += 1
		if rng.randf() < 0.55:
			att.st["on"] += 1
			line["on"] += 1
			_save(dfn)
			_event("PEN_MISS", att.idx, taker, -1, "SAVED")
		else:
			_event("PEN_MISS", att.idx, taker, -1, "MISSED")


# --- discipline --------------------------------------------------------------

func _foul(dfn: Team, att: Team) -> void:
	var pid := _pick(dfn, FOUL_W)
	if pid < 0:
		return
	dfn.st["fouls"] += 1
	var line: Dictionary = dfn.lines[pid]
	line["fouls"] += 1
	var r := rng.randf()
	var yellow_p := YELLOW_PER_FOUL * (0.6 if line["yel"] > 0 else 1.0)
	if r < RED_PER_FOUL:
		_send_off(dfn, pid, "RED", _red_ban())
	elif r < RED_PER_FOUL + yellow_p:
		line["yel"] += 1
		dfn.st["yel"] += 1
		if line["yel"] >= 2:
			_send_off(dfn, pid, "SECOND_YELLOW", 1)
		else:
			_event("YELLOW", dfn.idx, pid)
	var victim := _pick(att, CREATE_W)
	if victim >= 0 and rng.randf() < 0.005 * _injury_weight(victim):
		_injure(att, victim)


## Straight red: 1 match (most), 2 (serious foul play) or 3 (violent conduct).
func _red_ban() -> int:
	var r := rng.randf()
	if r < 0.5:
		return 1
	if r < 0.85:
		return 2
	return 3


func _send_off(s: Team, pid: int, type: String, ban: int) -> void:
	var line: Dictionary = s.lines[pid]
	line["red"] = true
	line["ban"] = ban
	line["off_min"] = minute
	line["off_t"] = t
	s.st["red"] += 1
	bans.append({"pid": pid, "team": s.idx, "matches": ban})
	var was_gk := _role(s, pid) == "GK"
	_remove(s, pid)
	_event(type, s.idx, pid, -1, str(ban))
	if was_gk:
		_emergency_keeper(s)
	dirty = true


func _remove(s: Team, pid: int) -> void:
	for i in s.on.size():
		if s.on[i]["pid"] == pid:
			s.on.remove_at(i)
			return


func _emergency_keeper(s: Team) -> void:
	if s.on.is_empty():
		return
	var bench_gk := -1
	for b in s.bench:
		if career.players[b].position == "GK":
			bench_gk = b
			break
	# Weakest outfielder makes way for (or becomes) the keeper.
	var weakest := -1
	var low := 99.0
	for o in s.on:
		var e := _eff(o["pid"], o["role"])
		if e < low:
			low = e
			weakest = o["pid"]
	if bench_gk >= 0 and s.subs_used < MAX_SUBS and s.on.size() > 1:
		_do_sub(s, weakest, bench_gk, "GK")
	else:
		for o in s.on:
			if o["pid"] == weakest:
				o["role"] = "GK"
	dirty = true


# --- injuries & substitutions -----------------------------------------------

func _injure(s: Team, pid: int) -> void:
	var line: Dictionary = s.lines[pid]
	if not line["inj"].is_empty():
		return
	var inj := Injuries.roll(rng)
	if inj["severity"] == "MINOR" and rng.randf() < 0.5 and not knocked_in_match.has(pid):
		# Shakes it off and plays on carrying a knock.
		line["knock"] = maxi(int(line["knock"]), int(inj["days"]))
		knocked_in_match[pid] = true
		_event("KNOCK", s.idx, pid, -1, inj["type"])
		return
	line["inj"] = inj
	line["knock"] = 0
	injuries.append({"pid": pid, "team": s.idx, "type": inj["type"], "severity": inj["severity"], "days": inj["days"]})
	_event("INJURY", s.idx, pid, -1, inj["type"])
	var role := _role(s, pid)
	var sub := _best_bench(s, role)
	if sub >= 0 and s.subs_used < MAX_SUBS:
		_do_sub(s, pid, sub, role)
	else:
		line["off_min"] = minute
		line["off_t"] = t
		_remove(s, pid)
		dirty = true
		if role == "GK":
			_emergency_keeper(s)


func _best_bench(s: Team, role: String) -> int:
	var best := -1
	var best_e := -1.0
	for b in s.bench:
		var e := _eff(b, role)
		if e > best_e:
			best_e = e
			best = b
	return best


func _do_sub(s: Team, off_pid: int, on_pid: int, role: String) -> void:
	var line: Dictionary = s.lines[off_pid]
	line["sub_off"] = true
	line["off_min"] = minute
	line["off_t"] = t
	for i in s.on.size():
		if s.on[i]["pid"] == off_pid:
			s.on[i] = {"pid": on_pid, "role": role}
			break
	s.bench.erase(on_pid)
	s.subs_used += 1
	_new_line(s, on_pid, role, false)
	_event("SUB", s.idx, off_pid, on_pid)
	dirty = true


func _ai_subs(s: Team, m: int) -> void:
	var diff: int = s.goals - sides[1 - s.idx].goals
	var n := 0
	match m:
		60:
			n = 1 if rng.randf() < (0.7 if diff < 0 else 0.45) else 0
		70:
			n = 1 + (1 if rng.randf() < 0.35 else 0)
		80:
			n = 1 if rng.randf() < 0.55 else 0
	for _i in n:
		if s.subs_used >= MAX_SUBS or s.bench.is_empty():
			return
		var cands := []
		for o in s.on:
			if o["role"] == "GK":
				continue
			var l: Dictionary = s.lines[o["pid"]]
			if l["sub_on"]:
				continue
			var score: float = _eff(o["pid"], o["role"]) + 0.8 * l["g"] + 0.4 * l["a"] - (0.7 if l["yel"] > 0 else 0.0) + rng.randf() * 0.8
			cands.append([score, o["pid"], o["role"]])
		cands.sort_custom(func(x, y): return x[0] < y[0])
		for c in cands:
			var b := _best_bench(s, c[2])
			if b >= 0 and _eff(b, c[2]) >= _eff(c[1], c[2]) * 0.7:
				_do_sub(s, c[1], b, c[2])
				break


# --- penalties ---------------------------------------------------------------

func _shootout() -> Array:
	var takers := []
	for s in sides:
		var list: Array = s.on.duplicate()
		list.sort_custom(func(x, y):
			var ex: float = _eff(x["pid"], x["role"]) * (SHOOT_W[x["role"]] + 0.3) - (10.0 if x["role"] == "GK" else 0.0)
			var ey: float = _eff(y["pid"], y["role"]) * (SHOOT_W[y["role"]] + 0.3) - (10.0 if y["role"] == "GK" else 0.0)
			return ex > ey)
		var ids := []
		for o in list:
			ids.append(o["pid"])
		takers.append(ids)
	var score := [0, 0]
	var kicks := [0, 0]
	while true:
		for side in 2:
			var s: Team = sides[side]
			var other: Team = sides[1 - side]
			var list: Array = takers[side]
			var ok := false
			var pid := -1
			if not list.is_empty():
				pid = list[kicks[side] % list.size()]
				var p := clampf(0.75 + 0.05 * (_eff(pid, _role(s, pid)) - other.gk), 0.55, 0.92)
				ok = rng.randf() < p
			kicks[side] += 1
			if ok:
				score[side] += 1
			shootout.append({"team": side, "pid": pid, "name": _name(pid), "scored": ok})
			if kicks[0] <= 5 and kicks[1] <= 5:
				if score[0] + (5 - kicks[0]) < score[1] or score[1] + (5 - kicks[1]) < score[0]:
					return score
		if kicks[0] >= 5 and score[0] != score[1]:
			return score
	return score


# --- report ------------------------------------------------------------------

func _build_report(end_min: int, went_et: bool, pens: Array, opts: Dictionary) -> Dictionary:
	# Ratings are judged against the standard of this match, not the global scale.
	var level := 0.0
	var n := 0
	for s in sides:
		for pid in s.order:
			if s.lines[pid]["started"]:
				level += _eff(pid, s.lines[pid]["role"])
				n += 1
	level /= maxi(n, 1)
	var lines := [[], []]
	for s in sides:
		var other: Team = sides[1 - s.idx]
		var gd: int = s.goals - other.goals
		for pid in s.order:
			var l: Dictionary = s.lines[pid]
			var on_t: int = l["on_t"]
			var off_t: int = l["off_t"] if l["off_t"] >= 0 else 1000000
			var conc := 0
			for ct in s.conceded_t:
				if ct > on_t and ct <= off_t:
					conc += 1
			l["conc"] = conc
			var off_min: int = l["off_min"] if l["off_min"] >= 0 else end_min
			l["minutes"] = maxi(off_min - int(l["on_min"]), 1)
			var role: String = l["role"]
			l["gkdef"] = role == "GK" or Positions.is_def(role)
			l["cs"] = l["gkdef"] and conc == 0 and l["minutes"] >= 60
			l["rating"] = RatingCalculator.rate(l, gd, _eff(pid, role) - level + RatingCalculator.PAR, rng)
			if l["minutes"] >= 60 and (l["inj"] as Dictionary).is_empty() and rng.randf() < KNOCK_AFTER_MATCH:
				l["knock"] = maxi(int(l["knock"]), rng.randi_range(2, 6))
			lines[s.idx].append(l)
	var motm: Dictionary = {}
	for side_lines in lines:
		for l in side_lines:
			if motm.is_empty() or l["rating"] > motm["rating"]:
				motm = l
	if not motm.is_empty():
		motm["motm"] = true

	var stats := []
	var total_poss: int = sides[0].st["poss"] + sides[1].st["poss"]
	for s in sides:
		var st: Dictionary = s.st.duplicate()
		st["poss"] = roundi(100.0 * s.st["poss"] / maxi(total_poss, 1))
		stats.append(st)
	stats[1]["poss"] = 100 - stats[0]["poss"]

	var home: Club = sides[0].club
	var away: Club = sides[1].club
	var comp: Competition = career.comps[fx.comp_id]
	var gate_n := attendance(home, away, opts, rng, comp.kind)
	return {
		"fixture_id": fx.id, "comp_id": fx.comp_id, "comp_name": comp.name, "round_label": fx.label,
		"date": fx.date, "home": home.id, "away": away.id, "home_name": home.name, "away_name": away.name,
		"agg": [sides[0].goals + int(opts["agg"][0]), sides[1].goals + int(opts["agg"][1])] if opts.has("agg") else [],
		"venue": opts.get("venue", home.stadium), "neutral": opts.get("neutral", false),
		"attendance": gate_n,
		"hg": sides[0].goals, "ag": sides[1].goals, "et": went_et, "pens": pens, "shootout": shootout,
		"formations": [sides[0].formation, sides[1].formation],
		"stats": stats, "events": events, "lines": lines, "injuries": injuries, "bans": bans,
	}
