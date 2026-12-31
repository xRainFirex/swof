class_name Tap
extends RefCounted
## Tap detection for list rows inside a ScrollContainer. A row moves with the
## list under the finger, so comparing positions inside the row can't tell a
## tap from a scroll. A press is a tap only if the finger stayed put on the
## screen, the list didn't scroll in between, and the list wasn't still moving
## (a flick) when it was touched: touching a moving list just stops it.
##
##   var tap := Tap.new()
##   func _gui_input(e): if tap.released(self, e): pressed.emit()

## Screen movement (logical pixels) that turns a press into a scroll.
const SLOP := 6.0
## A list that scrolled this recently (ms) was still moving when touched.
const SETTLE_MS := 150

var _down := false
var _at := Vector2.ZERO
var _scroll := Vector2.ZERO
var _list: ScrollContainer


## Feed every _gui_input event; true on the release that completes a tap.
func released(c: Control, e: InputEvent) -> bool:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_list = _scroll_parent(c)
			_down = not _moving(_list)
			_at = e.global_position
			_scroll = _offset(_list)
			return false
		var ok: bool = _down and e.global_position.distance_to(_at) < SLOP \
			and _offset(_list).distance_to(_scroll) < 2.0 and Rect2(Vector2.ZERO, c.size).has_point(e.position)
		_down = false
		return ok
	if e is InputEventMouseMotion and _down and e.global_position.distance_to(_at) >= SLOP:
		_down = false
	return false


## Forget a press (the row is being carried or the screen changed).
func cancel() -> void:
	_down = false


static func _scroll_parent(c: Control) -> ScrollContainer:
	var n := c.get_parent()
	while n != null:
		if n is ScrollContainer:
			_watch(n)
			return n
		n = n.get_parent()
	return null


static func _offset(s: ScrollContainer) -> Vector2:
	return Vector2(s.scroll_horizontal, s.scroll_vertical) if s != null else Vector2.ZERO


## When each list last scrolled, kept on the list itself.
static func _watch(s: ScrollContainer) -> void:
	if s.has_meta("tap_moved"):
		return
	s.set_meta("tap_moved", 0)
	var mark := func(_v: float): s.set_meta("tap_moved", Time.get_ticks_msec())
	s.get_v_scroll_bar().value_changed.connect(mark)
	s.get_h_scroll_bar().value_changed.connect(mark)


static func _moving(s: ScrollContainer) -> bool:
	return s != null and Time.get_ticks_msec() - int(s.get_meta("tap_moved", 0)) < SETTLE_MS
