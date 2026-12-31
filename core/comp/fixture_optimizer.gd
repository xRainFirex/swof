class_name FixtureOptimizer
extends RefCounted
## League season layout with no club playing more than MAX_RUN consecutive
## home or away games, built directly rather than searched for.
##
## A season is a single round robin S laid out as S, mirror(S), S[, mirror(S)]:
##   * Lower leagues: S ¬S S ¬S -> 2 home + 2 away against every opponent.
##   * Premiership:   S ¬S S    -> 16 or 17 home games, before the split.
## Meetings of the same pair are always a full round robin apart.
##
## S is the canonical circle-method schedule (fixed club alternates home/away;
## pair k in each round is oriented by the parity of k). In it every club's
## home/away pattern alternates with at most one break. Rotating its rounds by
## an odd offset of 3 or more keeps every break away from the ends of S, so the
## joins S->¬S->S never create a third game in a row either (verified in tests
## for every offset used). Variety comes from shuffling which club takes which
## slot, the offset, running the order backwards and swapping every venue;
## none of those can introduce a run.

const MAX_RUN := 2
const AWAY_W := 10
const HOME_W := 6
## Penalty for the same pair meeting 1 or 2 matchdays apart (Premiership split).
const REMATCH_W := [0, 8, 4]


static func season(ids: Array, blocks: int, rng: RandomNumberGenerator) -> Array:
	var clubs := RoundRobin.shuffled(ids, rng)
	var n := clubs.size()
	var shifts := []
	for s in range(3, n - 1, 2):
		shifts.append(s)
	if shifts.is_empty():
		# Tiny groups (a split league's bottom four): any rotation will do.
		shifts.append(1 if n > 2 else 0)
	var shift: int = shifts[rng.randi() % shifts.size()]
	var s_rounds := canonical(n)
	s_rounds = s_rounds.slice(shift) + s_rounds.slice(0, shift)
	if rng.randf() < 0.5:
		s_rounds.reverse()
	var swap_all := rng.randf() < 0.5
	var out := []
	for bl in blocks:
		var mirrored := (bl % 2 == 1) != swap_all
		for r in s_rounds:
			var rr := []
			for p in r:
				var h: String = clubs[p[1] if mirrored else p[0]]
				var a: String = clubs[p[0] if mirrored else p[1]]
				rr.append([h, a])
			out.append(rr)
	return out


## Canonical single round robin on club indices 0..n-1 (n even).
static func canonical(n: int) -> Array:
	var rounds := []
	var m := n - 1
	for r in m:
		var round := []
		round.append([m, r] if r % 2 == 0 else [r, m])
		for k in range(1, n / 2):
			var a := (r + k) % m
			var b := posmod(r - k, m)
			round.append([a, b] if k % 2 == 1 else [b, a])
		rounds.append(round)
	return rounds


# --- helpers shared with the Premiership split and tests ------------------------

static func _key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


static func _run_at(q: PackedByteArray, i: int) -> bool:
	for j in range(1, MAX_RUN + 1):
		if q[i + j] != q[i]:
			return false
	return true


static func _team_cost_window(q: PackedByteArray, lo: int, hi: int) -> int:
	var c := 0
	for i in range(maxi(lo, 0), mini(hi, q.size() - MAX_RUN - 1) + 1):
		if _run_at(q, i):
			c += HOME_W if q[i] == 1 else AWAY_W
	return c
