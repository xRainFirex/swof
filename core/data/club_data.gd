class_name ClubData
extends RefCounted
## Scottish league ids (the SPFL keeps its bespoke rules: split, play-offs,
## League Cup and Scottish Cup). Everything else lives in World.

const LEAGUES := [
	{"id": "PREM", "tier": 1, "name": "SCOTTISH DIVISION 1", "short": "DIVISION 1"},
	{"id": "CHAMP", "tier": 2, "name": "SCOTTISH DIVISION 2", "short": "DIVISION 2"},
	{"id": "L1", "tier": 3, "name": "SCOTTISH DIVISION 3", "short": "DIVISION 3"},
	{"id": "L2", "tier": 4, "name": "SCOTTISH DIVISION 4", "short": "DIVISION 4"},
]
const NON_LEAGUE := "SCO_NL"


## Every club in the world.
static func load_defs() -> Array:
	return World.club_defs()


static func league_name(tier: int) -> String:
	for l in LEAGUES:
		if l["tier"] == tier:
			return l["name"]
	return ""


## Scottish league id for a tier (tier 5 = non-league).
static func league_for_tier(tier: int) -> String:
	for l in LEAGUES:
		if l["tier"] == tier:
			return l["id"]
	return NON_LEAGUE
