class_name SquadScreen
extends Screen
## Squad & tactics. Acts as the controller for PlayerRow / PitchToken slots:
## the Selection is the single source of truth and every change redraws both
## the pitch and the list.
##   Tap a player, then tap another slot to swap them (tap again to cancel).
## Anyone can be moved anywhere; injured or suspended players only block
## kick-off while they are still in the matchday 18.

var club: Club
var sel: Selection
var selected: int = -1
## A player to point out (params highlight: from an offer for him in TRANSFERS).
var highlight: int = -1
var reserves: Array = []

var pitch: PitchView
var rows_box: VBoxContainer
var formation_btn: SwosButton
## PC: one button per formation (Formations.LIST).
var formation_btns := {}
var info: RetroBar
var profile_btn: SwosButton


func _ready() -> void:
	# The club, or the national team (params club, or whoever plays today).
	club = career().club(params["club"]) if params.has("club") else GameState.user_side(GameState.user_fixture())
	sel = club.selection
	highlight = int(params.get("highlight", -1))
	if Ui.pc:
		_build_pc()
		return

	var root := make_root(3, 2, true)
	bar(root, club.name.to_upper() + " - SQUAD", Pal.kit_bg(club), Color.WHITE, 14, true)
	# Portrait: pitch above the list. PC: the pitch and controls on the left,
	# the whole squad list on the right.
	var left := root
	var right := root
	if Ui.pc:
		var cols := columns(root, [1.0, 1.1])
		left = cols[0]
		right = cols[1]
	pitch = PitchView.new(self)
	pitch.custom_minimum_size = Vector2(0, 224 if Ui.phone else 184)
	if Ui.pc:
		pitch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(pitch)

	var fr := hrow(left, 2)
	btn(fr, "<", Pal.AMBER, _cycle.bind(-1), 18).custom_minimum_size.x = 28
	formation_btn = btn(fr, sel.formation, Pal.BLUE, _cycle.bind(1), 18)
	expand(formation_btn)
	btn(fr, ">", Pal.AMBER, _cycle.bind(1), 18).custom_minimum_size.x = 28
	btn(fr, "AUTO PICK", Pal.GREEN, _auto, 18).custom_minimum_size.x = 90

	var info_row := hrow(left, 2)
	info = expand(bar(info_row, "", Pal.PANEL_DARK, Color.WHITE, 12, true)) as RetroBar
	profile_btn = btn(info_row, "PROFILE", Pal.BLUE, _profile, 12)
	profile_btn.custom_minimum_size.x = 56
	profile_btn.disabled = true

	rows_box = scroll_list(right, 1)

	var foot := hrow(left, 3)
	expand(btn(foot, "BACK", Pal.RED, func(): Router.goto(params.get("back", "hub"), params.get("back_params", {})), 24))
	var play := expand(btn(foot, "PLAY MATCH", Pal.GREEN, _play, 24)) as SwosButton
	var today := GameState.user_fixture()
	play.disabled = today == null or GameState.user_side(today) != club
	refresh()


## PC: SWOS's team screen. The squad list fills the left; on the right the
## pitch, a button for every formation, and PLAY MATCH / EXIT / VIEW OPPO.
func _build_pc() -> void:
	var root := make_root(3, 3, true)
	bar(root, club.name.to_upper(), Pal.kit_bg(club), Color.WHITE, 13, true)
	var cols := columns(root, [1.45, 1.0], 6)
	var left: VBoxContainer = cols[0]
	var right: VBoxContainer = cols[1]
	rows_box = scroll_list(left, 1)
	var info_row := hrow(left, 2)
	info = expand(bar(info_row, "", Pal.PANEL_DARK, Color.WHITE, 13, true)) as RetroBar
	profile_btn = btn(info_row, "PROFILE", Pal.BLUE, _profile, 13)
	profile_btn.custom_minimum_size.x = 56
	profile_btn.disabled = true

	pitch = PitchView.new(self)
	pitch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pitch.custom_minimum_size = Vector2(0, 150)
	right.add_child(pitch)
	# Every formation one click away, the current one lit.
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	right.add_child(grid)
	formation_btns.clear()
	for f in Formations.LIST:
		var b := SwosButton.new(f, Pal.BLUE, 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_formation.bind(f))
		grid.add_child(b)
		formation_btns[f] = b
	btn(right, "AUTO PICK", Pal.AMBER, _auto, 15)
	var foot := GridContainer.new()
	foot.columns = 3
	foot.add_theme_constant_override("h_separation", 2)
	foot.add_theme_constant_override("v_separation", 2)
	right.add_child(foot)
	var today := GameState.user_fixture()
	var play := btn(foot, "PLAY MATCH", Pal.GREEN, _play, 19)
	play.disabled = today == null or GameState.user_side(today) != club
	btn(foot, "EXIT", Pal.RED, func(): Router.goto(params.get("back", "hub"), params.get("back_params", {})), 19)
	var opp := ""
	if today != null and GameState.user_side(today) == club:
		opp = today.away if today.home == club.id else today.home
	var oppo := btn(foot, "VIEW OPPO", Pal.BLUE, func(): Router.goto("team", {"club": opp, "back": "squad", "back_params": params}), 19)
	oppo.disabled = opp == ""
	for b in foot.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	refresh()


func _set_formation(f: String) -> void:
	sel.formation = f
	selected = -1
	refresh()


# --- slot model ----------------------------------------------------------------

func pid_at(slot: int) -> int:
	if slot < 0:
		return -1
	if slot < Selection.SIZE:
		return sel.slots[slot]
	var i := slot - Selection.SIZE
	return reserves[i] if i < reserves.size() else -1


func player_at(slot: int) -> Player:
	var pid := pid_at(slot)
	return career().player(pid) if pid >= 0 else null


## Any two slots can swap except reserve <-> reserve (their order is automatic).
func can_swap(a: int, b: int) -> bool:
	return a != b and not (a >= Selection.SIZE and b >= Selection.SIZE)


func swap(a: int, b: int) -> void:
	selected = -1
	if not can_swap(a, b):
		_redraw_slots()
		return
	var pa := pid_at(a)
	var pb := pid_at(b)
	# Reserves are derived from "everyone not in the 18", so only 18-slots are written.
	if a < Selection.SIZE:
		sel.slots[a] = pb
	if b < Selection.SIZE:
		sel.slots[b] = pa
	refresh.call_deferred()


# --- input from slots -----------------------------------------------------------

## Two taps on the same player within this many ms open his profile.
const DOUBLE_TAP_MS := 400
var _last_tap := {"slot": -1, "at": 0}


func on_tap(slot: int) -> void:
	var now := Time.get_ticks_msec()
	var double: bool = int(_last_tap["slot"]) == slot and now - int(_last_tap["at"]) < DOUBLE_TAP_MS
	_last_tap = {"slot": -1 if double else slot, "at": now}
	if double and pid_at(slot) >= 0:
		selected = slot
		_profile()
		return
	if selected < 0:
		if pid_at(slot) >= 0:
			selected = slot
			var p := player_at(slot)
			_message("%s SELECTED - DOUBLE-TAP: PROFILE" % p.display_name(), Pal.SELECT)
	elif selected == slot:
		selected = -1
		_message("TAP TWO PLAYERS TO SWAP THEM", Color.WHITE)
	else:
		swap(selected, slot)
		return
	_redraw_slots()



# --- view -----------------------------------------------------------------------

func refresh() -> void:
	reserves = []
	for p in career().club_players(club.id):
		if not sel.slots.has(p.id):
			reserves.append(p)
	reserves.sort_custom(func(a, b):
		if a.is_available() != b.is_available():
			return a.is_available()
		if a.position != b.position:
			return Positions.order(a.position) < Positions.order(b.position)
		return a.rating > b.rating)
	reserves = reserves.map(func(p): return p.id)
	_sort_bench()

	clear(rows_box)
	var slots := range(Selection.SIZE)
	for i in reserves.size():
		slots.append(Selection.SIZE + i)
	for s in slots:
		if s == Selection.XI:
			spacer(rows_box, 3)
		if s == Selection.SIZE:
			# Every reserve follows the bench: just scroll down.
			bar(rows_box, "RESERVES (%d)" % reserves.size(), Pal.PANEL, Pal.DIM, 12)
		rows_box.add_child(_row(s))
	for t in pitch.tokens:
		if not t.tapped.is_connected(on_tap):
			t.tapped.connect(on_tap)
	if formation_btn != null:
		formation_btn.text = sel.formation
	for f in formation_btns:
		formation_btns[f].color = Pal.LIME.darkened(0.3) if f == sel.formation else Pal.BLUE
	profile_btn.disabled = selected < 0
	pitch.layout()
	var problems := GameState.lineup_problems()
	if not problems.is_empty():
		_message("MOVE TO RESERVES: " + ", ".join(problems), Pal.RED)
	elif highlight >= 0 and selected < 0:
		_message(_where(highlight), Pal.LIME)
	else:
		_message("TAP TWO PLAYERS TO SWAP THEM", Color.WHITE)


## The bench (slots XI..SIZE-1) in position order, GK first, best first within
## a position, empty places last. Only the order changes: substitutes are
## picked by the match engine on merit, not by slot.
func _sort_bench() -> void:
	var bench := []
	for i in range(Selection.XI, Selection.SIZE):
		if sel.slots[i] >= 0:
			bench.append(sel.slots[i])
	bench.sort_custom(func(a, b):
		var pa := career().player(a)
		var pb := career().player(b)
		if pa.position != pb.position:
			return Positions.order(pa.position) < Positions.order(pb.position)
		return pa.rating > pb.rating)
	for i in range(Selection.XI, Selection.SIZE):
		var k := i - Selection.XI
		sel.slots[i] = bench[k] if k < bench.size() else -1


func _row(s: int) -> PlayerRow:
	var row := PlayerRow.new(self, s)
	row.tapped.connect(on_tap)
	if highlight >= 0 and pid_at(s) == highlight:
		# Bring the highlighted player's row into view.
		(func(): if is_instance_valid(row): rows_box.get_parent().ensure_control_visible(row)).call_deferred()
	return row


## Where a player is in the team: "J. SMITH: STARTING XI (CB)" etc.
func _where(pid: int) -> String:
	var p := career().player(pid)
	if p == null or p.club_id != club.id:
		return "THAT PLAYER IS NO LONGER IN YOUR SQUAD"
	var slot := sel.slots.find(pid)
	if slot >= 0 and slot < Selection.XI:
		return "%s: STARTING XI (%s)" % [p.display_name(), sel.role(slot)]
	if slot >= 0:
		return "%s: ON THE BENCH" % p.display_name()
	return "%s: IN THE RESERVES" % p.display_name()


func _profile() -> void:
	var p := player_at(selected)
	if p != null:
		# The profile's arrows step through the squad in this screen's order.
		var ids := sel.slots.filter(func(x): return x >= 0) + reserves
		Router.goto("player", {"pid": p.id, "back": "squad", "back_params": params, "ids": ids})


func _redraw_slots() -> void:
	profile_btn.disabled = selected < 0
	for r in rows_box.get_children():
		r.queue_redraw()
	for t in pitch.tokens:
		t.queue_redraw()


func _message(text: String, col: Color) -> void:
	var strength := LineupAI.xi_strength(career(), sel.xi(), sel.formation) / 11.0
	info.text = "XI %.1f*  %s" % [strength, text]
	info.fg = col


func _cycle(dir: int) -> void:
	sel.formation = Formations.cycle(sel.formation, dir)
	selected = -1
	refresh()


func _auto() -> void:
	LineupAI.auto_select(career(), club, sel.formation)
	sel = club.selection
	selected = -1
	refresh()


func _play() -> void:
	if GameState.user_fixture() == null:
		return
	var problems := GameState.lineup_problems()
	if not problems.is_empty():
		_message("MOVE TO RESERVES: " + ", ".join(problems), Pal.RED)
		_redraw_slots()
		return
	GameState.play_user_match()
	Router.goto("post_match")
