class_name DateUtil
extends RefCounted
## Dates are stored as whole days since the Unix epoch.

const MONTHS := ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
const DAYS := ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]


static func from_ymd(y: int, m: int, d: int) -> int:
	var secs := Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d, "hour": 12, "minute": 0, "second": 0})
	return int(secs) / 86400


static func to_dict(day: int) -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(day * 86400 + 43200)


static func weekday(day: int) -> int:
	return int(to_dict(day)["weekday"])


static func format(day: int) -> String:
	var d := to_dict(day)
	return "%s %02d %s %d" % [DAYS[d["weekday"]], d["day"], MONTHS[d["month"] - 1], d["year"]]


static func format_short(day: int) -> String:
	var d := to_dict(day)
	return "%02d %s" % [d["day"], MONTHS[d["month"] - 1]]


## The nth (1-based) given weekday (0 = Sunday .. 6 = Saturday) of a month.
static func nth_weekday(y: int, m: int, wd: int, n: int) -> int:
	var day := from_ymd(y, m, 1)
	while weekday(day) != wd:
		day += 1
	return day + 7 * (n - 1)


## All Saturdays from early August through May, skipping the January winter break.
static func season_saturdays(season: int) -> Array:
	var day := from_ymd(season, 8, 1)
	while weekday(day) != 6:
		day += 1
	var out := []
	var end := from_ymd(season + 1, 5, 31)
	# International weekends have no league football.
	var blocked := Intl.blocked_saturdays(season)
	while day <= end:
		var d := to_dict(day)
		if not (d["month"] == 1 and d["day"] <= 14) and not blocked.has(day):
			out.append(day)
		day += 7
	return out
