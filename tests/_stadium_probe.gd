extends SceneTree
## Scratch: a big club that has just had a stand built and keeps selling out,
## summer by summer: what its board wants, what it costs and what it does.
##   godot --headless --path . -s tests/_stadium_probe.gd -- --cap=61000 --bank=100 --profit=40 --debt=50
## (money in millions; its reputation rises 2 a year)


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	root.get_node("GameState").autosave = false
	Packs.enabled = false
	World.reload()
	var o := {"cap": 61000, "bank": 100, "profit": 40, "debt": 50, "years": 10}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2 and o.has(kv[0]):
			o[kv[0]] = int(kv[1])
	var c := CareerFactory.create("RAN", 5)
	var club := c.club("RAN")
	print("start: rep %d capacity %d scale %.3f ticket £%d" % [club.reputation, club.capacity, Stadium.scale(club), Stadium.ticket(club)])
	club.capacity = o["cap"]
	club.ticket_mult = 1.5
	club.balance = int(o["bank"]) * 1000000
	if o["debt"] > 0:
		club.ground["debt"] = int(o["debt"]) * 1000000
		club.ground["repay"] = int(o["debt"]) * 1000000 / (8 * 52)
	club.ground["streak"] = 2
	for year in int(o["years"]):
		club.reputation = mini(club.reputation + 2, 95)
		var demand := Finance.expected_crowd(club) * (1.0 + Finance.avg_rep("PREM") / 300.0) * Stadium.scale(club)
		club.ground["g"] = 19
		club.ground["so"] = 19 if demand >= club.capacity else 0
		club.ground["dem"] = 19 * roundi(demand)
		club.ground["att"] = 19 * mini(roundi(demand), club.capacity)
		c.season += 1
		c.date = DateUtil.from_ymd(c.season, 7, 1)
		var held := club.capacity
		var bank := club.balance
		var news := Stadium.summer(c)
		news = news.filter(func(l): return l.begins_with("THE BOARD"))
		print("%d rep %d crowd %d ground %d bank %s debt %s ticket £%d %s" % [c.season, club.reputation, roundi(demand), held, Fmt.money(bank), Fmt.money(Stadium.debt(club)), Stadium.ticket(club), " ".join(news)])
		for d in [DateUtil.from_ymd(c.season + 1, 1, 1), DateUtil.from_ymd(c.season + 1, 6, 30)]:
			c.date = d
			Stadium.open_due(c)
		club.balance += int(o["profit"]) * 1000000
		Stadium.repay(club, 52.0)
	quit(0)
