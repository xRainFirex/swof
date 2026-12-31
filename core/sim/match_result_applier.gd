class_name MatchResultApplier
extends RefCounted
## Commits a match report to the career: result, player stats, suspensions and
## injuries. Called when the user presses CONTINUE (and for every CPU match).

const YELLOW_LIMIT := 5


static func apply(career: CareerState, rep: Dictionary) -> void:
	var fx: Fixture = career.fixtures[int(rep["fixture_id"])]
	if fx.played:
		return
	fx.played = true
	fx.hg = int(rep["hg"])
	fx.ag = int(rep["ag"])
	fx.et = bool(rep["et"])
	var pens: Array = rep["pens"]
	if pens.size() == 2:
		fx.ph = int(pens[0])
		fx.pa = int(pens[1])
	var comp: Competition = career.comps[fx.comp_id]
	# Internationals: no gate money, and bans don't carry into club football.
	var intl := comp.kind == "intl"
	if not intl:
		Finance.gate(career, rep)
	if comp.kind == "euro":
		Europe.on_result(career, comp, fx)
	elif comp.kind == "cont":
		Continental.on_result(career, comp, fx)

	for side in 2:
		var club: Club = career.club(fx.home if side == 0 else fx.away)
		var is_user := club.id == career.user_club and Jobs.managing(career)
		# Existing bans are served by this match before new ones are added.
		for pid in ([] if intl else club.player_ids):
			var p: Player = career.players[pid]
			if p.suspended > 0:
				p.suspended -= 1
				if is_user and p.suspended == 0:
					career.add_news("%s HAS SERVED HIS SUSPENSION" % p.display_name())
		for l in rep["lines"][side]:
			var p: Player = career.player(int(l["pid"]))
			if p == null:
				continue
			var s := p.comp_stats(fx.comp_id)
			if l["started"]:
				s[PlayerSeasonStats.ST] += 1
			else:
				s[PlayerSeasonStats.SB] += 1
			s[PlayerSeasonStats.G] += int(l["g"])
			s[PlayerSeasonStats.OG] += int(l["og"])
			s[PlayerSeasonStats.A] += int(l["a"])
			s[PlayerSeasonStats.Y] += int(l["yel"])
			if l["red"]:
				s[PlayerSeasonStats.R] += 1
			if l["gkdef"]:
				s[PlayerSeasonStats.GC] += int(l["conc"])
				if l["cs"]:
					s[PlayerSeasonStats.CS] += 1
			s[PlayerSeasonStats.RS] += float(l["rating"])
			s[PlayerSeasonStats.RN] += 1
			s[PlayerSeasonStats.MI] += int(l.get("minutes", 0))
			s[PlayerSeasonStats.MN] += 1
			if l.get("motm", false):
				s[PlayerSeasonStats.MM] += 1

			# Yellows that led to a sending-off don't count towards accumulation.
			if comp.is_league() and not l["red"] and int(l["yel"]) > 0:
				p.league_yellows += int(l["yel"])
				if p.league_yellows >= YELLOW_LIMIT:
					p.league_yellows -= YELLOW_LIMIT
					p.suspended += 1
					if is_user:
						career.add_news("%s BANNED FOR 1 MATCH (%d BOOKINGS)" % [p.display_name(), YELLOW_LIMIT])
			if l["red"] and not intl:
				var ban := int(l["ban"])
				p.suspended += ban
				if is_user:
					career.add_news("%s SENT OFF - BANNED FOR %d MATCH%s" % [p.display_name(), ban, "" if ban == 1 else "ES"])
			var knock := int(l.get("knock", 0))
			if knock > 0 and p.injury.is_empty():
				var fresh := p.knock == 0
				p.knock = maxi(p.knock, knock)
				if is_user and fresh:
					career.add_news("%s HAS A KNOCK (%s) - CAN PLAY BUT RISKS INJURY" % [p.display_name(), Injuries.duration_text(knock)])
			var inj: Dictionary = l["inj"]
			if not inj.is_empty():
				p.knock = 0
				p.injury = {"type": inj["type"], "severity": inj["severity"], "days": int(inj["days"])}
				if is_user:
					career.add_news("%s INJURED: %s (%s)" % [p.display_name(), inj["type"], Injuries.duration_text(int(inj["days"]))])
				elif intl and p.club_id == career.user_club and Jobs.managing(career):
					career.add_news("%s INJURED ON INTERNATIONAL DUTY: %s (%s)" % [p.display_name(), inj["type"], Injuries.duration_text(int(inj["days"]))])
