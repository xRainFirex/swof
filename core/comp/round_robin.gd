class_name RoundRobin
extends RefCounted
## Fixture pairing helpers. A "round" is an Array of [home_id, away_id] pairs.


## Circle-method single round robin with home/away balanced so every club's
## home count is within one of every other's. `ids` must have an even size.
static func single(ids: Array, rng: RandomNumberGenerator) -> Array:
	var arr := ids.duplicate()
	_shuffle(arr, rng)
	var n := arr.size()
	var rounds := []
	for r in n - 1:
		var round := []
		for i in n / 2:
			var a = arr[i]
			var b = arr[n - 1 - i]
			if (r + i) % 2 == 0:
				round.append([a, b])
			else:
				round.append([b, a])
		rounds.append(round)
		arr.insert(1, arr.pop_back())
	var targets := {}
	for id in ids:
		targets[id] = (n - 1) / 2.0
	balance(rounds, targets)
	return rounds


## Same pairings with home and away swapped.
static func mirror(rounds: Array) -> Array:
	var out := []
	for r in rounds:
		var nr := []
		for p in r:
			nr.append([p[1], p[0]])
		out.append(nr)
	return out


static func copy(rounds: Array) -> Array:
	return rounds.duplicate(true)


static func home_counts(rounds: Array) -> Dictionary:
	var c := {}
	for r in rounds:
		for p in r:
			c[p[0]] = c.get(p[0], 0) + 1
			if not c.has(p[1]):
				c[p[1]] = 0
	return c


## Re-orients pairs so each club's home count moves as close as possible to its
## target. `targets` maps club -> desired home games within `rounds`.
## Each step flips a directed path u -> ... -> v (u hosting the next club), which
## moves one home game from u to v and leaves everyone in between unchanged.
static func balance(rounds: Array, targets: Dictionary) -> void:
	var pairs := []
	for r in rounds:
		for p in r:
			pairs.append(p)
	for _iter in 1000:
		var counts := {}
		for t in targets:
			counts[t] = 0
		for p in pairs:
			counts[p[0]] += 1
		var teams: Array = targets.keys()
		teams.sort_custom(func(x, y): return counts[x] - targets[x] > counts[y] - targets[y])
		var improved := false
		for u in teams:
			var eu: float = counts[u] - targets[u]
			if eu <= 0.0:
				break
			for vi in range(teams.size() - 1, -1, -1):
				var v = teams[vi]
				var ev: float = counts[v] - targets[v]
				if ev >= 0.0:
					break
				if eu - ev <= 1.0:
					continue
				var path := _path(pairs, u, v)
				if not path.is_empty():
					for p in path:
						var tmp = p[0]
						p[0] = p[1]
						p[1] = tmp
					improved = true
					break
			if improved:
				break
		if not improved:
			return


## BFS along "hosts" edges from u to v. Returns the pair arrays on the path.
static func _path(pairs: Array, u, v) -> Array:
	var prev := {u: null}
	var queue := [u]
	while not queue.is_empty():
		var x = queue.pop_front()
		if x == v:
			break
		for p in pairs:
			if p[0] == x and not prev.has(p[1]):
				prev[p[1]] = p
				queue.append(p[1])
	if not prev.has(v):
		return []
	var path := []
	var node = v
	while node != u:
		var p = prev[node]
		path.append(p)
		node = p[0]
	return path


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func shuffled(arr: Array, rng: RandomNumberGenerator) -> Array:
	var out := arr.duplicate()
	_shuffle(out, rng)
	return out
