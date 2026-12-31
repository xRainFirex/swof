class_name SeasonRollover
extends RefCounted
## End of season: work out who goes up and down, record the season, age the
## players and build the next season's fixtures.
##
## Scotland (per the SPFL rules):
##   Premiership 12th down, Championship 1st up; play-off winner from the
##   Championship swaps with Premiership 11th.
##   Championship 10th down, League One 1st up; play-off winner from League One
##   swaps with Championship 9th. Same pattern for League One / League Two.
##   League Two 10th drops out if the non-league champion wins the pyramid play-off.
## Everywhere else, per the league data: the bottom `down` clubs of a division
## swap with the top `up` of each division below plus its play-off winners.
## Relegated clubs join whichever lower group (Serie C etc.) is smallest.

const LEAGUES := ["PREM", "CHAMP", "L1", "L2"]
const SUMMER_DAYS := 60


## Final standings and consequences, computed without changing anything.
static func review(career: CareerState) -> Dictionary:
	var tables := {}
	for comp in career.comps.values():
		if comp.is_league():
			var ids := []
			for r in LeagueTable.build(career, comp):
				ids.append(r["club"])
			tables[comp.id] = ids
	var po := {}
	for comp in career.comps.values():
		if comp.kind == "playoff":
			po[comp.id] = comp.data.get("winner", "")

	var moves := _scottish_moves(career, tables, po)
	var league_moves := {}
	for id in moves:
		league_moves[id] = ClubData.league_for_tier(moves[id])
	for country in World.countries():
		if not country["bespoke"]:
			_country_moves(career, country["code"], tables, po, league_moves)

	var promoted := []
	var relegated := []
	for id in league_moves:
		var club := career.club(id)
		var to: int = World.league(league_moves[id])["tier"]
		if to < club.tier:
			promoted.append(id)
		elif to > club.tier:
			relegated.append(id)

	var scorers := {}
	for p in career.players.values():
		for id in p.stats:
			var g: int = p.stats[id][PlayerSeasonStats.G]
			if g > 0 and (not scorers.has(id) or g > scorers[id]["goals"]):
				scorers[id] = {"name": p.display_name(), "club": p.club_id, "goals": g, "pid": p.id}

	var cups := {}
	var euro := {}
	for comp in career.comps.values():
		if comp.kind == "cup":
			cups[comp.id] = comp.data.get("winner", "")
		elif comp.kind == "euro" or comp.kind == "cont" or (comp.kind == "intl" and comp.data.get("fmt", "") == "finals"):
			euro[comp.id] = comp.data.get("winner", "")

	var user := career.user_club
	var user_league := career.league_of(user)
	return {
		"season": career.season, "tables": tables, "moves": moves, "league_moves": league_moves,
		"promoted": promoted, "relegated": relegated, "playoffs": po, "cups": cups, "euro": euro, "scorers": scorers,
		"user_pos": LeagueTable.position_of(career, user_league, user) if user_league else 0,
		"user_tier": career.club(user).tier, "user_league": career.club(user).league,
		"user_country": career.club(user).country,
		"user_out": World.league(league_moves.get(user, career.club(user).league)).get("no_league", false),
	}


## SPFL movement as club id -> new tier.
static func _scottish_moves(career: CareerState, tables: Dictionary, po: Dictionary) -> Dictionary:
	var moves := {}
	for id in LEAGUES:
		if not tables.has(id):
			return moves
	var prem: Array = tables["PREM"]
	var champ: Array = tables["CHAMP"]
	var l1: Array = tables["L1"]
	var l2: Array = tables["L2"]
	moves[prem[prem.size() - 1]] = 2
	moves[champ[0]] = 1
	if po.get("PO_PREM", "") != "" and career.club(po["PO_PREM"]).tier == 2:
		moves[po["PO_PREM"]] = 1
		moves[prem[prem.size() - 2]] = 2
	moves[champ[champ.size() - 1]] = 3
	moves[l1[0]] = 2
	if po.get("PO_CHAMP", "") != "" and career.club(po["PO_CHAMP"]).tier == 3:
		moves[po["PO_CHAMP"]] = 2
		moves[champ[champ.size() - 2]] = 3
	moves[l1[l1.size() - 1]] = 4
	moves[l2[0]] = 3
	if po.get("PO_L1", "") != "" and career.club(po["PO_L1"]).tier == 4:
		moves[po["PO_L1"]] = 3
		moves[l1[l1.size() - 2]] = 4
	if po.get("PO_L2", "") != "" and career.club(po["PO_L2"]).tier == 5:
		moves[po["PO_L2"]] = 4
		moves[l2[l2.size() - 1]] = 5
	return moves


## Generic promotion and relegation for one country, into `out` (club -> league id).
static func _country_moves(career: CareerState, code: String, tables: Dictionary, po: Dictionary, out: Dictionary) -> void:
	var tiers := {}
	for l in World.leagues_of(code):
		if not l["no_league"]:
			tiers[l["tier"]] = true
	var tier_list: Array = tiers.keys()
	tier_list.sort()
	for t in tier_list:
		var upper := _present(World.leagues_at(code, t), tables)
		var lower := _present(World.leagues_at(code, t + 1), tables)
		if upper.is_empty() or lower.is_empty():
			continue
		var up := []
		var sizes := {}
		for l in lower:
			var table: Array = tables[l["id"]]
			var promoted: Array = table.slice(0, l["up"])
			var w: String = po.get(l["id"] + "_PO", "")
			if w != "" and not promoted.has(w):
				promoted.append(w)
			up.append_array(promoted)
			sizes[l["id"]] = table.size() - promoted.size()
		var down := []
		for l in upper:
			var table: Array = tables[l["id"]]
			down.append_array(table.slice(table.size() - l["down"]))
			sizes[l["id"]] = table.size() - l["down"]
		if up.size() != down.size():
			push_warning("%s tier %d: %d promoted but %d relegated" % [code, t, up.size(), down.size()])
		for id in up:
			out[id] = _smallest(upper, sizes)
			sizes[out[id]] += 1
		for id in down:
			out[id] = _smallest(lower, sizes)
			sizes[out[id]] += 1


static func _present(leagues: Array, tables: Dictionary) -> Array:
	var out := []
	for l in leagues:
		if tables.has(l["id"]):
			out.append(l)
	return out


static func _smallest(leagues: Array, sizes: Dictionary) -> String:
	var best: String = leagues[0]["id"]
	for l in leagues:
		if sizes[l["id"]] < sizes[best]:
			best = l["id"]
	return best


## Apply a review and set up the next season.
static func run(career: CareerState, rev: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, "rollover"])
	# The summer's team news goes into the hub's start-of-season popup too.
	career.news_capture = []
	Jobs.end_of_season(career, rev)
	Finance.season_prizes(career)
	var champions := {}
	for id in rev["tables"]:
		champions[id] = rev["tables"][id][0]
	var country: String = rev.get("user_country", World.HOME)
	career.history.append({
		"record": ManagementRecord.compute(career), "nat_records": ManagementRecord.compute_national(career),
		"season": career.season, "champions": champions, "cups": rev["cups"], "playoffs": rev["playoffs"], "euro": rev.get("euro", {}),
		"promoted": rev["promoted"].filter(func(id): return career.club(id).country == country),
		"relegated": rev["relegated"].filter(func(id): return career.club(id).country == country),
		"user_club": career.user_club, "user_tier": rev["user_tier"], "user_pos": rev["user_pos"],
		"user_league": rev.get("user_league", ""),
	})
	# Next season's European places come from this season's tables and cups,
	# with the country ranking from a year ago (UEFA's lag: it's fixed before
	# this season's points are added).
	var ranked_before := Europe.ranking(career)
	var entry := Europe.allocate(career, rev["tables"], rev["cups"], ranked_before,
		{"holders": Europe.holders(career), "eps": Europe.eps(career)})
	var euro_points: Dictionary = Europe.season_points(career)["clubs"]
	# Outside Europe: next season's continental places and this season's
	# points (judged against each country's own entrants, for reputation).
	var cont_entry := Continental.allocate(career, rev["tables"], rev["cups"], Continental.winners(career))
	var cont_points := Continental.season_points(career)
	var cont_avg := {}
	for club_id in cont_points:
		var code: String = career.club(club_id).country
		if World.is_uefa(code):
			continue
		if not cont_avg.has(code):
			cont_avg[code] = [0.0, 0]
		cont_avg[code][0] += float(cont_points[club_id])
		cont_avg[code][1] += 1
		euro_points[club_id] = float(euro_points.get(club_id, 0.0)) + float(cont_points[club_id])
	for code in cont_avg:
		cont_avg[code] = cont_avg[code][0] / maxi(int(cont_avg[code][1]), 1)
	Europe.update_coeffs(career)
	# The new ranking moves each country's standing (and so its money), then
	# every club's reputation moves for the season it had.
	Standing.advance(career)
	var rep_changes := Standing.drift(career, rev["tables"], euro_points, cont_avg, rev["league_moves"], _new_in_europe(career, entry, cont_entry))
	_standing_news(career, ranked_before, rep_changes)
	for id in rev["league_moves"]:
		var club := career.club(id)
		club.league = rev["league_moves"][id]
		club.tier = World.league(club.league)["tier"]
	if rev["tables"].has("PREM"):
		career.lc_byes = Europe.lc_byes(career, entry, rev["tables"]["PREM"])

	# Pay follows income, then every player is repriced at the new level.
	var pay_news := Finance.review_wages(career)
	var summer := {"retired": [], "youth": []}
	var squad_news := _players(career, rng, summer)
	if pay_news != "":
		squad_news.push_front(pay_news)
	Finance.close_season(career)
	trim(career)
	var season_end := career.date

	career.season += 1
	career.fixtures = []
	career.comps = {}
	career.reports = {}
	career.reindex()
	career.date = DateUtil.from_ymd(career.season, 7, 1)
	SeasonScheduler.build_leagues(career, rng)
	Cups.build(career, rng)
	Playoffs.build(career)
	Europe.build(career, entry, rng)
	Continental.build(career, cont_entry)
	# Promoted into a full league: players. Down into the background: none.
	Background.settle_clubs(career)
	Intl.ensure(career)
	Intl.summer_offers(career)
	Europe.resolve_clashes(career, 0)
	for club in career.clubs.values():
		if club.bg:
			continue
		if club.id == career.user_club:
			LineupAI.fill_gaps(career, club)
		else:
			club.remove_meta("pick_day")
			club.remove_meta("form_until")
			LineupAI.auto_select_cached(career, club)
	career.date = career.next_matchday()
	# Every board reviews its ticket prices and decides whether to build.
	var ground_news := Stadium.summer(career)
	# Wages and running costs keep going over the summer.
	Finance.pass_days(career, career.date - season_end)
	ground_news.append_array(Stadium.open_due(career))

	var user := career.club(career.user_club)
	career.add_news("THE %d/%02d SEASON BEGINS. %s ARE IN THE %s." % [career.season, (career.season + 1) % 100,
		user.name, World.league_name(user.league)])
	# Your squad's comings and goings over the summer (also the hub's popup).
	for n in squad_news:
		career.add_news(n)
	for n in ground_news:
		career.add_news(n)
	summer["season"] = career.season
	summer["seen"] = false
	# Everything else the summer brought the club (pay, tickets, the ranking,
	# reputation, the ground...): retirements and youngsters have their own
	# lists, and the season's opening line goes without saying.
	summer["news"] = (career.news_capture as Array).filter(func(t): return not (t.contains("HAS RETIRED") or t.contains("JOINS FROM THE YOUTH TEAM") or t.begins_with("THE %d/%02d SEASON BEGINS" % [career.season, (career.season + 1) % 100])))
	career.news_capture = null
	career.manager["summer"] = summer


## Clubs going into Europe or a continental cup next season that weren't in
## one this season (Standing.QUALIFY_REP): club id -> true. Call before the
## comps are reset. `entry`: Europe.allocate's {comp: {direct, rounds}};
## `cont_entry`: Continental.allocate's {comp: [ids]}.
static func _new_in_europe(career: CareerState, entry: Dictionary, cont_entry: Dictionary) -> Dictionary:
	var next := {}
	for comp_id in entry:
		var e: Dictionary = entry[comp_id]
		for id in e.get("direct", []):
			next[id] = true
		for key in e.get("rounds", {}):
			for id in e["rounds"][key]:
				next[id] = true
	for comp_id in cont_entry:
		for id in cont_entry[comp_id]:
			next[id] = true
	# Everyone who played in Europe or a continental cup this season.
	var now := {}
	for id in Europe.IDS + Continental.IDS:
		var comp: Competition = career.comps.get(id)
		if comp == null:
			continue
		for cid in comp.club_ids:
			now[cid] = true
		for f in career.comp_fixtures(id):
			now[f.home] = true
			now[f.away] = true
	var out := {}
	for id in next:
		if not now.has(id):
			out[id] = true
	return out


## News of the user's country moving in the European ranking (and what its TV
## money is now worth against the start of the career), and of the club's
## reputation moving.
static func _standing_news(career: CareerState, ranked_before: Array, rep_changes: Dictionary) -> void:
	var club := career.club(career.user_club)
	var code := club.country
	var was := ranked_before.find(code)
	var now := Europe.ranking(career).find(code)
	if was >= 0 and now >= 0 and now != was:
		var tv := roundi((Standing.factor(code, "tv") - 1.0) * 100.0)
		var deal := "" if tv == 0 else " TV MONEY IS NOW %s%d%% ON YOUR FIRST SEASON." % ["+" if tv > 0 else "", tv]
		career.add_news("%s %s TO %s IN THE EURO RANKINGS.%s" % [World.country_name(code), "RISE" if now < was else "FALL", Europe.ordinal(now + 1), deal])
	var d: int = rep_changes.get(club.id, 0)
	if d > 0:
		career.add_news("%s'S STANDING HAS GROWN (REPUTATION %d). BIGGER CROWDS AND SPONSORS WILL FOLLOW." % [club.name.to_upper(), club.reputation])
	elif d < 0:
		career.add_news("%s'S STANDING HAS SLIPPED (REPUTATION %d). CROWDS AND SPONSORS WILL FEEL IT." % [club.name.to_upper(), club.reputation])


## Age, develop, retire and top up every squad. Returns news lines for the
## user's club: who retired and which youngsters joined. `summer` gets the same
## as data: retired [{name, age, pos}], youth [player ids] and, in a rare summer,
## wonderkid (the id of the one who is).
static func _players(career: CareerState, rng: RandomNumberGenerator, summer: Dictionary = {}) -> Array:
	var retired := []
	for club in career.clubs.values():
		if club.bg:
			continue  # No squad until it's needed (Background).
		var keep := []
		for pid in club.player_ids:
			var p: Player = career.players[pid]
			if not p.loan_from.is_empty():
				# A loan keeper just starts the new season afresh.
				p.stats = {}
				p.league_yellows = 0
				keep.append(pid)
				continue
			p.age += 1
			if p.age >= 34 and rng.randf() < (p.age - 33) * 0.25:
				if club.id == career.user_club:
					retired.append("%s (%d) HAS RETIRED" % [p.display_name(), p.age - 1])
					if summer.has("retired"):
						summer["retired"].append({"name": ("%s %s" % [p.first_name, p.last_name]).to_upper(), "age": p.age - 1, "pos": p.position, "rating": p.rating})
				elif p.rating >= 4.0 or (club.country == career.club(career.user_club).country and club.tier == 1):
					career.add_news("%s OF %s HAS RETIRED AT %d" % [p.display_name(), club.name, p.age - 1], true)
				career.drop_player(pid)
				continue
			var row := PlayerSeasonStats.season_row(p, career.season)
			var mins: int = row[PlayerSeasonStats.H_MI] + (row[PlayerSeasonStats.H_AP] - row[PlayerSeasonStats.H_MN]) * ManagementRecord.EST_MINS
			p.rating = clampf(snappedf(p.rating + development(p, mins, rng), 0.1), PlayerGenerator.MIN_RATING, PlayerGenerator.MAX_RATING)
			if row[PlayerSeasonStats.H_AP] > 0:
				p.history.append(row)
			p.stats = {}
			p.league_yellows = 0
			p.knock = 0
			if not p.injury.is_empty():
				p.injury["days"] = int(p.injury["days"]) - SUMMER_DAYS
				if p.injury["days"] <= 0:
					p.injury = {}
			PlayerGenerator.reprice(p, club, CareerFactory.wage_rating(career, p))
			keep.append(pid)
		club.player_ids = keep
		# Emergency youth call-ups go back first, then the squad is topped up.
		SquadCover.ensure(career, club, rng)
		var star := PlayerGenerator.wonderkid(career, club)
		if star != null:
			if club.id == career.user_club:
				retired.append("WONDERKID! %s (%d, %s) JOINS FROM THE YOUTH TEAM, READY FOR THE FIRST TEAM" % [star.display_name(), star.age, star.position])
				if summer.has("youth"):
					summer["youth"].append(star.id)
					summer["wonderkid"] = star.id
			elif star.rating >= 4.0 or (club.country == career.club(career.user_club).country and club.tier == 1):
				career.add_news("%s HAVE A WONDERKID: %s (%d, %s) IS IN THE FIRST TEAM ALREADY" % [club.name, star.display_name(), star.age, star.position], true)
		for p in PlayerGenerator.top_up(career, club, rng):
			if club.id == career.user_club:
				retired.append("%s (%d, %s) JOINS FROM THE YOUTH TEAM" % [p.display_name(), p.age, p.position])
				if summer.has("youth"):
					summer["youth"].append(p.id)
	return retired


## Season rows kept for players who never played under the manager (older ones
## fold into EARLIER), and seasons of club accounts kept (the manager's clubs
## keep more).
const HISTORY_KEEP := 3
const FIN_KEEP := 5
const FIN_KEEP_MINE := 10


## Stop a long career's save growing without limit (it's what crashed phones
## around season ten): fold old season rows of players the manager never had,
## and drop old club accounts. Runs every summer and when a save loads.
static func trim(career: CareerState) -> void:
	var mine := {career.user_club: true}
	for h in career.manager.get("clubs", []):
		mine[str(h["club"])] = true
	for p in career.players.values():
		if p.history.size() <= HISTORY_KEEP + 1 or mine.has(p.club_id):
			continue
		if p.history.any(func(h): return mine.has(h[PlayerSeasonStats.H_C])):
			continue
		PlayerSeasonStats.compact(p.history, HISTORY_KEEP)
	for club in career.clubs.values():
		var keep := FIN_KEEP_MINE if mine.has(club.id) else FIN_KEEP
		if club.fin_history.size() > keep:
			club.fin_history = club.fin_history.slice(club.fin_history.size() - keep)


## Rating change over a summer (`age` is his new age, `mins` last season's
## minutes):
##   up to 24 - grows towards his hidden potential: a share of the gap each
##              year (more as he nears his peak), and faster with regular
##              football (1800+ minutes x1.3, under 600 x0.65)
##   25-29    - holds steady, a little catching up if he's below his ceiling,
##              and never more than 0.1 past it
##   30-32    - starts to fade; 33+ fades faster
static func development(p: Player, mins: int, rng: RandomNumberGenerator) -> float:
	var age := p.age
	var gap := maxf(0.0, p.potential - p.rating)
	# The ceiling is absolute: up to 0.1 past his potential, however many
	# lucky summers he has (a player already above it drifts back).
	var room := p.potential + 0.1 - p.rating
	if age <= 24:
		var share := 0.3 if age <= 20 else (0.35 if age <= 22 else 0.5)
		var games := 1.3 if mins >= 1800 else (1.0 if mins >= 600 else 0.65)
		var grow := gap * share * games + rng.randfn(0.0, 0.08)
		return minf(grow, room)
	if age <= 29:
		# Form goes up and down a little, but never past his ceiling.
		return minf(gap * 0.3 + rng.randfn(0.0, 0.1), room)
	if age <= 32:
		return rng.randfn(-0.12, 0.12)
	return rng.randfn(-0.3, 0.18)
