class_name Fixture
extends RefCounted

var id: int = 0
var comp_id: String = ""
var round: int = 0
var label: String = ""
var date: int = 0
var home: String = ""
var away: String = ""
var played: bool = false
var hg: int = 0
var ag: int = 0
var et: bool = false
## Penalty shootout score, -1 when there was none.
var ph: int = -1
var pa: int = -1


func involves(club_id: String) -> bool:
	return home == club_id or away == club_id


func opponent(club_id: String) -> String:
	return away if home == club_id else home


## Winning club id (penalties count), or "" for a draw / unplayed tie.
func winner() -> String:
	if not played:
		return ""
	if hg != ag:
		return home if hg > ag else away
	if ph >= 0 and ph != pa:
		return home if ph > pa else away
	return ""


## Goals for / against from one club's point of view.
func score_for(club_id: String) -> Vector2i:
	return Vector2i(hg, ag) if home == club_id else Vector2i(ag, hg)


## "W", "D" or "L" from one club's perspective (shootouts decide cup draws).
func result_for(club_id: String) -> String:
	var s := score_for(club_id)
	if s.x == s.y and ph >= 0:
		var p := Vector2i(ph, pa) if home == club_id else Vector2i(pa, ph)
		return "W" if p.x > p.y else "L"
	if s.x > s.y:
		return "W"
	if s.x < s.y:
		return "L"
	return "D"


func to_dict() -> Dictionary:
	# Unplayed fixtures and normal results leave the rest out (saves).
	var d := {"id": id, "c": comp_id, "r": round, "l": label, "d": date, "h": home, "a": away}
	if played:
		d["p"] = true
	if played or hg != 0 or ag != 0:
		d["hg"] = hg
		d["ag"] = ag
	if et:
		d["et"] = true
	if ph >= 0 or pa >= 0:
		d["ph"] = ph
		d["pa"] = pa
	return d


static func from_dict(d: Dictionary) -> Fixture:
	var f := Fixture.new()
	f.id = int(d["id"])
	f.comp_id = d["c"]
	f.round = int(d["r"])
	f.label = d["l"]
	f.date = int(d["d"])
	f.home = d["h"]
	f.away = d["a"]
	f.played = bool(d.get("p", false))
	f.hg = int(d.get("hg", 0))
	f.ag = int(d.get("ag", 0))
	f.et = bool(d.get("et", false))
	f.ph = int(d.get("ph", -1))
	f.pa = int(d.get("pa", -1))
	return f
