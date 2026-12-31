class_name Intl
extends RefCounted
## International football: a national team for every nation with a name pool
## (data/world/names.json), picked from the players of that nationality
## wherever they play. National teams are Club objects kept apart from the
## club game (career.nations, ids "NAT_<code>"), so finances, transfers and
## the rest never see them; career.club() still finds them for matches.
##
## The calendar has four international windows a season (Friday and Monday
## matches; the Saturday between has no league football - DateUtil skips it).
## About three weeks before a window every nation names a squad (the user's
## can be changed until kick-off) and that window's matches are drawn.
## This stage has friendlies; qualifiers and tournaments come next.
##
## The manager can run a national team alongside a club (manager["nation"]),
## offered by nations that suit the manager's reputation (manager["nat_offers"]).

const PREFIX := "NAT_"
const SQUAD := 26
const KEEPERS := 3
## A nation needs this many fit players (and two keepers) to play.
const MIN_PLAYERS := 16
const CALLUP_DAYS := 21
const FRI := 5
const COMP := "INTL_F"
const OFFER_DAYS := 21
const MAX_NAT_OFFERS := 2

## Nations without a league in the game: confederation, kit [shirt, trim],
## national stadium [name, capacity].
const EXTRA := {
	"LIE": ["UEFA", ["e30613", "0055a4"], ["Vaduz Stadium", 7584]],
	"URU": ["CONMEBOL", ["6cb4e8", "111111"], ["Montevideo Stadium", 60000]],
	"COL": ["CONMEBOL", ["ffd200", "0055a4"], ["Barranquilla Stadium", 46000]],
	"ECU": ["CONMEBOL", ["ffd200", "0055a4"], ["Quito Stadium", 41575]],
	"CHI": ["CONMEBOL", ["e30613", "0055a4"], ["Santiago Stadium", 48000]],
	"PAR": ["CONMEBOL", ["e30613", "ffffff"], ["Asuncion Stadium", 45000]],
	"CAN": ["CONCACAF", ["e30613", "ffffff"], ["Toronto Stadium", 45000]],
	"JAM": ["CONCACAF", ["ffd200", "008c45"], ["Kingston Stadium", 35000]],
	"GHA": ["CAF", ["ffffff", "111111"], ["Kumasi Stadium", 40528]],
	"SEN": ["CAF", ["ffffff", "008c45"], ["Diamniadio Stadium", 50000]],
	"NGA": ["CAF", ["008c45", "ffffff"], ["Uyo Stadium", 30000]],
	"CIV": ["CAF", ["f58220", "ffffff"], ["Ebimpe Stadium", 60000]],
	"CMR": ["CAF", ["008c45", "e30613"], ["Yaounde Stadium", 60000]],
	"MAR": ["CAF", ["e30613", "008c45"], ["Rabat Stadium", 69500]],
	"ALG": ["CAF", ["ffffff", "008c45"], ["Algiers Stadium", 40000]],
	"TUN": ["CAF", ["e30613", "ffffff"], ["Rades Stadium", 60000]],
	"EGY": ["CAF", ["e30613", "ffffff"], ["Cairo Stadium", 75000]],
	"MLI": ["CAF", ["ffd200", "008c45"], ["Bamako Stadium", 50000]],
	"GUI": ["CAF", ["e30613", "ffd200"], ["Conakry Stadium", 25000]],
	"COD": ["CAF", ["6cb4e8", "e30613"], ["Kinshasa Stadium", 80000]],
}
## Shirts that aren't simply the flag's first colour [shirt, trim].
const KITS := {
	"ENG": ["ffffff", "14215c"], "SCO": ["14215c", "ffffff"], "WAL": ["e30613", "ffffff"], "NIR": ["008c45", "ffffff"],
	"IRL": ["008c45", "ffffff"], "ITA": ["0055a4", "ffffff"], "NED": ["f58220", "ffffff"], "GER": ["ffffff", "111111"],
	"FRA": ["14215c", "ffffff"], "ESP": ["e30613", "ffd200"], "POR": ["8b1a3c", "008c45"], "BEL": ["e30613", "111111"],
	"CRO": ["e30613", "ffffff"], "SUI": ["e30613", "ffffff"], "DEN": ["e30613", "ffffff"], "SWE": ["ffd200", "0055a4"],
	"NOR": ["e30613", "ffffff"], "POL": ["ffffff", "e30613"], "AUT": ["e30613", "ffffff"], "CZE": ["e30613", "ffffff"],
	"SRB": ["e30613", "ffffff"], "TUR": ["e30613", "ffffff"], "GRE": ["0055a4", "ffffff"], "UKR": ["ffd200", "0055a4"],
	"ROU": ["ffd200", "0055a4"], "HUN": ["e30613", "ffffff"], "ISL": ["0055a4", "ffffff"], "SVK": ["ffffff", "0055a4"],
	"SVN": ["ffffff", "008c45"], "BIH": ["0055a4", "ffffff"], "BUL": ["ffffff", "008c45"], "FIN": ["ffffff", "0055a4"],
	"ALB": ["e30613", "111111"], "ISR": ["ffffff", "0055a4"], "GEO": ["ffffff", "e30613"], "RUS": ["ffffff", "0055a4"],
	"BRA": ["ffd200", "008c45"], "ARG": ["6cb4e8", "ffffff"], "MEX": ["008c45", "ffffff"], "USA": ["ffffff", "14215c"],
	"JPN": ["14215c", "ffffff"], "KOR": ["e30613", "111111"], "AUS": ["ffd200", "008c45"], "KSA": ["ffffff", "008c45"],
}
const SHORT := {
	"BOSNIA-HERZEGOVINA": "BOSNIA", "NORTH MACEDONIA": "N. MACEDONIA", "UNITED STATES": "USA", "NORTHERN IRELAND": "N. IRELAND",
	"REP. OF IRELAND": "IRELAND", "FAROE ISLANDS": "FAROE ISL.", "LIECHTENSTEIN": "LIECHTENST.",
	"CENTRAL AFRICAN REPUBLIC": "C. AFRICA", "DOMINICAN REPUBLIC": "DOMINICAN R.", "TRINIDAD AND TOBAGO": "TRINIDAD",
	"UNITED ARAB EMIRATES": "UAE", "BRITISH VIRGIN ISLANDS": "BRIT. V.I.", "US VIRGIN ISLANDS": "US V.I.",
	"TURKS AND CAICOS": "TURKS & C.", "ANTIGUA AND BARBUDA": "ANTIGUA", "ST KITTS AND NEVIS": "ST KITTS",
	"SAO TOME AND PRINCIPE": "SAO TOME", "EQUATORIAL GUINEA": "EQ. GUINEA", "PAPUA NEW GUINEA": "PAPUA N.G.",
	"SOLOMON ISLANDS": "SOLOMON IS.", "AMERICAN SAMOA": "AM. SAMOA", "CHINESE TAIPEI": "TAIPEI",
	"CAYMAN ISLANDS": "CAYMAN IS.", "GUINEA-BISSAU": "G. BISSAU",
}


static func nation_id(code: String) -> String:
	return PREFIX + code


static func code_of(id: String) -> String:
	return id.trim_prefix(PREFIX)


static func is_nation(id: String) -> bool:
	return id.begins_with(PREFIX)


static func conf(code: String) -> String:
	if EXTRA.has(code):
		return EXTRA[code][0]
	if not World.country(code).is_empty():
		return World.country(code).get("conf", World.UEFA)
	return Nations.info(code).get("conf", World.UEFA)


# --- the nations -----------------------------------------------------------------------

## Make sure every nation has a team and this season has its competition
## (new careers, older saves, each new season).
static func ensure(career: CareerState) -> void:
	HomePools.ensure(career)
	for code in Nations.names():
		var id := nation_id(code)
		if not career.nations.has(id):
			career.nations[id] = _make(code)
	# Saves from before CareerState.drop_player can have gone players in a squad.
	for nat in career.nations.values():
		for pid in nat.player_ids.duplicate():
			if not career.players.has(pid):
				nat.player_ids.erase(pid)
		for s in Selection.SIZE:
			if nat.selection.slots[s] >= 0 and not career.players.has(nat.selection.slots[s]):
				nat.selection.slots[s] = -1
	rate_all(career)
	if not career.comps.has(COMP):
		build_season(career)


static func _make(code: String) -> Club:
	var c := Club.new()
	c.id = nation_id(code)
	var name := Nations.name_of(code)
	if World.country(code).has("name"):
		name = World.country(code)["name"]
	c.name = name.capitalize()
	c.short_name = SHORT.get(name, name.left(12))
	c.country = code
	c.league = ""
	c.tier = 0
	c.fin = Finance.blank_ledger()
	var kit: Array = KITS.get(code, [])
	if kit.is_empty() and EXTRA.has(code):
		kit = EXTRA[code][1]
	if kit.is_empty():
		kit = Nations.info(code).get("kit", [])
	if kit.is_empty():
		var cols: Array = World.country(code).get("flag", {}).get("c", ["ffffff", "111111"])
		kit = [cols[0], cols[1] if cols.size() > 1 else ("111111" if cols[0] == "ffffff" else "ffffff")]
	c.kit1 = Color(kit[0])
	c.kit2 = Color(kit[1])
	var away := Kits.default_away(c.kit1, c.kit2)
	c.away1 = away[0]
	c.away2 = away[1]
	var ground: Array = ["%s National Stadium" % c.name, 40000]
	if EXTRA.has(code):
		ground = EXTRA[code][2]
	elif Nations.info(code).has("stadium"):
		ground = Nations.info(code)["stadium"]
	elif code == World.HOME:
		ground = [Cups.NEUTRAL_VENUE, Cups.NEUTRAL_CAPACITY]
	else:
		var cups: Array = World.country(code).get("cups", [])
		if not cups.is_empty() and str(cups[0].get("venue", "")) != "":
			ground = [cups[0]["venue"], int(cups[0].get("cap", 40000))]
	c.stadium = ground[0]
	c.capacity = int(ground[1])
	c.reputation = 40
	return c


## Fit players of a nationality, best first. Don't change the array.
static func eligible(career: CareerState, code: String) -> Array:
	var key := [career.get_instance_id(), career.date]
	if _index_for != key and _batch_for == key:
		_build_index(career)
	if _index_for == key:
		return _index.get(code, [])
	var out := []
	for p in career.players.values():
		if p.nationality == code and p.injury.is_empty() and career.clubs.has(p.club_id):
			out.append(p)
	out.sort_custom(_better)
	return out


static func _better(a: Player, b: Player) -> bool:
	return a.rating > b.rating if a.rating != b.rating else a.id < b.id


## eligible() for every nation from one pass over the players. A window, a
## draw or a summer's offers ask about all 82 nations at once, and scanning
## all 35,000 players three times for each one was most of an international
## day's work. Between begin() and end() the first eligible() builds it and
## the rest share it; it's tied to the career and date, so a later day or
## another career never sees a stale one.
static var _index: Dictionary = {}
static var _index_for: Array = []
static var _batch_for: Array = []


## Work that asks about many nations (no player changes until end()).
static func begin(career: CareerState) -> void:
	_batch_for = [career.get_instance_id(), career.date]


static func end() -> void:
	_batch_for = []
	_index = {}
	_index_for = []


static func _build_index(career: CareerState) -> void:
	var by := {}
	for p in career.players.values():
		if p.injury.is_empty() and career.clubs.has(p.club_id):
			if not by.has(p.nationality):
				by[p.nationality] = []
			by[p.nationality].append(p)
	for code in by:
		by[code].sort_custom(_better)
	_index = by
	_index_for = [career.get_instance_id(), career.date]


## The best squad available: KEEPERS keepers and the best outfielders.
static func best_squad(career: CareerState, code: String) -> Array:
	var keepers := []
	var others := []
	for p in eligible(career, code):
		if p.position == "GK":
			if keepers.size() < KEEPERS:
				keepers.append(p.id)
		elif others.size() < SQUAD - KEEPERS:
			others.append(p.id)
	return keepers + others


## Can this nation put out a team (enough players, two keepers)?
static func active(career: CareerState, code: String) -> bool:
	var keepers := 0
	var n := 0
	for p in eligible(career, code):
		n += 1
		if p.position == "GK":
			keepers += 1
	return n >= MIN_PLAYERS and keepers >= 2


## A nation's strength, 1-99, from its best eleven's average rating: RATE_LO
## stars is 1 and RATE_HI is 99 (the world's best sides). A scale of its own -
## national sides' best elevens sit far closer together than clubs' squads.
## Below RATE_KNEE the minnows (whole sides under 2 stars) would all be 1, so
## that end is stretched instead: RATE_FLOOR stars is 1, rising evenly to
## RATE_KNEE, where it meets the main scale (nothing above it changes).
const RATE_LO := 1.9
const RATE_HI := 4.75
const RATE_KNEE := 10
const RATE_FLOOR := 0.75


static func rate(career: CareerState, nat: Club) -> void:
	var best := eligible(career, nat.country).slice(0, 11)
	if best.is_empty():
		nat.reputation = 1
		return
	var t := 0.0
	for p in best:
		t += p.rating
	nat.reputation = _scale(t / best.size())


static func _scale(avg: float) -> int:
	var knee_avg := RATE_LO + (RATE_KNEE - 1) * (RATE_HI - RATE_LO) / 98.0
	if avg < knee_avg:
		return clampi(roundi(1.0 + (RATE_KNEE - 1) * (avg - RATE_FLOOR) / (knee_avg - RATE_FLOOR)), 1, RATE_KNEE)
	return clampi(roundi(1.0 + 98.0 * (avg - RATE_LO) / (RATE_HI - RATE_LO)), 1, 99)


## Every nation's strength in one pass over the players (as rate).
static func rate_all(career: CareerState) -> void:
	var by_nat := {}
	for p in career.players.values():
		if p.injury.is_empty() and career.clubs.has(p.club_id):
			if not by_nat.has(p.nationality):
				by_nat[p.nationality] = []
			by_nat[p.nationality].append(p.rating)
	for nat in career.nations.values():
		var r: Array = by_nat.get(nat.country, [])
		if r.is_empty():
			nat.reputation = 1
			continue
		r.sort()
		r.reverse()
		var best := r.slice(0, 11)
		var t := 0.0
		for x in best:
			t += x
		nat.reputation = _scale(t / best.size())


# --- the calendar ----------------------------------------------------------------------

## The season's windows: [[friday, monday], ...].
static func windows(season: int) -> Array:
	var out := []
	for w in [[season, 9, 1], [season, 10, 2], [season, 11, 3], [season + 1, 3, 4]]:
		var fri := DateUtil.nth_weekday(w[0], w[1], FRI, w[2])
		out.append([fri, fri + 3])
	return out


## Saturdays with no league football (between a window's two matchdays).
static func blocked_saturdays(season: int) -> Array:
	var out := []
	for w in windows(season):
		out.append(int(w[0]) + 1)
	return out


static func build_season(career: CareerState) -> void:
	var comp := Competition.new()
	comp.id = COMP
	comp.name = "INTERNATIONAL FRIENDLIES"
	comp.short_name = "FRIENDLY"
	comp.kind = "intl"
	comp.country = "FIFA"
	var ws := []
	for w in windows(career.season):
		ws.append({"days": w, "drawn": false})
	comp.data = {"windows": ws}
	career.comps[COMP] = comp
	begin(career)
	IntlComps.build_season(career)
	end()


## Daily: name squads and draw each window's matches three weeks ahead;
## name tournament squads three weeks before the finals; run the competitions.
static func after_day(career: CareerState) -> void:
	begin(career)
	_after_day(career)
	end()


static func _after_day(career: CareerState) -> void:
	IntlComps.after_day(career)
	_tournament_squads(career)
	var comp: Competition = career.comps.get(COMP)
	if comp == null:
		return
	for w in comp.data["windows"]:
		if w["drawn"] or career.date < int(w["days"][0]) - CALLUP_DAYS:
			continue
		w["drawn"] = true
		if career.date >= int(w["days"][0]):
			continue  # Already past (a save loaded mid-season): nothing to draw.
		_window(career, comp, w["days"])


static func _window(career: CareerState, comp: Competition, days: Array) -> void:
	var playing := []
	var mine := user_nation(career)
	for nat in career.nations.values():
		if not active(career, nat.country):
			continue
		rate(career, nat)
		if nat.id != mine:
			nat.player_ids = best_squad(career, nat.country)
		else:
			_complete(career, nat)
		playing.append(nat)
	if mine != "" and career.nations.has(mine):
		var nat: Club = career.nations[mine]
		career.add_news("%s: YOUR SQUAD FOR THE %s MATCHES IS NAMED - ONLY INJURED OR SUSPENDED PLAYERS CAN BE REPLACED NOW" % [nat.name.to_upper(), DateUtil.format_short(days[0])])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, days[0], "friendlies"])
	for d in days:
		# Similar strength meets similar strength, with a little shuffle; nations
		# with a competitive match that day are busy.
		var order := playing.filter(func(n): return not IntlComps.busy(career, n.id, d))
		var key := {}
		for n in order:
			key[n.id] = n.reputation + rng.randf() * 8.0
		order.sort_custom(func(a, b): return key[a.id] > key[b.id])
		for i in range(0, order.size() - 1, 2):
			var a: Club = order[i]
			var b: Club = order[i + 1]
			if rng.randf() < 0.5:
				var t := a
				a = b
				b = t
			var f := career.add_fixture(comp, 1, "FRIENDLY", d, a.id, b.id)
			if f.involves(mine):
				career.add_news("FRIENDLY: %s V %s (%s)" % [a.name.to_upper(), b.name.to_upper(), DateUtil.format_short(d)])
	comp.club_ids = []
	for nat in playing:
		comp.club_ids.append(nat.id)


## Friendlies can end level; competitions have their own rules.
static func match_opts(career: CareerState, comp: Competition, f: Fixture) -> Dictionary:
	if comp.id == COMP:
		return {}
	return IntlComps.match_opts(career, comp, f)


## Every finals squad named three weeks before its first match.
static func _tournament_squads(career: CareerState) -> void:
	var mine := user_nation(career)
	for comp in career.comps.values():
		if comp.kind != "intl" or comp.data.get("fmt", "") != "finals" or comp.data.get("called", false):
			continue
		var first := 999999
		for f in career.comp_fixtures(comp.id):
			first = mini(first, f.date)
		if career.date < first - CALLUP_DAYS:
			continue
		comp.data["called"] = true
		for id in comp.club_ids:
			var nat: Club = career.club(id)
			if id != mine:
				nat.player_ids = best_squad(career, nat.country)
			else:
				_complete(career, nat)
		if comp.club_ids.has(mine):
			career.add_news("%s: YOUR SQUAD FOR THE %s IS NAMED - ONLY INJURED OR SUSPENDED PLAYERS CAN BE REPLACED NOW" % [career.club(mine).name.to_upper(), comp.name])


## The national board's verdict after a qualifying campaign or tournament:
## a bad one costs the manager the job, a trophy lifts the manager's name.
static func judge(career: CareerState, why: String, bad: bool) -> void:
	var id := user_nation(career)
	if id == "":
		return
	var nat: Club = career.club(id)
	if bad:
		career.add_news("YOU HAVE BEEN SACKED AS %s MANAGER - %s" % [nat.name.to_upper(), why])
		career.manager["nation"] = ""
		career.manager["nat_scout"] = []
		Jobs._set_rep(career, Jobs.rep(career) - 4)
	else:
		Jobs._set_rep(career, Jobs.rep(career) + 6)


static func all_done(career: CareerState) -> bool:
	if not IntlComps.all_done(career):
		return false
	var comp: Competition = career.comps.get(COMP)
	if comp == null:
		return true
	for w in comp.data["windows"]:
		if not w["drawn"]:
			return false
	for f in career.comp_fixtures(COMP):
		if not f.played:
			return false
	return true


# --- the job ---------------------------------------------------------------------------

## The national team the manager runs ("" if none).
static func user_nation(career: CareerState) -> String:
	var code: String = career.manager.get("nation", "")
	return nation_id(code) if code != "" else ""


## Summer: nations may offer the manager their job (if the manager has none).
static func summer_offers(career: CareerState) -> void:
	if user_nation(career) != "":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, "nat offers"])
	var r := Jobs.rep(career)
	var fits := []
	begin(career)
	for nat in career.nations.values():
		rate(career, nat)
		if active(career, nat.country) and nat.reputation >= r - 30 and nat.reputation <= r + 5:
			fits.append(nat)
	end()
	var offers: Array = career.manager.get("nat_offers", [])
	for nat in RoundRobin.shuffled(fits, rng):
		if offers.size() >= MAX_NAT_OFFERS:
			break
		if rng.randf() < 0.5:
			offers.append({"nation": nat.country, "exp": career.date + OFFER_DAYS})
			career.add_news("%s WANT YOU AS THEIR NATIONAL TEAM MANAGER - SEE JOBS" % nat.name.to_upper())
	career.manager["nat_offers"] = offers


static func offers(career: CareerState) -> Array:
	var out: Array = career.manager.get("nat_offers", [])
	for i in range(out.size() - 1, -1, -1):
		if int(out[i]["exp"]) < career.date:
			out.remove_at(i)
	return out


static func accept(career: CareerState, code: String) -> void:
	career.manager["nation"] = code
	career.manager["nat_offers"] = []
	career.manager["nat_scout"] = []
	var nat: Club = career.nations[nation_id(code)]
	if nat.player_ids.is_empty():
		nat.player_ids = best_squad(career, code)
	career.add_news("YOU ARE THE NEW %s MANAGER - ALONGSIDE YOUR CLUB JOB" % nat.name.to_upper() if Jobs.managing(career) else "YOU ARE THE NEW %s MANAGER" % nat.name.to_upper())


static func reject(career: CareerState, code: String) -> void:
	var out := offers(career)
	for i in range(out.size() - 1, -1, -1):
		if out[i]["nation"] == code:
			out.remove_at(i)


static func resign(career: CareerState) -> void:
	var id := user_nation(career)
	if id == "":
		return
	career.add_news("YOU HAVE LEFT THE %s JOB" % career.nations[id].name.to_upper())
	career.manager["nation"] = ""
	career.manager["nat_scout"] = []


## Change the user's squad: add or drop a player (returns "" or why not).
## Once a squad is named (lock) it stands: only an injured or suspended player
## can be dropped, and someone called up only into a place that frees.
static func toggle(career: CareerState, pid: int) -> String:
	var id := user_nation(career)
	if id == "":
		return "NO NATIONAL TEAM"
	var nat: Club = career.nations[id]
	var p := career.player(pid)
	if p == null or p.nationality != nat.country:
		return "NOT ELIGIBLE"
	var locked := not lock(career).is_empty()
	if nat.player_ids.has(pid):
		if locked and p.is_available():
			return "THE SQUAD IS NAMED - ONLY INJURED OR SUSPENDED PLAYERS CAN BE REPLACED"
		nat.player_ids.erase(pid)
		for s in Selection.SIZE:
			if nat.selection.slots[s] == pid:
				nat.selection.slots[s] = -1
		return ""
	if nat.player_ids.size() >= SQUAD:
		return "THE SQUAD IS FULL (%d)" % SQUAD
	if locked and not p.is_available():
		return "HE'S NOT FIT TO JOIN THE SQUAD"
	nat.player_ids.append(pid)
	return ""


## While a squad stands: from its naming (CALLUP_DAYS before a window, or
## before the finals of a tournament the manager's nation is in) to that
## window's or tournament's last match. {"until": day, "what": text}, or {}
## when the manager is free to pick his next squad.
static func lock(career: CareerState) -> Dictionary:
	var mine := user_nation(career)
	if mine == "":
		return {}
	var d := career.date
	for w in windows(career.season):
		if d >= int(w[0]) - CALLUP_DAYS and d <= int(w[1]):
			return {"until": int(w[1]), "what": "THE %s WINDOW" % DateUtil.format_short(int(w[0]))}
	for comp in career.comps.values():
		if comp.kind != "intl" or comp.data.get("fmt", "") != "finals" or not comp.club_ids.has(mine):
			continue
		var first := 999999
		var last := 0
		for f in career.comp_fixtures(comp.id):
			first = mini(first, f.date)
			last = maxi(last, f.date)
		if first < 999999 and d >= first - CALLUP_DAYS and d <= last:
			return {"until": last, "what": comp.name}
	return {}


## The next day a squad is named (the manager's must be ready by then), or -1.
static func next_naming(career: CareerState) -> int:
	var best := -1
	for w in windows(career.season) + windows(career.season + 1):
		var day := int(w[0]) - CALLUP_DAYS
		if day > career.date and (best < 0 or day < best):
			best = day
	return best


## The manager's squad as it's named: kept as he picked it, with any empty
## places filled by the best fit players (KEEPERS keepers at least).
static func _complete(career: CareerState, nat: Club) -> void:
	var squad: Array = nat.player_ids.filter(func(pid): return career.player(pid) != null and career.player(pid).nationality == nat.country)
	var keepers := squad.filter(func(pid): return career.player(pid).position == "GK").size()
	for p in eligible(career, nat.country):
		if squad.size() >= SQUAD:
			break
		if squad.has(p.id):
			continue
		var is_gk: bool = p.position == "GK"
		# Leave room for the keepers still needed.
		if not is_gk and SQUAD - squad.size() <= KEEPERS - keepers:
			continue
		squad.append(p.id)
		if is_gk:
			keepers += 1
	nat.player_ids = squad


## AUTO PICK on CALL UPS: the best squad when free to choose; once named, only
## the empty places are filled.
static func auto_pick(career: CareerState) -> void:
	var id := user_nation(career)
	if id == "":
		return
	var nat: Club = career.nations[id]
	if lock(career).is_empty():
		nat.player_ids = best_squad(career, nat.country)
	else:
		_complete(career, nat)


## The manager's scouting list for the national team (starred players).
static func scouted(career: CareerState) -> Array:
	return (career.manager.get("nat_scout", []) as Array).map(func(x): return int(x))


static func toggle_scout(career: CareerState, pid: int) -> void:
	var list := scouted(career)
	if list.has(pid):
		list.erase(pid)
	else:
		list.append(pid)
	career.manager["nat_scout"] = list
