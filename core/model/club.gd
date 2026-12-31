class_name Club
extends RefCounted

## Opening bank balance = reputation^2 * this.
const STARTING_CASH_PER_REP2 := 1500

var id: String = ""
var name: String = ""
var short_name: String = ""
var stadium: String = ""
var capacity: int = 0
var tier: int = 1
## Nations code and league id (World.league); tier is the level within the country.
var country: String = "SCO"
var league: String = ""
var kit1: Color = Color.WHITE
var kit2: Color = Color.BLACK
## Away (change) kit: shirt and trim (Kits).
var away1: Color = Color.WHITE
var away2: Color = Color.BLACK
var reputation: int = 50
## Reputation change at the last season's end (Standing.drift).
var rep_trend: int = 0
## This club's own lift above its country's reputation ceiling, earned in Europe.
var euro_lift: int = 0
## The board's ticket price multiplier (Stadium.ticket).
var ticket_mult: float = 1.0
## The club's pay level: wages follow its income (Finance.review_wages).
var wage_level: float = 1.0
## Ground book-keeping (Stadium): this season's gates {g, so, ta, att, dem}, the
## sell-out streak, a building project {proj}, loan {debt, repay}.
var ground: Dictionary = {}
var balance: int = 0
## This season's money by Finance category, and past seasons' ledgers.
var fin: Dictionary = {}
var fin_history: Array = []
var player_ids: Array = []
var selection: Selection = Selection.new()
## The usual player level when it isn't set by reputation (a nation's
## home-based pool, HomePools); -1 otherwise.
var level: float = -1.0
## A background club (Background): no players yet, results from its strength.
var bg := false


## Build from a World club definition (see World._club_def).
static func from_def(d: Dictionary) -> Club:
	var c := Club.new()
	c.id = d["id"]
	c.name = d["name"]
	c.short_name = d["short"]
	c.stadium = d["stadium"]
	c.capacity = int(d["capacity"])
	c.tier = int(d["tier"])
	c.kit1 = Color(d["kit1"])
	c.kit2 = Color(d["kit2"])
	var away: Array = [Color(d["away1"]), Color(d["away2"])] if d.has("away1") else Kits.default_away(c.kit1, c.kit2)
	c.away1 = away[0]
	c.away2 = away[1]
	c.reputation = int(d["rep"])
	c.country = d.get("country", "SCO")
	c.league = d.get("league", "")
	c.balance = c.reputation * c.reputation * STARTING_CASH_PER_REP2
	c.fin = Finance.blank_ledger()
	c.bg = bool(d.get("bg", false))
	return c


## `squad` false (computer clubs) leaves out the squad list and team
## selection: the squad is rebuilt from the players' clubs on load
## (CareerState.from_dict) and computer sides re-pick before every match anyway.
func to_dict(squad := true) -> Dictionary:
	var d := {
		"id": id, "name": name, "short": short_name, "stadium": stadium, "capacity": capacity,
		"tier": tier, "kit1": kit1.to_html(false), "kit2": kit2.to_html(false),
		"away1": away1.to_html(false), "away2": away2.to_html(false), "rep": reputation,
		"country": country, "league": league, "rt": rep_trend, "el": euro_lift, "tm": ticket_mult, "wl": wage_level, "gr": ground.duplicate(true),
		"bal": balance, "fin": fin.duplicate(), "fin_hist": fin_history.duplicate(true),
	}
	if squad:
		d["pids"] = player_ids.duplicate()
		d["sel"] = selection.to_dict()
	if level >= 0.0:
		d["lv"] = level
	if bg:
		d["bg"] = true
	return d


static func from_dict(d: Dictionary) -> Club:
	if not d.has("away1"):
		# Saved before away kits: take the kit from the world data.
		for wd in World.club_defs_of(d.get("country", "SCO")):
			if wd["id"] == d["id"] and wd.has("away1"):
				d = d.duplicate()
				d["away1"] = wd["away1"]
				d["away2"] = wd["away2"]
	var c := from_def(d)
	c.balance = int(d.get("bal", c.balance))
	c.rep_trend = int(d.get("rt", 0))
	c.euro_lift = int(d.get("el", 0))
	c.ticket_mult = float(d.get("tm", 1.0))
	c.wage_level = float(d.get("wl", 1.0))
	c.level = float(d.get("lv", -1.0))
	c.bg = bool(d.get("bg", false))
	c.ground = CareerState._restore_ints(d.get("gr", {}))
	if c.ground.has("scale"):
		c.ground["scale"] = float(c.ground["scale"])
	c.player_ids = []
	for pid in d.get("pids", []):
		c.player_ids.append(int(pid))
	c.selection = Selection.from_dict(d.get("sel", {}))
	var f: Dictionary = d.get("fin", {})
	for k in Finance.CATEGORIES:
		c.fin[k] = int(f.get(k, 0))
	c.fin_history = CareerState._restore_ints(d.get("fin_hist", []))
	return c
