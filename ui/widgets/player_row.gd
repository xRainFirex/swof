class_name PlayerRow
extends SlotControl
## One line of the squad list: shirt + number, name, position, stars, status.

const H := 15


func _init(s: SquadScreen, slot_index: int) -> void:
	squad = s
	slot = slot_index
	custom_minimum_size = Vector2(0, Ui.h(H))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_setup_touch()


## SWOS's squad list shading: the XI from teal to blue, the bench from purple
## to pink (stopping short of red, which marks unavailable players here).
static func swos_colour(slot: int) -> Color:
	if slot < Selection.XI:
		return Color.from_hsv(lerpf(0.47, 0.64, slot / 10.0), 0.72, 0.72)
	return Color.from_hsv(lerpf(0.74, 0.88, (slot - Selection.XI) / 6.0), 0.6, 0.68)


func _draw() -> void:
	var p := squad.player_at(slot)
	var w := size.x
	var h := size.y
	var club := squad.club

	var bg := Pal.PANEL
	if Ui.pc and slot < Selection.SIZE:
		bg = swos_colour(slot)
	elif slot < 11:
		bg = Pal.CYAN
	elif slot < 18:
		bg = Pal.PURPLE
	if p != null and not p.is_available():
		# Unavailable but still in the 18: must be swapped out before kick-off.
		bg = Pal.RED.darkened(0.25) if slot < Selection.SIZE else Pal.GREY
	if squad.selected == slot:
		bg = Pal.SELECT
	elif p != null and p.id == squad.highlight:
		bg = Pal.LIME.darkened(0.35)

	# Number cell with a kit-coloured shirt.
	Retro.bevel(self, Rect2(0, 0, 30, h), Pal.PANEL_DARK)
	if p != null:
		Retro.shirt(self, Vector2(2, floorf((h - 7) / 2.0)), club.kit1, club.kit2)
		Retro.text_in(self, Rect2(12, 0, 18, h), str(p.shirt), Color.WHITE, Retro.RIGHT, 8, true, 2)

	var name_w := w - 32 - 118
	Retro.gradient_bar(self, Rect2(32, 0, name_w, h), bg, bg.darkened(0.25))
	var name_text := p.display_name() if p != null else "- EMPTY -"
	Retro.text_in(self, Rect2(32, 0, name_w, h), name_text, Color.WHITE if p != null else Pal.DIM)
	if p != null and Retro.status_icon(p) != "":
		Retro.icon(self, Vector2(32 + name_w - 11, floorf((h - 7) / 2.0)), Retro.status_icon(p))

	var x := 32 + name_w + 2
	Retro.bevel(self, Rect2(x, 0, 22, h), Pal.PANEL_DARK)
	if p != null:
		var pos_col := Color.WHITE
		if slot < 11:
			match PositionFit.band(p.position, squad.sel.role(slot)):
				1: pos_col = Pal.AMBER
				2: pos_col = Pal.RED
		Retro.text_in(self, Rect2(x, 0, 22, h), p.position, pos_col, Retro.CENTER)
		Retro.stars(self, Vector2(x + 25, floorf((h - 7) / 2.0)), p.rating)
	x += 67
	var tail := Rect2(x, 0, w - x, h)
	if p != null:
		var status := p.status_text()
		if status != "":
			Retro.text_in(self, tail, status, Pal.AMBER if p.is_available() else Pal.RED, Retro.RIGHT, 8, true, 1)
		elif not p.loan_from.is_empty():
			Retro.text_in(self, tail, "LOAN", Pal.CYAN, Retro.RIGHT, 8, true, 1)
		elif p.youth and slot >= Selection.SIZE:
			Retro.text_in(self, tail, "YOUTH", Pal.LIME, Retro.RIGHT, 8, true, 1)
		elif slot < 11:
			Retro.text_in(self, tail, squad.sel.role(slot), Pal.DIM, Retro.RIGHT, 8, true, 1)
		elif slot < 18:
			Retro.text_in(self, tail, "SUB", Pal.DIM, Retro.RIGHT, 8, true, 1)
