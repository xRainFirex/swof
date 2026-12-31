extends Node
## Owns the active career and drives the matchday loop:
##   play_user_match() -> (post-match screen) -> continue_after_match()
##   or advance_day() when the user's club has no fixture that day.

signal career_changed

const TRAINING_INJURY_PER_DAY := 0.0003
const TRAINING_KNOCK_PER_DAY := 0.0008

var career: CareerState
## Off for tests / the screenshot tour so they never overwrite the player's save.
var autosave := true
## The save slot this career lives in (SaveManager.SLOTS of them).
var slot := 0
## The slot chosen for a new career that hasn't started yet, or -1.
var new_slot := -1
## Simulate other matches on worker threads.
var parallel := true
## Report for the user's match, simulated but not yet committed.
var pending_report: Dictionary = {}
## Autosave once a game week, not every day: each save copies the whole
## career (about a second a time on a phone). MENU, closing the app or the
## phone sending it to the background always save (commit), so at worst a
## crash loses AUTOSAVE_DAYS.
const AUTOSAVE_DAYS := 7
var _saved_date := -1
## True while the loading screen's worker thread has the career (a load, the
## summer, a new career): nothing else may save or change it until it's
## handed back (adopt_loaded / adopt_new / summer_done).
var busy := false


func has_career() -> bool:
	return career != null


func new_game(club_id: String, seed: int = -1, manager: Dictionary = {}) -> void:
	if seed < 0:
		seed = randi()
	career = CareerFactory.create(club_id, seed, CareerFactory.START_SEASON, manager)
	pending_report = {}
	_saved_date = career.date
	_take_new_slot()
	if autosave:
		SaveManager.save_career(career, slot)
	career_changed.emit()


## Adopt a career built elsewhere (the loading screen builds it on a thread).
func start_career(c: CareerState) -> void:
	career = c
	pending_report = {}
	_saved_date = career.date
	_take_new_slot()
	if autosave:
		SaveManager.save_career(career, slot)
	career_changed.emit()


func _take_new_slot() -> void:
	if new_slot >= 0:
		slot = new_slot
		new_slot = -1


func load_game(from: int = 0) -> bool:
	# Holding the career being played while another loads was the memory peak
	# (two whole careers plus the parsed save): save this one and let it go
	# first. If the load fails it comes back from its slot.
	var keep: CareerState = null
	if career != null:
		if autosave:
			commit(true)
		else:
			keep = career  # Never saved (tests): hold on to it instead.
		career = null
	var c := SaveManager.load_career(from)
	if c == null:
		career = keep if keep != null else (SaveManager.load_career(slot) if autosave and SaveManager.has_save(slot) else null)
		return false
	prepare_loaded(c)
	adopt_loaded(c, from)
	return true


## A loaded save brought up to date. Touches nothing but `c`, so the loading
## screen runs it on a worker thread.
static func prepare_loaded(c: CareerState) -> void:
	Jobs.ensure(c)
	# A save from before the world grew gets the new clubs (playing next season).
	CareerFactory.add_missing_clubs(c)
	# ...and national teams.
	Intl.ensure(c)
	# Saves from before a hard-coded player was added get him now.
	PlayerGenerator.add_fixed(c)
	# ...and saves from before potential get it rolled.
	PlayerGenerator.ensure_potential(c)
	# Long careers saved before trimming shrink back down now.
	SeasonRollover.trim(c)


## Play the career loaded (and prepared) from slot `from`.
func adopt_loaded(c: CareerState, from: int) -> void:
	slot = from
	SaveManager.set_last(from)
	career = c
	pending_report = {}
	_saved_date = career.date
	busy = false
	career_changed.emit()


## The slot a new career goes in (the one chosen for it, or this one).
func claim_new_slot() -> int:
	_take_new_slot()
	return slot


## Play a new career that the loading screen has built and saved.
func adopt_new(c: CareerState) -> void:
	career = c
	pending_report = {}
	_saved_date = career.date
	busy = false
	career_changed.emit()


## The summer is done (the loading screen ran SeasonRollover.run and saved).
func summer_done() -> void:
	_saved_date = career.date
	busy = false
	career_changed.emit()


func user_club() -> Club:
	return career.club(career.user_club)


func user_league() -> Competition:
	return career.league_of(career.user_club)


func season_over() -> bool:
	return career.next_matchday() < 0 and Playoffs.all_done(career) and Europe.all_done(career) and Continental.all_done(career) and Intl.all_done(career)


## End-of-season summary (champions, promotions, relegations...).
func season_review() -> Dictionary:
	return SeasonRollover.review(career)


func start_next_season() -> void:
	SeasonRollover.run(career, season_review())
	if autosave:
		_saved_date = career.date
		SaveManager.save_career_async(career, slot)
	career_changed.emit()


## The user's unplayed fixture on the current matchday, or null.
## False while the manager is out of work (sacked, waiting for offers).
func managing() -> bool:
	return Jobs.managing(career)


## Autosave straight away (no news line): after decisions that change the
## career between matchdays - transfer deals, job moves - and when leaving
## for the menu, so CONTINUE CAREER never rewinds them.
## It writes in the background unless `now` (the app is closing).
func commit(now: bool = false) -> void:
	if not autosave or career == null or busy:
		return
	_saved_date = career.date
	if now:
		SaveManager.save_career(career, slot)
	else:
		SaveManager.save_career_async(career, slot)


## Save to a slot (default: this career's own) with a news line. Saving to
## another slot makes that the career's slot from then on.
func save(to: int = -1) -> bool:
	if to >= 0:
		slot = to
	var ok := SaveManager.save_career(career, slot)
	career.add_news("GAME SAVED" if ok else "SAVE FAILED")
	return ok


func user_fixture() -> Fixture:
	var nation := Intl.user_nation(career)
	for f in career.fixtures_on(career.date):
		if f.played:
			continue
		if (managing() and f.involves(career.user_club)) or (nation != "" and f.involves(nation)):
			return f
	return null


## The team the user sends out in a fixture: the club, or the national team.
func user_side(f: Fixture) -> Club:
	var nation := Intl.user_nation(career)
	if f != null and nation != "" and f.involves(nation):
		return career.club(nation)
	return user_club()


## Is the user's club still in this competition? A league: while it's in it.
## A cup, play-off or European competition: until the competition moves on
## to a round without it. A club waiting to enter, or for the next draw,
## still counts.
func still_in(comp: Competition) -> bool:
	var club := career.user_club
	if not comp.club_ids.has(club):
		return false
	if comp.is_league():
		return true
	var last := -1
	var latest := -1
	for f in career.comp_fixtures(comp.id):
		latest = maxi(latest, f.round)
		if f.involves(club):
			if not f.played:
				return true
			last = maxi(last, f.round)
	if last < 0:
		return true
	if Europe.is_euro(comp) and last > Europe.LP_BASE and last < Europe.KO_BASE:
		# League phase done: the top 24 go on (the top 8 skip the next round).
		var st: Array = comp.data.get("standing", [])
		return st.is_empty() or st.find(club) < 24
	return latest <= last


## The day's fixtures in competitions the user is still in.
func relevant_on(day: int) -> Array:
	var keep := {}
	var out := []
	for f in career.fixtures_on(day):
		if not keep.has(f.comp_id):
			keep[f.comp_id] = still_in(career.comps[f.comp_id])
		if keep[f.comp_id]:
			out.append(f)
	return out


## Things waiting for the manager's answer: counter-offers, personal terms,
## bids for his players, job offers.
func attention() -> int:
	var n: int = (career.manager.get("offers", []) as Array).size()
	for b in career.transfers["bids"]:
		if b["status"] in ["countered", "terms"]:
			n += 1
	for o in career.transfers["offers"]:
		if o["status"] == "open":
			n += 1
	return n


func match_opts(f: Fixture) -> Dictionary:
	var comp: Competition = career.comps[f.comp_id]
	if comp.kind == "cup":
		return Cups.match_opts(comp, f.round)
	if comp.kind == "playoff":
		return Playoffs.match_opts(career, comp, f)
	if comp.kind == "euro":
		return Europe.match_opts(career, comp, f)
	if comp.kind == "cont":
		return Continental.match_opts(career, comp, f)
	if comp.kind == "intl":
		return Intl.match_opts(career, comp, f)
	return {}


## Reasons the user's selection can't be sent out: injured / suspended players
## anywhere in the matchday 18, or starting places left empty while fit
## players sit in the reserves. The manager has to fix these by hand.
func lineup_problems() -> Array:
	var today := user_fixture()
	var club := user_side(today)
	if club == null or (club == user_club() and not managing()):
		return []
	var sel := club.selection
	var out := []
	for s in Selection.SIZE:
		var pid: int = sel.slots[s]
		if pid < 0:
			continue
		var p := career.player(pid)
		if not p.is_available():
			out.append("%s (%s)" % [p.display_name(), p.status_text()])
	var empty := 0
	for s in Selection.XI:
		if sel.slots[s] < 0:
			empty += 1
	if empty > 0:
		var spare := 0
		for p in career.club_players(club.id):
			if p.is_available() and not sel.slots.has(p.id):
				spare += 1
		if spare > 0:
			out.append("%d EMPTY PLACE%s IN THE STARTING XI" % [empty, "" if empty == 1 else "S"])
	return out


func play_user_match() -> Dictionary:
	var f := user_fixture()
	if f == null or not lineup_problems().is_empty():
		return {}
	var opp := career.club(f.opponent(user_side(f).id))
	LineupAI.auto_select(career, opp)
	pending_report = MatchEngine.simulate(career, f, match_opts(f))
	return pending_report


func continue_after_match() -> void:
	if pending_report.is_empty():
		return
	MatchResultApplier.apply(career, pending_report)
	pending_report["user_side"] = user_side(career.fixtures[int(pending_report["fixture_id"])]).id
	career.reports[str(pending_report["fixture_id"])] = pending_report
	Jobs.after_match(career, career.fixtures[int(pending_report["fixture_id"])])
	pending_report = {}
	_finish_day()


## Used when the user's club is idle on the current matchday.
func advance_day() -> void:
	_finish_day()


func _finish_day() -> void:
	var others := []
	# The user's sides: the club (while employed) and the national team.
	var mine := []
	if managing():
		mine.append(career.user_club)
	if Intl.user_nation(career) != "":
		mine.append(Intl.user_nation(career))
	var background := []
	for f in career.fixtures_on(career.date):
		if f.played:
			continue
		if Background.settles(career, f):
			background.append(f)
			continue
		for id in [f.home, f.away]:
			if not mine.has(id):
				LineupAI.auto_select_cached(career, career.club(id))
		var side: String = f.home if mine.has(f.home) else (f.away if mine.has(f.away) else "")
		if side != "":
			LineupAI.repair(career, career.club(side))
			var rep := MatchEngine.simulate(career, f, match_opts(f))
			MatchResultApplier.apply(career, rep)
			rep["user_side"] = side
			career.reports[str(f.id)] = rep
			Jobs.after_match(career, f)
		else:
			others.append(f)
	# Everyone else's games use the fast simulation, run in parallel (each game
	# only reads the career and has its own seeded RNG), then applied in order.
	var opts := []
	for f in others:
		opts.append(match_opts(f))
	var reps := []
	reps.resize(others.size())
	var sim := func(i: int) -> void:
		reps[i] = QuickSim.simulate(career, others[i], opts[i])
	if others.size() > 8 and parallel:
		var task := WorkerThreadPool.add_group_task(sim, others.size())
		WorkerThreadPool.wait_for_group_task_completion(task)
	else:
		for i in others.size():
			sim.call(i)
	for rep in reps:
		MatchResultApplier.apply(career, rep)
	# Background leagues: scores from the two sides' strength.
	for f in background:
		Background.play(career, f, match_opts(f))
	for comp in career.compact_comps():
		Background.play_due(career, comp, career.date)

	var drawn_before := career.fixtures.size()
	Cups.after_day(career)
	for comp in career.comps.values():
		if comp.split_round > 0 and PremiershipSplit.ready_to_split(career, comp):
			if comp.country != World.HOME:
				LeagueSplit.generate(career, comp)
				continue
			PremiershipSplit.generate(career, comp)
			if comp.club_ids.has(career.user_club):
				var top: bool = comp.groups[0].has(career.user_club)
				career.add_news("THE LEAGUE HAS SPLIT - YOU ARE IN THE %s SIX" % ("TOP" if top else "BOTTOM"))
	Playoffs.after_day(career)
	_crown_champions()
	Europe.after_day(career)
	Continental.after_day(career)
	Intl.after_day(career)
	if career.fixtures.size() != drawn_before:
		# New draws may double-book clubs with European ties: domestic games move.
		var drawn := {}
		for i in range(drawn_before, career.fixtures.size()):
			drawn[career.fixtures[i].home] = true
			drawn[career.fixtures[i].away] = true
		Europe.resolve_clashes(career, career.date + 1, drawn)
	Transfers.after_day(career)
	Jobs.after_day(career)

	# The next matchday, or transfer deadline day if that comes first.
	var next := Transfers.next_stop(career, career.next_matchday())
	if next > career.date:
		var days := next - career.date
		career.date = next
		_pass_days(days)
		if Transfers.deadline_day(career) and managing():
			career.add_news("TRANSFER DEADLINE DAY - THE WINDOW SHUTS TONIGHT. CLUBS ANSWER TODAY, BUT PRICES ARE UP")
	var cover_rng := RandomNumberGenerator.new()
	cover_rng.seed = hash([career.seed, career.date, "cover"])
	for club in career.clubs.values():
		if not club.bg:
			SquadCover.ensure(career, club, cover_rng)
	for problem in lineup_problems():
		if not problem.contains("EMPTY"):
			career.add_news("%s MUST BE MOVED TO THE RESERVES" % problem)
	if autosave and (_saved_date < 0 or career.date - _saved_date >= AUTOSAVE_DAYS):
		# In the background, so the next day isn't held up by the write.
		_saved_date = career.date
		SaveManager.save_career_async(career, slot)
	career_changed.emit()


## News when a top division finishes (the manager's country and the big
## nations): world news, or team news if it's his club.
func _crown_champions() -> void:
	var home: String = career.club(career.user_club).country
	for comp in career.comps.values():
		if not comp.is_league() or comp.tier != 1 or comp.data.get("crowned", false):
			continue
		if comp.country != home and not World.NEWS_NATIONS.has(comp.country):
			continue
		if comp.split_round > 0 and not comp.split_done:
			continue
		var fx := career.comp_fixtures(comp.id)
		if fx.is_empty() or fx.any(func(f): return not f.played):
			continue
		comp.data["crowned"] = true
		var t := LeagueTable.build(career, comp)
		if t.is_empty():
			continue
		var champ: String = t[0]["club"]
		career.add_news("%s ARE %s CHAMPIONS!" % [career.club(champ).name, comp.name], champ != career.user_club)


func _pass_days(days: int) -> void:
	Finance.pass_days(career, days)
	for n in Stadium.open_due(career):
		career.add_news(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.date, "training"])
	for p in career.players.values():
		if not p.injury.is_empty():
			p.injury["days"] = int(p.injury["days"]) - days
			if p.injury["days"] <= 0:
				p.injury = {}
				if p.club_id == career.user_club:
					career.add_news("%s IS BACK IN TRAINING" % p.display_name())
		else:
			if p.knock > 0:
				p.knock = maxi(0, p.knock - days)
			elif rng.randf() < TRAINING_KNOCK_PER_DAY * days:
				p.knock = rng.randi_range(2, 7)
				if p.club_id == career.user_club:
					career.add_news("%s TOOK A KNOCK IN TRAINING (%s)" % [p.display_name(), Injuries.duration_text(p.knock)])
		var risk := MatchEngine.KNOCK_RISK if p.knock > 0 else 1.0
		if p.injury.is_empty() and rng.randf() < TRAINING_INJURY_PER_DAY * days * risk:
			p.knock = 0
			var inj := Injuries.roll(rng)
			p.injury = inj
			if p.club_id == career.user_club:
				career.add_news("%s INJURED IN TRAINING: %s (%s)" % [p.display_name(), inj["type"], Injuries.duration_text(inj["days"])])
