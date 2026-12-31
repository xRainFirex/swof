class_name CareerState
extends RefCounted
## Everything that makes up a saved career. Invariant: `date` is always the next
## matchday (the earliest date with unplayed fixtures), or the last played date
## once the season is over.

## 2: 25-man squads with 3 keepers, play-offs, season history.
## 3: every UEFA nation, global 0.1-step ratings.
const VERSION := 3
const MAX_NEWS := 30

var seed: int = 0
var season: int = 2026
var user_club: String = ""
var date: int = 0
var next_player_id: int = 1
var clubs: Dictionary = {}        # id -> Club
var players: Dictionary = {}      # int id -> Player
var comps: Dictionary = {}        # id -> Competition
var fixtures: Array = []          # Fixture, index == id
var reports: Dictionary = {}      # str(fixture id) -> report dict (user club matches only)
var news: Array = []              # newest first
## Previous season's Premiership top five (League Cup byes); empty = use Cups.PREV_TOP5.
var lc_byes: Array = []
## One summary per completed season (see SeasonRollover).
var history: Array = []
## The user: {"name", "nat" (Nations code), "sex" ("M"/"F")}.
var manager: Dictionary = {"name": "MANAGER", "nat": "SCO", "sex": "M"}
## Transfer market state (see Transfers.blank()).
var transfers: Dictionary = Transfers.blank()
## UEFA coefficients: {"cc": {country: [5 seasons]}, "clubs": {id: [5 seasons]}}.
var euro: Dictionary = {}
## National teams (Intl), "NAT_<code>" -> Club. Kept out of `clubs` so the club
## game never sees them; club() still finds them.
var nations: Dictionary = {}
## International football that carries between seasons (IntlComps): a
## preliminary round's losers, this cycle's qualifiers, tournament winners.
var intl: Dictionary = {}

## Lookup indexes over `fixtures` (not saved; rebuilt whenever they fall out of step).
var _by_date: Dictionary = {}
var _by_club: Dictionary = {}
var _indexed := 0


func club(id: String) -> Club:
	var c: Club = clubs.get(id)
	return c if c != null else nations.get(id)


func player(pid: int) -> Player:
	return players.get(pid)


## A player leaves the game (released, retired, a youth back to the youth team,
## a loan keeper gone home): out of the players and out of any national squad
## or line-up that had called him up. His club's own list is the caller's.
func drop_player(pid: int) -> void:
	players.erase(pid)
	for nat in nations.values():
		if nat.player_ids.has(pid):
			nat.player_ids.erase(pid)
			for s in Selection.SIZE:
				if nat.selection.slots[s] == pid:
					nat.selection.slots[s] = -1


func club_players(club_id: String) -> Array:
	var out := []
	for pid in club(club_id).player_ids:
		out.append(players[pid])
	return out


func league_of(club_id: String) -> Competition:
	var cl: Club = clubs.get(club_id)
	if cl == null:
		return null
	var comp: Competition = comps.get(cl.league)
	if comp != null and comp.is_league() and comp.club_ids.has(club_id):
		return comp
	for c in comps.values():
		if c.is_league() and c.club_ids.has(club_id):
			return c
	return null


## A country's competitions in display order: leagues top down, then cups, then
## play-offs. Country "" is Europe (UCL, UEL, UECL).
func country_comps(code: String) -> Array:
	var leagues := []
	var cups := []
	var pos := []
	for c in comps.values():
		if c.country != code:
			continue
		if c.is_league():
			leagues.append(c)
		elif c.kind == "cup" or c.kind == "euro" or c.kind == "cont":
			cups.append(c)
		elif c.kind == "playoff":
			pos.append(c)
	leagues.sort_custom(func(a, b): return a.tier < b.tier if a.tier != b.tier else a.id < b.id)
	var spfl := ["PO_PREM", "PO_CHAMP", "PO_L1", "PO_L2"]
	pos.sort_custom(func(a, b): return spfl.find(a.id) < spfl.find(b.id) if spfl.has(a.id) and spfl.has(b.id) else a.id < b.id)
	return leagues + cups + pos


func add_fixture(comp: Competition, round: int, label: String, day: int, home: String, away: String) -> Fixture:
	var f := Fixture.new()
	f.id = fixtures.size()
	f.comp_id = comp.id
	f.round = round
	f.label = label
	f.date = day
	f.home = home
	f.away = away
	fixtures.append(f)
	comp.fixture_ids.append(f.id)
	if _indexed == fixtures.size() - 1:
		_index(f)
		_indexed += 1
	return f


## Rebuild the date / club indexes from `fixtures`.
func reindex() -> void:
	_by_date = {}
	_by_club = {}
	for f in fixtures:
		_index(f)
	_indexed = fixtures.size()


func _index(f: Fixture) -> void:
	if not _by_date.has(f.date):
		_by_date[f.date] = []
	_by_date[f.date].append(f)
	for id in [f.home, f.away]:
		if not _by_club.has(id):
			_by_club[id] = []
		_by_club[id].append(f)


func _check_index() -> void:
	if _indexed != fixtures.size():
		reindex()


func comp_fixtures(comp_id: String) -> Array:
	var comp: Competition = comps[comp_id]
	if comp.data.has("sched"):
		var s := sched(comp)
		var out := []
		for i in s.size() / SCHED_STRIDE:
			out.append(_stand_in(comp, s, i))
		return out
	var out := []
	for fid in comp.fixture_ids:
		out.append(fixtures[fid])
	return out


# --- compact schedules ------------------------------------------------------------------
# A background league (Background) keeps its season as comp.data["sched"]:
# SCHED_STRIDE ints a match - round, date, home and away (indexes into
# club_ids), home and away goals (-1 = not played yet) - in date order, with
# comp.data["sched_at"] the first match not yet played. A Fixture object costs
# about 1.8 KB and the background leagues have 40,000 matches a season.
# comp_fixtures and club_fixtures hand out stand-in Fixtures (id < 0) made on
# the spot, so tables, the season review and the rest read them as usual.

const SCHED_STRIDE := 6


## The schedule (packed arrays are copied on change: write back with set_sched).
func sched(comp: Competition) -> PackedInt32Array:
	var s = comp.data.get("sched", PackedInt32Array())
	if not s is PackedInt32Array:
		s = PackedInt32Array(s)  # Read from a save.
		comp.data["sched"] = s
	return s


func set_sched(comp: Competition, s: PackedInt32Array, at: int) -> void:
	comp.data["sched"] = s
	comp.data["sched_at"] = at


## The background leagues with a compact schedule this season.
func compact_comps() -> Array:
	return comps.values().filter(func(c): return c.data.has("sched"))


func _stand_in(comp: Competition, s: PackedInt32Array, i: int) -> Fixture:
	var b := i * SCHED_STRIDE
	var f := Fixture.new()
	f.id = -1 - i
	f.comp_id = comp.id
	f.round = s[b]
	f.label = "MATCHDAY %d" % s[b]
	f.date = s[b + 1]
	f.home = comp.club_ids[s[b + 2]]
	f.away = comp.club_ids[s[b + 3]]
	f.played = s[b + 4] >= 0
	f.hg = maxi(0, s[b + 4])
	f.ag = maxi(0, s[b + 5])
	return f


## Earliest date with an unplayed fixture, or -1 when the season is complete.
func next_matchday() -> int:
	_check_index()
	var best := -1
	var days: Array = _by_date.keys()
	days.sort()
	for day in days:
		for f in _by_date[day]:
			if not f.played:
				best = day
				break
		if best >= 0:
			break
	for comp in compact_comps():
		var s := sched(comp)
		var at := int(comp.data.get("sched_at", 0))
		if at * SCHED_STRIDE < s.size():
			var d: int = s[at * SCHED_STRIDE + 1]
			if best < 0 or d < best:
				best = d
	return best


func fixtures_on(day: int) -> Array:
	_check_index()
	return _by_date.get(day, []).duplicate()


## A club's fixtures in date order; `real_only` leaves out its compact league
## schedule's stand-ins (for code that moves or indexes fixtures).
func club_fixtures(club_id: String, real_only: bool = false) -> Array:
	_check_index()
	var out: Array = _by_club.get(club_id, []).duplicate()
	# Its league's matches, if that's a compact schedule.
	var cl: Club = clubs.get(club_id)
	if not real_only and cl != null and comps.has(cl.league) and comps[cl.league].data.has("sched"):
		var comp: Competition = comps[cl.league]
		var idx := comp.club_ids.find(club_id)
		var s := sched(comp)
		for i in s.size() / SCHED_STRIDE:
			if s[i * SCHED_STRIDE + 2] == idx or s[i * SCHED_STRIDE + 3] == idx:
				out.append(_stand_in(comp, s, i))
	out.sort_custom(func(a, b): return a.date < b.date if a.date != b.date else a.id < b.id)
	return out


## world: other clubs' news (WORLD NEWS on the hub); else it's about the
## manager's own club (TEAM NEWS).
## While set (an Array; not saved), the team's news is copied into it too:
## SeasonRollover collects the summer's for the hub's start-of-season popup.
var news_capture = null


func add_news(text: String, world: bool = false) -> void:
	if news_capture != null and not world:
		news_capture.append(text.to_upper())
	var n := {"d": date, "t": text.to_upper()}
	if world:
		n["w"] = true
	news.push_front(n)
	# Keep MAX_NEWS of each kind, so world news never crowds out the team's.
	var kept := 0
	for i in news.size():
		if news[i].get("w", false) == world:
			kept += 1
			if kept > MAX_NEWS:
				news.remove_at(i)
				break


func to_dict() -> Dictionary:
	var cl := []
	for c in clubs.values():
		cl.append(c.to_dict(c.id == user_club))
	var pl := []
	for p in players.values():
		pl.append(p.to_dict())
	var co := []
	for c in comps.values():
		co.append(c.to_dict())
	var fx := []
	for f in fixtures:
		fx.append(f.to_dict())
	var nat := []
	for n in nations.values():
		nat.append(n.to_dict())
	return {
		"version": VERSION, "seed": seed, "season": season, "user": user_club, "date": date,
		"next_pid": next_player_id, "clubs": cl, "players": pl, "comps": co, "fixtures": fx,
		"reports": reports, "news": news, "lc_byes": lc_byes, "history": history, "manager": manager,
		"tr": transfers, "eu": euro, "nat": nat, "intl": intl,
	}


## Builds the career from a parsed save. Uses `d` up: its player and fixture
## lists are emptied (pass a copy to keep them).
static func from_dict(d: Dictionary) -> CareerState:
	var c := CareerState.new()
	c.seed = int(d["seed"])
	c.season = int(d["season"])
	c.user_club = d["user"]
	c.date = int(d["date"])
	c.next_player_id = int(d["next_pid"])
	for cd in d["clubs"]:
		var club := Club.from_dict(cd)
		c.clubs[club.id] = club
	var rebuild := {}
	for cd in d["clubs"]:
		if not cd.has("pids"):
			rebuild[cd["id"]] = true
	# The big lists are emptied as they're read (`d` is used up): the parsed
	# save and the rebuilt career together were the game's memory peak.
	var pl: Array = d["players"]
	for i in pl.size():
		var p := Player.from_dict(pl[i])
		pl[i] = null
		c.players[p.id] = p
		if rebuild.has(p.club_id):
			c.clubs[p.club_id].player_ids.append(p.id)
	pl.clear()
	for cd in d["comps"]:
		var comp := Competition.from_dict(cd)
		c.comps[comp.id] = comp
	var fx: Array = d["fixtures"]
	for i in fx.size():
		c.fixtures.append(Fixture.from_dict(fx[i]))
		fx[i] = null
	fx.clear()
	c.reports = _restore_ints(d.get("reports", {}))
	for n in d.get("news", []):
		var item := {"d": int(n["d"]), "t": n["t"]}
		if n.get("w", false):
			item["w"] = true
		c.news.append(item)
	c.lc_byes = d.get("lc_byes", []).duplicate()
	c.history = _restore_ints(d.get("history", []))
	var m: Dictionary = d.get("manager", {})
	if not m.is_empty():
		c.manager = CareerState._restore_ints(m)
		for k in ["name", "nat", "sex"]:
			if not c.manager.has(k):
				c.manager[k] = {"name": "MANAGER", "nat": "SCO", "sex": "M"}[k]
		if c.manager.has("conf"):
			c.manager["conf"] = float(c.manager["conf"])
	c.transfers = Transfers.from_dict(d.get("tr", {}))
	c.euro = CareerState._restore_ints(d.get("eu", {}))
	c.intl = CareerState._restore_ints(d.get("intl", {}))
	for nd in d.get("nat", []):
		var n := Club.from_dict(nd)
		c.nations[n.id] = n
	Standing.refresh(c)
	return c


## JSON turns every number into a float; put whole numbers back to ints so
## stored match reports look exactly as the engine produced them. Match ratings
## are the one float field and are snapped back to one decimal.
static func _restore_ints(v: Variant, key: String = "") -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			if key == "rating":
				return snappedf(v, 0.1)
			return int(v) if v == floorf(v) else v
		TYPE_ARRAY:
			var out := []
			for x in v:
				out.append(_restore_ints(x, key))
			return out
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = _restore_ints(v[k], k)
			return out
	return v
