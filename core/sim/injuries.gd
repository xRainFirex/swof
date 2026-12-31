class_name Injuries
extends RefCounted
## Injury types grouped by severity, with [name, min_days, max_days].

const TYPES := {
	"MINOR": [["KNOCK", 1, 7], ["BRUISED SHIN", 1, 7], ["DEAD LEG", 2, 6], ["CORKED THIGH", 3, 7]],
	"MODERATE": [["HAMSTRING STRAIN", 14, 28], ["TWISTED ANKLE", 14, 28], ["GROIN STRAIN", 14, 24], ["CALF STRAIN", 14, 21]],
	"SEVERE": [["FRACTURED FOOT", 60, 120], ["TORN KNEE LIGAMENTS", 60, 120], ["TORN HAMSTRING", 60, 90]],
	"CRITICAL": [["ACL TEAR", 180, 270], ["BROKEN LEG", 180, 270]],
}

## Relative likelihood of each severity when an injury happens.
const WEIGHTS := {"MINOR": 60.0, "MODERATE": 28.0, "SEVERE": 9.0, "CRITICAL": 3.0}


static func roll(rng: RandomNumberGenerator) -> Dictionary:
	var total := 0.0
	for w in WEIGHTS.values():
		total += w
	var r := rng.randf() * total
	var sev := "MINOR"
	for k in WEIGHTS:
		r -= WEIGHTS[k]
		if r <= 0.0:
			sev = k
			break
	var list: Array = TYPES[sev]
	var t: Array = list[rng.randi() % list.size()]
	return {"type": t[0], "severity": sev, "days": rng.randi_range(t[1], t[2])}


static func duration_text(days: int) -> String:
	if days < 7:
		return "%dD" % maxi(days, 1)
	if days < 60:
		return "%dW" % ceili(days / 7.0)
	return "%dM" % ceili(days / 30.0)
