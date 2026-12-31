class_name FeedbackScreen
extends Screen
## REPORT A BUG / MESSAGE THE CREATOR (from SETTINGS). Sends through the
## Cloudflare Worker to Discord (Feedback). params: kind ("bug" / "message"),
## back + back_params (where SETTINGS was opened from).

var kind: String
var name_edit: LineEdit
var text_edit: TextEdit
var send_btn: SwosButton
var status: Label
var http: HTTPRequest


func _ready() -> void:
	kind = params.get("kind", "bug")
	var root := make_root(10, 5)
	bar(root, "REPORT A BUG" if kind == "bug" else "MESSAGE THE CREATOR", Pal.TITLE, Pal.TITLE_TEXT, 16)
	label(root, "WHAT HAPPENED, AND WHAT WERE YOU DOING? YOUR CLUB, DATE AND DEVICE ARE SENT WITH IT." if kind == "bug" else "IDEAS, PRAISE, MOANS - IT ALL GOES STRAIGHT TO THE CREATOR.", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	spacer(root, 4)
	label(root, "YOUR NAME (OPTIONAL)", Pal.AMBER)
	name_edit = LineEdit.new()
	name_edit.max_length = Feedback.MAX_NAME
	var c := career()
	name_edit.text = str(c.manager.get("name", "")) if c != null else ""
	name_edit.custom_minimum_size = Vector2(0, Ui.h(22))
	_style(name_edit)
	root.add_child(name_edit)
	label(root, "YOUR BUG REPORT" if kind == "bug" else "YOUR MESSAGE", Pal.AMBER)
	text_edit = TextEdit.new()
	text_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_edit.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_edit.custom_minimum_size = Vector2(0, 120)
	text_edit.text_changed.connect(_refresh)
	_style(text_edit)
	root.add_child(text_edit)
	status = label(root, "", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var foot := hrow(root, 3)
	expand(btn(foot, "BACK", Pal.RED, _back, 26)).size_flags_stretch_ratio = 0.6
	send_btn = expand(btn(foot, "SEND", Pal.GREEN, _send, 26)) as SwosButton
	http = HTTPRequest.new()
	http.timeout = 20.0
	http.request_completed.connect(_done)
	add_child(http)
	if not Feedback.ready():
		status.text = "SENDING ISN'T SET UP IN THIS VERSION YET."
		status.add_theme_color_override("font_color", Pal.AMBER)
	_refresh()


func _style(e: Control) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Pal.PANEL_DARK
	box.border_color = Pal.CYAN
	box.set_border_width_all(1)
	box.set_content_margin_all(5)
	var focus := box.duplicate() as StyleBoxFlat
	focus.border_color = Pal.SELECT
	e.add_theme_stylebox_override("normal", box)
	e.add_theme_stylebox_override("focus", focus)
	e.add_theme_color_override("font_color", Color.WHITE)
	e.add_theme_color_override("caret_color", Pal.SELECT)


func _refresh() -> void:
	if text_edit.text.length() > Feedback.MAX_TEXT:
		text_edit.text = text_edit.text.left(Feedback.MAX_TEXT)
		text_edit.set_caret_column(text_edit.text.length())
	send_btn.disabled = not Feedback.ready() or text_edit.text.strip_edges().length() < 3


func _send() -> void:
	send_btn.disabled = true
	status.text = "SENDING..."
	status.add_theme_color_override("font_color", Pal.DIM)
	var err := http.request(Feedback.URL, Feedback.headers(), HTTPClient.METHOD_POST,
		Feedback.payload(kind, name_edit.text, text_edit.text))
	if err != OK:
		_fail("COULDN'T SEND - CHECK YOUR CONNECTION")


func _done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		status.text = "SENT - THANK YOU!"
		status.add_theme_color_override("font_color", Pal.LIME)
		text_edit.text = ""
		_refresh()
	elif code == 429:
		_fail("TOO MANY SENT - TRY AGAIN IN A FEW MINUTES")
	else:
		_fail("COULDN'T SEND (%s) - TRY AGAIN LATER" % (str(code) if code > 0 else "NO CONNECTION"))


func _fail(text: String) -> void:
	status.text = text
	status.add_theme_color_override("font_color", Pal.RED)
	_refresh()


func _back() -> void:
	Router.goto("settings", params.get("back_params", {}))
