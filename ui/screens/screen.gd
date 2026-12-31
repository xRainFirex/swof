class_name Screen
extends Control
## Base for full-screen views. Router sets `params` before adding to the tree;
## subclasses build their layout in _ready().

var params: Dictionary = {}


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func career() -> CareerState:
	return GameState.career


## Full-screen margin + vertical stack that screens build into. In PC mode a
## plain screen sits in a centred column Ui.PC_COLUMN wide; `wide` screens
## (with their own landscape layout) get the whole width; column narrows it.
func make_root(margin: int = 4, sep: int = 3, wide: bool = false, column: int = Ui.PC_COLUMN) -> VBoxContainer:
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if Ui.pc:
		margin = maxi(margin, 8)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, margin)
	if Ui.pc and not wide:
		var centre := func():
			var wid: float = m.size.x if m.size.x > 0 else get_viewport_rect().size.x
			var side := maxi(margin, int((wid - column) / 2))
			m.add_theme_constant_override("margin_left", side)
			m.add_theme_constant_override("margin_right", side)
		m.resized.connect(centre)
		centre.call()
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	m.add_child(v)
	return v


## The SAVE | MENU | SETTINGS row pinned to the bottom of the hub and squad screens.
static func bottom_bar(parent: Node, here: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 3)
	parent.add_child(r)
	for item in [["SAVE", Pal.BLUE, func(): Router.goto("saves", {"mode": "save", "back": here})], ["MENU", Pal.RED, func():
				GameState.commit()
				Router.goto("menu")],
			["SETTINGS", Pal.PURPLE, func(): Router.goto("settings", {"back": here})]]:
		var b := SwosButton.new(item[0], item[1], 22)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(item[2])
		r.add_child(b)
	return r


## PC landscape layouts: a row of columns sharing the height, widths by
## stretch ratio. Returns the columns (VBoxes).
static func columns(parent: Node, ratios: Array, sep: int = 8) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", sep)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	var out := []
	for r in ratios:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_stretch_ratio = float(r)
		row.add_child(v)
		out.append(v)
	return out


static func btn(parent: Node, t: String, c: Color, cb: Callable, h: int = 20) -> SwosButton:
	var b := SwosButton.new(t, c, h)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


static func bar(parent: Node, t: String, bg: Color = Pal.TITLE, fg: Color = Pal.TITLE_TEXT, h: int = 14, shadow: bool = false) -> RetroBar:
	var b := RetroBar.new(t, bg, fg, h, shadow)
	parent.add_child(b)
	return b


static func label(parent: Node, t: String, col: Color = Color.WHITE, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = align
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


static func spacer(parent: Node, h: int = -1) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if h < 0:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		c.custom_minimum_size = Vector2(0, h)
	parent.add_child(c)
	return c


static func hrow(parent: Node, sep: int = 2) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	parent.add_child(h)
	return h


static func expand(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## A HOME button for a footer row: straight back to the hub from deep in the
## browsing screens (WORLD -> region -> nation -> league -> team -> player).
static func hub_btn(foot: Node, h: int = 24) -> void:
	if GameState.has_career():
		expand(btn(foot, "HOME", Pal.GREEN, func(): Router.goto("hub"), h)).size_flags_stretch_ratio = 0.6


## BACK and HOME side by side (HOME only when BACK doesn't already go there).
func back_row(parent: Node, back: Callable, h: int = 24, to_hub: bool = false) -> HBoxContainer:
	var foot := hrow(parent, 3)
	expand(btn(foot, "BACK", Pal.RED, back, h))
	if not to_hub:
		hub_btn(foot, h)
	return foot


## Vertically scrolling list; returns the inner VBox to add rows to.
static func scroll_list(parent: Node, sep: int = 1) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.scroll_deadzone = 6
	parent.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", sep)
	s.add_child(v)
	return v


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func ordinal(n: int) -> String:
	var suffix := "TH"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1: suffix = "ST"
			2: suffix = "ND"
			3: suffix = "RD"
	return "%d%s" % [n, suffix]
