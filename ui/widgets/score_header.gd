class_name ScoreHeader
extends Control
## Post-match header: both clubs in kit colours with large scores, then venue,
## attendance and any extra-time / penalties line.

var rep: Dictionary
var home: Club
var away: Club


func _init(r: Dictionary, h: Club, a: Club) -> void:
	rep = r
	home = h
	away = a
	var extra_line := _extra_text() != ""
	custom_minimum_size = Vector2(0, 66 if extra_line else 56)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The team bars' widest (PC): names and scores close together, centred,
## rather than at opposite ends of a wide screen.
const MAX_BARS := 360.0


func _draw() -> void:
	var w := size.x
	var kits := Kits.for_match(home, away)
	var bw := minf(w, MAX_BARS)
	var x := floorf((w - bw) / 2.0)
	_team(Rect2(x, 0, bw, 20), home, kits[0], int(rep["hg"]))
	_team(Rect2(x, 22, bw, 20), away, kits[1], int(rep["ag"]))
	var info := "%s   ATT %s" % [rep["venue"], _thousands(int(rep["attendance"]))]
	Retro.text_in(self, Rect2(0, 44, w, 10), info.to_upper(), Pal.DIM, Retro.CENTER)
	var extra := _extra_text()
	if extra != "":
		Retro.text_in(self, Rect2(0, 55, w, 10), extra, Pal.YELLOW, Retro.CENTER)


## "AGG 3-2", extra time and shootout details, e.g. "AGG 2-2 - AET - HEARTS WIN 4-3 ON PENS".
func _extra_text() -> String:
	var parts := []
	var agg: Array = rep.get("agg", [])
	if agg.size() == 2:
		parts.append("AGG %d-%d" % [agg[0], agg[1]])
	var pens: Array = rep["pens"]
	if rep["et"]:
		parts.append("AET")
	if pens.size() == 2:
		var winner := home if pens[0] > pens[1] else away
		parts.append("%s WIN %d-%d ON PENS" % [winner.short_name, maxi(pens[0], pens[1]), mini(pens[0], pens[1])])
	elif rep["et"] and agg.is_empty():
		parts[parts.size() - 1] = "AFTER EXTRA TIME"
	return " - ".join(parts)

## A team bar in the kit it wore.
func _team(r: Rect2, club: Club, kit: Array, goals: int) -> void:
	var bg: Color = kit[0]
	var sw := 40.0
	Retro.gradient_bar(self, Rect2(r.position.x, r.position.y, r.size.x - sw - 2, r.size.y), bg, bg.darkened(0.25))
	draw_rect(Rect2(r.position.x + 3, r.position.y + 3, 4, r.size.y - 6), Pal.trim(kit))
	Retro.text_in(self, Rect2(r.position.x + 10, r.position.y, r.size.x - sw - 12, r.size.y), club.name.to_upper(), Pal.ink(bg), Retro.LEFT, 8, Pal.lum(bg) < 0.6)
	var sr := Rect2(r.end.x - sw, r.position.y, sw, r.size.y)
	Retro.bevel(self, sr, Pal.PANEL_DARK)
	Retro.text_in(self, sr, str(goals), Color.WHITE, Retro.CENTER, 16, true, 0)


static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out
