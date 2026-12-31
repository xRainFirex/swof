class_name Pal
extends RefCounted
## SWOS-inspired palette.

const SHADOW := Color(0, 0, 0, 0.9)
const BG := Color("0a0f5c")
const PANEL := Color("1c2a8c")
const PANEL_DARK := Color("0b1250")
const TITLE := Color("d8b4b8")
const TITLE_TEXT := Color("2a2a3a")
const GREEN := Color("2f8f1f")
const LIME := Color("9ec41c")
const RED := Color("d42020")
const AMBER := Color("e07818")
const ORANGE := Color("e89020")
const BLUE := Color("2f7fe0")
const CYAN := Color("3aa8e8")
const PURPLE := Color("8a36b8")
const MAGENTA := Color("b03090")
const GREY := Color("5a5a6a")
const CELL := Color("b0949c")
const SELECT := Color("c8d820")
const YELLOW := Color("f8e020")
const GOLD := Color("f0b820")
const WHITE := Color.WHITE
const DIM := Color("a0a8d0")
const PITCH_A := Color("2c8c2c")
const PITCH_B := Color("35a035")


static func lum(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


## Background colour for a club bar that keeps white text readable.
static func kit_bg(club: Club) -> Color:
	if lum(club.kit1) < 0.75:
		return club.kit1
	if lum(club.kit2) < 0.75:
		return club.kit2
	return club.kit1.darkened(0.5)


## Accent colour contrasting with kit_bg (for shirt numbers, stripes).
static func kit_fg(club: Club) -> Color:
	var bg := kit_bg(club)
	var other := club.kit2 if bg == club.kit1 else club.kit1
	if absf(lum(other) - lum(bg)) < 0.3:
		return WHITE if lum(bg) < 0.5 else Color.BLACK
	return other


## Readable text on a (possibly light) background.
static func ink(bg: Color) -> Color:
	return WHITE if lum(bg) < 0.6 else Color("1a1a2a")


## The trim of a [shirt, trim] kit, or a contrasting colour if the two are too alike.
static func trim(kit: Array) -> Color:
	var s: Color = kit[0]
	var t: Color = kit[1]
	if Kits.clash(s, t):
		return WHITE if lum(s) < 0.5 else Color.BLACK
	return t


## A team's name text on its match-kit bar: `mine` in yellow where readable.
static func kit_text(bg: Color, mine: bool = false) -> Color:
	if mine:
		return YELLOW if lum(bg) < 0.6 else Color("6a1a8a")
	return ink(bg)


static func rating_color(r: float) -> Color:
	if r >= 8.0:
		return GREEN
	if r >= 7.0:
		return LIME.darkened(0.15)
	if r >= 6.0:
		return AMBER
	return RED
