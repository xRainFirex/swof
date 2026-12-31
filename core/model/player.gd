class_name Player
extends RefCounted

var id: int = 0
var club_id: String = ""
var first_name: String = ""
var last_name: String = ""
var shirt: int = 0
var position: String = "CM"
## Star rating 0.5..5.0 in half-star steps.
var rating: float = 2.5
## Hidden ceiling young players grow towards (never shown). -1 = not rolled
## yet (older saves: PlayerGenerator.ensure_potential).
var potential: float = -1.0
var age: int = 25
var value: int = 0
var wage: int = 0
## {type, severity, days} or empty when fit.
var injury: Dictionary = {}
## Days left on a knock: can still play, slightly below par, and more likely
## to pick up a proper injury.
var knock: int = 0
## Emergency youth call-up, sent back once the squad has enough fit players.
var youth: bool = false
## On loan from this club (emergency keeper, SquadCover); "" = his own player.
var loan_from: String = ""
## Matches still to serve.
var suspended: int = 0
## Yellow cards towards the next league accumulation ban.
var league_yellows: int = 0
## Nations code, e.g. "SCO".
var nationality: String = "SCO"
## comp_id -> PlayerSeasonStats stats row (current season)
var stats: Dictionary = {}
## Past seasons, oldest first: PlayerSeasonStats history rows (season 0 = before the game).
var history: Array = []


func display_name() -> String:
	# Pack players can go by one name (no first name).
	if first_name == "":
		return last_name.to_upper()
	return ("%s. %s" % [first_name.left(1), last_name]).to_upper()


func is_available() -> bool:
	return injury.is_empty() and suspended == 0


func status_text() -> String:
	if not injury.is_empty():
		return "INJ " + Injuries.duration_text(int(injury["days"]))
	if suspended > 0:
		return "SUS %d" % suspended
	if knock > 0:
		return "KNOCK " + Injuries.duration_text(knock)
	return ""



func comp_stats(comp_id: String) -> Array:
	if not stats.has(comp_id):
		stats[comp_id] = PlayerSeasonStats.blank()
	return stats[comp_id]


## Fields at their default are left out, and history rows are stored as
## arrays (PlayerSeasonStats.pack_row): with 35,000 players that halves the
## save. Returns fresh copies, so a save can be written while the game runs on.
func to_dict() -> Dictionary:
	var d := {
		"id": id, "club": club_id, "fn": first_name, "ln": last_name, "no": shirt,
		"pos": position, "rat": rating, "age": age, "val": value, "wage": wage,
		"nat": nationality, "pot": potential,
	}
	if not injury.is_empty():
		d["inj"] = injury.duplicate()
	if suspended != 0:
		d["sus"] = suspended
	if league_yellows != 0:
		d["ly"] = league_yellows
	if knock != 0:
		d["kn"] = knock
	if youth:
		d["yth"] = true
	if loan_from != "":
		d["loan"] = loan_from
	if not stats.is_empty():
		var st := {}
		for comp_id in stats:
			st[comp_id] = PlayerSeasonStats.pack(stats[comp_id])
		d["stats"] = st
	if not history.is_empty():
		d["hist"] = history.map(PlayerSeasonStats.pack_row)
	return d


static func from_dict(d: Dictionary) -> Player:
	var p := Player.new()
	p.id = int(d["id"])
	p.club_id = d["club"]
	p.first_name = d["fn"]
	p.last_name = d["ln"]
	p.shirt = int(d["no"])
	p.position = d["pos"]
	p.rating = float(d["rat"])
	p.age = int(d["age"])
	p.value = int(d["val"])
	p.wage = int(d["wage"])
	var inj: Dictionary = d.get("inj", {})
	if not inj.is_empty():
		p.injury = {"type": inj["type"], "severity": inj["severity"], "days": int(inj["days"])}
	p.suspended = int(d.get("sus", 0))
	p.knock = int(d.get("kn", 0))
	p.youth = bool(d.get("yth", false))
	p.potential = float(d.get("pot", -1.0))
	p.loan_from = d.get("loan", "")
	p.nationality = d.get("nat", "SCO")
	for h in d.get("hist", []):
		p.history.append(PlayerSeasonStats.history_from_dict(h))
	p.league_yellows = int(d.get("ly", 0))
	var st: Dictionary = d.get("stats", {})
	for comp_id in st:
		p.stats[comp_id] = PlayerSeasonStats.from_dict(st[comp_id])
	return p
