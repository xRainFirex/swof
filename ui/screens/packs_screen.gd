class_name PacksScreen
extends Screen
## DATA PACKS (from SETTINGS): install, list and remove Packs - your own club
## names, kits, stadiums and competition names. Packs are imported from the
## clipboard (works on phones) or dropped into the packs folder (PC).
## params: back_params (where SETTINGS was opened from).

var status: Label


func _ready() -> void:
	Packs.refresh()
	var root := make_root(10, 5)
	bar(root, "DATA PACKS", Pal.TITLE, Pal.TITLE_TEXT, 16)
	label(root, "YOUR OWN CLUB NAMES, KITS, STADIUMS AND COMPETITION NAMES. CLUBS CHANGE IN NEW CAREERS; COMPETITIONS FROM NEXT SEASON.", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	spacer(root, 4)
	label(root, "INSTALLED", Pal.AMBER)
	var list := scroll_list(root, 2)
	var files := Packs.installed()
	if files.is_empty():
		label(list, "NONE - USING THE BUILT-IN NAMES.", Pal.DIM)
	for file in files:
		var r := hrow(list, 3)
		expand(label(r, Packs.title(file).to_upper(), Color.WHITE))
		btn(r, "REMOVE", Pal.RED, func():
			Packs.remove(file)
			Router.goto("packs", params), 20)
	status = label(root, "", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	# The system's own file picker (phones too): no storage permission needed.
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		btn(root, "IMPORT FILE", Pal.GREEN, _pick_file, 24)
	if Ui.is_web():
		btn(root, "IMPORT FILE", Pal.GREEN, _pick_web, 24)
	else:
		btn(root, "IMPORT FROM CLIPBOARD", Pal.GREEN, _import, 24)
	var tr := hrow(root, 3)
	expand(btn(tr, "COPY TEMPLATE", Pal.BLUE, _copy_template, 22))
	if Ui.is_desktop():
		expand(btn(tr, "OPEN FOLDER", Pal.BLUE, _open_folder, 22))
	btn(root, "BACK", Pal.RED, func(): Router.goto("settings", params.get("back_params", {})), 26)


func _import() -> void:
	_install(DisplayServer.clipboard_get())


## Android's picker filters by file type, and phones often don't know .json,
## so it shows everything there; Packs.install checks what comes back.
func _pick_file() -> void:
	var filters := PackedStringArray() if OS.get_name() == "Android" else PackedStringArray(["*.json ; Data packs"])
	DisplayServer.file_dialog_show("CHOOSE A DATA PACK", "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, filters,
		func(ok: bool, paths: PackedStringArray, _filter: int): _picked.call_deferred(ok, paths))


var _on_web_file: JavaScriptObject

## Browser: its own file chooser (pages can't read the clipboard freely).
func _pick_web() -> void:
	_on_web_file = JavaScriptBridge.create_callback(func(args):
		if is_inside_tree():
			_install(str(args[0])))
	JavaScriptBridge.get_interface("window").swofPack = _on_web_file
	JavaScriptBridge.eval("""(() => { const i = document.createElement('input'); i.type = 'file'; i.accept = '.json,application/json';
		i.onchange = () => i.files[0] && i.files[0].text().then(t => window.swofPack(t)); i.click(); })()""", true)


func _picked(ok: bool, paths: PackedStringArray) -> void:
	if not ok or paths.is_empty() or not is_inside_tree():
		return
	var text := FileAccess.get_file_as_string(paths[0])
	if text == "":
		_say("COULD NOT READ THAT FILE", Pal.RED)
		return
	_install(text)


func _install(text: String) -> void:
	var err := Packs.install(text)
	if err != "":
		_say(err, Pal.RED)
		return
	Router.goto("packs", params)


## The built-in data as a pack, to edit and import back.
func _copy_template() -> void:
	DisplayServer.clipboard_set(JSON.stringify(Packs.template("My Pack"), " "))
	_say("TEMPLATE COPIED - EDIT IT, COPY IT, THEN IMPORT.", Pal.LIME)


func _open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(Packs.DIR)
	OS.shell_open(ProjectSettings.globalize_path(Packs.DIR))


func _say(text: String, col: Color) -> void:
	status.text = text
	status.add_theme_color_override("font_color", col)
