extends Control
## Root scene: global theme, globe backdrop and the screen host.
## Dev aid: run with `-- --tour=<dir>` to click through every screen and save
## PNG screenshots into <dir> (uses a throwaway career; never touches saves).

var screen_root: Control


func _ready() -> void:
	theme = SwosTheme.build()
	Ui.load_settings()
	Ui.apply(get_window(), _arg("tour") == "")
	# Fullscreen switches and window resizes re-fit the layout.
	get_window().size_changed.connect(func():
		Ui.fit(get_window())
		_clear_notch.call_deferred()
		_web_reshape.call_deferred()
		PixelCursor.apply(get_window()))
	PixelCursor.apply(get_window())
	var bg := GlobeBackground.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	screen_root = Control.new()
	screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(screen_root)
	Router.main = self
	if Ui.is_web():
		_web_autosave()
	var tour := _arg("tour")
	if tour != "":
		_run_tour(tour)
	elif _arg("shots") != "":
		_run_shots(_arg("shots"))
	elif _arg("store") != "":
		_run_store(_arg("store"))
	else:
		Router.goto("menu")


## Closing the window, or the phone putting the app in the background, saves
## anything done since the last matchday.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		GameState.commit(true)


## Browser: a turned phone or reshaped window swaps layout. Not mid-job, and not
## while typing (a phone's keyboard reshapes the page too).
func _web_reshape() -> void:
	if not Ui.web_outgrown(get_window()) or Router.current in ["", "loading"] or GameState.busy:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	Ui.apply(get_window())
	Router.goto(Router.current, Router.current_params)


var _on_hidden: JavaScriptObject

## Browser: switching tab or app is the last we may hear, so save then, and
## have the browser store it at once.
func _web_autosave() -> void:
	_on_hidden = JavaScriptBridge.create_callback(func(_args):
		if JavaScriptBridge.eval("document.visibilityState", true) == "hidden":
			GameState.commit(true)
			JavaScriptBridge.force_fs_sync())
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _on_hidden)


## The screens keep clear of an iPhone's notch; the globe still fills it.
func _clear_notch() -> void:
	var m := Ui.safe_margins(get_window())
	screen_root.offset_top = m.x
	screen_root.offset_bottom = -m.y


func show_screen(s: Screen) -> void:
	_clear_notch()
	for c in screen_root.get_children():
		screen_root.remove_child(c)
		c.queue_free()
	screen_root.add_child(s)


## The pixel hand presses down while a mouse button is held (seen, not used up).
func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		PixelCursor.press(e.pressed)


## F11 (and Alt+Enter) toggle fullscreen in PC mode.
func _unhandled_input(e: InputEvent) -> void:
	if not Ui.pc or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if e.keycode == KEY_F11 or (e.keycode == KEY_ENTER and e.alt_pressed):
		Ui.toggle_fullscreen(get_window())
		get_viewport().set_input_as_handled()


func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.split("=", true, 1)[1]
	return ""


# --- screenshot tour -------------------------------------------------------------

func _shot(dir: String, name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(name + ".png"))


func _current() -> Screen:
	return screen_root.get_child(screen_root.get_child_count() - 1) as Screen


## `-- --shots=<dir>`: the main screens of a fresh career, a few games in,
## without playing a season (quick layout checks).
func _run_shots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	GameState.autosave = false
	Router.goto("menu")
	await _shot(dir, "menu")
	GameState.career = CareerFactory.create(_arg("club") if _arg("club") != "" else "HEA", 2025, CareerFactory.START_SEASON, {"name": "RAINFIRE", "nat": "SCO", "sex": "F"})
	var c := GameState.career
	for i in 40:
		if GameState.user_fixture() != null:
			LineupAI.repair(c, GameState.user_club())
			GameState.play_user_match()
			GameState.continue_after_match()
		else:
			GameState.advance_day()
	var club := GameState.user_club()
	var best: Player = null
	for p in c.club_players("CEL"):
		if best == null or p.rating > best.rating:
			best = p
	var mine: Player = c.player(club.selection.slots[9])
	for s in [["hub", {}], ["squad", {}], ["tables", {"comp": "PREM"}], ["fixtures", {}],
			["transfers", {"tab": "search", "rat": 4}], ["player", {"pid": mine.id, "back": "squad"}],
			["player", {"pid": best.id, "back": "transfers"}], ["bid", {"pid": best.id}], ["team", {"club": "CEL", "back": "clubs"}],
			["world", {"mode": "world"}], ["world", {"mode": "world", "country": "ENG"}], ["clubs", {"league": "PREM"}],
			["finances", {}], ["record", {}], ["day", {"date": c.date - 1}], ["settings", {"back": "hub"}],
			["saves", {"mode": "save", "back": "hub"}], ["jobs", {}], ["coeffs", {"tab": "clubs"}], ["tables", {"comp": "UCL"}],
			["transfers", {"tab": "deals"}], ["transfers", {"tab": "search", "pos": "CB"}]]:
		Router.goto(s[0], s[1])
		await _shot(dir, "%02d_%s" % [Array(DirAccess.get_files_at(dir)).size(), s[0]])
	# National team view: CALL UPS, profiles, marked players on a team page.
	Intl.accept(c, "SCO")
	Intl.auto_pick(c)
	# The club home with a national job, to compare with the national home.
	Router.goto("hub")
	await _shot(dir, "%02d_hub_club_and_nation" % Array(DirAccess.get_files_at(dir)).size())
	Router.goto("fixtures")
	await _shot(dir, "%02d_fixtures_club_and_nation" % Array(DirAccess.get_files_at(dir)).size())
	HubScreen.view = "nation"
	var scot: Player = null
	for p in c.club_players("CEL"):
		if p.nationality == "SCO":
			scot = p
			break
	# A few friendlies played, for the national record.
	for opp in ["NAT_WAL", "NAT_NOR", "NAT_ISL"]:
		var f := c.add_fixture(c.comps[Intl.COMP], 1, "FRIENDLY", c.date - 1, "NAT_SCO", opp)
		LineupAI.auto_select(c, c.club("NAT_SCO"))
		LineupAI.auto_select(c, c.club(opp))
		var rep := MatchEngine.simulate(c, f, {})
		MatchResultApplier.apply(c, rep)
		c.reports[str(f.id)] = rep
	for s in [["hub", {}], ["callups", {"tab": "squad"}], ["callups", {"tab": "search", "pos": "CB"}], ["callups", {"tab": "starred"}],
			["player", {"pid": scot.id if scot != null else mine.id, "back": "callups"}], ["team", {"club": "CEL", "back": "clubs"}],
			["record", {"nat": true}], ["record", {"nat": true, "all": true}]]:
		Router.goto(s[0], s[1])
		await _shot(dir, "%02d_nat_%s" % [Array(DirAccess.get_files_at(dir)).size(), s[0]])
	HubScreen.view = "club"
	Intl.resign(c)
	Router.goto("cloud", {"in_game": true})
	await get_tree().create_timer(4.0).timeout
	await _shot(dir, "%02d_cloud" % Array(DirAccess.get_files_at(dir)).size())
	# The league picker over TRANSFERS.
	Router.goto("transfers", {"tab": "search"})
	CountryPicker.open(_current(), ["ENG", "ESP", "SCO", "BRA", "ARG", "JPN", "EGY", "MEX", "USA", "GER"], "SCO", func(_code): pass)
	await _shot(dir, "%02d_league_picker" % Array(DirAccess.get_files_at(dir)).size())
	# The start-of-season popup (sample data).
	c.manager["summer"] = {"season": c.season, "seen": false, "youth": club.player_ids.slice(-2),
		"news": ["SEASON TICKET PRICES RISE 3% (NOW £31)", "PLAYERS' PAY RISES 34% IN LINE WITH THE CLUB'S INCOME.", "SCOTLAND FALL TO 24TH IN THE EURO RANKINGS. TV MONEY IS NOW -7% ON YOUR FIRST SEASON."],
		"retired": [{"name": "DAVID WEIR", "age": 36, "pos": "CB", "rating": 2.4}, {"name": "CRAIG GORDON", "age": 38, "pos": "GK", "rating": 2.6}]}
	Router.goto("hub")
	await _shot(dir, "%02d_summer_popup" % Array(DirAccess.get_files_at(dir)).size())
	get_tree().quit()


## `-- --store=<dir>`: the screenshots for the game's store page, with the built-in
## names only: menu, home, squad, a match report (a good win), the world, league
## tables, transfers, a player, finances and the Champions League.
func _run_store(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	GameState.autosave = false
	Packs.enabled = false
	World.reload()
	Router.goto("menu")
	await _shot(dir, "1_menu")
	GameState.career = CareerFactory.create(_arg("club") if _arg("club") != "" else "HEA", 2025, CareerFactory.START_SEASON, {"name": "THE GAFFER", "nat": "SCO", "sex": "F"})
	var c := GameState.career
	var played := 0
	for i in 120:
		var f := GameState.user_fixture()
		if f == null:
			GameState.advance_day()
			continue
		LineupAI.repair(c, GameState.user_club())
		var rep := GameState.play_user_match()
		played += 1
		var home: bool = rep["home"] == c.user_club
		var us := int(rep["hg"] if home else rep["ag"])
		var them := int(rep["ag"] if home else rep["hg"])
		if played >= 6 and home and us >= 2 and us > them and c.comps[f.comp_id].is_league():
			Router.goto("post_match")
			await _shot(dir, "4_match_report")
			GameState.continue_after_match()
			break
		GameState.continue_after_match()
	while GameState.user_fixture() == null:
		GameState.advance_day()
	LineupAI.repair(c, GameState.user_club())
	Router.goto("hub")
	await _shot(dir, "2_home")
	Router.goto("squad")
	await _shot(dir, "3_team_selection")
	Router.goto("world", {"mode": "world"})
	await _shot(dir, "5_world")
	Router.goto("tables", {"comp": "PREM"})
	await _shot(dir, "6_league_table")
	Router.goto("transfers", {"tab": "search", "pos": "CB", "rat": 3})
	await _shot(dir, "7_transfers")
	var star: Player = null
	for p in c.club_players(c.user_club):
		if star == null or p.rating > star.rating:
			star = p
	Router.goto("player", {"pid": star.id, "back": "squad"})
	await _shot(dir, "8_player")
	Router.goto("finances")
	await _shot(dir, "9_finances")
	Router.goto("tables", {"comp": "UCL"})
	for sc in _current().find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 420
	await _shot(dir, "10_champions_league")
	Router.goto("tables", {"comp": "ENG1"})
	await _shot(dir, "11_english_league")
	get_tree().quit()


func _run_tour(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	GameState.autosave = false
	Router.goto("menu")
	await _shot(dir, "01_menu")
	Router.goto("manager", {"manager": {"name": "RAINFIRE", "nat": "SCO", "sex": "F"}})
	await _shot(dir, "01b_manager")
	Router.goto("countries", {"mode": "new"})
	await _shot(dir, "02_countries")
	Router.goto("countries", {"mode": "new", "country": "ENG"})
	await _shot(dir, "02b_leagues_england")
	Router.goto("club_select", {"league": "ENG1"})
	await _shot(dir, "02c_club_select_prem")
	GameState.career = CareerFactory.create(_arg("club") if _arg("club") != "" else "HEA", 2025, CareerFactory.START_SEASON, {"name": "RAINFIRE", "nat": "SCO", "sex": "F"})
	Router.goto("hub")
	await _shot(dir, "03_hub")
	Router.goto("transfers", {"tab": "search", "rat": 4})
	await _shot(dir, "03b_transfers_search")
	var target: Player = null
	for p in GameState.career.club_players("KIL"):
		if target == null or p.rating > target.rating:
			target = p
	Router.goto("player", {"pid": target.id, "back": "transfers"})
	await _shot(dir, "03c_profile_bid")
	Router.goto("bid", {"pid": target.id})
	await _shot(dir, "03d_bid")
	Transfers.bid(GameState.career, target.id, roundi(Transfers.asking_price(GameState.career, target) * 0.9))
	Transfers.after_day(GameState.career)
	Router.goto("transfers", {"tab": "bids"})
	await _shot(dir, "03e_transfers_bids")
	var talks: Dictionary = Transfers.active_bid(GameState.career, target.id)
	if not talks.is_empty():
		Router.goto("bid", {"pid": target.id, "bid": int(talks["id"]), "msg": "KILMARNOCK WANT " + Fmt.money(int(talks["ask"])), "msg_col": Pal.YELLOW})
		await _shot(dir, "03e2_haggle")
	Router.goto("transfers", {"tab": "listed", "rat": 3})
	await _shot(dir, "03e3_listed")
	Router.goto("transfers", {"tab": "deals"})
	await _shot(dir, "03f_transfers_deals")
	Router.goto("squad")
	await _shot(dir, "04_squad")
	var sq := _current() as SquadScreen
	sq.on_tap(9)
	await _shot(dir, "05_squad_selected")
	sq.on_tap(12)
	await _shot(dir, "06_squad_swapped")
	# In a 5-club League Cup group one club rests each matchday.
	while GameState.user_fixture() == null:
		GameState.advance_day()
	LineupAI.repair(GameState.career, GameState.user_club())
	GameState.play_user_match()
	Router.goto("post_match")
	await _shot(dir, "07_report_stats")
	var pm := _current() as PostMatchScreen
	pm._show_tab(1)
	await _shot(dir, "08_report_lineups")
	pm._show_tab(2)
	await _shot(dir, "09_report_events")
	pm._continue()
	await _shot(dir, "10_results")
	for i in 16:
		if GameState.user_fixture() != null:
			LineupAI.repair(GameState.career, GameState.user_club())
			GameState.play_user_match()
			GameState.continue_after_match()
		else:
			GameState.advance_day()
	Router.goto("tables", {"comp": "PREM"})
	await _shot(dir, "11_table")
	Router.goto("tables", {"comp": "PREM", "tab": "goals"})
	await _shot(dir, "12_scorers")
	Router.goto("tables", {"comp": "LC"})
	await _shot(dir, "12b_league_cup")
	for sc in _current().find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 330
	await _shot(dir, "12c_league_cup_groups")
	Router.goto("tables", {"comp": "SC"})
	await _shot(dir, "12d_scottish_cup")
	Router.goto("fixtures")
	await _shot(dir, "13_fixtures")
	Router.goto("hub")
	await _shot(dir, "14_hub_later")
	Router.goto("finances")
	await _shot(dir, "14b_finances")
	Router.goto("squad")
	await _shot(dir, "15_squad_later")
	for sc in _current().find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 100000
	await _shot(dir, "15b_squad_reserves_page2")
	var sq2 := _current() as SquadScreen
	sq2.on_tap(9)
	sq2._profile()
	await _shot(dir, "15p_player_profile")
	Router.goto("world", {"mode": "world"})
	await _shot(dir, "15q_clubs")
	Router.goto("clubs", {"league": "PREM"})
	await _shot(dir, "15q2_clubs_prem")
	Router.goto("team", {"club": "CEL", "back": "clubs"})
	await _shot(dir, "15r_team_celtic")
	Router.goto("team", {"club": "ESP_RMA", "back": "clubs"})
	await _shot(dir, "15s_team_real_madrid")
	Router.goto("tables", {"comp": "ENG1"})
	await _shot(dir, "15t_table_premier_league")
	Router.goto("tables", {"comp": "ITA3B"})
	await _shot(dir, "15u_table_serie_c")
	Router.goto("world", {"mode": "world", "country": "GER"})
	await _shot(dir, "15v_competitions_germany")
	Router.goto("world", {"mode": "world", "country": "SCO"})
	await _shot(dir, "15v2_country_scotland")
	Router.goto("day", {"date": GameState.career.date - 7, "country": "ESP"})
	await _shot(dir, "15w_day_spain")
	Router.goto("squad")
	for sc in _current().find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 100000
	await _shot(dir, "15c_squad_reserves_page3")
	# Unavailable starter: the hub warns and PLAY MATCH routes to the squad screen.
	var club := GameState.user_club()
	var hurt := GameState.career.player(club.selection.slots[4])
	hurt.injury = {"type": "HAMSTRING STRAIN", "severity": "MODERATE", "days": 20}
	Router.goto("hub")
	await _shot(dir, "16_hub_blocked")
	Router.goto("squad")
	(_current() as SquadScreen)._play()
	await _shot(dir, "17_squad_blocked")
	LineupAI.repair(GameState.career, club)
	# Play on to a day the club isn't involved in (e.g. a cup round it's not in).
	for i in 40:
		if GameState.user_fixture() == null:
			break
		GameState.play_user_match()
		GameState.continue_after_match()
		LineupAI.repair(GameState.career, club)
	Router.goto("hub")
	await _shot(dir, "18_hub_no_match")
	await (_current() as HubScreen)._advance()
	await _shot(dir, "19_day_results")
	# Play out the season: play-offs, review and the start of the next season.
	for i in 300:
		if GameState.season_over():
			break
		if GameState.user_fixture() != null:
			LineupAI.repair(GameState.career, club)
			GameState.play_user_match()
			GameState.continue_after_match()
		else:
			GameState.advance_day()
	Router.goto("tables", {"comp": "PO_PREM"})
	await _shot(dir, "20_playoff_prem")
	Router.goto("tables", {"comp": "PO_CHAMP"})
	await _shot(dir, "21_playoff_champ")
	Router.goto("tables", {"comp": "ENG2_PO"})
	await _shot(dir, "21a_playoff_england")
	Router.goto("tables", {"comp": "UCL"})
	await _shot(dir, "21c_champions_league")
	for sc in _current().find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 420
	await _shot(dir, "21d_champions_league_table")
	Router.goto("world", {"mode": "world"})
	await _shot(dir, "21e_world")
	Router.goto("coeffs", {"tab": "countries"})
	await _shot(dir, "21g_coeffs_countries")
	Router.goto("coeffs", {"tab": "clubs"})
	await _shot(dir, "21h_coeffs_clubs")
	Router.goto("tables", {"comp": "BEL1"})
	await _shot(dir, "21i_belgium_split")
	Router.goto("tables", {"comp": "UECL"})
	for sc in _current().find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 2400
	await _shot(dir, "21j_uecl_qualifying")
	var ucl_night: int = GameState.career.comp_fixtures("UCL")[GameState.career.comp_fixtures("UCL").size() - 20].date
	Router.goto("day", {"date": ucl_night})
	await _shot(dir, "21f_day_europe")
	Router.goto("record", {"then": "review"})
	await _shot(dir, "21b_management_record")
	Router.goto("review")
	await _shot(dir, "22_season_review")
	for sc in _current().find_children("*", "ScrollContainer", true, false):
		sc.scroll_vertical = 400
	await _shot(dir, "23_season_review_more")
	GameState.start_next_season()
	Router.goto("hub")
	await _shot(dir, "24_next_season_hub")
	Router.goto("record", {"index": 0})
	await _shot(dir, "24b_record_browse_back")
	Router.goto("squad")
	await _shot(dir, "25_next_season_squad")
	Router.goto("record", {"all": true})
	await _shot(dir, "26_record_all_time")
	Router.goto("record", {"room": true})
	await _shot(dir, "26b_trophy_room")
	Router.goto("settings", {"back": "hub"})
	await _shot(dir, "27_settings")
	Router.goto("feedback", {"kind": "bug", "back_params": {"back": "hub"}})
	await _shot(dir, "27a_report_bug")
	Router.goto("packs", {"back_params": {"back": "hub"}})
	await _shot(dir, "27a2_data_packs")
	Router.goto("saves", {"mode": "save", "back": "hub"})
	await _shot(dir, "27b_saves_save")
	Router.goto("saves", {"mode": "load", "confirm": 1, "what": "delete"})
	await _shot(dir, "27c_saves_load")
	Router.goto("menu")
	await _shot(dir, "27d_menu_in_career")
	GameState.career.manager["offers"] = [{"club": "ENG_BAR", "exp": GameState.career.date + 14}]
	Router.goto("hub")
	await _shot(dir, "28_hub_job_offer")
	Router.goto("jobs")
	await _shot(dir, "29_jobs")
	Jobs.next_filter(GameState.career)
	Router.goto("jobs")
	await _shot(dir, "29b_jobs_bigger_only")
	Jobs.next_filter(GameState.career)
	Jobs.next_filter(GameState.career)
	Jobs.sack(GameState.career, "IN THE TOUR")
	Router.goto("hub")
	await _shot(dir, "30_hub_unemployed")
	get_tree().quit()
