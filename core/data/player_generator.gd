class_name PlayerGenerator
extends RefCounted
## Seeded squad generator. Club identities are real; players are fictional.
## A real-data importer can later fill the same Player fields instead.
##
## Ratings are one global scale, 0.5 to 5.0 in 0.1 steps: a club's average
## follows its reputation (Madrid White ~4.3, Glasgow Green ~3.3, League Two ~1.3).

## 24 fixed squad roles (always three goalkeepers); one random outfielder makes 25.
const TEMPLATE := [
	"GK", "GK", "GK", "RB", "RB", "LB", "LB", "CB", "CB", "CB", "CB", "CB",
	"CM", "CM", "CM", "CM", "AMC", "RM", "LM", "RW", "LW", "ST", "ST", "ST",
]
const SQUAD_SIZE := 25
## Weekly wage: WAGE_TOP for a 5.0 player in a league with wage factor 1
## (the English Division 1), divided by WAGE_STEP per star below that, times the
## league's wage factor and a club-size factor (big clubs pay more for the
## same player). Under-21s earn 40% less, 21-23s 15% less.
const WAGE_TOP := 350000.0
const WAGE_STEP := 5.1
const WAGE_CAP := 1000000
## However rich the club, nobody earns more than this many times the going rate:
## WAGE_TOP's scale times the league's *value* factor, so pay keeps in step with
## what players are worth there. Without it a long career's success (reputation,
## country ranking and income all multiply) had a £14M right back on £209K a week.
static var WAGE_OVER := 1.7
## Club-size factor: e^(WAGE_REP * (rep - 80)), clamped.
const WAGE_REP := 0.035
const WAGE_REP_MIN := 0.5
const WAGE_REP_MAX := 2.2
## Transfer value: VALUE_TOP at 5.0, falling away faster at lower ratings.
const VALUE_TOP := 100000000.0
const MIN_RATING := 0.5
const MAX_RATING := 5.0
## Generated ratings above this are compressed (see new_player).
const SOFT_CAP := 4.4
## Potential above POT_CAP keeps only this share of the excess.
const POT_CAP := 4.3
const POT_SQUEEZE := 0.15
const MIN_KEEPERS := 3
const EXTRA := ["RB", "LB", "CB", "CM", "AMC", "ST", "RW", "LW", "RM", "LM"]

## How many of each position count as "first choice" (rated a little higher).
const FIRST_CHOICE := {"GK": 1, "RB": 1, "LB": 1, "CB": 2, "CM": 2, "AMC": 1, "RM": 1, "LM": 1, "RW": 1, "LW": 1, "ST": 2}

## Traditional shirt numbers for first-choice players.
const NUMBERS := {"GK": [1], "RB": [2], "LB": [3], "CB": [4, 5], "CM": [8, 6], "AMC": [10], "RM": [7], "RW": [7], "LM": [11], "LW": [11], "ST": [9, 10]}


const FIXED_PATH := "res://data/world/fixed_players.json"


static func populate(career: CareerState, rng: RandomNumberGenerator) -> void:
	for club in career.clubs.values():
		if not club.bg:
			make_squad(career, club, rng)
	add_fixed(career)
	add_pack_players(career)


## Players from installed Packs, written over generated ones when a career
## starts. Each takes the weakest unclaimed player in his position (or, with
## none left there, the weakest unclaimed outfielder, so a squad never loses a
## keeper) and keeps that player's shirt, age, rating and nationality unless
## the pack gives them. fixed_players are never replaced.
static func add_pack_players(career: CareerState) -> void:
	var fixed := {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(FIXED_PATH))
	if typeof(data) == TYPE_DICTIONARY:
		for club_id in data:
			if typeof(data[club_id]) == TYPE_ARRAY:
				for d in data[club_id]:
					fixed[d["first"] + " " + d["last"]] = true
	var squads := Packs.players()
	for club_id in squads:
		var club := career.club(club_id)
		if club == null:
			continue
		var taken := {}
		for d in squads[club_id]:
			var slot := _pack_slot(career, club, d["pos"], taken, fixed)
			if slot == null:
				continue
			taken[slot.id] = true
			slot.first_name = d.get("first", "")
			slot.last_name = d["last"]
			slot.position = d["pos"]
			slot.nationality = d.get("nat", slot.nationality)
			slot.rating = float(d.get("rating", slot.rating))
			if d.has("age") and int(d["age"]) != slot.age:
				slot.age = int(d["age"])
				slot.history = [] if slot.age <= 18 else [prior_career(slot, RandomNumberGenerator.new())]
			if d.has("shirt"):
				_take_shirt(career, club, slot, int(d["shirt"]))
			var prng := RandomNumberGenerator.new()
			prng.seed = hash([club_id, d["last"], d.get("first", ""), "potential"])
			roll_potential(slot, prng)
			reprice(slot, club)


static func _pack_slot(career: CareerState, club: Club, pos: String, taken: Dictionary, fixed: Dictionary) -> Player:
	var best: Player = null
	var fallback: Player = null
	for pid in club.player_ids:
		var p: Player = career.players[pid]
		if taken.has(p.id) or fixed.has(p.first_name + " " + p.last_name):
			continue
		if p.position == pos:
			if best == null or p.rating < best.rating:
				best = p
		elif p.position != "GK" and (fallback == null or p.rating < fallback.rating):
			fallback = p
	return best if best != null else fallback


## Gives `p` shirt `no`, swapping with whoever at the club wore it.
static func _take_shirt(career: CareerState, club: Club, p: Player, no: int) -> void:
	for pid in club.player_ids:
		var other: Player = career.players[pid]
		if other != p and other.shirt == no:
			other.shirt = p.shirt
	p.shirt = no


## Hard-coded real players (data/world/fixed_players.json): each replaces the
## weakest generated player in his position at his club, keeping the shirt.
## Runs for new careers and on every load (skipping anyone already in the
## game, wherever he plays now), so older saves pick them up too.
static func add_fixed(career: CareerState) -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(FIXED_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var names := {}
	for club_id in data:
		if typeof(data[club_id]) == TYPE_ARRAY:
			for d in data[club_id]:
				names[d["first"] + " " + d["last"]] = true
	for club_id in data:
		var club := career.club(club_id)
		if club == null or typeof(data[club_id]) != TYPE_ARRAY:
			continue
		for d in data[club_id]:
			# Already in the game (an older save loaded again, or a transfer)?
			var there := false
			for p in career.players.values():
				if p.first_name == d["first"] and p.last_name == d["last"] and p.nationality == d["nat"]:
					there = true
					break
			if there:
				continue
			var slot: Player = null
			for pid in club.player_ids:
				var p: Player = career.players[pid]
				if p.position == d["pos"] and not names.has(p.first_name + " " + p.last_name) and (slot == null or p.rating < slot.rating):
					slot = p
			if slot == null:
				continue
			slot.first_name = d["first"]
			slot.last_name = d["last"]
			slot.nationality = d["nat"]
			slot.rating = float(d["rating"])
			slot.age = int(d["age"])
			slot.history = [] if slot.age <= 18 else [prior_career(slot, RandomNumberGenerator.new())]
			# Mid-season in an older save: he doesn't inherit the old player's stats.
			slot.stats = {}
			var prng := RandomNumberGenerator.new()
			prng.seed = hash([d["first"], d["last"], "potential"])
			roll_potential(slot, prng)
			reprice(slot, club)


static func mean_rating(reputation: int) -> float:
	return 0.6 + reputation * 0.037


## The best South American and Asian clubs are as famous and well supported
## as their reputation says, but a step below Europe's elite on the pitch:
## their squads sit CONF_DROP stars lower, in full from CONF_DROP_FULL
## reputation and tapering to nothing at CONF_DROP_FROM (smaller clubs are
## as before). Keeps the Intercontinental Cup a European cup more often than
## not, as in real life.
const CONF_DROP := {"CONMEBOL": 0.2, "AFC": 0.2}
const CONF_DROP_FROM := 60
const CONF_DROP_FULL := 72


## The usual player level at this club (mean_rating with CONF_DROP).
static func club_mean(club: Club) -> float:
	if club.level >= 0.0:
		return club.level
	var m := mean_rating(club.reputation)
	var drop: float = CONF_DROP.get(World.country(club.country).get("conf", World.UEFA), 0.0)
	if drop > 0.0:
		m -= drop * clampf(float(club.reputation - CONF_DROP_FROM) / (CONF_DROP_FULL - CONF_DROP_FROM), 0.0, 1.0)
	return m


static func make_squad(career: CareerState, club: Club, rng: RandomNumberGenerator) -> void:
	var mean := club_mean(club)
	var positions: Array = TEMPLATE.duplicate()
	positions.append(EXTRA[rng.randi() % EXTRA.size()])
	var seen := {}
	var names := {}
	var squad := []
	for pos in positions:
		var n: int = seen.get(pos, 0)
		seen[pos] = n + 1
		var first_choice: bool = n < FIRST_CHOICE.get(pos, 1)
		var p := new_player(career, club, pos, mean + (0.25 if first_choice else -0.3), clampi(roundi(rng.randfn(26.0, 4.2)), 17, 37), rng, names)
		p.set_meta("first_choice", first_choice)
		squad.append(p)
	_assign_numbers(squad)
	for p in squad:
		p.remove_meta("first_choice")
		career.players[p.id] = p
		club.player_ids.append(p.id)


static func new_player(career: CareerState, club: Club, pos: String, mean: float, age: int, rng: RandomNumberGenerator, names: Dictionary) -> Player:
	var p := Player.new()
	p.id = career.next_player_id
	career.next_player_id += 1
	p.club_id = club.id
	p.position = pos
	var r := rng.randfn(mean, 0.35)
	if r > SOFT_CAP:
		# Squeeze the very top so a true 5.0 is rare even at the biggest clubs.
		r = SOFT_CAP + (r - SOFT_CAP) * 0.6
	p.rating = clampf(snappedf(r, 0.1), MIN_RATING, MAX_RATING)
	p.age = age
	roll_potential(p, rng)
	_name(p, club, rng, names)
	reprice(p, club)
	if age > 18:
		p.history.append(prior_career(p, rng))
	return p


## Hidden potential: how far above his rating a player can still grow. The
## younger he is, the more room on average: (25 - age) x 0.22 stars, give or
## take 0.55 (17: about +1.8, 21: +0.9, 24: +0.2), never below his rating or
## above 5.0. From 25 there's next to none.
static func roll_potential(p: Player, rng: RandomNumberGenerator) -> void:
	var room := 0.0
	if p.age < 25:
		room = maxf(0.0, rng.randfn((25 - p.age) * 0.22, 0.55))
		# Less room the nearer the top he already is (a 4.2 has under half).
		room *= clampf((MAX_RATING - p.rating) / 2.0, 0.2, 1.0)
	else:
		room = maxf(0.0, rng.randfn(0.0, 0.1))
	var pot := p.rating + room
	if pot > POT_CAP:
		# Squeezed hard near the top: real 5-star talents are rare.
		pot = POT_CAP + (pot - POT_CAP) * POT_SQUEEZE
	# Rounded down, so the squeeze can't round anyone up into the next half-star.
	p.potential = clampf(maxf(p.rating, floorf(pot * 10.0 + 0.001) / 10.0), p.rating, MAX_RATING)


## Older saves: give every player a potential (seeded per player, so the same
## save always gets the same ones).
static func ensure_potential(career: CareerState) -> void:
	for p in career.players.values():
		if p.potential < 0.0:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([career.seed, p.id, "potential"])
			roll_potential(p, rng)


## `wage_rating`: the rating the wage is set by, if not his own (the Jon Hare
## easter egg's legends keep the wages of the players they were).
static func reprice(p: Player, club: Club, wage_rating: float = -1.0) -> void:
	p.value = value_for(p.rating, p.age, club)
	p.wage = wage_for(p.rating if wage_rating < 0.0 else wage_rating, p.age, club)


## The squad a formation wants: two of every outfield role in it (so cover for
## each starter) and MIN_KEEPERS goalkeepers. Roles it doesn't use want none.
static func squad_shape(formation: String) -> Dictionary:
	var want := {"GK": MIN_KEEPERS}
	for role in Formations.roles(formation):
		if role != "GK":
			want[role] = want.get(role, 0) + 2
	return want


## A club's yearly chance of a wonderkid from its youth team: about one in
## ten seasons, so a division of twelve sees one most years.
const WONDERKID_CHANCE := 0.1
## He never starts above this, however good the side he joins.
const WONDERKID_MAX := 4.3


## Once in a while a youngster comes through who can walk into the first team:
## 17 or 18, as good as the club's eleventh-best player or a little better, with
## far more to come (still a talent of the club's own size: a League Two
## wonderkid may make a Premiership player, a giant's may reach 5.0). Joins on
## top of a full squad if need be. Returns him, or null most years.
static func wonderkid(career: CareerState, club: Club) -> Player:
	# His own dice, so the rest of the summer is the same with or without him.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, club.id, "wonderkid"])
	if rng.randf() >= WONDERKID_CHANCE or club.player_ids.size() >= Transfers.MAX_SQUAD:
		return null
	return make_wonderkid(career, club, rng)


static func make_wonderkid(career: CareerState, club: Club, rng: RandomNumberGenerator) -> Player:
	var names := {}
	var shirts := {}
	var ratings := []
	var have := {}
	for p in career.club_players(club.id):
		names[p.last_name] = true
		shirts[p.shirt] = true
		ratings.append(p.rating)
		have[p.position] = have.get(p.position, 0) + 1
	ratings.sort()
	ratings.reverse()
	var level: float = ratings[mini(10, ratings.size() - 1)] if not ratings.is_empty() else club_mean(club)
	# A bought-in galaxy of stars doesn't make the youth team as good.
	level = minf(level, club_mean(club) + 0.8)
	# An outfield role the side plays, the shortest of cover first.
	var roles := Array(Formations.roles(club.selection.formation)).filter(func(r): return r != "GK")
	var pos: String = roles[rng.randi() % roles.size()]
	for r in roles:
		if have.get(r, 0) < have.get(pos, 0) and rng.randf() < 0.5:
			pos = r
	var p := new_player(career, club, pos, level, rng.randi_range(17, 18), rng, names)
	p.rating = clampf(snappedf(level + rng.randf_range(0.0, 0.3), 0.1), MIN_RATING, WONDERKID_MAX)
	# Less room the nearer the top he already is.
	var room := rng.randf_range(1.0, 2.0) * clampf((MAX_RATING - p.rating) / 2.5, 0.2, 1.0)
	p.potential = clampf(snappedf(p.rating + room, 0.1), p.rating, MAX_RATING)
	reprice(p, club)
	var no := 12
	while shirts.has(no):
		no += 1
	p.shirt = no
	career.players[p.id] = p
	club.player_ids.append(p.id)
	return p


## Brings a squad up to SQUAD_SIZE with at least MIN_KEEPERS goalkeepers by
## adding youth players (17-19, a little below the club's usual level) in the
## positions the club's formation is shortest of. Returns the players added.
static func top_up(career: CareerState, club: Club, rng: RandomNumberGenerator) -> Array:
	var have := {}
	var names := {}
	var shirts := {}
	for pid in club.player_ids:
		var p: Player = career.players[pid]
		have[p.position] = have.get(p.position, 0) + 1
		names[p.last_name] = true
		shirts[p.shirt] = true
	var want := squad_shape(club.selection.formation)
	var added := []
	var mean := club_mean(club) - 0.5
	while have.get("GK", 0) < MIN_KEEPERS or club.player_ids.size() < SQUAD_SIZE:
		var pos := "GK"
		if have.get("GK", 0) >= MIN_KEEPERS:
			# Position furthest below its template share.
			var worst := -99.0
			for k in want:
				var gap: float = want[k] - have.get(k, 0) + rng.randf() * 0.5
				if k != "GK" and gap > worst:
					worst = gap
					pos = k
		var p := new_player(career, club, pos, mean, rng.randi_range(17, 19), rng, names)
		var no := 12
		while shirts.has(no):
			no += 1
		p.shirt = no
		shirts[no] = true
		career.players[p.id] = p
		club.player_ids.append(p.id)
		have[pos] = have.get(pos, 0) + 1
		added.append(p)
	return added


## A club's pay for its league, country and size, before its own pay level.
static func _club_rate(club: Club) -> float:
	return float(World.fin(club.league)["wage"]) * Standing.factor(club.country, "wage") \
		* clampf(exp(WAGE_REP * (club.reputation - 80)), WAGE_REP_MIN, WAGE_REP_MAX)


## The pay level at which a club reaches WAGE_OVER times the going rate.
static func top_wage_level(club: Club) -> float:
	return WAGE_OVER * float(World.fin(club.league)["value"]) / maxf(_club_rate(club), 0.001)


static func wage_for(rating: float, age: int, club: Club) -> int:
	var w := WAGE_TOP * pow(WAGE_STEP, rating - MAX_RATING) * _club_rate(club)
	# What the club can afford: its wages follow its income (Finance.review_wages).
	w *= minf(club.wage_level, top_wage_level(club))
	if age < 21:
		w *= 0.6
	elif age < 24:
		w *= 0.85
	w = minf(w, WAGE_CAP)
	if w >= 10000:
		return snappedi(int(w), 500)
	return maxi(10, snappedi(int(w), 100 if w >= 1000 else 10))


static func value_for(rating: float, age: int, club: Club) -> int:
	var d := MAX_RATING - rating
	var v := VALUE_TOP * exp(-1.6 * d - 0.12 * d * d) * float(World.fin(club.league)["value"])
	if age < 24:
		v *= 1.3
	elif age > 33:
		v *= 0.35
	elif age > 31:
		v *= 0.6
	if v >= 1000000.0:
		return snappedi(int(v), 50000)
	return maxi(5000, snappedi(int(v), 5000))


static func _name(p: Player, club: Club, rng: RandomNumberGenerator, used: Dictionary) -> void:
	for _i in 20:
		p.nationality = Nations.pick(club, rng, p.rating)
		var first: Array = Nations.first_names(p.nationality)
		var last: Array = Nations.last_names(p.nationality)
		p.first_name = first[rng.randi() % first.size()]
		p.last_name = last[rng.randi() % last.size()]
		if not used.has(p.last_name):
			break
	used[p.last_name] = true


## Goals / assists per appearance by position, for invented pre-game careers.
const GOAL_RATE := {"GK": 0.0, "CB": 0.04, "RB": 0.03, "LB": 0.03, "CM": 0.08, "AMC": 0.18, "RM": 0.12, "LM": 0.12, "RW": 0.2, "LW": 0.2, "ST": 0.35}
const ASSIST_RATE := {"GK": 0.0, "CB": 0.03, "RB": 0.08, "LB": 0.08, "CM": 0.12, "AMC": 0.2, "RM": 0.15, "LM": 0.15, "RW": 0.18, "LW": 0.18, "ST": 0.12}


## A plausible career record from before the game starts (history row with
## season 0), so lifetime stats mean something from day one.
static func prior_career(p: Player, rng: RandomNumberGenerator) -> Array:
	var seasons := maxi(0, p.age - 18)
	var ap := 0
	for i in seasons:
		ap += rng.randi_range(8, 34)
	var quality := p.rating / 3.0
	var row := PlayerSeasonStats.history_row(0, "")
	row[PlayerSeasonStats.H_AP] = ap
	row[PlayerSeasonStats.H_G] = roundi(ap * GOAL_RATE[p.position] * quality * rng.randf_range(0.7, 1.3))
	row[PlayerSeasonStats.H_A] = roundi(ap * ASSIST_RATE[p.position] * quality * rng.randf_range(0.7, 1.3))
	if p.position == "GK" or Positions.is_def(p.position):
		row[PlayerSeasonStats.H_CS] = roundi(ap * rng.randf_range(0.2, 0.35))
	row[PlayerSeasonStats.H_Y] = roundi(ap * rng.randf_range(0.05, 0.18))
	row[PlayerSeasonStats.H_R] = roundi(ap * rng.randf_range(0.0, 0.01))
	row[PlayerSeasonStats.H_RN] = ap
	row[PlayerSeasonStats.H_RS] = ap * clampf(6.3 + (p.rating - 2.5) * 0.25 + rng.randfn(0.0, 0.15), 5.5, 8.0)
	return row


static func _assign_numbers(squad: Array) -> void:
	var taken := {}
	var pending := []
	for p in squad:
		var assigned := false
		if p.get_meta("first_choice"):
			for n in NUMBERS[p.position]:
				if not taken.has(n):
					p.shirt = n
					taken[n] = true
					assigned = true
					break
		if not assigned:
			pending.append(p)
	var next := 12
	for p in pending:
		while taken.has(next):
			next += 1
		p.shirt = next
		taken[next] = true
