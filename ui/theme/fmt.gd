class_name Fmt
extends RefCounted
## Text formatting shared by screens.

const POSITION_NAMES := {
	"GK": "GOALKEEPER", "RB": "RIGHT BACK", "LB": "LEFT BACK", "CB": "CENTRE BACK",
	"RM": "RIGHT MIDFIELD", "LM": "LEFT MIDFIELD", "CM": "CENTRAL MIDFIELD", "AMC": "ATTACKING MIDFIELD",
	"RW": "RIGHT WING", "LW": "LEFT WING", "ST": "STRIKER",
}


## £1.25M / £450K / £900
static func money(v: int) -> String:
	if v < 0:
		return "-" + money(-v)  # Not "£-,370,920".
	if v >= 1000000:
		var m := v / 1000000.0
		return "£%sM" % (("%.2f" % m).rstrip("0").rstrip("."))
	if v >= 10000:
		return "£%dK" % roundi(v / 1000.0)
	return "£" + ScoreHeader._thousands(v)


static func position_name(pos: String) -> String:
	return POSITION_NAMES.get(pos, pos)


static func season(s: int) -> String:
	return "%d/%02d" % [s, (s + 1) % 100]
