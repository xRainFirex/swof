class_name GameLogo
extends RefCounted
## The title logo, after SWOS's: "Sensational" in bouncing multicoloured
## script, "WORLD (ball) OF" in outlined capitals, and a big red, white and
## blue "FOOTBALL", then the season.
## draw() fills a box HEIGHT * k tall (k = 2 on PC).

const HEIGHT := 112
const NAME := "Sensational"
const COLOURS := [Color("e82820"), Color("f8d820"), Color("30b8f0"), Color("58d030"), Color("f08818"), Color("c048d8")]
const NAVY := Color("0c1448")
const RED := Color("e02020")

## Chunky script letters, 6 wide: the capital 9 rows, the rest 7 (drawn on the
## same baseline; lowercase sit on the bottom 5).
const SCRIPT := {
	"S": [".####.", "##..##", "##....", "###...", ".####.", "...###", "....##", "##..##", ".####."],
	"e": ["......", "......", ".####.", "##..##", "######", "##....", ".####."],
	"n": ["......", "......", "#####.", "##..##", "##..##", "##..##", "##..##"],
	"s": ["......", "......", ".#####", "###...", ".####.", "...###", "#####."],
	"a": ["......", "......", ".####.", "....##", ".#####", "##..##", ".#####"],
	"t": ["..##..", "..##..", "######", "..##..", "..##..", "..##..", "...###"],
	"i": ["..##..", "......", ".###..", "..##..", "..##..", "..##..", ".####."],
	"o": ["......", "......", ".####.", "##..##", "##..##", "##..##", ".####."],
	"l": [".###..", "..##..", "..##..", "..##..", "..##..", "..##..", ".####."],
}

const BALL := [
	"...kkkkk...",
	"..kkwwwkk..",
	".kwwwwwwwk.",
	"kwwwkkkwwwk",
	"kwwkkkkkwwk",
	"kkwkkkkkwkk",
	"kwwwkkkwwwk",
	"kwwwwwwwwwk",
	".kkwwwwwkk.",
	"..kkwwwkk..",
	"...kkkkk...",
]


static func draw(ci: CanvasItem, w: float, k: int, season: String) -> void:
	# Script unit: as big as fits the width.
	var u := clampi(int((w - 8) / (NAME.length() * 7 + 3)), 1, 3 * k)
	_script(ci, w, 0, u)
	var y := 9 * u + 3 * u + 4 * k
	_world_of(ci, w, y, k)
	y += 26 * k
	_football(ci, w, y, k)
	y += 46 * k
	Retro.text_in(ci, Rect2(0, y, w, 12 * k), season, Pal.DIM, Retro.CENTER, 8 * k)


## "Sensational": each letter its own colour, slanted, bouncing up and down,
## with a black outline and a light top edge.
static func _script(ci: CanvasItem, w: float, y0: float, u: int) -> void:
	var total := NAME.length() * 7 * u + 3 * u
	var x := floorf((w - total) / 2.0)
	for i in NAME.length():
		var g: Array = SCRIPT[NAME[i]]
		var col: Color = COLOURS[i % COLOURS.size()]
		var lift := u * 2 if i % 2 == 0 else 0
		# Everything sits on the capital's baseline.
		var at := Vector2(x + i * 7 * u, y0 + lift + u + (9 - g.size()) * u)
		# Outline, then the letter, then its highlight.
		for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			_glyph(ci, g, at + d * u, u, Color.BLACK, false)
		_glyph(ci, g, at, u, col, false)
		_glyph(ci, g, at, u, col.lightened(0.55), true)


## One script glyph in unit-sized pixels, slanted forward. `top_only` draws
## just the top pixel of each column (the highlight).
static func _glyph(ci: CanvasItem, g: Array, at: Vector2, u: int, col: Color, top_only: bool) -> void:
	var seen := {}
	for r in g.size():
		var row: String = g[r]
		var slant := floorf((g.size() - 1 - r) * u / 3.0)
		for c in row.length():
			if row[c] != "#":
				continue
			if top_only:
				if seen.has(c):
					continue
				seen[c] = true
			ci.draw_rect(Rect2(at.x + c * u + slant, at.y + r * u, u, u), col)


## "WORLD", a football, "OF": white capitals outlined in navy.
static func _world_of(ci: CanvasItem, w: float, y: float, k: int) -> void:
	var size := 16 * k
	var ball := BALL.size() * 2 * k
	var gap := 6 * k
	var total := Retro.text_width("WORLD", size) + ball + Retro.text_width("OF", size) + gap * 2
	var x := floorf((w - total) / 2.0)
	var ty := y + floorf((ball - 7 * 2 * k) / 2.0)
	_outlined(ci, Vector2(x, ty), "WORLD", size, Color.WHITE, NAVY, k)
	x += Retro.text_width("WORLD", size) + gap
	Retro.pattern(ci, Vector2(x + k, y + k), BALL, {"k": NAVY, "w": NAVY}, 2 * k)
	Retro.pattern(ci, Vector2(x, y), BALL, {"k": Color("101010"), "w": Color.WHITE}, 2 * k)
	x += ball + gap
	_outlined(ci, Vector2(x, ty), "OF", size, Color.WHITE, NAVY, k)


static func _outlined(ci: CanvasItem, pos: Vector2, t: String, size: int, fill: Color, edge: Color, k: int) -> void:
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(2, 2)]:
		Retro.text(ci, pos + d * k * 2, t, edge, size, false)
	Retro.text(ci, pos, t, fill, size, false)


## "FOOTBALL": big red letters with a white rim, a navy outline and shadow,
## and a lighter top edge.
static func _football(ci: CanvasItem, w: float, y: float, k: int) -> void:
	var size := 32 * k
	var t := "FOOTBALL"
	var p := Vector2(floorf((w - Retro.text_width(t, size)) / 2.0), y)
	var o := 2.0 * k
	Retro.text(ci, p + Vector2(o * 2.5, o * 2.5), t, NAVY, size, false)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		Retro.text(ci, p + d * o * 2.0, t, NAVY, size, false)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		Retro.text(ci, p + d * o, t, Color.WHITE, size, false)
	Retro.text(ci, p + Vector2(0, -k), t, Color("ff8070"), size, false)
	Retro.text(ci, p + Vector2(0, k), t, RED.darkened(0.25), size, false)
	Retro.text(ci, p, t, RED, size, false)
