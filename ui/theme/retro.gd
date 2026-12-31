class_name Retro
extends RefCounted
## Immediate-mode drawing helpers for the SWOS look: bevelled blocks, shadowed
## pixel text and tiny pixel-art icons. All positions are snapped to whole pixels.

const LEFT := 0
const CENTER := 1
const RIGHT := 2

const STAR := ["...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", ".#...#."]

const SHIRT := [".ss...ss.", "sspppppss", "sspppppss", "..ppppp..", "..ppppp..", "..ppppp..", "..ppppp.."]

const ICONS := {
	"ball": [".kkkkk.", "kwwwwwk", "kwwkwwk", "kwkkkwk", "kwwkwwk", "kwwwwwk", ".kkkkk."],
	"og": [".kkkkk.", "krrrrrk", "krrkrrk", "krkkkrk", "krrkrrk", "krrrrrk", ".kkkkk."],
	"assist": ["bbbbbbb", "bbbwbbb", "bbwbwbb", "bbwwwbb", "bbwbwbb", "bbwbwbb", "bbbbbbb"],
	"yellow": [".kkkkk.", ".kyyyk.", ".kyyyk.", ".kyyyk.", ".kyyyk.", ".kyyyk.", ".kkkkk."],
	"red": [".kkkkk.", ".krrrk.", ".krrrk.", ".krrrk.", ".krrrk.", ".krrrk.", ".kkkkk."],
	"second_yellow": ["kkkk...", "kyykkkk", "kyykrrk", "kyykrrk", "kkkkrrk", "...krrk", "...kkkk"],
	"injury": ["kkkkkkk", "kwwrwwk", "kwwrwwk", "krrrrrk", "kwwrwwk", "kwwrwwk", "kkkkkkk"],
	"knock": ["kkkkkkk", "kwwowwk", "kwwowwk", "kooooook", "kwwowwk", "kwwowwk", "kkkkkkk"],
	"sub_on": ["...g...", "..ggg..", ".ggggg.", "ggggggg", "..ggg..", "..ggg..", "..ggg.."],
	"sub_off": ["..rrr..", "..rrr..", "..rrr..", "rrrrrrr", ".rrrrr.", "..rrr..", "...r..."],
	"star": ["...o...", "..ooo..", "ooooooo", ".ooooo.", "..ooo..", ".oo.oo.", ".o...o."],
	"miss": ["r.....r", ".r...r.", "..r.r..", "...r...", "..r.r..", ".r...r.", "r.....r"],
}

const ICON_COLORS := {
	"k": Color(0.05, 0.05, 0.1), "w": Color.WHITE, "r": Color("e02020"), "y": Color("f8e020"),
	"b": Color("2060d0"), "g": Color("30c030"), "o": Color("f0b820"),
}


static func font() -> Font:
	return PixelFont.get_font()


static func scale_of(size: int) -> int:
	return maxi(1, size / PixelFont.BASE_SIZE)


static func text_width(s: String, size: int = 8) -> int:
	return s.length() * PixelFont.CELL_W * scale_of(size)


## Draw text with its top-left corner at pos.
static func text(ci: CanvasItem, pos: Vector2, s: String, col: Color = Color.WHITE, size: int = 8, shadow: bool = true) -> void:
	var k := scale_of(size)
	var base := Vector2(floorf(pos.x), floorf(pos.y) + PixelFont.ASCENT * k)
	if shadow:
		ci.draw_string(font(), base + Vector2(k, k), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Pal.SHADOW)
	ci.draw_string(font(), base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## Draw text aligned inside a rect, vertically centred.
static func text_in(ci: CanvasItem, rect: Rect2, s: String, col: Color = Color.WHITE, align: int = LEFT, size: int = 8, shadow: bool = true, pad: int = 3) -> void:
	var k := scale_of(size)
	var max_chars := int((rect.size.x - pad * 2) / (PixelFont.CELL_W * k))
	if s.length() > max_chars and max_chars > 0:
		s = s.left(max_chars)
	var w := text_width(s, size)
	var x := rect.position.x + pad
	if align == CENTER:
		x = rect.position.x + (rect.size.x - w) / 2.0
	elif align == RIGHT:
		x = rect.end.x - w - pad
	var y := rect.position.y + (rect.size.y - PixelFont.ASCENT * k) / 2.0
	text(ci, Vector2(roundf(x), roundf(y)), s, col, size, shadow)


## SWOS-style embossed block: light top/left edge, dark bottom/right edge.
static func bevel(ci: CanvasItem, rect: Rect2, col: Color, sunken: bool = false) -> void:
	var r := Rect2(rect.position.floor(), rect.size.floor())
	ci.draw_rect(r, col)
	var hi := col.lightened(0.4)
	var lo := col.darkened(0.55)
	if sunken:
		var tmp := hi
		hi = lo
		lo = tmp
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), hi)
	ci.draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), hi)
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), lo)
	ci.draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), lo)


## Horizontal gradient bar, as used for SWOS name rows.
static func gradient_bar(ci: CanvasItem, rect: Rect2, a: Color, b: Color) -> void:
	var r := Rect2(rect.position.floor(), rect.size.floor())
	var steps := 8
	var w := r.size.x / steps
	for i in steps:
		var x0 := floorf(r.position.x + i * w)
		var x1 := floorf(r.position.x + (i + 1) * w) if i < steps - 1 else r.end.x
		ci.draw_rect(Rect2(x0, r.position.y, x1 - x0, r.size.y), a.lerp(b, i / float(steps - 1)))
	ci.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), a.lightened(0.4))
	ci.draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), b.darkened(0.55))


static func pattern(ci: CanvasItem, pos: Vector2, rows: Array, colors: Dictionary, px: int = 1) -> void:
	var p := pos.floor()
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if colors.has(ch):
				ci.draw_rect(Rect2(p + Vector2(x, y) * px, Vector2(px, px)), colors[ch])


static func icon(ci: CanvasItem, pos: Vector2, kind: String, px: int = 1) -> void:
	if ICONS.has(kind):
		pattern(ci, pos, ICONS[kind], ICON_COLORS, px)


## Icon for a player's availability, or "" when fit.
static func status_icon(p: Player) -> String:
	if not p.injury.is_empty():
		return "injury"
	if p.suspended > 0:
		return "red"
	if p.knock > 0:
		return "knock"
	return ""


static func shirt(ci: CanvasItem, pos: Vector2, body: Color, sleeves: Color) -> void:
	pattern(ci, pos + Vector2(1, 1), SHIRT, {"p": Pal.SHADOW, "s": Pal.SHADOW})
	pattern(ci, pos, SHIRT, {"p": body, "s": sleeves})


## Five 7x7 stars with half-star support. Width 5 * 8 = 40px.
static func stars(ci: CanvasItem, pos: Vector2, rating: float) -> void:
	var on := Pal.YELLOW
	var off := Color(0.2, 0.22, 0.4)
	# Ratings are stored to 0.1; stars show the nearest half.
	rating = snappedf(rating, 0.5)
	for i in 5:
		var fill := clampf(rating - i, 0.0, 1.0)
		var origin := pos.floor() + Vector2(i * 8, 0)
		for y in STAR.size():
			var row: String = STAR[y]
			for x in row.length():
				if row[x] != "#":
					continue
				var lit := fill >= 1.0 or (fill >= 0.5 and x <= 3)
				ci.draw_rect(Rect2(origin + Vector2(x, y), Vector2.ONE), on if lit else off)


## Flags for what has no World data: the regions (confederation codes, as the
## WORLD screen and continental competitions use them) and the nations with a
## national team but no league (Intl.EXTRA).
const EXTRA_FLAGS := {
	"CONMEBOL": {"t": "h", "c": ["0055a4"], "dot": "ffd200"}, "CONCACAF": {"t": "h", "c": ["14215c"], "dot": "ffffff"},
	"AFC": {"t": "h", "c": ["008c45"], "dot": "ffffff"}, "CAF": {"t": "h", "c": ["ffd200"], "dot": "008c45"},
	"OFC": {"t": "h", "c": ["0055a4"], "dot": "ffd200"}, "FIFA": {"t": "h", "c": ["0055a4"], "dot": "ffffff"},
	"LIE": {"t": "h", "c": ["0055a4", "e30613"]}, "URU": {"t": "h", "c": ["ffffff", "6cb4e8", "ffffff", "6cb4e8"]},
	"COL": {"t": "h", "c": ["ffd200", "ffd200", "0055a4", "e30613"]}, "ECU": {"t": "h", "c": ["ffd200", "ffd200", "0055a4", "e30613"], "dot": "8b5a2b"},
	"CHI": {"t": "h", "c": ["ffffff", "e30613"]}, "PAR": {"t": "h", "c": ["e30613", "ffffff", "0055a4"]},
	"CAN": {"t": "v", "c": ["e30613", "ffffff", "e30613"], "dot": "e30613"}, "JAM": {"t": "h", "c": ["008c45", "ffd200", "111111"]},
	"GHA": {"t": "h", "c": ["e30613", "ffd200", "008c45"], "dot": "111111"}, "SEN": {"t": "v", "c": ["008c45", "ffd200", "e30613"], "dot": "008c45"},
	"NGA": {"t": "v", "c": ["008c45", "ffffff", "008c45"]}, "CIV": {"t": "v", "c": ["f58220", "ffffff", "008c45"]},
	"CMR": {"t": "v", "c": ["008c45", "e30613", "ffd200"]}, "MAR": {"t": "h", "c": ["e30613"], "dot": "008c45"},
	"ALG": {"t": "v", "c": ["008c45", "ffffff"], "dot": "e30613"}, "TUN": {"t": "h", "c": ["e30613"], "dot": "ffffff"},
	"EGY": {"t": "h", "c": ["e30613", "ffffff", "111111"]}, "MLI": {"t": "v", "c": ["008c45", "ffd200", "e30613"]},
	"GUI": {"t": "v", "c": ["e30613", "ffd200", "008c45"]}, "COD": {"t": "h", "c": ["0055a4"], "dot": "ffd200"},
}


## A nation's flag as a small pixel rectangle (World data: {t, c, dot?, tri?, small?}).
## Types: "h" / "v" stripes, "nordic" cross, "cross" (St George / Swiss), "saltire".
## Unknown nations get a plain grey box.
static func flag(ci: CanvasItem, rect: Rect2, code: String) -> void:
	var f: Dictionary = World.country(code).get("flag", EXTRA_FLAGS.get(code, Nations.info(code).get("flag", {})))
	if code == "" or code == World.EUROPE or code == World.UEFA:
		f = {"t": "h", "c": ["003399"], "dot": "ffcc00"}
	var r := Rect2(rect.position.floor(), rect.size.floor())
	ci.draw_rect(Rect2(r.position + Vector2(1, 1), r.size), Pal.SHADOW)
	if f.is_empty():
		ci.draw_rect(r, Pal.GREY)
		return
	var cols: Array = []
	for c in f.get("c", ["888888"]):
		cols.append(Color(c))
	var w := r.size.x
	var h := r.size.y
	match str(f.get("t", "h")):
		"v":
			var n := cols.size()
			for i in n:
				var x0 := floorf(w * i / n)
				var x1 := floorf(w * (i + 1) / n)
				ci.draw_rect(Rect2(r.position + Vector2(x0, 0), Vector2(x1 - x0, h)), cols[i])
		"nordic":
			ci.draw_rect(r, cols[0])
			var cx := floorf(w * 0.33)
			var cy := floorf(h / 2.0)
			ci.draw_rect(Rect2(r.position + Vector2(cx - 1, 0), Vector2(3, h)), cols[1])
			ci.draw_rect(Rect2(r.position + Vector2(0, cy - 1), Vector2(w, 3)), cols[1])
			if cols.size() > 2:
				ci.draw_rect(Rect2(r.position + Vector2(cx, 0), Vector2(1, h)), cols[2])
				ci.draw_rect(Rect2(r.position + Vector2(0, cy), Vector2(w, 1)), cols[2])
		"cross":
			ci.draw_rect(r, cols[0])
			var cx := floorf(w / 2.0)
			var cy := floorf(h / 2.0)
			if f.get("small", false):
				ci.draw_rect(Rect2(r.position + Vector2(cx - 1, 1), Vector2(2, h - 2)), cols[1])
				ci.draw_rect(Rect2(r.position + Vector2(cx - 3, cy - 1), Vector2(6, 2)), cols[1])
			else:
				ci.draw_rect(Rect2(r.position + Vector2(cx - 1, 0), Vector2(2, h)), cols[1])
				ci.draw_rect(Rect2(r.position + Vector2(0, cy - 1), Vector2(w, 2)), cols[1])
		"saltire":
			ci.draw_rect(r, cols[0])
			for x in int(w):
				var y := int(roundf(x * (h - 1) / maxf(w - 1, 1.0)))
				ci.draw_rect(Rect2(r.position + Vector2(x, y), Vector2(1, 1)), cols[1])
				ci.draw_rect(Rect2(r.position + Vector2(x, h - 1 - y), Vector2(1, 1)), cols[1])
		_:
			var n := cols.size()
			for i in n:
				var y0 := floorf(h * i / n)
				var y1 := floorf(h * (i + 1) / n)
				ci.draw_rect(Rect2(r.position + Vector2(0, y0), Vector2(w, y1 - y0)), cols[i])
	if f.has("tri"):
		var tc := Color(f["tri"])
		for x in int(w / 2.0):
			var span := int(h / 2.0) - int(x * h / w)
			if span > 0:
				ci.draw_rect(Rect2(r.position + Vector2(x, h / 2.0 - span), Vector2(1, span * 2)), tc)
	if f.has("dot"):
		ci.draw_rect(Rect2(r.position + Vector2(floorf(w / 2.0) - 1, floorf(h / 2.0) - 1), Vector2(3, 3)), Color(f["dot"]))