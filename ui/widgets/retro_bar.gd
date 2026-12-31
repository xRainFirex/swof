class_name RetroBar
extends Control
## A non-interactive bevelled bar with a line of text (titles, section headers).

var text: String = "":
	set(v):
		text = v
		queue_redraw()
var bg: Color = Pal.TITLE
var fg: Color = Pal.TITLE_TEXT
var text_size: int = 8
var align: int = Retro.CENTER
var shadow: bool = false


func _init(t: String = "", b: Color = Pal.TITLE, f: Color = Pal.TITLE_TEXT, h: int = 14, sh: bool = false) -> void:
	text = t
	bg = b
	fg = f
	shadow = sh
	custom_minimum_size = Vector2(0, Ui.h(h))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	Retro.bevel(self, r, bg)
	Retro.text_in(self, r, text, fg, align, text_size, shadow)
