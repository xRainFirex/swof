class_name LineupRow
extends Control
## Post-match lineup line: shirt/number, name, role, event badges, rating /10.

signal pressed(pid: int)

var line: Dictionary
var club: Club
## [shirt, trim] worn in the match.
var kit: Array
var _tap := Tap.new()


func _init(l: Dictionary, c: Club, k: Array = []) -> void:
	line = l
	club = c
	kit = k if not k.is_empty() else Kits.home(c)
	custom_minimum_size = Vector2(0, Ui.h(13))
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _gui_input(e: InputEvent) -> void:
	if _tap.released(self, e):
		pressed.emit(int(line["pid"]))


func _draw() -> void:
	var w := size.x
	var h := size.y
	Retro.bevel(self, Rect2(0, 0, 28, h), Pal.PANEL_DARK)
	Retro.shirt(self, Vector2(2, floorf((h - 7) / 2.0)), kit[0], kit[1])
	Retro.text_in(self, Rect2(12, 0, 16, h), str(line["shirt"]), Color.WHITE, Retro.RIGHT, 8, true, 1)
	var started: bool = line["started"]
	var bg := Pal.CYAN if started else Pal.PURPLE
	var name_w := 100.0 if Ui.phone else 118.0
	Retro.gradient_bar(self, Rect2(30, 0, name_w, h), bg, bg.darkened(0.25))
	Retro.text_in(self, Rect2(30, 0, name_w, h), line["name"], Color.WHITE)
	Retro.bevel(self, Rect2(30 + name_w + 2, 0, 20, h), Pal.PANEL_DARK)
	Retro.text_in(self, Rect2(30 + name_w + 2, 0, 20, h), line["role"], Color.WHITE, Retro.CENTER, 8, true, 0)

	# Badges.
	var x := 30 + name_w + 25
	var y := floorf((h - 7) / 2.0)
	var badge_end := w - 34
	var badges := []
	for i in int(line["g"]):
		badges.append("ball")
	for i in int(line["og"]):
		badges.append("og")
	for i in int(line["a"]):
		badges.append("assist")
	if line["red"]:
		badges.append("second_yellow" if int(line["yel"]) >= 2 else "red")
	elif int(line["yel"]) > 0:
		badges.append("yellow")
	if not (line["inj"] as Dictionary).is_empty():
		badges.append("injury")
	elif int(line.get("knock", 0)) > 0:
		badges.append("knock")
	if line["motm"]:
		badges.append("star")
	for b in badges:
		if x + 8 > badge_end:
			break
		Retro.icon(self, Vector2(x, y), b)
		x += 9
	if line["sub_on"] and x + 22 <= badge_end:
		Retro.icon(self, Vector2(x, y), "sub_on")
		Retro.text(self, Vector2(x + 8, y), str(line["on_min"]), Pal.DIM, 8, true)
		x += 9 + Retro.text_width(str(line["on_min"])) + 2
	if line["sub_off"] and x + 22 <= badge_end:
		Retro.icon(self, Vector2(x, y), "sub_off")
		Retro.text(self, Vector2(x + 8, y), str(line["off_min"]), Pal.DIM, 8, true)

	var r: float = line["rating"]
	Retro.bevel(self, Rect2(w - 32, 0, 32, h), Pal.rating_color(r))
	Retro.text_in(self, Rect2(w - 32, 0, 32, h), "%.1f" % r, Color.WHITE, Retro.CENTER, 8, true, 0)
