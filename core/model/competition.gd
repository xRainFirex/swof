class_name Competition
extends RefCounted
## A league or cup competition. Tables are always rebuilt
## from fixtures, so only the structure is stored here.

var id: String = ""
var name: String = ""
var short_name: String = ""
var kind: String = "league"
var tier: int = 0
## Nations code ("" for European competitions).
var country: String = "SCO"
var club_ids: Array = []
var fixture_ids: Array = []
## Premiership: the split happens after this round (0 = no split).
var split_round: int = 0
var split_done: bool = false
## Premiership after the split: [[top six ids], [bottom six ids]].
## League Cup: the eight group-stage groups.
var groups: Array = []
## Cup state: knockout round definitions, draw progress, winner (see Cups).
var data: Dictionary = {}


func is_league() -> bool:
	return kind == "league"


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "short": short_name, "kind": kind, "tier": tier, "country": country,
		"clubs": club_ids.duplicate(), "fx": fixture_ids.duplicate(),
		"split": split_round, "split_done": split_done, "groups": groups.duplicate(true),
		"data": data.duplicate(true),
	}


static func from_dict(d: Dictionary) -> Competition:
	var c := Competition.new()
	c.id = d["id"]
	c.name = d["name"]
	c.short_name = d["short"]
	c.kind = d["kind"]
	c.tier = int(d["tier"])
	c.country = d.get("country", "SCO")
	c.club_ids = d["clubs"].duplicate()
	for fid in d["fx"]:
		c.fixture_ids.append(int(fid))
	c.split_round = int(d.get("split", 0))
	c.split_done = bool(d.get("split_done", false))
	c.groups = d.get("groups", []).duplicate(true)
	c.data = CareerState._restore_ints(d.get("data", {}))
	return c
