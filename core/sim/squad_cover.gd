class_name SquadCover
extends RefCounted
## Emergency youth call-ups. Whenever a club has fewer than MIN_FIT players
## who can play (or fewer than MIN_FIT_GK keepers), 16-17 year olds are called
## up from the youth team so a full matchday 18 can always be named. Once the
## senior squad can cover the numbers again the youngsters go back, except any
## the manager has picked in his matchday 18; they stay until he drops them.
## A manager left with no senior keeper at all gets one on loan instead
## (_loan_keeper), until he signs one.

const MIN_FIT := 18
const MIN_FIT_GK := 2


static func ensure(career: CareerState, club: Club, rng: RandomNumberGenerator) -> void:
	var is_user := club.id == career.user_club and Jobs.managing(career)
	# Fast path (this runs for every club every day): nobody to send back, no
	# loans to end and enough fit players - nothing to do.
	if not is_user and _covered(career, club):
		return
	_release(career, club, is_user)
	if is_user:
		_loan_keeper(career, club, rng)
	else:
		end_loans(career, club, "")
	var fit := 0
	var fit_gk := 0
	var have := {}
	for p in career.club_players(club.id):
		if p.is_available():
			fit += 1
			have[p.position] = have.get(p.position, 0) + 1
			if p.position == "GK":
				fit_gk += 1
	var names := {}
	for p in career.club_players(club.id):
		names[p.last_name] = true
	while fit_gk < MIN_FIT_GK or fit < MIN_FIT:
		var pos := "GK"
		if fit_gk >= MIN_FIT_GK:
			pos = _neediest(have, rng)
		var p := _call_up(career, club, pos, rng, names)
		have[pos] = have.get(pos, 0) + 1
		fit += 1
		if pos == "GK":
			fit_gk += 1
		if is_user:
			career.add_news("%s (%d, %s) CALLED UP FROM THE YOUTH TEAM" % [p.display_name(), p.age, p.position])


## No youth call-ups or loan players, and MIN_FIT fit players with MIN_FIT_GK
## keepers among them: ensure() would change nothing.
static func _covered(career: CareerState, club: Club) -> bool:
	var fit := 0
	var fit_gk := 0
	for pid in club.player_ids:
		var p: Player = career.players[pid]
		if p.youth or p.loan_from != "":
			return false
		if p.injury.is_empty() and p.suspended == 0:
			fit += 1
			if p.position == "GK":
				fit_gk += 1
	return fit >= MIN_FIT and fit_gk >= MIN_FIT_GK


## Send youngsters back while the rest of the squad still covers the numbers.
static func _release(career: CareerState, club: Club, is_user: bool) -> void:
	var fit_senior := 0
	var fit_senior_gk := 0
	var callups := []
	for p in career.club_players(club.id):
		if p.youth:
			callups.append(p)
		elif p.is_available():
			fit_senior += 1
			if p.position == "GK":
				fit_senior_gk += 1
	if callups.is_empty():
		return
	var kept_fit := 0
	var kept_gk := 0
	for p in callups:
		var picked: bool = is_user and club.selection.slots.has(p.id)
		if picked:
			if p.is_available():
				kept_fit += 1
				if p.position == "GK":
					kept_gk += 1
	for p in callups:
		if is_user and club.selection.slots.has(p.id):
			continue
		var covered_gk: bool = fit_senior_gk + kept_gk >= MIN_FIT_GK or p.position != "GK"
		if fit_senior + kept_fit >= MIN_FIT and covered_gk:
			club.player_ids.erase(p.id)
			career.drop_player(p.id)
			if is_user:
				career.add_news("%s RETURNS TO THE YOUTH TEAM" % p.display_name())
		elif p.is_available():
			kept_fit += 1
			if p.position == "GK":
				kept_gk += 1


## No senior keeper at the manager's club (sold, released...): a keeper joins
## on loan from a bigger club in the same country, rated a step or two (half
## to one star) below the squad's average. He goes back as soon as a keeper
## is signed (Transfers.complete -> end_loans). Half his wage is paid.
static func _loan_keeper(career: CareerState, club: Club, rng: RandomNumberGenerator) -> void:
	var total := 0.0
	var n := 0
	for p in career.club_players(club.id):
		if not p.loan_from.is_empty():
			return
		if p.youth:
			continue
		if p.position == "GK":
			return
		total += p.rating
		n += 1
	var avg := total / maxi(1, n) if n > 0 else PlayerGenerator.club_mean(club)
	var lenders := career.clubs.values().filter(func(c): return c.country == club.country and c.id != club.id and c.reputation > club.reputation and Finance.in_game(c))
	if lenders.is_empty():
		lenders = career.clubs.values().filter(func(c): return c.id != club.id and Finance.in_game(c))
	var from: Club = lenders[rng.randi() % lenders.size()]
	var names := {}
	for p in career.club_players(club.id):
		names[p.last_name] = true
	var p := PlayerGenerator.new_player(career, from, "GK", avg, rng.randi_range(21, 31), rng, names)
	p.club_id = club.id
	p.rating = clampf(snappedf(avg - rng.randf_range(0.5, 1.0), 0.1), PlayerGenerator.MIN_RATING, PlayerGenerator.MAX_RATING)
	PlayerGenerator.roll_potential(p, rng)
	PlayerGenerator.reprice(p, club)
	p.wage = maxi(10, p.wage / 2)
	p.loan_from = from.id
	var used := {}
	for pid in club.player_ids:
		used[career.players[pid].shirt] = true
	var no := 1 if not used.has(1) else 13
	while used.has(no):
		no += 1
	p.shirt = no
	career.players[p.id] = p
	club.player_ids.append(p.id)
	LineupAI.fill_gaps(career, club)
	career.add_news("NO KEEPER! %s (GK, %.1f STARS) JOINS ON LOAN FROM %s UNTIL YOU SIGN ONE" % [p.display_name(), p.rating, from.name])


## Send loan players home (all of them, or only keepers if `pos` is "GK").
static func end_loans(career: CareerState, club: Club, pos: String) -> void:
	for pid in club.player_ids.duplicate():
		var p: Player = career.players[pid]
		if p.loan_from.is_empty() or (pos != "" and p.position != pos):
			continue
		club.player_ids.erase(pid)
		for s in Selection.SIZE:
			if club.selection.slots[s] == pid:
				club.selection.slots[s] = -1
		career.drop_player(pid)
		if club.id == career.user_club:
			var home := career.club(p.loan_from)
			career.add_news("%s'S LOAN IS OVER - HE GOES BACK TO %s" % [p.display_name(), home.name if home != null else "HIS CLUB"])


static func _neediest(have: Dictionary, rng: RandomNumberGenerator) -> String:
	var want := {}
	for pos in PlayerGenerator.TEMPLATE:
		want[pos] = want.get(pos, 0) + 1
	var best := "CM"
	var best_gap := -99.0
	for pos in want:
		if pos == "GK":
			continue
		var gap: float = want[pos] - have.get(pos, 0) + rng.randf() * 0.5
		if gap > best_gap:
			best_gap = gap
			best = pos
	return best


static func _call_up(career: CareerState, club: Club, pos: String, rng: RandomNumberGenerator, names: Dictionary) -> Player:
	var mean := PlayerGenerator.club_mean(club) - 1.0
	var p := PlayerGenerator.new_player(career, club, pos, mean, rng.randi_range(16, 17), rng, names)
	p.youth = true
	var used := {}
	for pid in club.player_ids:
		used[career.players[pid].shirt] = true
	var no := 30
	while used.has(no):
		no += 1
	p.shirt = no
	career.players[p.id] = p
	club.player_ids.append(p.id)
	return p
