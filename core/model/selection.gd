class_name Selection
extends RefCounted
## A matchday squad: slots 0-10 are the starting XI in formation-role order,
## slots 11-17 the named substitutes. -1 marks an empty slot.

const SIZE := 18
const XI := 11

var formation: String = "4-4-2"
var slots: Array = []


func _init() -> void:
	slots.resize(SIZE)
	slots.fill(-1)


func xi() -> Array:
	return slots.slice(0, XI)


func bench() -> Array:
	return slots.slice(XI, SIZE)


func role(slot: int) -> String:
	if slot < 0 or slot >= XI:
		return ""
	return Formations.roles(formation)[slot]


func to_dict() -> Dictionary:
	return {"f": formation, "s": slots.duplicate()}


static func from_dict(d: Dictionary) -> Selection:
	var s := Selection.new()
	s.formation = d.get("f", "4-4-2")
	var src: Array = d.get("s", [])
	for i in mini(src.size(), SIZE):
		s.slots[i] = int(src[i])
	return s
