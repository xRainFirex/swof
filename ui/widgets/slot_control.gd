class_name SlotControl
extends Control
## Base for anything that represents a squad slot (list rows and pitch tokens).
## Tap a slot to pick a player, then tap another to swap them -> `tapped(slot)`.
## Swipes pass through to the list's ScrollContainer (see Tap).
## Slots 0-10 are the XI, 11-17 the bench, 18+ reserves outside the 18.

signal tapped(slot: int)

var slot: int = -1
var squad: SquadScreen
var _tap := Tap.new()


func _setup_touch() -> void:
	# Let swipes reach the parent ScrollContainer.
	mouse_filter = Control.MOUSE_FILTER_PASS


func _gui_input(e: InputEvent) -> void:
	if _tap.released(self, e):
		tapped.emit(slot)
		accept_event()
