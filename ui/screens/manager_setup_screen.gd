class_name ManagerSetupScreen
extends Screen
## New career, step 1: the manager's name, nationality and sex. Step 2 is
## country, league and club. params: manager (to restore choices when coming back)

const HOME_FIRST := ["SCO", "ENG", "WAL", "NIR", "IRL"]

var manager_name: LineEdit
var nat_bar: RetroBar
var sex_buttons := {}
var nations: Array = []
var nat_index := 0
var sex := "M"
var next_btn: SwosButton


func _ready() -> void:
	var prev: Dictionary = params.get("manager", {})
	nations = HOME_FIRST.duplicate()
	var others: Array = Nations.names().keys().filter(func(k): return not HOME_FIRST.has(k))
	others.sort_custom(func(a, b): return Nations.name_of(a) < Nations.name_of(b))
	nations.append_array(others)
	nat_index = maxi(0, nations.find(prev.get("nat", "SCO")))
	sex = prev.get("sex", "M")

	var root := make_root(12, 6)
	bar(root, "NEW MANAGER", Pal.TITLE, Pal.TITLE_TEXT, 16)
	spacer(root, 10)

	_heading(root, "NAME")
	manager_name = LineEdit.new()
	manager_name.placeholder_text = "ENTER YOUR NAME"
	manager_name.max_length = 22
	manager_name.text = prev.get("name", "")
	manager_name.custom_minimum_size = Vector2(0, Ui.h(22))
	manager_name.alignment = HORIZONTAL_ALIGNMENT_CENTER
	manager_name.text_changed.connect(_on_name)
	_style_input(manager_name)
	root.add_child(manager_name)

	spacer(root, 8)
	_heading(root, "NATIONALITY")
	var nr := hrow(root, 2)
	btn(nr, "<", Pal.AMBER, _cycle_nat.bind(-1), 22).custom_minimum_size.x = 32
	nat_bar = expand(bar(nr, "", Pal.BLUE, Color.WHITE, 22, true)) as RetroBar
	btn(nr, ">", Pal.AMBER, _cycle_nat.bind(1), 22).custom_minimum_size.x = 32

	spacer(root, 8)
	_heading(root, "SEX")
	var sr := hrow(root, 4)
	for s in [["M", "MALE"], ["F", "FEMALE"]]:
		var b := expand(btn(sr, s[1], Pal.PURPLE, _set_sex.bind(s[0]), 22)) as SwosButton
		sex_buttons[s[0]] = b

	spacer(root)
	var foot := hrow(root, 3)
	expand(btn(foot, "BACK", Pal.RED, func(): Router.goto("menu"), 26)).size_flags_stretch_ratio = 0.6
	next_btn = expand(btn(foot, "CHOOSE CLUB", Pal.GREEN, _next, 26)) as SwosButton
	_refresh()


func _heading(parent: Node, t: String) -> void:
	label(parent, t, Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER)


func _style_input(e: LineEdit) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Pal.PANEL_DARK
	normal.border_color = Pal.CYAN
	normal.set_border_width_all(1)
	normal.content_margin_left = 6
	normal.content_margin_right = 6
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Pal.SELECT
	e.add_theme_stylebox_override("normal", normal)
	e.add_theme_stylebox_override("focus", focus)
	e.add_theme_color_override("font_color", Color.WHITE)
	e.add_theme_color_override("font_placeholder_color", Pal.DIM)
	e.add_theme_color_override("caret_color", Pal.SELECT)


## Keep the name in the game's uppercase style as it's typed.
func _on_name(t: String) -> void:
	var up := t.to_upper()
	if up != t:
		var caret := manager_name.caret_column
		manager_name.text = up
		manager_name.caret_column = caret
	_refresh()


func _cycle_nat(dir: int) -> void:
	nat_index = posmod(nat_index + dir, nations.size())
	_refresh()


func _set_sex(s: String) -> void:
	sex = s
	_refresh()


func _refresh() -> void:
	nat_bar.text = Nations.name_of(nations[nat_index])
	for k in sex_buttons:
		sex_buttons[k].color = Pal.BLUE if k == sex else Pal.PURPLE
	next_btn.disabled = manager_name.text.strip_edges() == ""


func _next() -> void:
	var n := manager_name.text.strip_edges()
	if n == "":
		return
	Router.goto("countries", {"mode": "new", "manager": {"name": n, "nat": nations[nat_index], "sex": sex}})
