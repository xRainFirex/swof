class_name CountryPicker
extends ColorRect
## A popup for choosing a country (the transfer and call-up LEAGUE filters):
## type to search, or narrow by region, then click one. ALL LEAGUES clears it.
##   CountryPicker.open(screen, codes, current, func(code): ...)
## `codes`: the countries on offer (others can't have any results).

signal picked(code: String)

var codes: Array
var current := ""
var region := ""
var search: LineEdit
var list: VBoxContainer
var region_btns := {}


static func open(host: Control, offer: Array, now: String, on_pick: Callable) -> CountryPicker:
	var p := CountryPicker.new()
	p.codes = offer
	p.current = now
	p.picked.connect(on_pick)
	host.add_child(p)
	return p


func _ready() -> void:
	color = Color(0, 0, 0, 0.65)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Pal.PANEL_DARK
	sb.border_color = Pal.TITLE
	sb.set_border_width_all(2)
	sb.set_content_margin_all(5)
	panel.add_theme_stylebox_override("panel", sb)
	var vp := get_viewport_rect().size
	panel.custom_minimum_size = Vector2(minf(420.0, vp.x - 12.0), minf(vp.y - 16.0, 320.0))
	centre.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	panel.add_child(v)
	Screen.bar(v, "CHOOSE A LEAGUE", Pal.TITLE, Pal.TITLE_TEXT, 14)
	search = LineEdit.new()
	search.placeholder_text = "TYPE TO SEARCH..."
	search.custom_minimum_size = Vector2(0, Ui.h(18))
	search.add_theme_color_override("font_color", Color.WHITE)
	search.text_changed.connect(func(_t): _fill())
	search.text_submitted.connect(func(_t): _pick_only())
	v.add_child(search)
	# Region filter: ALL plus each confederation (two rows on phones).
	var row := Screen.hrow(v, 2)
	var keys: Array = [""] + World.REGIONS.keys().filter(func(k): return k != "FIFA")
	for i in keys.size():
		if Ui.phone and i == 4:
			row = Screen.hrow(v, 2)
		var k: String = keys[i]
		var lbl := "ALL" if k == "" else str(World.REGIONS[k][0]).replace("NORTH & CENTRAL AMERICA", "N/C AMERICA").replace("SOUTH AMERICA", "S AMERICA")
		var b := Screen.expand(Screen.btn(row, lbl, Pal.PURPLE, func():
			region = k
			_fill(), 15)) as SwosButton
		b.text_size = 8
		region_btns[k] = b
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.scroll_deadzone = 6
	v.add_child(sc)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 1)
	sc.add_child(list)
	var foot := Screen.hrow(v, 3)
	Screen.expand(Screen.btn(foot, "ALL LEAGUES", Pal.GREEN, _choose.bind(""), 20))
	Screen.expand(Screen.btn(foot, "CANCEL", Pal.RED, queue_free, 20))
	_fill()
	if not Ui.phone:
		search.grab_focus.call_deferred()


func _fill() -> void:
	for k in region_btns:
		region_btns[k].color = Pal.BLUE if k == region else Pal.PURPLE
	Screen.clear(list)
	var q := search.text.strip_edges().to_upper()
	var shown := []
	for code in codes:
		var cname := World.country_name(code).to_upper()
		if q != "" and not cname.contains(q) and not str(code).to_upper().begins_with(q):
			continue
		if region != "" and World.region_of(code) != region:
			continue
		shown.append([cname, code])
	shown.sort_custom(func(a, b): return a[0] < b[0])
	for s in shown:
		var r := CountryRow.new(s[1], s[0], "SELECTED" if s[1] == current else "", Pal.SELECT.darkened(0.2) if s[1] == current else Pal.PANEL)
		r.pressed.connect(_choose.bind(s[1]))
		list.add_child(r)
	if shown.is_empty():
		Screen.label(list, "NO LEAGUE MATCHES", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _choose(code: String) -> void:
	picked.emit(code)
	queue_free()


## Enter in the search box picks the only match left.
func _pick_only() -> void:
	var rows := list.get_children().filter(func(n): return n is CountryRow)
	if rows.size() == 1:
		_choose(rows[0].code)


## Escape closes it.
func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
