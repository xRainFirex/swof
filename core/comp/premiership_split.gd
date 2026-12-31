class_name PremiershipSplit
extends RefCounted
## After matchday 33 the Premiership splits into a top six and bottom six. Each
## group plays a single round robin (5 games). Home/away is chosen so every club
## finishes as close as possible to 19 home / 19 away: a club on 16 pre-split
## home games gets 3 more, a club on 17 gets 2. When a group's pre-split home
## totals make an exact 19/19 impossible (each group only has 15 home games to
## hand out), the balancer minimises the total deviation instead. Among equally
## balanced options it picks the round order with no 3-in-a-row home/away runs
## (counting matchdays 32-33) and no immediate rematches.


const ATTEMPTS := 40
## All orderings of the five post-split rounds.
const PERMS := [
	[0, 1, 2, 3, 4],
	[0, 1, 2, 4, 3],
	[0, 1, 3, 2, 4],
	[0, 1, 3, 4, 2],
	[0, 1, 4, 2, 3],
	[0, 1, 4, 3, 2],
	[0, 2, 1, 3, 4],
	[0, 2, 1, 4, 3],
	[0, 2, 3, 1, 4],
	[0, 2, 3, 4, 1],
	[0, 2, 4, 1, 3],
	[0, 2, 4, 3, 1],
	[0, 3, 1, 2, 4],
	[0, 3, 1, 4, 2],
	[0, 3, 2, 1, 4],
	[0, 3, 2, 4, 1],
	[0, 3, 4, 1, 2],
	[0, 3, 4, 2, 1],
	[0, 4, 1, 2, 3],
	[0, 4, 1, 3, 2],
	[0, 4, 2, 1, 3],
	[0, 4, 2, 3, 1],
	[0, 4, 3, 1, 2],
	[0, 4, 3, 2, 1],
	[1, 0, 2, 3, 4],
	[1, 0, 2, 4, 3],
	[1, 0, 3, 2, 4],
	[1, 0, 3, 4, 2],
	[1, 0, 4, 2, 3],
	[1, 0, 4, 3, 2],
	[1, 2, 0, 3, 4],
	[1, 2, 0, 4, 3],
	[1, 2, 3, 0, 4],
	[1, 2, 3, 4, 0],
	[1, 2, 4, 0, 3],
	[1, 2, 4, 3, 0],
	[1, 3, 0, 2, 4],
	[1, 3, 0, 4, 2],
	[1, 3, 2, 0, 4],
	[1, 3, 2, 4, 0],
	[1, 3, 4, 0, 2],
	[1, 3, 4, 2, 0],
	[1, 4, 0, 2, 3],
	[1, 4, 0, 3, 2],
	[1, 4, 2, 0, 3],
	[1, 4, 2, 3, 0],
	[1, 4, 3, 0, 2],
	[1, 4, 3, 2, 0],
	[2, 0, 1, 3, 4],
	[2, 0, 1, 4, 3],
	[2, 0, 3, 1, 4],
	[2, 0, 3, 4, 1],
	[2, 0, 4, 1, 3],
	[2, 0, 4, 3, 1],
	[2, 1, 0, 3, 4],
	[2, 1, 0, 4, 3],
	[2, 1, 3, 0, 4],
	[2, 1, 3, 4, 0],
	[2, 1, 4, 0, 3],
	[2, 1, 4, 3, 0],
	[2, 3, 0, 1, 4],
	[2, 3, 0, 4, 1],
	[2, 3, 1, 0, 4],
	[2, 3, 1, 4, 0],
	[2, 3, 4, 0, 1],
	[2, 3, 4, 1, 0],
	[2, 4, 0, 1, 3],
	[2, 4, 0, 3, 1],
	[2, 4, 1, 0, 3],
	[2, 4, 1, 3, 0],
	[2, 4, 3, 0, 1],
	[2, 4, 3, 1, 0],
	[3, 0, 1, 2, 4],
	[3, 0, 1, 4, 2],
	[3, 0, 2, 1, 4],
	[3, 0, 2, 4, 1],
	[3, 0, 4, 1, 2],
	[3, 0, 4, 2, 1],
	[3, 1, 0, 2, 4],
	[3, 1, 0, 4, 2],
	[3, 1, 2, 0, 4],
	[3, 1, 2, 4, 0],
	[3, 1, 4, 0, 2],
	[3, 1, 4, 2, 0],
	[3, 2, 0, 1, 4],
	[3, 2, 0, 4, 1],
	[3, 2, 1, 0, 4],
	[3, 2, 1, 4, 0],
	[3, 2, 4, 0, 1],
	[3, 2, 4, 1, 0],
	[3, 4, 0, 1, 2],
	[3, 4, 0, 2, 1],
	[3, 4, 1, 0, 2],
	[3, 4, 1, 2, 0],
	[3, 4, 2, 0, 1],
	[3, 4, 2, 1, 0],
	[4, 0, 1, 2, 3],
	[4, 0, 1, 3, 2],
	[4, 0, 2, 1, 3],
	[4, 0, 2, 3, 1],
	[4, 0, 3, 1, 2],
	[4, 0, 3, 2, 1],
	[4, 1, 0, 2, 3],
	[4, 1, 0, 3, 2],
	[4, 1, 2, 0, 3],
	[4, 1, 2, 3, 0],
	[4, 1, 3, 0, 2],
	[4, 1, 3, 2, 0],
	[4, 2, 0, 1, 3],
	[4, 2, 0, 3, 1],
	[4, 2, 1, 0, 3],
	[4, 2, 1, 3, 0],
	[4, 2, 3, 0, 1],
	[4, 2, 3, 1, 0],
	[4, 3, 0, 1, 2],
	[4, 3, 0, 2, 1],
	[4, 3, 1, 0, 2],
	[4, 3, 1, 2, 0],
	[4, 3, 2, 0, 1],
	[4, 3, 2, 1, 0],
]


static func ready_to_split(career: CareerState, comp: Competition) -> bool:
	if comp.split_round <= 0 or comp.split_done:
		return false
	for f in career.comp_fixtures(comp.id):
		if f.round <= comp.split_round and not f.played:
			return false
	return true


static func generate(career: CareerState, comp: Competition) -> void:
	var table := LeagueTable.build(career, comp)
	var top := []
	var bottom := []
	for i in table.size():
		if i < 6:
			top.append(table[i]["club"])
		else:
			bottom.append(table[i]["club"])
	comp.groups = [top, bottom]
	comp.split_done = true

	var fixtures := career.comp_fixtures(comp.id)
	var homes := {}
	var hosted := {}   # "A|B" -> times A hosted B
	var last_date := 0
	for f in fixtures:
		homes[f.home] = homes.get(f.home, 0) + 1
		var k: String = f.home + "|" + f.away
		hosted[k] = hosted.get(k, 0) + 1
		last_date = maxi(last_date, f.date)

	# Each club's home/away in the last two pre-split rounds, and when it last met each opponent.
	var recent := {}
	var met := {}
	for f in fixtures:
		if f.round > comp.split_round - FixtureOptimizer.MAX_RUN:
			for id in [f.home, f.away]:
				if not recent.has(id):
					recent[id] = {}
				recent[id][f.round] = 1 if f.home == id else 0
		if f.round > comp.split_round - FixtureOptimizer.REMATCH_W.size():
			met[FixtureOptimizer._key(f.home, f.away)] = f.round

	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, "split"])
	var target_total := SeasonScheduler.PREM_ROUNDS / 2
	var group_rounds := []
	for g in comp.groups:
		var best: Array = []
		var best_score := Vector2i(1 << 30, 1 << 30)
		for attempt in ATTEMPTS:
			var rounds := _pairings(RoundRobin.shuffled(g, rng) if attempt > 0 else g)
			_orient(rounds, hosted, homes, rng, 0.0 if attempt == 0 else 0.3)
			var targets := {}
			for id in g:
				targets[id] = float(target_total - homes.get(id, 0))
			RoundRobin.balance(rounds, targets)
			var dev := 0
			var added := RoundRobin.home_counts(rounds)
			for id in g:
				dev += absi(homes.get(id, 0) + added.get(id, 0) - target_total)
			for perm in PERMS:
				var ordered := []
				for i in perm:
					ordered.append(rounds[i])
				var score := Vector2i(dev, _order_cost(ordered, recent, met, comp.split_round))
				if score.x < best_score.x or (score.x == best_score.x and score.y < best_score.y):
					best_score = score
					best = ordered
		group_rounds.append(best)
	for r in 5:
		var round_no := comp.split_round + r + 1
		var day := last_date + 7 * (r + 1)
		for gr in group_rounds:
			for p in gr[r]:
				career.add_fixture(comp, round_no, "MATCHDAY %d" % round_no, day, p[0], p[1])


## Initial orientation: whoever has hosted this opponent less this season hosts,
## then whoever has fewer home games; `noise` randomises some choices so
## repeated attempts explore different balanced solutions.
static func _orient(rounds: Array, hosted: Dictionary, homes: Dictionary, rng: RandomNumberGenerator, noise: float) -> void:
	for r in rounds:
		for p in r:
			var ab: int = hosted.get(p[0] + "|" + p[1], 0)
			var ba: int = hosted.get(p[1] + "|" + p[0], 0)
			var swap := false
			if ab != ba:
				swap = ab > ba
			elif homes.get(p[0], 0) != homes.get(p[1], 0):
				swap = homes.get(p[0], 0) > homes.get(p[1], 0)
			else:
				swap = rng.randf() < 0.5
			if rng.randf() < noise:
				swap = not swap
			if swap:
				var tmp = p[0]
				p[0] = p[1]
				p[1] = tmp


## Run and quick-rematch penalties for the post-split order, including the join
## with the last pre-split rounds.
static func _order_cost(ordered: Array, recent: Dictionary, met: Dictionary, split_round: int) -> int:
	var seqs := {}
	for id in recent:
		var q := PackedByteArray()
		var rs: Array = recent[id].keys()
		rs.sort()
		for r in rs:
			q.append(recent[id][r])
		seqs[id] = q
	var c := 0
	for r in ordered.size():
		for p in ordered[r]:
			seqs[p[0]].append(1)
			seqs[p[1]].append(0)
			var k := FixtureOptimizer._key(p[0], p[1])
			if met.has(k):
				var d: int = split_round + r + 1 - met[k]
				if d < FixtureOptimizer.REMATCH_W.size():
					c += FixtureOptimizer.REMATCH_W[d]
	for id in seqs:
		var q: PackedByteArray = seqs[id]
		c += FixtureOptimizer._team_cost_window(q, 0, q.size())
	return c


## Unoriented circle-method pairings for 6 clubs (5 rounds).
static func _pairings(ids: Array) -> Array:
	var arr := ids.duplicate()
	var n := arr.size()
	var rounds := []
	for r in n - 1:
		var round := []
		for i in n / 2:
			round.append([arr[i], arr[n - 1 - i]])
		rounds.append(round)
		arr.insert(1, arr.pop_back())
	return rounds
