class_name Ui
extends RefCounted
## Phone, tablet and PC presentation.
##
## Tablet: 360-wide logical portrait screen (the original design).
## Phone:  270-wide logical screen, so the same pixel art is drawn a third
##         bigger (a 1080px-wide phone gets a clean 4x scale), plus taller
##         rows and buttons for thumbs. Layouts that can't fit 270px switch to
##         compact variants by checking `Ui.phone`.
## PC:     640x360 logical landscape screen (a clean 3x on a 1080p monitor),
##         fullscreen by default. The main screens have landscape layouts
##         (checking `Ui.pc`); the rest sit in a centred column (Screen.make_root).
##
## Mode is AUTO, PHONE, TABLET or PC, saved in user://settings.cfg. AUTO means
## PC on a desktop computer, otherwise phone or tablet by screen size (under
## 7" counts as a phone). PC is never used on a phone or tablet, whatever the
## setting. `-- --phone` / `-- --tablet` / `-- --pc` force a mode on the
## command line (handy for previewing on desktop).

const TABLET_SIZE := Vector2i(360, 640)
const PHONE_SIZE := Vector2i(270, 480)
## 640x360: a clean 3x on a 1080p monitor, chunky pixels like SWOS's 320x200.
const PC_SIZE := Vector2i(640, 360)
## The widest a plain (one-column) screen gets in PC mode: the whole frame, as
## SWOS screens filled theirs.
const PC_COLUMN := 640
const PHONE_PREVIEW_ASPECT := 2.17   # height / width of a typical modern phone
const MODES := ["auto", "phone", "tablet", "pc"]
const SETTINGS := "user://settings.cfg"
const PHONE_MAX_INCHES := 7.0

static var phone := false
static var pc := false
static var mode := "auto"
## PC mode: fullscreen (else a window sized to a whole multiple of PC_SIZE).
static var fullscreen := true


## Scale a row / button height for the current mode.
static func h(n: int) -> int:
	return ceili(n * 4 / 3.0) if phone else n


static func is_desktop() -> bool:
	return OS.has_feature("pc") and not OS.has_feature("mobile")


## Running inside the Godot editor's Game tab: the window can't go fullscreen
## or change shape there, so AUTO keeps the portrait (tablet) layout.
static func in_editor_tab() -> bool:
	return Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor")


## In a browser there's no telling the device, and one window can be any shape:
## landscape gets the PC layout, portrait phone or tablet by its width in CSS
## pixels (`scale` = screen pixels per CSS pixel).
static func web_layout(size: Vector2, scale: float) -> String:
	if size.x > size.y:
		return "pc"
	return "phone" if size.x / maxf(scale, 0.1) < 600.0 else "tablet"


static func is_web() -> bool:
	return OS.has_feature("web")


## Browser: the window has turned or been reshaped, so AUTO now picks another
## layout than the one on screen.
static func web_outgrown(win: Window) -> bool:
	if not is_web() or mode != "auto":
		return false
	return web_layout(Vector2(win.size), DisplayServer.screen_get_scale()) != ("pc" if pc else ("phone" if phone else "tablet"))


static func detect_phone() -> bool:
	if not OS.has_feature("mobile"):
		return false
	var dpi := DisplayServer.screen_get_dpi()
	if dpi <= 0:
		return true
	var inches := Vector2(DisplayServer.screen_get_size()).length() / dpi
	return inches < PHONE_MAX_INCHES


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		mode = cfg.get_value("ui", "size", "auto")
		fullscreen = cfg.get_value("ui", "fullscreen", true)
	if is_web():
		fullscreen = false  # A page always starts in its window.
	var args := OS.get_cmdline_user_args()
	if args.has("--phone"):
		mode = "phone"
	elif args.has("--tablet"):
		mode = "tablet"
	elif args.has("--pc"):
		mode = "pc"
	if not MODES.has(mode):
		mode = "auto"


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("ui", "size", mode)
	cfg.set_value("ui", "fullscreen", fullscreen)
	cfg.save(SETTINGS)


## The modes on offer here: PC only on a desktop computer.
static func modes() -> Array:
	return MODES if is_desktop() or is_web() else MODES.filter(func(m): return m != "pc")


static func cycle_mode() -> void:
	var list := modes()
	mode = list[(list.find(mode) + 1) % list.size()]
	save_settings()


static func mode_label() -> String:
	var active := "PC" if pc else ("PHONE" if phone else "TABLET")
	if mode == "auto":
		return "SCREEN: AUTO (%s)" % active
	return "SCREEN: " + active


static func window_label() -> String:
	return "WINDOW: FULLSCREEN" if fullscreen else "WINDOW: WINDOWED"


## Set the logical resolution for the current mode. On desktop the window is
## also sized: fullscreen (or a window) for PC, a device-shaped preview for
## phone / tablet.
static func apply(win: Window, resize_window: bool = true) -> void:
	pc = is_desktop() and (mode == "pc" or (mode == "auto" and not in_editor_tab()))
	phone = false if pc else (detect_phone() if mode == "auto" else mode == "phone")
	if is_web():
		var layout := web_layout(Vector2(win.size), DisplayServer.screen_get_scale()) if mode == "auto" else mode
		pc = layout == "pc"
		phone = layout == "phone"
		# The page sizes the canvas to suit (WEB PAGE in docs/running.md).
		var base := PC_SIZE if pc else (PHONE_SIZE if phone else TABLET_SIZE)
		JavaScriptBridge.eval("window.swofBase = [%d, %d]" % [base.x, base.y], true)
	if pc:
		win.content_scale_size = PC_SIZE
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	else:
		win.content_scale_size = PHONE_SIZE if phone else TABLET_SIZE
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
	fit(win)
	if not resize_window or not OS.has_feature("pc") or DisplayServer.get_name() == "headless":
		return
	if pc:
		_apply_pc_window(win)
		return
	if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		win.mode = Window.MODE_WINDOWED
	var usable := DisplayServer.screen_get_usable_rect()
	var avail_h := usable.size.y - 60
	var base_w: int = PHONE_SIZE.x if phone else TABLET_SIZE.x
	var base_h: int = int(PHONE_SIZE.x * PHONE_PREVIEW_ASPECT) if phone else TABLET_SIZE.y
	var k := maxi(1, mini(usable.size.x / base_w, avail_h / (PHONE_SIZE.y if phone else base_h)))
	win.size = Vector2i(base_w * k, mini(base_h * k, avail_h))
	win.move_to_center()


## Keep the whole layout on screen whatever the window's size (call again when
## it changes): whole-number scaling when the window is at least the logical
## size (crisp pixels), smooth scaling down when it's smaller, so a PC layout
## in a small or portrait window shrinks instead of being cut off.
static func fit(win: Window) -> void:
	var need: Vector2i = win.content_scale_size
	var small := win.size.x < need.x or win.size.y < need.y
	win.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL if small else Window.CONTENT_SCALE_STRETCH_INTEGER
	if pc and small:
		# Show the whole landscape canvas (letterboxed) rather than stretching it.
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	elif pc:
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND


## iPhones only: how far the screens come in from the top and bottom (x and y,
## in logical pixels) to clear the notch and the home bar. Android's full-screen
## mode needs none. `-- --notch` fakes an iPhone's for previewing on desktop.
static func safe_margins(win: Window) -> Vector2:
	var safe := Rect2i()
	if OS.get_name() == "iOS":
		safe = DisplayServer.get_display_safe_area()
	elif OS.get_cmdline_user_args().has("--notch"):
		safe = Rect2i(0, roundi(win.size.y * 0.07), win.size.x, roundi(win.size.y * 0.89))
	return margins_for(Vector2(win.size), win.get_visible_rect().size, safe)


## The canvas is drawn at a whole-number scale and centred, so any border left
## over already clears part of the notch.
static func margins_for(screen: Vector2, canvas: Vector2, safe: Rect2i) -> Vector2:
	if not safe.has_area() or canvas.x <= 0 or canvas.y <= 0:
		return Vector2.ZERO
	var k := minf(screen.x / canvas.x, screen.y / canvas.y)
	if k >= 1.0:
		k = floorf(k + 0.01)
	var border := (screen.y - canvas.y * k) / 2.0
	return Vector2(maxf(0.0, ceilf((safe.position.y - border) / k)), maxf(0.0, ceilf((screen.y - safe.end.y - border) / k)))


static func _apply_pc_window(win: Window) -> void:
	if is_web():
		win.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		return
	if fullscreen:
		win.mode = Window.MODE_FULLSCREEN
		return
	if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		win.mode = Window.MODE_WINDOWED
	var usable := DisplayServer.screen_get_usable_rect()
	var k := maxi(1, mini(usable.size.x / PC_SIZE.x, (usable.size.y - 60) / PC_SIZE.y))
	win.size = PC_SIZE * k
	win.move_to_center()


## PC: switch between fullscreen and a window (SETTINGS, or F11).
static func toggle_fullscreen(win: Window) -> void:
	# (The browser's own Esc may have left full screen.)
	fullscreen = win.mode != Window.MODE_FULLSCREEN if is_web() else not fullscreen
	save_settings()
	if pc:
		_apply_pc_window(win)
