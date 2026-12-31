class_name Positions
extends RefCounted
## Position codes and groupings. Positions are stored as plain strings so they
## serialise cleanly to JSON.

const ALL := ["GK", "RB", "LB", "CB", "RM", "LM", "CM", "AMC", "RW", "LW", "ST"]

## Sort order used for squad lists (back to front, right to left).
const ORDER := {"GK": 0, "RB": 1, "CB": 2, "LB": 3, "RM": 4, "CM": 5, "LM": 6, "AMC": 7, "RW": 8, "ST": 9, "LW": 10}


static func is_gk(pos: String) -> bool:
	return pos == "GK"


static func is_def(pos: String) -> bool:
	return pos == "RB" or pos == "LB" or pos == "CB"


static func is_mid(pos: String) -> bool:
	return pos == "RM" or pos == "LM" or pos == "CM" or pos == "AMC"


static func is_att(pos: String) -> bool:
	return pos == "RW" or pos == "LW" or pos == "ST"


static func order(pos: String) -> int:
	return ORDER.get(pos, 99)
