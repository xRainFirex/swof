class_name PitchToken
extends SlotControl
## A round kit-coloured token with the shirt number and surname underneath.
## Bigger on phones so it makes a decent touch target.

var R := 8
## Vertical centre of the disc inside the token; PitchView anchors on this.
var cy := 11


func _init(s: SquadScreen, slot_index: int) -> void:
	squad = s
	slot = slot_index
	R = 10 if Ui.phone else 8
	cy = R + 3
	size = Vector2(48 if Ui.phone else 54, cy + R + 13)
	custom_minimum_size = size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_setup_touch()


func _draw() -> void:
	var p := squad.player_at(slot)
	var club := squad.club
	var w := size.x
	var c := Vector2(w / 2.0, cy)
	if squad.selected == slot:
		draw_circle(c, R + 3, Pal.SELECT)
	elif p != null and p.id == squad.highlight:
		draw_circle(c, R + 3, Pal.LIME)
	draw_circle(c + Vector2(1, 1), R + 1, Pal.SHADOW)
	draw_circle(c, R + 1, Color(0.05, 0.05, 0.1))
	var num_rect := Rect2(0, cy - 8, w, 16)
	if p == null:
		draw_circle(c, R, Pal.GREY)
		Retro.text_in(self, num_rect, "?", Color.WHITE, Retro.CENTER)
		return
	var body := Pal.kit_bg(club) if p.is_available() else Pal.GREY
	draw_circle(c, R, Pal.kit_fg(club) if p.is_available() else Pal.GREY.darkened(0.3))
	draw_circle(c, R - 1, body)
	Retro.text_in(self, num_rect, str(p.shirt), Color.WHITE, Retro.CENTER, 8, true, 0)
	match PositionFit.band(p.position, squad.sel.role(slot)):
		1:
			draw_rect(Rect2(c.x + R - 1, c.y - R - 1, 4, 4), Pal.AMBER)
		2:
			draw_rect(Rect2(c.x + R - 1, c.y - R - 1, 4, 4), Pal.RED)
	if Retro.status_icon(p) != "":
		Retro.icon(self, Vector2(c.x - R - 5, c.y - R - 1), Retro.status_icon(p))
	Retro.text_in(self, Rect2(0, cy + R + 2, w, 10), p.last_name.to_upper(), Color.WHITE, Retro.CENTER, 8, true, 0)
