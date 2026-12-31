class_name CountrySelectScreen
extends Screen
## The football world, a region at a time. params:
##   mode    - "world" (browse) or "new" (pick a club for a new career)
##   region  - a REGIONS key: that region's competitions and nations
##   country - one nation's page instead
##   manager - carried through for a new career
## World: your country, then the regions -> a region's club and international
## competitions (Europe: coefficients too) and its nations, including those
## with only a national team -> a nation's coefficient, places, national team
## and competitions. New career: regions with leagues -> nations -> leagues ->
## club list.

## Regions: World.REGIONS.
const REGIONS := World.REGIONS


func _ready() -> void:
	var mode: String = params.get("mode", "world")
	var code: String = params.get("country", "")
	var region: String = params.get("region", "")
	# Choosing a club for a new career: names from the packs in the folder now.
	if mode == "new":
		Packs.refresh()
	var root := make_root(4, 3)
	if code != "":
		bar(root, _name(code), Pal.TITLE, Pal.TITLE_TEXT, 16)
		var list := scroll_list(root, 2)
		if mode == "new":
			_new_leagues(list, code)
		else:
			_country_page(list, code)
		back_row(root, func(): _go(mode, region_of(code), ""), 22, mode == "new")
	elif region != "":
		bar(root, REGIONS[region][0], Pal.TITLE, Pal.TITLE_TEXT, 16)
		_region_page(scroll_list(root, 2), mode, region)
		back_row(root, func(): _go(mode, "", ""), 22, mode == "new")
	else:
		bar(root, "SELECT A REGION" if mode == "new" else "WORLD", Pal.TITLE, Pal.TITLE_TEXT, 16)
		if mode == "new":
			var s: int = GameState.new_slot if GameState.new_slot >= 0 else GameState.slot
			label(root, "SAVING TO SLOT %d%s" % [s + 1, " - REPLACING THE CAREER THERE" if SaveManager.has_save(s) else ""], Pal.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
		_regions(scroll_list(root, 2), mode)
		btn(root, "BACK", Pal.RED, _back, 22)


static func region_of(code: String) -> String:
	return World.region_of(code)


static func league_nations(region: String) -> Array:
	return World.region_nations(region)


## Nations with only a national team (no league data), by region.
func _team_only(region: String) -> Array:
	var out := []
	if not GameState.has_career():
		return out
	for code in Nations.names():
		if World.country(code).is_empty() and region_of(code) == region and career().nations.has(Intl.nation_id(code)):
			out.append(code)
	out.sort_custom(func(a, b): return _name(a) < _name(b))
	return out


func _name(code: String) -> String:
	if not World.country(code).is_empty():
		return World.country_name(code)
	if GameState.has_career() and career().nations.has(Intl.nation_id(code)):
		return career().nations[Intl.nation_id(code)].name.to_upper()
	return Nations.name_of(code)


# --- the top: your country and the regions ------------------------------------------

func _regions(list: VBoxContainer, mode: String) -> void:
	if mode != "new" and GameState.has_career():
		var home: String = GameState.user_club().country
		bar(list, "YOUR COUNTRY", Pal.AMBER, Color.WHITE, 12, true)
		var row := CountryRow.new(home, World.country_name(home), REGIONS[region_of(home)][0], Pal.SELECT.darkened(0.2))
		row.pressed.connect(_go.bind(mode, "", home))
		list.add_child(row)
		var mine := Intl.user_nation(career())
		if mine != "":
			var nat: Club = career().club(mine)
			var nrow := CountryRow.new(nat.country, nat.name.to_upper() + " NATIONAL TEAM", "YOUR TEAM", Pal.SELECT.darkened(0.2))
			nrow.pressed.connect(func(): Router.goto("nation", {"back": "world", "back_params": {"mode": "world"}}))
			list.add_child(nrow)
		spacer(list, 3)
	bar(list, "REGIONS", Pal.BLUE, Color.WHITE, 12, true)
	for r in REGIONS:
		var leagues := league_nations(r).size()
		var note := ""
		if r == "FIFA":
			if mode == "new":
				continue
			note = "WORLD COMPETITIONS"
		elif mode == "new":
			if leagues == 0:
				continue
			note = "%d COUNTR%s" % [leagues, "Y" if leagues == 1 else "IES"]
		else:
			var teams := leagues + _team_only(r).size()
			note = "%d NATION%s" % [teams, "" if teams == 1 else "S"]
		var row := CountryRow.new(r, REGIONS[r][0], note, Pal.BLUE.darkened(0.2))
		row.pressed.connect(_go.bind(mode, r, ""))
		list.add_child(row)


# --- a region --------------------------------------------------------------------------

func _region_page(list: VBoxContainer, mode: String, region: String) -> void:
	var back := {"back": "world", "back_params": {"mode": "world", "region": region}}
	if mode != "new" and GameState.has_career():
		_club_comps(list, region, back)
		_intl_comps(list, region, back)
	if region == "FIFA":
		return
	var nations := league_nations(region)
	var ranked := Europe.ranking(career()) if mode != "new" and GameState.has_career() else []
	if region == "UEFA" and not ranked.is_empty():
		# Unranked (suspended) nations last.
		var pos := func(code): return ranked.find(code) if ranked.has(code) else 999
		nations.sort_custom(func(a, b): return pos.call(a["code"]) < pos.call(b["code"]))
	else:
		nations.sort_custom(func(a, b): return a["rank"] < b["rank"])
	var home: String = GameState.user_club().country if mode != "new" and GameState.has_career() else ""
	if not nations.is_empty():
		bar(list, "NATIONS", Pal.AMBER, Color.WHITE, 12, true)
	for n in nations:
		var note := ""
		if mode == "new":
			var top: Array = World.leagues_at(n["code"], 1)
			note = top[0]["short"] if not top.is_empty() else ""
		elif region != "UEFA":
			note = _strength_note(n["code"])
		elif n.get("banned", false):
			note = "SUSPENDED"
		else:
			note = "#%d  %.1f" % [ranked.find(n["code"]) + 1, Europe.country_coeff(career(), n["code"])]
		var row := CountryRow.new(n["code"], n["name"], note, Pal.SELECT.darkened(0.2) if n["code"] == home else Pal.PANEL)
		row.pressed.connect(_go.bind(mode, region, n["code"]))
		list.add_child(row)
	if mode == "new":
		return
	var others := _team_only(region)
	if not others.is_empty():
		spacer(list, 3)
		bar(list, "NATIONAL TEAMS ONLY", Pal.AMBER, Color.WHITE, 12, true)
		for code in others:
			var row := CountryRow.new(code, _name(code), _strength_note(code), Pal.PANEL)
			row.pressed.connect(_go.bind(mode, region, code))
			list.add_child(row)


func _strength_note(code: String) -> String:
	var nat: Club = career().nations.get(Intl.nation_id(code))
	return "STRENGTH %d" % nat.reputation if nat != null else ""


## The region's club competitions (Europe: and the coefficients).
func _club_comps(list: VBoxContainer, region: String, back: Dictionary) -> void:
	var ids: Array = Europe.IDS if region == "UEFA" else Continental.IDS.filter(func(id): return Continental.INFO[id]["conf"] == region)
	var comps := ids.filter(func(id): return career().comps.has(id))
	if comps.is_empty() and region != "UEFA":
		return
	bar(list, "CLUB COMPETITIONS", Pal.BLUE, Color.WHITE, 12, true)
	for id in comps:
		_comp_row(list, career().comps[id], back)
	if region == "UEFA":
		for t in [["COUNTRY COEFFICIENTS", "countries"], ["CLUB COEFFICIENTS", "clubs"]]:
			var row := CountryRow.new(World.EUROPE, t[0], "EURO RANKINGS", Pal.PURPLE)
			row.pressed.connect(func(): Router.goto("coeffs", {"tab": t[1]}))
			list.add_child(row)
	spacer(list, 3)


## The region's national-team competitions (WORLD: friendlies and the rest).
func _intl_comps(list: VBoxContainer, region: String, back: Dictionary) -> void:
	var comps := career().comps.values().filter(func(x): return x.kind == "intl" and _comp_region(x.country) == region)
	if comps.is_empty():
		return
	bar(list, "INTERNATIONAL", Pal.BLUE, Color.WHITE, 12, true)
	for ic in comps:
		_comp_row(list, ic, back)
	spacer(list, 3)


## The region of a competition's "country" (a confederation, or FIFA for the
## world's own).
static func _comp_region(conf: String) -> String:
	return World.region_of_conf(conf)


func _comp_row(list: VBoxContainer, comp: Competition, back: Dictionary) -> void:
	var w: String = comp.data.get("winner", "")
	var row := CountryRow.new(comp.country, comp.name, ("WON BY " + career().club(w).short_name) if w != "" else "", Pal.BLUE.darkened(0.2))
	var p := back.duplicate()
	p["comp"] = comp.id
	row.pressed.connect(func(): Router.goto("tables", p))
	list.add_child(row)


# --- a nation ----------------------------------------------------------------------------

## A nation in the world view: coefficient, places, national team, then its
## competitions.
func _country_page(list: VBoxContainer, code: String) -> void:
	var c := career()
	var has_league := not World.country(code).is_empty()
	var ranked := Europe.ranking(c)
	var rank := ranked.find(code) + 1
	var info := ""
	if not has_league:
		info = "%s - NO LEAGUE IN THE GAME" % REGIONS[region_of(code)][0]
	elif not World.is_uefa(code):
		info = "%s - OUTSIDE THE EUROPEAN COMPETITIONS" % World.conf_name(code)
	elif World.country(code).get("banned", false):
		info = "SUSPENDED FROM EUROPEAN COMPETITIONS"
	else:
		info = "EURO RANK %d - COEFFICIENT %.3f" % [rank, Europe.country_coeff(c, code)]
	list.add_child(CountryRow.new(code, info, "", Pal.PANEL_DARK))
	if rank > 0:
		_coeff_detail(list, code, rank)
	spacer(list, 3)
	var back := {"back": "world", "back_params": {"mode": "world", "country": code}}
	var nat: Club = c.nations.get(Intl.nation_id(code))
	if nat != null:
		var nrow := CountryRow.new(code, "NATIONAL TEAM", "STRENGTH %d" % nat.reputation, Pal.kit_bg(nat))
		nrow.pressed.connect(func(): Router.goto("nation", {"code": code, "back": "world", "back_params": back["back_params"]}))
		list.add_child(nrow)
	# Nations without a league: their home-based players (HomePools).
	var pool: Club = c.clubs.get(HomePools.pool_id(code))
	if pool != null:
		var prow := CountryRow.new(code, "HOME-BASED PLAYERS", "%d PLAYERS" % pool.player_ids.size(), Pal.PANEL)
		prow.pressed.connect(func(): Router.goto("team", {"club": pool.id, "back": "world", "back_params": back["back_params"]}))
		list.add_child(prow)
	for comp in c.country_comps(code):
		var colour := Pal.AMBER if comp.is_league() else (Pal.BLUE if comp.kind == "cup" else Pal.PURPLE)
		var note := ""
		if comp.is_league():
			var t := LeagueTable.build(c, comp)
			if not t.is_empty() and t[0]["pl"] > 0:
				note = "LEADERS: " + c.club(t[0]["club"]).short_name
		elif comp.data.get("winner", "") != "":
			note = "WON BY " + c.club(comp.data["winner"]).short_name
		var row := CountryRow.new(code, comp.name, note, colour)
		var p := back.duplicate()
		p["comp"] = comp.id
		row.pressed.connect(func(): Router.goto("tables", p))
		list.add_child(row)
	# Its continent's club competitions (outside Europe).
	if has_league and not World.is_uefa(code):
		for id in Continental.IDS:
			var cc: Competition = c.comps.get(id)
			if cc == null or cc.country != World.country(code).get("conf", ""):
				continue
			var row := CountryRow.new(code, cc.name, World.country_name(cc.country), Pal.PURPLE)
			var p := back.duplicate()
			p["comp"] = id
			row.pressed.connect(func(): Router.goto("tables", p))
			list.add_child(row)
	if has_league:
		for l in World.leagues_of(code):
			if l["no_league"]:
				var row := CountryRow.new(code, l["name"], "CLUBS", Pal.PANEL)
				row.pressed.connect(func(): Router.goto("clubs", {"league": l["id"]}))
				list.add_child(row)


## The five seasons behind the coefficient, this season so far, and what each
## finishing place earns next season.
func _coeff_detail(list: VBoxContainer, code: String, rank: int) -> void:
	var c := career()
	var hist: Array = c.euro.get("cc", {}).get(code, [])
	var labels := Europe.season_labels(c)
	var now: float = float(Europe.season_points(c)["cc"].get(code, 0.0))
	var cw := 38 if Ui.phone else 50
	var head := []
	var vals := []
	for i in 5:
		head.append({"x": i * (cw + 2), "w": cw, "t": labels[i], "bg": Pal.ORANGE, "al": Retro.CENTER, "pad": 0})
		var v: float = int(hist[i]) / 1000.0 if i < hist.size() else 0.0
		vals.append({"x": i * (cw + 2), "w": cw, "t": "%.2f" % v, "bg": Pal.PANEL_DARK if i > 0 else Pal.PANEL, "fg": Color.WHITE if i > 0 else Pal.DIM, "al": Retro.CENTER, "pad": 0})
	head.append({"x": 5 * (cw + 2), "w": 0, "t": "NOW", "bg": Pal.GREEN, "al": Retro.CENTER, "pad": 0})
	vals.append({"x": 5 * (cw + 2), "w": 0, "t": "%.2f" % now, "bg": Pal.CELL, "al": Retro.CENTER, "pad": 0})
	list.add_child(CellRow.new(head, 12))
	list.add_child(CellRow.new(vals, 13))
	var drop: float = int(hist[0]) / 1000.0 if not hist.is_empty() else 0.0
	label(list, "%s DROPS OFF AT THE END OF THE SEASON: WITH THIS SEASON SO FAR IT WOULD BE %.3f." % [labels[0], Europe.country_coeff(c, code) - drop + now], Pal.DIM)
	var nxt := c.season + 1
	bar(list, "%d/%02d PLACES - RANK %d" % [nxt, (nxt + 1) % 100, rank], Pal.BLUE, Color.WHITE, 12, true)
	var fp := Europe.finish_places(rank, code)
	if fp.is_empty():
		label(list, "NO EUROPEAN PLACES", Pal.DIM)
	for p in fp:
		list.add_child(CellRow.new([
			{"x": 0, "w": 78 if Ui.phone else 96, "t": p[0], "bg": Pal.AMBER if p[0] == "CUP WINNERS" or str(p[0]).begins_with("LEAGUE CUP") else Pal.PANEL},
			{"x": (78 if Ui.phone else 96) + 2, "w": 0, "t": p[1], "bg": Pal.PANEL_DARK},
		], 12))
	label(list, "THE RANKING AT THE END OF LAST SEASON DECIDES NEXT SEASON'S PLACES. A CUP WINNER WHO HAS ALREADY QUALIFIED PASSES THE PLACE TO THE NEXT CLUB IN THE LEAGUE.", Pal.DIM)


func _new_leagues(list: VBoxContainer, code: String) -> void:
	for l in World.leagues_of(code):
		if l["no_league"]:
			continue
		var row := CountryRow.new(code, l["name"], "%d CLUBS" % l["defs"].size(), Pal.AMBER)
		row.pressed.connect(func(): Router.goto("club_select", {"league": l["id"], "manager": params.get("manager", {})}))
		list.add_child(row)


func _go(mode: String, region: String, code: String) -> void:
	var p := {"mode": mode, "manager": params.get("manager", {})}
	if region != "":
		p["region"] = region
	if code != "":
		p["country"] = code
	Router.goto("world" if mode == "world" else "countries", p)


func _back() -> void:
	if params.get("mode", "world") == "new":
		Router.goto("manager", {"manager": params.get("manager", {})})
	else:
		Router.goto("hub")
