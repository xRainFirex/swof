class_name SwosTheme
extends RefCounted
## Global Theme built in code so it can use the runtime pixel font.


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = PixelFont.get_font()
	t.default_font_size = PixelFont.BASE_SIZE

	t.set_color("font_color", "Label", Color.WHITE)
	t.set_color("font_shadow_color", "Label", Pal.SHADOW)
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("line_spacing", "Label", 2)

	t.set_constant("separation", "VBoxContainer", 2)
	t.set_constant("separation", "HBoxContainer", 2)
	t.set_constant("h_separation", "GridContainer", 2)
	t.set_constant("v_separation", "GridContainer", 2)

	var track := StyleBoxFlat.new()
	track.bg_color = Pal.PANEL_DARK
	track.content_margin_left = 2
	track.content_margin_right = 2
	var grab := StyleBoxFlat.new()
	grab.bg_color = Pal.AMBER
	var grab_hi := StyleBoxFlat.new()
	grab_hi.bg_color = Pal.ORANGE.lightened(0.2)
	for s in ["scroll", "scroll_focus"]:
		t.set_stylebox(s, "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab_hi)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab_hi)
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	return t
