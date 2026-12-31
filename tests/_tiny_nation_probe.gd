extends SceneTree
## Scratch: a tiny nation's champion - how far its reputation can climb, the
## crowd at each level and when its board would build.
##   godot --headless --path . -s tests/_tiny_nation_probe.gd


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	root.get_node("GameState").autosave = false
	Packs.enabled = false
	World.reload()
	var c := CareerFactory.create("SMR_DOM", 5)
	var club := c.club("SMR_DOM")
	var reps := []
	for id in c.league_of(club.id).club_ids:
		reps.append(c.club(id).reputation)
	reps.sort()
	print("rep %d capacity %d scale %.2f ticket £%d league reps %s" % [club.reputation, club.capacity, Stadium.scale(club), Stadium.ticket(club), reps])
	var base := Standing.base_coeff("SMR")
	print("coeff %.1f slope %.2f rank %d" % [base, Standing.slope(), Europe.ranking(c).find("SMR") + 1])
	# San Marino's standing after climbing the European ranking.
	for coeff in [base, 5.0, 10.0, 20.0, 40.0]:
		Standing._standing["SMR"] = coeff
		Standing._ratio["SMR"] = coeff / base
		var top := Standing.ceiling(c, "SMR")
		print("COEFF %.1f: ceiling %d, with own European lift %d, crowd factor %.2f" % [coeff, top, top + Standing.LIFT_MAX, Standing.factor("SMR", "crowd")])
		var fills := 0
		for r in range(5, 100):
			club.reputation = r
			club.ticket_mult = 1.0
			var d := Finance.expected_crowd(club) * (1.0 + Finance.avg_rep(club.league) / 300.0) * Stadium.scale(club)
			if fills == 0 and d >= club.capacity * (1.0 + Stadium.TURN_SHARE):
				fills = r
			if r in [11, 15, 20, 25, 30, 35, 40, 45, 50, 60] and coeff in [base, 10.0]:
				club.ticket_mult = Stadium.PRICE_MIN
				var cheap := Finance.expected_crowd(club) * (1.0 + Finance.avg_rep(club.league) / 300.0)
				print("  rep %d: crowd %d (%d at the lowest prices)" % [r, roundi(d), roundi(cheap)])
		print("  expands from rep %d" % fills)
	quit(0)
