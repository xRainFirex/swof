class_name PlayerSeasonStats
extends RefCounted
## Per-player counters, kept as plain Arrays in a fixed order (index with the
## constants below) - a Dictionary per row cost about three times the memory,
## and with 35,000 players a season's stats came to over 100 MB.
##
## A stats row (Player.stats, keyed by competition id), STAT_KEYS order:
##   st/sb  starts / sub appearances     g/og  goals / own goals     a  assists
##   y/r    yellow / red cards           cs/gc clean sheets / goals conceded (GK + DEF)
##   rn/rs  match rating count / sum      mm    man of the match awards
##   mi/mn  minutes played / appearances with minutes counted (saves from
##          before minutes were counted have appearances without them)
## A history row (Player.history, a season at a time), ROW_KEYS order: season
## (0 = before the game / EARLIER), club, then totals across every
## competition; ap = appearances.
## Saves use the same orders (pack / unpack), with the rating sum in tenths
## and trailing zeros left off. Older saves have dictionaries; both load.

const STAT_KEYS := ["st", "sb", "g", "og", "a", "y", "r", "cs", "gc", "rn", "mm", "mi", "mn", "rs"]
const ST := 0
const SB := 1
const G := 2
const OG := 3
const A := 4
const Y := 5
const R := 6
const CS := 7
const GC := 8
const RN := 9
const MM := 10
const MI := 11
const MN := 12
const RS := 13

const ROW_KEYS := ["s", "c", "ap", "g", "a", "cs", "y", "r", "rn", "mm", "mi", "mn", "rs"]
const H_S := 0
const H_C := 1
const H_AP := 2
const H_G := 3
const H_A := 4
const H_CS := 5
const H_Y := 6
const H_R := 7
const H_RN := 8
const H_MM := 9
const H_MI := 10
const H_MN := 11
const H_RS := 12


static func blank() -> Array:
	return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.0]


static func apps(s: Array) -> int:
	return s[ST] + s[SB]


static func avg_rating(s: Array) -> float:
	return float(s[RS]) / s[RN] if s[RN] > 0 else 0.0


static func history_row(season: int, club_id: String) -> Array:
	return [season, club_id, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.0]


## Current-season stats (comp -> stats) folded into one history row.
## `skip`: competition ids to leave out (ManagementRecord: internationals).
static func season_row(p: Player, season: int, skip: Dictionary = {}) -> Array:
	var h := history_row(season, p.club_id)
	for comp_id in p.stats:
		if skip.has(comp_id):
			continue
		var s: Array = p.stats[comp_id]
		h[H_AP] += apps(s)
		h[H_G] += s[G]
		h[H_A] += s[A]
		h[H_CS] += s[CS]
		h[H_Y] += s[Y]
		h[H_R] += s[R]
		h[H_RN] += s[RN]
		h[H_MM] += s[MM]
		h[H_MI] += s[MI]
		h[H_MN] += s[MN]
		h[H_RS] += s[RS]
	return h


## a + b, counter by counter (season and club from a).
static func add_rows(a: Array, b: Array) -> Array:
	var out := a.duplicate()
	for i in range(H_AP, ROW_KEYS.size()):
		out[i] = a[i] + b[i]
	return out


## Keep the last `keep` season rows; older ones are folded into the season-0
## ("EARLIER") row at the front. Keeps long careers' saves from growing
## without limit.
static func compact(history: Array, keep: int) -> void:
	var seasons := history.filter(func(h): return h[H_S] > 0)
	if seasons.size() <= keep:
		return
	var earlier: Array = []
	for h in history:
		if h[H_S] == 0:
			earlier = h
	if earlier.is_empty():
		earlier = history_row(0, "")
		history.push_front(earlier)
	seasons.sort_custom(func(a, b): return a[H_S] < b[H_S])
	for h in seasons.slice(0, seasons.size() - keep):
		for i in range(H_AP, ROW_KEYS.size()):
			earlier[i] += h[i]
		history.erase(h)


static func row_avg(h: Array) -> float:
	return float(h[H_RS]) / h[H_RN] if h[H_RN] > 0 else 0.0


# --- saves -------------------------------------------------------------------------------

static func pack(s: Array) -> Array:
	return _pack(s, RS)


static func pack_row(h: Array) -> Array:
	return _pack(h, H_RS)


## The row with the rating sum in tenths and trailing zeros dropped.
static func _pack(row: Array, rs: int) -> Array:
	var out := row.duplicate()
	out[rs] = roundi(float(row[rs]) * 10.0)
	while not out.is_empty() and (out.back() is int or out.back() is float) and out.back() == 0:
		out.pop_back()
	return out


## A saved stats row (packed array, or a dictionary from an older save).
static func from_dict(v: Variant) -> Array:
	return _unpack(v, STAT_KEYS, blank(), RS)


static func history_from_dict(v: Variant) -> Array:
	return _unpack(v, ROW_KEYS, history_row(0, ""), H_RS)


static func _unpack(v: Variant, keys: Array, row: Array, rs: int) -> Array:
	if v is Dictionary:
		for i in keys.size():
			if v.has(keys[i]):
				row[i] = v[keys[i]]
		row[rs] = float(row[rs])
	else:
		for i in mini(v.size(), keys.size()):
			row[i] = v[i]
		row[rs] = float(row[rs]) / 10.0
	for i in keys.size():
		if i != rs and row[i] is float:
			row[i] = int(row[i])
	return row
