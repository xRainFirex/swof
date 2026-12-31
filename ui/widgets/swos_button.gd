class_name SwosButton
extends BaseButton
## Bevelled SWOS menu button.

var text: String = "":
	set(v):
		text = v
		queue_redraw()
var color: Color = Pal.AMBER:
	set(v):
		color = v
		queue_redraw()
var text_size: int = 8
var text_color: Color = Color.WHITE
var align: int = Retro.CENTER
## Blink to draw attention (bids waiting, a job offer).
var flash := false:
	set(v):
		flash = v
		set_process(v)
		queue_redraw()
var _blink := 0.0


func _init(t: String = "", c: Color = Pal.AMBER, h: int = 20) -> void:
	text = t
	color = c
	custom_minimum_size = Vector2(0, Ui.h(h))
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_process(false)


func _process(delta: float) -> void:
	var was := fmod(_blink, 0.5) < 0.25
	_blink += delta
	if was != (fmod(_blink, 0.5) < 0.25):
		queue_redraw()


func _draw() -> void:
	var c := color
	if flash and fmod(_blink, 0.5) < 0.25:
		c = c.lightened(0.45)
	if disabled:
		c = c.lerp(Pal.GREY, 0.7).darkened(0.3)
	elif is_hovered():
		c = c.lightened(0.12)
	var mode := get_draw_mode()
	var down := mode == DRAW_PRESSED or mode == DRAW_HOVER_PRESSED
	var r := Rect2(Vector2.ZERO, size)
	Retro.bevel(self, r, c, down)
	if down:
		r.position += Vector2.ONE
	Retro.text_in(self, r, text, Pal.DIM if disabled else text_color, align, text_size)
