class_name Nations
extends RefCounted
## Nationalities and name pools (data/world/names.json). Each nation has its
## own first and last names and a weight for how often its players turn up
## abroad. Names are folded to plain ASCII for the pixel font.

const PATH := "res://data/world/names.json"

## Share of foreign-born players by the club's league wealth (see foreign_share).
const FOREIGN_MIN := 0.12
const FOREIGN_MAX := 0.65
## Home-grown players at British clubs come from the neighbouring nations too.
const HOME_WEIGHTS := {
	"SCO": {"SCO": 85.0, "ENG": 7.0, "NIR": 3.0, "IRL": 3.0, "WAL": 2.0},
	"ENG": {"ENG": 88.0, "SCO": 3.0, "WAL": 3.0, "IRL": 4.0, "NIR": 2.0},
	"WAL": {"WAL": 80.0, "ENG": 18.0, "IRL": 2.0},
	"NIR": {"NIR": 85.0, "IRL": 10.0, "SCO": 5.0},
}

## Football talent (0-1): the better a generated player, the likelier they come
## from a strong football nation. Foreign (and neighbouring-nation) picks are
## weighted by TALENT ^ ((rating - TALENT_FROM) x TALENT_STEEP), so ordinary
## squad players are spread by the pool weights alone while the elite are
## concentrated where they really come from - which is what makes national
## teams' strengths realistic. Unlisted nations: TALENT_DEFAULT.
const TALENT := {
	"BRA": 1.0, "FRA": 1.0, "ESP": 1.0, "ENG": 1.0, "ARG": 1.0, "POR": 1.0, "GER": 1.0,
	"NED": 0.9, "ITA": 0.9, "BEL": 0.9,
	"CRO": 0.8, "URU": 0.8, "COL": 0.8, "MAR": 0.8,
	"SEN": 0.75, "DEN": 0.75, "SUI": 0.75, "USA": 0.75, "JPN": 0.75,
	"NOR": 0.7, "SWE": 0.7, "AUT": 0.7, "SRB": 0.7, "TUR": 0.7, "POL": 0.7, "UKR": 0.7, "NGA": 0.7, "CIV": 0.7,
	"MEX": 0.7, "ECU": 0.7, "KOR": 0.7,
	"CZE": 0.65, "GHA": 0.65, "ALG": 0.65, "CMR": 0.65,
	"GEO": 0.6, "TUN": 0.6, "EGY": 0.6, "MLI": 0.6, "HUN": 0.6, "GRE": 0.6, "CHI": 0.6, "PAR": 0.6, "ROU": 0.6,
	"SVK": 0.6, "SVN": 0.6, "CAN": 0.6, "RUS": 0.6,
	"SCO": 0.55, "AUS": 0.55, "ALB": 0.55, "COD": 0.55,
	"WAL": 0.5, "IRL": 0.5, "BIH": 0.5, "GUI": 0.5,
	"ISR": 0.45, "KSA": 0.45, "FIN": 0.45, "ISL": 0.45, "MKD": 0.45, "KOS": 0.45, "BUL": 0.45, "MNE": 0.45,
	"NIR": 0.4, "JAM": 0.4,
	"BLR": 0.35, "ARM": 0.35,
	"AZE": 0.3, "KAZ": 0.3, "CYP": 0.3,
	"EST": 0.25, "LVA": 0.25, "LTU": 0.25, "LUX": 0.25,
	"MDA": 0.2, "FRO": 0.2,
	"MLT": 0.15, "AND": 0.1, "LIE": 0.1, "SMR": 0.08, "GIB": 0.08,
}
const TALENT_DEFAULT := 0.4
const TALENT_FROM := 2.5
const TALENT_STEEP := 2.5

const FOLD := {
	"á": "a", "à": "a", "â": "a", "ä": "a", "ã": "a", "å": "a", "ā": "a", "ą": "a", "ă": "a",
	"é": "e", "è": "e", "ê": "e", "ë": "e", "ē": "e", "ę": "e", "ě": "e", "ė": "e",
	"í": "i", "ì": "i", "î": "i", "ï": "i", "ī": "i", "ı": "i",
	"ó": "o", "ò": "o", "ô": "o", "ö": "o", "õ": "o", "ø": "o", "ō": "o", "ő": "o",
	"ú": "u", "ù": "u", "û": "u", "ü": "u", "ū": "u", "ů": "u", "ű": "u",
	"ý": "y", "ÿ": "y", "ñ": "n", "ń": "n", "ň": "n", "ç": "c", "ć": "c", "č": "c",
	"š": "s", "ś": "s", "ş": "s", "ș": "s", "ž": "z", "ź": "z", "ż": "z", "ř": "r", "ť": "t", "ț": "t", "ţ": "t",
	"đ": "d", "ď": "d", "ð": "d", "ł": "l", "ľ": "l", "ğ": "g", "ģ": "g", "ķ": "k", "ļ": "l", "ņ": "n",
	"þ": "th", "æ": "ae", "œ": "oe", "ß": "ss",
	"Á": "A", "À": "A", "Â": "A", "Ä": "A", "Å": "A", "É": "E", "È": "E", "Ê": "E", "Í": "I", "Î": "I", "İ": "I",
	"Ó": "O", "Ö": "O", "Ø": "O", "Ú": "U", "Ü": "U", "Ç": "C", "Č": "C", "Ć": "C", "Š": "S", "Ş": "S", "Ș": "S",
	"Ž": "Z", "Ř": "R", "Đ": "D", "Ł": "L", "Ñ": "N", "Þ": "Th", "Æ": "Ae", "Ğ": "G", "Ě": "E",
}

static var _data: Dictionary = {}
static var _foreign: Array = []
static var _foreign_total := 0.0
static var _names: Dictionary = {}


static func _ensure() -> void:
	if not _data.is_empty():
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(d) != TYPE_DICTIONARY:
		push_error("names.json could not be parsed")
		return
	for code in d:
		var e: Dictionary = d[code]
		var first := []
		for n in e["first"]:
			first.append(ascii(n))
		var last := []
		for n in e["last"]:
			last.append(ascii(n))
		_data[code] = {"first": first, "last": last, "w": float(e.get("w", 0.5))}
		_names[code] = e["name"]
		_foreign.append(code)
		_foreign_total += float(e.get("w", 0.5))
		var extra := e.duplicate()
		extra.erase("first")
		extra.erase("last")
		_info[code] = extra


## Code -> what names.json says besides the names (for nations without a
## league: conf, kit, flag, stadium [name, capacity], talent, pool level).
static var _info: Dictionary = {}


static func info(code: String) -> Dictionary:
	_ensure()
	return _info.get(code, {})


## The usual level of a nation's home-based players (its pool club), or -1
## for a nation with a league in the game.
static func pool_level(code: String) -> float:
	return float(info(code).get("pool", -1.0))


## Plain ASCII version of a name.
static func ascii(s: String) -> String:
	var out := ""
	for ch in s:
		out += FOLD.get(ch, ch)
	return out


## Code -> display name, for every nation with a name pool.
static func names() -> Dictionary:
	_ensure()
	return _names


static func name_of(code: String) -> String:
	_ensure()
	return _names.get(code, code)


static func has(code: String) -> bool:
	_ensure()
	return _data.has(code)


## Share of a club's players born abroad: rises with league wealth.
static func foreign_share(club: Club) -> float:
	if club.country == World.HOME:
		return 0.2
	var wage: float = World.fin(club.league)["wage"]
	return clampf(FOREIGN_MIN + wage * 0.5, FOREIGN_MIN, FOREIGN_MAX)


## A nationality for a player rated `rating` at `club` (see TALENT).
static func pick(club: Club, rng: RandomNumberGenerator, rating: float = 0.0) -> String:
	_ensure()
	var home := club.country
	# A nation's home-based pool is all its own.
	if club.league == World.POOL:
		return home
	if rng.randf() >= foreign_share(club):
		return _home_nation(home, rng, rating)
	for _i in 10:
		var code := _weighted_foreign(rng, rating)
		if code != home and not HOME_WEIGHTS.get(home, {}).has(code):
			return code
	return _home_nation(home, rng, rating)


## How much a nation's talent counts for a player of this rating (1 below TALENT_FROM).
static func talent_weight(code: String, rating: float) -> float:
	var k := maxf(0.0, rating - TALENT_FROM) * TALENT_STEEP
	return pow(float(TALENT.get(code, info(code).get("talent", TALENT_DEFAULT))), k) if k > 0.0 else 1.0


static func _home_nation(home: String, rng: RandomNumberGenerator, rating: float = 0.0) -> String:
	var weights: Dictionary = HOME_WEIGHTS.get(home, {})
	if weights.is_empty():
		return home if _data.has(home) else "ENG"
	# The club's own nation keeps its share; neighbours' elite are talent-weighted.
	var w := {}
	var total := 0.0
	for k in weights:
		w[k] = float(weights[k]) * (1.0 if k == home else talent_weight(k, rating))
		total += w[k]
	var r := rng.randf() * total
	for k in w:
		r -= w[k]
		if r <= 0.0:
			return k
	return home


static func _weighted_foreign(rng: RandomNumberGenerator, rating: float = 0.0) -> String:
	if rating <= TALENT_FROM:
		var r := rng.randf() * _foreign_total
		for code in _foreign:
			r -= _data[code]["w"]
			if r <= 0.0:
				return code
		return _foreign[0]
	var total := 0.0
	for code in _foreign:
		total += _data[code]["w"] * talent_weight(code, rating)
	var r2 := rng.randf() * total
	for code in _foreign:
		r2 -= _data[code]["w"] * talent_weight(code, rating)
		if r2 <= 0.0:
			return code
	return _foreign[0]


static func first_names(code: String) -> Array:
	_ensure()
	return _data.get(code, _data["ENG"])["first"]


static func last_names(code: String) -> Array:
	_ensure()
	return _data.get(code, _data["ENG"])["last"]


## Scottish-club nationality for old callers (SCO home mix).
static func home_nation(rng: RandomNumberGenerator) -> String:
	return _home_nation("SCO", rng)
