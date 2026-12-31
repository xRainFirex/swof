class_name RatingCalculator
extends RefCounted
## Individual match rating out of 10 from a player's line in the match report.

## Effective rating that earns a neutral 6.0 before events (callers pass the
## player's rating relative to the match's level, centred here).
const PAR := 2.75


static func rate(l: Dictionary, team_gd: int, eff: float, rng: RandomNumberGenerator) -> float:
	var r := 6.0 + (eff - PAR) * 0.2
	r += l["g"] * 1.0 + l["a"] * 0.6 + l["on"] * 0.15 - (l["shots"] - l["on"]) * 0.05
	r -= l["og"] * 1.0 + l["pen_miss"] * 0.6 + l["fouls"] * 0.05
	if l["yel"] > 0:
		r -= 0.4
	if l["red"]:
		r -= 1.5
	r += clampi(team_gd, -3, 3) * 0.12
	if team_gd > 0:
		r += 0.3
	elif team_gd < 0:
		r -= 0.3
	var role: String = l["role"]
	if role == "GK":
		r += l["saves"] * 0.15 - l["conc"] * 0.35
		if l["cs"]:
			r += 0.8
	elif Positions.is_def(role):
		r -= l["conc"] * 0.2
		if l["cs"]:
			r += 0.5
	r += rng.randfn(0.0, 0.35)
	# Short cameos drift back towards an average mark.
	var mins: int = l["minutes"]
	if mins < 60:
		r = 6.0 + (r - 6.0) * clampf(mins / 60.0, 0.35, 1.0)
	return snappedf(clampf(r, 3.0, 10.0), 0.1)
