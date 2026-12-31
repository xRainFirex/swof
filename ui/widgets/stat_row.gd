class_name StatRow
extends Control
## "12   SHOTS   8" with mirrored bars in each side's colours.

var label: String
var left: int
var right: int
var suffix: String
var lcol: Color
var rcol: Color


func _init(l: String, a: int, b: int, ca: Color, cb: Color, suf: String = "") -> void:
	label = l
	left = a
	right = b
	lcol = ca
	rcol = cb
	suffix = suf
	custom_minimum_size = Vector2(0, Ui.h(16))
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	var mid := w / 2.0
	var lw := 96.0
	Retro.bevel(self, Rect2(mid - lw / 2.0, 0, lw, h), Pal.PANEL_DARK)
	Retro.text_in(self, Rect2(mid - lw / 2.0, 0, lw, h), label, Pal.DIM, Retro.CENTER)
	Retro.text_in(self, Rect2(0, 0, 34, h), str(left) + suffix, Color.WHITE, Retro.LEFT, 8, true, 1)
	Retro.text_in(self, Rect2(w - 34, 0, 34, h), str(right) + suffix, Color.WHITE, Retro.RIGHT, 8, true, 1)
	var total := maxi(left + right, 1)
	var bar_max := mid - lw / 2.0 - 38
	var bh := 6.0
	var y := floorf((h - bh) / 2.0)
	var la := floorf(bar_max * left / total)
	var ra := floorf(bar_max * right / total)
	var lx := mid - lw / 2.0 - 2
	var rx := mid + lw / 2.0 + 2
	draw_rect(Rect2(lx - bar_max, y, bar_max, bh), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(rx, y, bar_max, bh), Color(0, 0, 0, 0.35))
	if la > 0:
		Retro.bevel(self, Rect2(lx - la, y, la, bh), lcol)
	if ra > 0:
		Retro.bevel(self, Rect2(rx, y, ra, bh), rcol)
