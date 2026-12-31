class_name PlayerInfoRow
extends Control
## Read-only squad line (other clubs, youth etc.): shirt + number, name,
## position, stars, age and status. Tap to open the player's profile.

signal pressed(pid: int)

var p: Player
var club: Club
## The manager's national team: 1 = eligible (name in yellow, his flag),
## 2 = called up (a green bar too). 0 = nothing to mark.
var nat_mark := 0
var _tap := Tap.new()


func _init(player: Player, c: Club) -> void:
	p = player
	club = c
	custom_minimum_size = Vector2(0, Ui.h(15))
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(e: InputEvent) -> void:
	if _tap.released(self, e):
		pressed.emit(p.id)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var y := floorf((h - 7) / 2.0)
	Retro.bevel(self, Rect2(0, 0, 30, h), Pal.PANEL_DARK)
	Retro.shirt(self, Vector2(2, y), club.kit1, club.kit2)
	Retro.text_in(self, Rect2(12, 0, 18, h), str(p.shirt), Color.WHITE, Retro.RIGHT, 8, true, 2)
	var bg := Pal.CYAN if p.is_available() else Pal.GREY
	if nat_mark == 2:
		bg = Pal.GREEN.darkened(0.15)
	var name_w := w - 32 - 118
	Retro.gradient_bar(self, Rect2(32, 0, name_w, h), bg, bg.darkened(0.25))
	Retro.text_in(self, Rect2(32, 0, name_w, h), p.display_name(), Pal.YELLOW if nat_mark > 0 else Color.WHITE)
	var icon_x := 32 + name_w - 11
	if Retro.status_icon(p) != "":
		Retro.icon(self, Vector2(icon_x, y), Retro.status_icon(p))
		icon_x -= 14
	if nat_mark > 0:
		Retro.flag(self, Rect2(icon_x - 2, y, 12, 7), p.nationality)
	var x := 32 + name_w + 2
	Retro.bevel(self, Rect2(x, 0, 22, h), Pal.PANEL_DARK)
	Retro.text_in(self, Rect2(x, 0, 22, h), p.position, Color.WHITE, Retro.CENTER)
	Retro.stars(self, Vector2(x + 25, y), p.rating)
	var tail := Rect2(x + 67, 0, w - x - 67, h)
	var status := p.status_text()
	if status != "":
		Retro.text_in(self, tail, status, Pal.AMBER if p.is_available() else Pal.RED, Retro.RIGHT, 8, true, 1)
	else:
		Retro.text_in(self, tail, ("YTH " if p.youth else "") + str(p.age), Pal.DIM, Retro.RIGHT, 8, true, 1)
