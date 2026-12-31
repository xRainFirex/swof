class_name ClubSelectScreen
extends Screen
## One league's clubs. Two uses:
##   default      - pick a club to start a new career (from the world data)
##   mode "view"  - browse the career's clubs in that league and open a team page
## params: league (id), mode, manager (new career). Without a league it goes to
## the country list first.


func _ready() -> void:
	var viewing: bool = params.get("mode", "") == "view"
	var league_id: String = params.get("league", "")
	if league_id == "":
		Router.goto.call_deferred("world" if viewing else "countries", {"mode": "world" if viewing else "new", "manager": params.get("manager", {})})
		return
	var league := World.league(league_id)
	var code: String = league["country"]
	var root := make_root(4, 3)
	bar(root, league["name"], Pal.TITLE, Pal.TITLE_TEXT, 16)
	if not viewing:
		label(root, "SELECT YOUR CLUB", Pal.YELLOW, HORIZONTAL_ALIGNMENT_CENTER)
	var list := scroll_list(root, 2)
	var clubs := []
	if viewing:
		for club in career().clubs.values():
			if club.league == league_id:
				clubs.append(club)
	else:
		for d in league["defs"]:
			clubs.append(Club.from_def(d))
	# Biggest clubs first, so the famous names are easy to find.
	clubs.sort_custom(func(a, b): return a.reputation > b.reputation if a.reputation != b.reputation else a.name < b.name)
	var grid := GridContainer.new()
	grid.columns = 2
	list.add_child(grid)
	for club in clubs:
		var b := SwosButton.new((club.short_name if Ui.phone else club.name).to_upper(), Pal.kit_bg(club), 20)
		b.text_color = Pal.YELLOW if viewing and club.id == career().user_club else Color.WHITE
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_view.bind(club.id) if viewing else _pick.bind(club.id))
		grid.add_child(b)
	back_row(root, func(): Router.goto("world" if viewing else "countries", {"mode": "world" if viewing else "new", "country": code, "manager": params.get("manager", {})}), 22, not viewing)


func _pick(club_id: String) -> void:
	Router.goto("loading", {"club": club_id, "manager": params.get("manager", {})})


func _view(club_id: String) -> void:
	Router.goto("team", {"club": club_id, "back": "clubs", "back_params": {"league": params.get("league", "")}})
