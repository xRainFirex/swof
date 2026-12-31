class_name CountryRow
extends Control
## Tappable list row: a nation's flag, a name and a right-hand note.

signal pressed

var code: String
var title: String
var note: String
var bg: Color
var fg: Color
var _tap := Tap.new()


func _init(country_code: String, text: String, right: String = "", colour: Color = Pal.PANEL, text_colour: Color = Color.WHITE) -> void:
	code = country_code
	title = text
	note = right
	bg = colour
	fg = text_colour
	custom_minimum_size = Vector2(0, Ui.h(16))
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(e: InputEvent) -> void:
	if _tap.released(self, e):
		pressed.emit()


func _draw() -> void:
	var w := size.x
	var h := size.y
	Retro.bevel(self, Rect2(0, 0, 22, h), Pal.PANEL_DARK)
	Retro.flag(self, Rect2(3, floorf((h - 9) / 2.0), 15, 9), code)
	Retro.gradient_bar(self, Rect2(24, 0, w - 24, h), bg, bg.darkened(0.25))
	Retro.text_in(self, Rect2(24, 0, w - 24, h), title, fg)
	if note != "":
		Retro.text_in(self, Rect2(24, 0, w - 24, h), note, Pal.DIM, Retro.RIGHT)
