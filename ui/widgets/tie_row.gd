class_name TieRow
extends RefCounted
## Builds the standard "HOME  2-1  AWAY" fixture row used by results, cups and
## the day screen. Shootout results show "P"; knocked-out cup sides are dimmed.
## Rows with a stored match report are tappable (connect `pressed`).


static func build(career: CareerState, f: Fixture) -> CellRow:
	var comp: Competition = career.comps[f.comp_id]
	var h := career.club(f.home)
	var a := career.club(f.away)
	var mine: bool = f.involves(career.user_club)
	var score := "V"
	if f.played:
		score = "%d-%d" % [f.hg, f.ag]
		if f.ph >= 0:
			score += "P"
	var won := f.winner()
	# Each side in the kit it wears for this match (the visitors change on a clash).
	var kits := Kits.for_match(h, a)
	var hb: Color = kits[0][0]
	var ab: Color = kits[1][0]
	var row := CellRow.new([
		{"x": 0, "wf": 0.43, "t": h.short_name, "bg": hb, "al": Retro.RIGHT, "fg": Pal.kit_text(hb, mine)},
		{"xf": 0.435, "wf": 0.13, "t": score, "bg": Pal.PANEL_DARK, "al": Retro.CENTER, "pad": 0, "fg": Pal.LIME if f.ph >= 0 else Color.WHITE},
		{"xf": 0.57, "wf": 0.43, "t": a.short_name, "bg": ab, "fg": Pal.kit_text(ab, mine)},
	], 13)
	if comp.kind == "cup" and won != "" and not Cups.is_group_round(comp, f.round):
		var out := 0 if won == f.away else 2
		row.cells[out]["bg"] = Pal.GREY.darkened(0.3)
		row.cells[out]["fg"] = Pal.YELLOW if mine else Color.WHITE
	if f.played and career.reports.has(str(f.id)):
		row.make_pressable()
	return row


## Heading for a set of same-day fixtures in one competition.
static func round_title(comp: Competition, f: Fixture) -> String:
	if Cups.is_group_round(comp, f.round):
		return "GROUPS MATCHDAY %d" % f.round
	return f.label
