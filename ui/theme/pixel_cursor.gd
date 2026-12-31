class_name PixelCursor
extends RefCounted
## The mouse pointer: an old-school pixel hand, index finger up, that presses
## down while a mouse button is held. Drawn at the game's pixel scale (the
## window over 640x360 in PC mode), so it's as chunky as the rest of the art.
## Not on phones and tablets (no pointer), nor headless.

## k = outline, w = hand; the fingertip is at HOTSPOT.
const HAND := [
	".....kk.........",
	"....kwwk........",
	"....kwwk........",
	"....kwwk........",
	"....kwwkkk......",
	"....kwwkwwkkk...",
	"....kwwkwwkwwkk.",
	".kk.kwwkwwkwwkwk",
	"kwwkkwwwwwwwwkwk",
	"kwwwkwwwwwwwwwwk",
	".kwwkwwwwwwwwwwk",
	"..kwwwwwwwwwwwwk",
	"..kwwwwwwwwwwwk.",
	"...kwwwwwwwwwwk.",
	"...kwwwwwwwwwk..",
	"....kwwwwwwwwk..",
	"....kkkkkkkkkk..",
]
const HOTSPOT := Vector2(5, 1)
const COLORS := {"k": Color.BLACK, "w": Color.WHITE}

static var _scale := 0
static var _up: ImageTexture
static var _down: ImageTexture
static var _pressed := false


static func enabled() -> bool:
	return not OS.has_feature("mobile") and DisplayServer.get_name() != "headless"


## Build the pointer for this window's size (again whenever it changes).
static func apply(win: Window) -> void:
	if not enabled():
		return
	var s := clampi(roundi(win.size.y / 360.0) if Ui.pc else 2, 1, 6)
	if s == _scale:
		return
	_scale = s
	_up = _texture(HAND, s)
	# Pressed: the finger bends down, three pixels shorter, tip just below
	# where it was.
	_down = _texture(["................", "................", "................", HAND[0]] + HAND.slice(4), s)
	_show(_pressed)


## A mouse button went down (true) or up (false).
static func press(down: bool) -> void:
	if not enabled() or _up == null or down == _pressed:
		return
	_pressed = down
	_show(down)


static func _show(down: bool) -> void:
	var tex := _down if down else _up
	for shape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
		Input.set_custom_mouse_cursor(tex, shape, HOTSPOT * _scale)


static func _texture(rows: Array, s: int) -> ImageTexture:
	var w: int = (rows[0] as String).length()
	var img := Image.create(w * s, rows.size() * s, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if COLORS.has(row[x]):
				img.fill_rect(Rect2i(x * s, y * s, s, s), COLORS[row[x]])
	return ImageTexture.create_from_image(img)
