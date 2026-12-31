class_name PositionFit
extends RefCounted
## How well a player's natural position suits the role he is asked to play.
## Effective rating = star rating * fit.

const FIT := {
	"GK": {"GK": 1.0},
	"RB": {"RB": 1.0, "LB": 0.8, "CB": 0.8, "RM": 0.8, "RW": 0.65, "CM": 0.65, "LM": 0.6},
	"LB": {"LB": 1.0, "RB": 0.8, "CB": 0.8, "LM": 0.8, "LW": 0.65, "CM": 0.65, "RM": 0.6},
	"CB": {"CB": 1.0, "RB": 0.75, "LB": 0.75, "CM": 0.7},
	"CM": {"CM": 1.0, "AMC": 0.85, "RM": 0.8, "LM": 0.8, "CB": 0.7, "RW": 0.65, "LW": 0.65, "ST": 0.65, "RB": 0.6, "LB": 0.6},
	"RM": {"RM": 1.0, "RW": 0.9, "LM": 0.8, "CM": 0.8, "AMC": 0.7, "RB": 0.75, "LW": 0.7},
	"LM": {"LM": 1.0, "LW": 0.9, "RM": 0.8, "CM": 0.8, "AMC": 0.7, "LB": 0.75, "RW": 0.7},
	"RW": {"RW": 1.0, "RM": 0.9, "LW": 0.85, "ST": 0.75, "AMC": 0.75, "LM": 0.7, "CM": 0.65},
	"LW": {"LW": 1.0, "LM": 0.9, "RW": 0.85, "ST": 0.75, "AMC": 0.75, "RM": 0.7, "CM": 0.65},
	"ST": {"ST": 1.0, "AMC": 0.75, "RW": 0.75, "LW": 0.75, "CM": 0.6, "RM": 0.55, "LM": 0.55},
	# The playmaker behind the strikers (4-2-3-1, the diamond's tip).
	"AMC": {"AMC": 1.0, "CM": 0.85, "ST": 0.8, "RW": 0.75, "LW": 0.75, "RM": 0.75, "LM": 0.75},
}

const GOOD := 0.95
const OK := 0.75


## Full fit row for a natural position, every role filled in (cached).
static var _rows: Dictionary = {}


static func row(natural: String) -> Dictionary:
	if not _rows.has(natural):
		var r := {}
		for role in Positions.ALL:
			r[role] = fit(natural, role)
		_rows[natural] = r
	return _rows[natural]


static func fit(natural: String, role: String) -> float:
	if role == "" or natural == role:
		return 1.0
	var row: Dictionary = FIT.get(natural, {})
	if row.has(role):
		return row[role]
	if role == "GK" or natural == "GK":
		return 0.2
	return 0.5


## 0 = natural, 1 = passable, 2 = badly out of position.
static func band(natural: String, role: String) -> int:
	var f := fit(natural, role)
	if f >= GOOD:
		return 0
	if f >= OK:
		return 1
	return 2
