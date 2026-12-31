class_name SettingsScreen
extends Screen
## Music, screen layout, display (PC) and feedback. Opened from the hub and
## squad bottom bar and the main menu. params: back (screen to return to;
## default hub)


func _ready() -> void:
	var root := make_root(12, 6 if not Ui.pc else 3)
	# PC (640x360): tighter, so everything fits without scrolling.
	var gap := 3 if Ui.pc else 8
	var h := 18 if Ui.pc else 24
	bar(root, "SETTINGS", Pal.TITLE, Pal.TITLE_TEXT, 16)
	spacer(root, gap)
	label(root, "MUSIC", Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	btn(root, Music.label(), Pal.BLUE, func():
		Music.toggle()
		Router.goto("settings", params), h)
	spacer(root, gap)
	label(root, "SCREEN LAYOUT", Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	btn(root, Ui.mode_label(), Pal.BLUE, func():
		# Re-lay out and come straight back here.
		Ui.cycle_mode()
		Ui.apply(get_window())
		Router.goto("settings", params), h)
	var auto := "AUTO: PC ON A COMPUTER, ELSE PHONE OR TABLET BY SCREEN SIZE." if Ui.is_desktop() else "AUTO PICKS PHONE OR TABLET BY SCREEN SIZE."
	if Ui.is_web():
		auto = "AUTO FITS THE SHAPE OF THE WINDOW."
	label(root, auto, Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	if Ui.pc:
		spacer(root, gap)
		label(root, "DISPLAY", Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
		btn(root, Ui.window_label(), Pal.BLUE, func():
			Ui.toggle_fullscreen(get_window())
			Router.goto("settings", params), h)
		label(root, "F11 OR ALT+ENTER ALSO SWITCHES.", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	spacer(root, gap)
	label(root, "DATA PACKS", Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	btn(root, "IMPORT TEAMS + STADIUMS", Pal.BLUE, func(): Router.goto("packs", {"back_params": params}), h)
	spacer(root, gap)
	label(root, "FEEDBACK", Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	var fr := hrow(root, 3)
	expand(btn(fr, "REPORT A BUG", Pal.PURPLE, func(): Router.goto("feedback", {"kind": "bug", "back_params": params}), h))
	expand(btn(fr, "MESSAGE CREATOR", Pal.PURPLE, func(): Router.goto("feedback", {"kind": "message", "back_params": params}), h))
	spacer(root)
	btn(root, "BACK", Pal.RED, func(): Router.goto(params.get("back", "hub")), 26)
