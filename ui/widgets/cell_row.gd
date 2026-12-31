class_name CellRow
extends Control
## A table row described as data. Each cell is a Dictionary:
##   x      left edge in px (xf: fraction of width, xr: px in from the right edge)
##   w      width in px; <= 0 means "to the right edge minus |w|"
##   t      text                        bg  background Color (omit for none)
##   fg     text Color (default white)  al  Retro.LEFT/CENTER/RIGHT
##   icon   icon name drawn instead of / before text
## Optional `on_press` Callable makes the row tappable.

signal pressed

var cells: Array = []
var hover := false


func _init(c: Array = [], h: int = 12) -> void:
	cells = c
	custom_minimum_size = Vector2(0, Ui.h(h))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func make_pressable() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))


func _set_hover(v: bool) -> void:
	hover = v
	queue_redraw()


var _tap := Tap.new()


func _gui_input(e: InputEvent) -> void:
	if _tap.released(self, e):
		pressed.emit()


func _draw() -> void:
	for c in cells:
		var x: float = c.get("x", 0)
		var w: float = c.get("w", 0)
		if c.has("xf"):
			x = floorf(c["xf"] * size.x)
		if c.has("xr"):
			x = size.x - c["xr"]
		if c.has("wf"):
			w = floorf(c["wf"] * size.x)
		elif w <= 0:
			w = size.x - x + w
		var r := Rect2(x, 0, w, size.y)
		if c.has("bg"):
			var bgc: Color = c["bg"]
			if hover:
				bgc = bgc.lightened(0.15)
			Retro.bevel(self, r, bgc)
		if c.has("icon"):
			Retro.icon(self, Vector2(x + 2, floorf((size.y - 7) / 2.0)), c["icon"])
		if c.has("t"):
			Retro.text_in(self, r, str(c["t"]), c.get("fg", Color.WHITE), c.get("al", Retro.LEFT), 8, Pal.lum(c.get("fg", Color.WHITE)) > 0.3, c.get("pad", 3))
