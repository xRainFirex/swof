class_name MainMenuScreen
extends Screen

func _ready() -> void:
	var root := make_root(20, 6, false, 440) if not Ui.pc else make_root(6, 4, false, 520)
	spacer(root, 4 if Ui.pc else 36)
	# PC: the logo at twice the size, the buttons in a grid under it (as SWOS).
	root.add_child(DrawBox.new(GameLogo.HEIGHT * (2 if Ui.pc else 1), _draw_logo))
	spacer(root)
	var box: Container = root
	if Ui.pc:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		root.add_child(grid)
		box = grid
	var h := 20 if Ui.pc else 26
	var buttons := []
	buttons.append(btn(box, "NEW CAREER", Pal.GREEN, _new, h))
	var cont := btn(box, "CONTINUE CAREER", Pal.AMBER, _continue, h)
	buttons.append(cont)
	# The career to continue: the one in memory (back from MENU), else the
	# slot played last.
	var last := GameState.slot if GameState.has_career() else SaveManager.last_slot()
	var meta := SaveManager.read_meta(last) if last >= 0 else {}
	cont.disabled = not GameState.has_career() and (meta.is_empty() or meta.get("old", false))
	var note := ""
	if meta.get("old", false):
		note = "SAVE FROM AN OLDER VERSION - START A NEW CAREER"
	elif not meta.is_empty():
		note = "SLOT %d: %s - %s" % [last + 1, str(meta.get("club", "")).to_upper(), DateUtil.format(int(meta.get("date", 0)))]
	if note != "" and not Ui.pc:
		label(root, note, Pal.AMBER if meta.get("old", false) else Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	var any := false
	for s in SaveManager.SLOTS:
		any = any or SaveManager.has_save(s)
	var ld := btn(box, "LOAD CAREER", Pal.BLUE, func(): Router.goto("saves", {"mode": "load"}), h)
	# With no saves it still leads to CLOUD SAVES (a new device fetching one).
	ld.disabled = not any and not CloudSave.ready()
	buttons.append(ld)
	# Music, screen layout, bug reports and messages, as in the game.
	buttons.append(btn(box, "SETTINGS", Pal.PURPLE, func(): Router.goto("settings", {"back": "menu"}), h))
	var rate := btn(box, "RATE THIS GAME", Pal.GOLD.darkened(0.25), func(): pass, h)
	rate.pressed.connect(Rate.press.bind(rate))
	buttons.append(rate)
	if not OS.has_feature("mobile") and not Ui.is_web():
		buttons.append(btn(box, "QUIT", Pal.RED, func():
			SaveManager.wait()
			get_tree().quit(), h))
	if Ui.pc:
		for b in buttons:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if note != "":
			label(root, note, Pal.AMBER if meta.get("old", false) else Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		label(root, "A MANAGEMENT TRIBUTE TO SWOS - CREATED BY RAINFIRE", Pal.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
		spacer(root, 2)
		return
	spacer(root, 10)
	label(root, "A MANAGEMENT TRIBUTE TO SWOS", Pal.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	label(root, "CREATED BY RAINFIRE", Pal.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	spacer(root, 8)


func _continue() -> void:
	Music.end_intro()
	# Back from the MENU button: carry on with the career in memory (it was
	# just saved). Otherwise load the slot played last.
	if GameState.has_career():
		Router.goto("hub")
	elif SaveManager.last_slot() >= 0:
		Router.goto("loading", {"job": "load", "slot": SaveManager.last_slot(), "back": "menu"})


## Straight to the manager if there are no saves yet; otherwise pick a slot.
func _new() -> void:
	Music.end_intro()
	for s in SaveManager.SLOTS:
		if SaveManager.has_save(s):
			Router.goto("saves", {"mode": "new"})
			return
	GameState.new_slot = 0
	Router.goto("manager")


func _draw_logo(ci: Control) -> void:
	GameLogo.draw(ci, ci.size.x, 2 if Ui.pc else 1, "SEASON %d/%02d" % [CareerFactory.START_SEASON, (CareerFactory.START_SEASON + 1) % 100])
