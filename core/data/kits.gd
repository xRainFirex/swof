class_name Kits
extends RefCounted
## Home and away kits as [shirt, trim] colour pairs, and which ones two clubs
## wear against each other. The home side always wears its home kit; the
## visitors change when their shirts are too close to the home side's.

## Shirt colours closer than this (RGB distance) clash, as do two very dark ones.
const CLASH := 0.3
const DARK := 0.18
const NAVY := Color("1a2a6c")


static func lum(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


## An away kit for a club whose data doesn't give one: white trimmed in the
## home colour, or for a light home shirt, the trim colour (navy if that's
## light too).
static func default_away(k1: Color, k2: Color) -> Array:
	if lum(k1) > 0.7:
		return [k2, Color.WHITE] if lum(k2) < 0.5 else [NAVY, Color.WHITE]
	return [Color.WHITE, k1]


static func clash(a: Color, b: Color) -> bool:
	if lum(a) < DARK and lum(b) < DARK:
		return true
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < CLASH


static func home(club: Club) -> Array:
	return [club.kit1, club.kit2]


static func away(club: Club) -> Array:
	return [club.away1, club.away2]


## [home side's kit, away side's kit] for a match.
static func for_match(h: Club, a: Club) -> Array:
	var hk := home(h)
	var ak := home(a)
	if clash(hk[0], ak[0]):
		ak = away(a)
		if clash(hk[0], ak[0]):
			# A third kit: the away colours swapped, else black or yellow.
			if not clash(hk[0], a.away2):
				ak = [a.away2, a.away1]
			elif not clash(hk[0], Color("111111")):
				ak = [Color("111111"), Color("f8e020")]
			else:
				ak = [Color("f8e020"), Color("111111")]
	return [hk, ak]


## Is this club in its change kit?
static func changed(h: Club, a: Club) -> bool:
	return for_match(h, a)[1][0] != a.kit1
