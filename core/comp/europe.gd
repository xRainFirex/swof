class_name Europe
extends RefCounted
## UEFA competitions in the modern format: Champions Cup (UCL), Europa
## League (UEL) and European Shield (UECL).
##
## Entry follows the real 2024-27 access list (DIRECT / QUAL), by the country
## ranking at the end of the season BEFORE the one just finished (UEFA's
## one-year lag: 2026/27 places came from the 2025 ranking, 2027/28 from the
## end of 2025/26). Ranks count only countries that can enter (Russia is
## suspended, Liechtenstein has no league), so they run one or two below
## UEFA's own numbers further down the list. On top of that:
##   - the UCL and UEL holders get a UCL league-phase place, the UECL holder a
##     UEL one, unless they already qualified for that competition or better
##   - European Performance Spots: the two countries with the best season just
##     gone get an extra UCL league-phase place for their best league
##     finisher without a UCL place
##   - a cup winner who has already qualified hands the place to the highest
##     league finisher who hasn't, and a league place taken by someone else
##     passes down the table
## The first season uses the real 2026/27 entry: the 2025 ranking with the
## real 2025/26 final tables and cup winners (SEASON_ONE).
##
## Qualifying (July-August): two-legged knockout rounds in a champions path
## and a league path (UCL) or one main path. Losers drop into the next
## competition down, as in the real thing (DIRECT / QUAL "lose_to"). If a
## league phase comes out short (a bye, a holder already qualified) it takes
## the best club that dropped out of it; if it comes out long the weakest
## qualifier drops into the next one down.
##
## League phase (September-January): 36 clubs in 4 pots by club coefficient.
## Each plays 8 different opponents, 2 from each pot (one at home, one away),
## never from its own country: rounds 101-108 of the competition. 1st-8th go
## to the round of 16, 9th-24th to a two-legged knockout play-off, 25th-36th
## are out. Then R16, QF and SF over two legs, and a one-off final at a
## neutral venue. UCL plays Tuesdays, UEL and UECL Thursdays; domestic games
## that clash are moved (resolve_clashes).
##
## Coefficients (UEFA's method, stored as whole thousandths of a point so
## saves round-trip exactly): clubs earn 2 points a win and 1 a draw (half in
## qualifying), a bonus for reaching a league phase (UCL 6, UEL 3, UECL 2), a
## league-phase position bonus (UCL 6 for 1st down to 0.25 for 24th; UEL half
## that, UECL a quarter) and a bonus for each knockout round from the round of
## 16 (UCL 1.5, UEL 1, UECL 0.5). A country's season score is its clubs'
## points divided by how many clubs it entered; the last five seasons make its
## coefficient. A club's coefficient is its own five-season total or 20% of
## its country's, whichever is higher. Club coefficients seed the draws.

const IDS := ["UCL", "UEL", "UECL"]
const INFO := {
	"UCL": {"name": "CHAMPIONS CUP", "short": "CHAMPS CUP", "wd": 2, "qual": 7,
		"finals": [["Budapest Arena", 67215], ["San Blas Stadium", 70460], ["Frottmaning Arena", 75024], ["Wembley Park", 90000]], "final_wd": 6, "final_n": 5},
	"UEL": {"name": "EUROPEAN TROPHY", "short": "EURO TROPHY", "wd": 4, "qual": 11,
		"finals": [["Dolmabahce Stadium", 42590], ["Stadio Olimpico", 70634], ["Decines Stadium", 59186]], "final_wd": 3, "final_n": 3},
	"UECL": {"name": "EUROPEAN SHIELD", "short": "EURO SHIELD", "wd": 4, "qual": 16,
		"finals": [["Leipzig Central Stadium", 47069], ["Warsaw National Stadium", 58580], ["Lansdowne Road", 51700]], "final_wd": 3, "final_n": 4},
}
const LEAGUE_SIZE := 36
const LP_BASE := 100
const KO_BASE := 200
const KO_NAMES := ["KNOCKOUT PLAY-OFF", "ROUND OF 16", "QUARTER-FINAL", "SEMI-FINAL", "FINAL"]
const TUE := 2
## Scotland's cup winner (the bespoke SPFL has no World cup entries).
const HOME_CUPS := {"SCO": ["SC", ""]}

## Prize money (£): league phase place, per league-phase win / draw, each knockout
## round reached, winning the final. Qualifying rounds pay QUAL_ROUND each.
const PRIZE := {
	"UCL": {"lp": 16000000, "win": 1800000, "draw": 600000, "ko": [900000, 9500000, 10500000, 12500000, 15500000], "champ": 5000000},
	"UEL": {"lp": 3900000, "win": 390000, "draw": 130000, "ko": [250000, 1500000, 2100000, 3600000, 5800000], "champ": 4200000},
	"UECL": {"lp": 2700000, "win": 340000, "draw": 110000, "ko": [170000, 700000, 1100000, 2100000, 3500000], "champ": 2500000},
}
const QUAL_ROUND := 250000
## Coefficient bonuses: reaching the league phase, league-phase position (x the
## places above 25th), each knockout round from the round of 16.
const COEF_LP := {"UCL": 6.0, "UEL": 3.0, "UECL": 2.0}
const COEF_POS := {"UCL": 0.25, "UEL": 0.125, "UECL": 0.0625}
const COEF_KO := {"UCL": 1.5, "UEL": 1.0, "UECL": 0.5}
## A club's coefficient never falls below this share of its country's.
const CLUB_FLOOR := 0.2

## Real country coefficients, 2021/22 to 2025/26 (thousandths of a point):
## the ranking at the end of 2025/26, which decides the 2027/28 places.
const COEFF_2026 := {
	"ENG": [21000, 23000, 17375, 29464, 28680], "ITA": [15714, 22357, 21000, 21875, 19000],
	"ESP": [18428, 16571, 16062, 23892, 22093], "GER": [16214, 17125, 19357, 18421, 21785],
	"FRA": [18416, 12583, 16250, 17928, 18321], "POR": [12916, 12500, 11000, 16250, 20500],
	"NED": [19200, 13500, 10000, 15250, 9979], "BEL": [6600, 14200, 14400, 15650, 11400],
	"TUR": [6700, 11800, 12000, 10300, 11075], "CZE": [6700, 6750, 13500, 10550, 11025],
	"GRE": [8000, 2125, 11400, 12687, 14200], "POL": [4625, 7750, 6875, 11750, 15750],
	"DEN": [7800, 5900, 8500, 7656, 12250], "NOR": [7625, 5750, 8000, 11812, 8050],
	"CYP": [4125, 5100, 3750, 10562, 12156], "SUI": [7750, 8500, 5200, 7050, 6200],
	"AUT": [10400, 4900, 4800, 9650, 4100], "SCO": [7900, 3500, 6400, 9250, 5000],
	"SWE": [5125, 6250, 1875, 11375, 5000], "CRO": [6000, 3375, 5875, 5875, 7031],
	"ISR": [6750, 6250, 8750, 2875, 2875], "HUN": [2750, 5875, 4500, 6625, 7437],
	"UKR": [4200, 5700, 4100, 3600, 8312], "SRB": [9500, 5375, 1400, 3725, 5750],
	"ROU": [2250, 6250, 3250, 7750, 5750], "SVN": [3000, 2125, 3875, 9093, 6375],
	"AZE": [4375, 4000, 5875, 2875, 5812], "RUS": [5300, 4333, 4333, 4333, 4333],
	"SVK": [4125, 6000, 5000, 4625, 2625], "BUL": [3375, 4500, 4375, 3625, 5187],
	"IRL": [2875, 3375, 1500, 5343, 4250], "ISL": [1500, 3000, 3833, 4562, 3625],
	"ARM": [1875, 2375, 2250, 4375, 4187], "MDA": [5250, 3750, 2000, 2125, 1500],
	"FIN": [3750, 2625, 1750, 2250, 3625], "KOS": [2333, 2875, 3000, 2000, 3781],
	"KAZ": [2875, 1125, 3125, 3000, 3625], "BIH": [1625, 2000, 2250, 4531, 3312],
	"LVA": [2625, 2750, 1625, 3875, 2000], "FRO": [1500, 2250, 2750, 1500, 1750],
	"MLT": [1875, 2625, 1500, 1000, 2000], "LIE": [0, 6500, 500, 500, 1000],
	"EST": [3666, 1166, 125, 1625, 1625], "ALB": [1625, 875, 2125, 1250, 2250],
	"MKD": [625, 1625, 1500, 666, 3343], "LTU": [1750, 2375, 1125, 1375, 1125],
	"NIR": [1625, 1250, 1125, 1500, 1750], "GIB": [1250, 875, 166, 1500, 3333],
	"AND": [1500, 666, 1666, 1000, 2000], "BLR": [250, 625, 1750, 1875, 2125],
	"LUX": [1250, 1125, 2250, 1250, 750], "MNE": [750, 1000, 1333, 2500, 1000],
	"GEO": [1250, 1125, 1250, 1250, 1125], "WAL": [1500, 1166, 625, 2000, 333],
	"SMR": [166, 833, 333, 666, 833],
}

## The first season (2026/27), as it really happened: the 2025 country
## ranking, the 2025/26 holders and European Performance Spots, and the
## 2025/26 final tables (top finishers by club code, "" = not known, filled by
## reputation) and cup winners.
const RANK_2025 := ["ENG", "ITA", "ESP", "GER", "FRA", "NED", "POR", "BEL", "CZE", "TUR", "NOR", "GRE", "AUT",
	"SCO", "POL", "DEN", "SUI", "ISR", "CYP", "SWE", "CRO", "SRB", "UKR", "HUN", "ROU", "RUS", "SVK", "SVN", "BUL",
	"AZE", "IRL", "MDA", "ISL", "BIH", "ARM", "LVA", "KOS", "FIN", "KAZ", "FRO", "MLT", "NIR", "LTU", "LIE", "EST",
	"ALB", "MNE", "LUX", "WAL", "GEO", "MKD", "BLR", "AND", "GIB", "SMR"]
const SEASON_ONE := {
	"holders": {"UCL": "FRA_PSG", "UEL": "ENG_AVL", "UECL": "ENG_CRY"},
	"eps": ["ENG", "ESP"],
	"tables": {
		"ENG": ["ARS", "MCI", "MUN", "AVL", "LIV", "BOU", "SUN", "BHA"],
		"ITA": ["INT", "NAP", "ROM", "COM", "MIL", "JUV", "ATA"],
		"ESP": ["FCB", "RMA", "VIL", "ATM", "BET", "CEL", "GET"],
		"GER": ["FCB", "BVB", "RBL", "VFB", "TSG", "B04", "SCF"],
		"FRA": ["PSG", "RCL", "LIL", "OL", "OM", "SRF", "ASM"],
		"NED": ["PSV", "FEY", "NEC", "TWE", "AJA", "AZ"],
		"POR": ["FCP", "SCP", "SLB", "SCB"],
		"BEL": ["CLU", "USG", "STV", "AND", "GNT"],
		"CZE": ["SLA", "SPA", "PLZ", "HRK", "JAB"],
		"TUR": ["GS", "FB", "TS", "BJK", "IBFK"],
		"NOR": ["VIK", "BOD", "TRO", "BRA"],
		"GRE": ["AEK", "OLY", "PAOK", "PAO"],
		"AUT": ["LASK", "STU", "RBS", "AWI", "RAP"],
		"SCO": ["CEL", "HEA", "RAN", "MOT", "HIB"],
		"POL": ["LPO", "GOR", "", "RAK", "GKS"],
		"DEN": ["AGF", "FCM", "FCN", "FCK"],
		"SUI": ["THU", "STG", "LUG", "SIO"],
		"ISR": ["HBS", "BEI", "MTA", "HTA"],
		"CYP": ["OMO", "AEK", "APL", "PAF"],
		"SWE": ["MJA", "HAM", "GAI", "IFK"],
		"CRO": ["DIN", "HAJ", "VAR", "RIJ"],
		"SRB": ["CZV", "VOJ", "PAR", "ZEL"],
		"UKR": ["SHA", "LNZ", "POL", "DYN"],
		"HUN": ["GYO", "FTC", "PAK", "DEB"],
		"ROU": ["UCV", "UCL", "CFR", "FCSB"],
		"SVK": ["SLO", "DAC", "SPT", "ZIL"],
		"SVN": ["CEL", "KOP", "BRA", "ALU"],
		"BUL": ["LEV", "C48", "LUD", "CSK"],
		"AZE": ["SAB", "QAR", "", "NEF", "ZIR"],
		"IRL": ["SHR", "DER", "SHE", "BOH"],
		"MDA": ["PET", "SHE", "ZIM", "MIL"],
		"ISL": ["VIK", "VAL", "STJ", "VES"],
		"BIH": ["BOR", "ZRI", "SAR", "VEL"],
		"ARM": ["ARA", "ALA", "PYU", "NOA"],
		"LVA": ["RIG", "", "RFS", "LIE", "AUD"],
		"KOS": ["DRI", "PRI", "BAL", "DUK"],
		"FIN": ["KUP", "HJK"],
		"KAZ": ["KAI", "AKT", "TOB"],
		"FRO": ["KI", "HB", "B36"],
		"MLT": ["FLO", "HIB", "MOS", "NAX", "VAL"],
		"NIR": ["LAR", "GLT", "", "", "COL"],
		"LTU": ["KZA", "", "", "ZAL", "PAN"],
		"EST": ["FLO"], "ALB": ["EGN"], "MNE": ["SUT"], "WAL": ["TNS"], "GEO": ["IBE"], "MKD": ["VAR"],
		"BLR": ["MLV"], "AND": ["ICE"], "GIB": ["LRI"], "SMR": ["TFI"],
	},
	"cups": {
		"ESP": "RSO", "NED": "AZ", "POR": "TOR", "NOR": "LSK", "TUR": "TS", "GRE": "OFI", "DEN": "FCM", "SUI": "STG", "ISR": "MTA",
		"CYP": "PAF", "UKR": "DYN", "HUN": "FTC", "SVK": "ZIL", "SVN": "ALU", "BUL": "CSK", "MDA": "SHE",
		"ISL": "VES", "BIH": "ZRI", "ARM": "NOA", "LVA": "AUD", "KOS": "DUK", "FIN": "HJK", "KAZ": "TOB",
		"MLT": "VAL", "NIR": "COL", "LTU": "PAN",
	},
}


# --- coefficients -----------------------------------------------------------------

static func blank_coeffs() -> Dictionary:
	return {"cc": {}, "clubs": {}}


## Seed coefficients: countries from the real table (COEFF_2026), clubs from
## reputation.
static func init_coeffs(career: CareerState) -> void:
	var e := blank_coeffs()
	for n in World.countries():
		if not World.is_uefa(n["code"]):
			continue  # Outside Europe: no coefficient.
		if COEFF_2026.has(n["code"]):
			e["cc"][n["code"]] = (COEFF_2026[n["code"]] as Array).duplicate()
		else:
			var per := roundi(float(n.get("coeff", 1.0)) / 5.0 * 1000.0)
			e["cc"][n["code"]] = [per, per, per, per, per]
	for c in career.clubs.values():
		var per := roundi(maxf(0.0, (c.reputation - 50) * 0.6) * 1000.0)
		e["clubs"][c.id] = [per, per, per, per, per]
	career.euro = e


static func country_coeff(career: CareerState, code: String) -> float:
	var t := 0
	for v in career.euro.get("cc", {}).get(code, []):
		t += int(v)
	return t / 1000.0


## A club's own five-season total.
static func club_own(career: CareerState, id: String) -> float:
	var t := 0
	for v in career.euro.get("clubs", {}).get(id, []):
		t += int(v)
	return t / 1000.0


## The club coefficient: its own total or 20% of its country's, whichever is higher.
static func club_coeff(career: CareerState, id: String) -> float:
	var own := club_own(career, id)
	var club := career.club(id)
	if club == null:
		return own
	return maxf(own, snappedf(country_coeff(career, club.country) * CLUB_FLOOR, 0.001))


## Is the club on the 20%-of-country floor?
static func on_floor(career: CareerState, id: String) -> bool:
	return club_coeff(career, id) > club_own(career, id)


## Eligible countries, best coefficient first. This is the ranking at the end
## of the last completed season: it decides NEXT season's places.
static func ranking(career: CareerState) -> Array:
	var out := []
	for n in World.countries():
		if n.get("banned", false) or not World.is_uefa(n["code"]) or World.leagues_at(n["code"], 1).is_empty():
			continue
		out.append(n["code"])
	out.sort_custom(func(a, b):
		var ca := country_coeff(career, a)
		var cb := country_coeff(career, b)
		return ca > cb if ca != cb else World.country(a)["rank"] < World.country(b)["rank"])
	return out


## The 2025 ranking (which set the real 2026/27 places), eligible countries only.
static func rank_2025() -> Array:
	var out := []
	for code in RANK_2025:
		var n := World.country(code)
		if n.is_empty() or n.get("banned", false) or World.leagues_at(code, 1).is_empty():
			continue
		out.append(code)
	return out


## The five seasons in the stored coefficients, oldest first: "21/22".
static func season_labels(career: CareerState) -> Array:
	var out := []
	for i in 5:
		var y := career.season - 5 + i
		out.append("%02d/%02d" % [y % 100, (y + 1) % 100])
	return out


## The two countries with the best season: next season's European Performance Spots.
static func eps(career: CareerState, sp: Dictionary = {}) -> Array:
	if sp.is_empty():
		sp = season_points(career)
	var codes: Array = sp["cc"].keys().filter(func(code): return not World.country(code).get("banned", false))
	codes.sort_custom(func(a, b): return float(sp["cc"][a]) > float(sp["cc"][b]) if sp["cc"][a] != sp["cc"][b] else a < b)
	return codes.slice(0, 2)


## The three European winners this season, as next season's holders.
static func holders(career: CareerState) -> Dictionary:
	var out := {}
	for id in IDS:
		var comp: Competition = career.comps.get(id)
		if comp != null and comp.data.get("winner", "") != "":
			out[id] = comp.data["winner"]
	return out


## This season's coefficient points so far: {"clubs": {id: pts}, "cc": {country: pts}}.
static func season_points(career: CareerState) -> Dictionary:
	var pts := {}
	for id in IDS:
		var comp: Competition = career.comps.get(id)
		if comp == null:
			continue
		for club_id in comp.club_ids:
			pts[club_id] = pts.get(club_id, 0.0)
		for f in career.comp_fixtures(id):
			if not f.played:
				continue
			var half := 0.5 if f.round < LP_BASE else 1.0
			var w: String = f.winner() if f.round >= KO_BASE else ("" if f.hg == f.ag else (f.home if f.hg > f.ag else f.away))
			if f.hg == f.ag and f.ph < 0:
				pts[f.home] += half
				pts[f.away] += half
			elif w != "":
				pts[w] += 2.0 * half
		for club_id in comp.data.get("lp", []):
			pts[club_id] += COEF_LP[id]
		var st: Array = comp.data.get("standing", [])
		for i in mini(24, st.size()):
			pts[st[i]] += COEF_POS[id] * (24 - i)
		for t in comp.data.get("ties", []):
			if int(t["round"]) > KO_BASE + 1:
				for fid in t["legs"]:
					var f: Fixture = career.fixtures[int(fid)]
					for club_id in [f.home, f.away]:
						pts[club_id] += COEF_KO[id] / (t["legs"] as Array).size()
	var by_country := {}
	for club_id in pts:
		var code: String = career.club(club_id).country
		if not by_country.has(code):
			by_country[code] = [0.0, 0]
		by_country[code][0] += pts[club_id]
		by_country[code][1] += 1
	var cc := {}
	for code in by_country:
		cc[code] = by_country[code][0] / by_country[code][1]
	return {"clubs": pts, "cc": cc}


## Fold the season just played into the rolling five-season coefficients.
static func update_coeffs(career: CareerState) -> void:
	var sp := season_points(career)
	for code in career.euro["cc"]:
		var hist: Array = career.euro["cc"][code]
		hist.append(roundi(float(sp["cc"].get(code, 0.0)) * 1000.0))
		while hist.size() > 5:
			hist.pop_front()
	for club_id in career.clubs:
		if not career.euro["clubs"].has(club_id):
			career.euro["clubs"][club_id] = []
		var hist: Array = career.euro["clubs"][club_id]
		hist.append(roundi(float(sp["clubs"].get(club_id, 0.0)) * 1000.0))
		while hist.size() > 5:
			hist.pop_front()


## European places for a country at a coefficient rank: {comp: [direct, qualifying]}.
static func places(rank: int) -> Dictionary:
	var out := {}
	for id in IDS:
		var d := 0
		var q := 0
		for spec in DIRECT[id]:
			if rank >= int(spec[0]) and rank <= int(spec[1]):
				d += 1
		for round in QUAL[id]:
			for spec in round[3]:
				if rank >= int(spec[0]) and rank <= int(spec[1]):
					q += 1
		out[id] = [d, q]
	return out


## "UCL 4 / UEL 2 / UECL 1" (qualifying places shown with a Q).
static func places_text(rank: int) -> String:
	var parts := []
	var p := places(rank)
	for id in IDS:
		var d: int = p[id][0]
		var q: int = p[id][1]
		if d + q == 0:
			continue
		var bits := []
		if d > 0:
			bits.append(str(d))
		if q > 0:
			bits.append("%dQ" % q)
		parts.append("%s %s" % [id, "+".join(bits)])
	return " / ".join(parts)


## What each finishing place (and the cup) earns at a rank, best first:
## [["CHAMPIONS", "CHAMPS CUP LEAGUE PHASE"], ["2ND", "CHAMPS CUP Q2 LEAGUE PATH"],
## ..., ["CUP WINNERS", ...]]. `code` sorts out second-cup places.
static func finish_places(rank: int, code: String = "") -> Array:
	var league := {}
	var cups := []
	for id in IDS:
		var where := []
		for spec in DIRECT[id]:
			where.append([spec, "LEAGUE PHASE"])
		for q in QUAL[id]:
			for spec in q[3]:
				where.append([spec, Q_SHORT[int(q[2])] + ("" if q[1] == "MP" else " " + PATH_NAMES[q[1]])])
		for w in where:
			var spec: Array = w[0]
			if rank < int(spec[0]) or rank > int(spec[1]):
				continue
			var text: String = info(id)["short"] + " " + w[1]
			if spec[2] == "L" or (spec[2] == "C2" and (code == "" or _cups_of(code).size() < 2)):
				league[int(spec[3])] = text
			elif spec[2] == "C":
				cups.append(["CUP WINNERS", text])
			else:
				cups.append(["LEAGUE CUP WINNERS (ELSE %s)" % ordinal(int(spec[3])), text])
	var out := []
	var pos: Array = league.keys()
	pos.sort()
	for p in pos:
		out.append(["CHAMPIONS" if p == 1 else ordinal(p), league[p]])
	out.append_array(cups)
	return out

# --- entry (the access list) ---------------------------------------------------------

## Direct league-phase places: [rank from, rank to, "L" league place / "C" cup
## winner / "C2" second cup winner (a country with two cups; else that league
## place), league position]. The holders and the two European Performance
## Spots come on top (allocate).
const DIRECT := {
	"UCL": [[1, 4, "L", 1], [1, 4, "L", 2], [1, 4, "L", 3], [1, 4, "L", 4],
		[5, 5, "L", 1], [5, 5, "L", 2], [5, 5, "L", 3], [6, 6, "L", 1], [6, 6, "L", 2], [7, 10, "L", 1]],
	"UEL": [[1, 7, "C", 0], [1, 5, "L", 5]],
	"UECL": [],
}
## Qualifying rounds: [key, path, slot (0 Q1 .. 3 play-off), entry places,
## where the round's losers go ("<key>" / "LP:<comp>" / "" = out)].
## CP = champions path, LG = league path, MP = main path.
const QUAL := {
	"UCL": [
		["UCL_CP_Q1", "CP", 0, [[25, 53, "L", 1]], "UECL_MP_Q2"],
		["UCL_CP_Q2", "CP", 1, [[15, 24, "L", 1]], "UEL_MP_Q3"],
		["UCL_CP_Q3", "CP", 2, [], "UEL_MP_PO"],
		["UCL_CP_PO", "CP", 3, [[11, 14, "L", 1]], "LP:UEL"],
		["UCL_LG_Q2", "LG", 1, [[10, 15, "L", 2]], "UEL_MP_Q3"],
		["UCL_LG_Q3", "LG", 2, [[5, 5, "L", 4], [6, 6, "L", 3], [7, 9, "L", 2]], "LP:UEL"],
		["UCL_LG_PO", "LG", 3, [], "LP:UEL"],
	],
	"UEL": [
		["UEL_MP_Q1", "MP", 0, [[21, 32, "C", 0]], "UECL_MP_Q2"],
		["UEL_MP_Q2", "MP", 1, [[16, 20, "C", 0], [6, 6, "L", 4], [7, 12, "L", 3]], "UECL_MP_Q3"],
		["UEL_MP_Q3", "MP", 2, [[13, 15, "C", 0]], "UECL_MP_PO"],
		["UEL_MP_PO", "MP", 3, [[8, 12, "C", 0]], "LP:UECL"],
	],
	"UECL": [
		["UECL_MP_Q1", "MP", 0, [[29, 32, "L", 3], [33, 53, "C", 0], [33, 53, "L", 2], [33, 48, "L", 3]], ""],
		["UECL_MP_Q2", "MP", 1, [[6, 6, "L", 5], [7, 12, "L", 4], [13, 15, "L", 3], [13, 15, "L", 4],
			[16, 28, "L", 2], [16, 28, "L", 3], [29, 32, "L", 2]], ""],
		["UECL_MP_Q3", "MP", 2, [], ""],
		["UECL_MP_PO", "MP", 3, [[1, 5, "C2", 6]], ""],
	],
}
const Q_NAMES := ["FIRST QUALIFYING ROUND", "SECOND QUALIFYING ROUND", "THIRD QUALIFYING ROUND", "PLAY-OFF ROUND"]
const Q_SHORT := ["Q1", "Q2", "Q3", "PLAY-OFF"]
const PATH_NAMES := {"CP": "CHAMPIONS PATH", "LG": "LEAGUE PATH", "MP": ""}


## Which clubs enter where, from last season's top-division tables and cup
## winners: {comp: {"direct": [...], "rounds": {key: [...]}}}.
## tables: top league id -> club ids in final order; cups: cup id -> winner;
## ranked: the country ranking that decides the places (default: the current
## one); extra: {"holders": {comp: club}, "eps": [country codes]}.
static func allocate(career: CareerState, tables: Dictionary, cups: Dictionary, ranked: Array = [], extra: Dictionary = {}) -> Dictionary:
	if ranked.is_empty():
		ranked = ranking(career)
	var out := {}
	for id in IDS:
		out[id] = {"direct": [], "rounds": {}}
		for q in QUAL[id]:
			out[id]["rounds"][q[0]] = []
	var used := {}
	for id in IDS:
		# Most prestigious first: direct places, then qualifying from the play-off down.
		var slots := []
		for spec in DIRECT[id]:
			slots.append(["", spec])
		for slot in [3, 2, 1, 0]:
			for q in QUAL[id]:
				if int(q[2]) == slot:
					for spec in q[3]:
						slots.append([q[0], spec])
		# Cup winners claim their places before the league places pass down.
		for phase in ["cup", "direct", "rounds", "eps"]:
			if phase == "eps":
				if id == "UCL":
					for code in extra.get("eps", []):
						if ranked.has(code):
							var club := _next_free(_table(tables, code), used)
							if club != "":
								used[club] = true
								out[id]["direct"].append(club)
				continue
			for sl in slots:
				var spec: Array = sl[1]
				var is_cup: bool = spec[2] == "C" or spec[2] == "C2"
				var ph := "cup" if is_cup else ("direct" if sl[0] == "" else "rounds")
				if ph != phase:
					continue
				for rank in range(int(spec[0]), int(spec[1]) + 1):
					if rank > ranked.size():
						break
					var code: String = ranked[rank - 1]
					var table := _table(tables, code)
					var club := ""
					if spec[2] == "L" or (spec[2] == "C2" and _cups_of(code).size() < 2):
						club = _next_free(table, used, int(spec[3]) - 1)
					else:
						club = _cup_winner(code, cups, 0 if spec[2] == "C" else 1)
						if club == "" or used.has(club):
							club = _next_free(table, used)
					if club == "" or used.has(club):
						continue
					used[club] = true
					if sl[0] == "":
						out[id]["direct"].append(club)
					else:
						out[id]["rounds"][sl[0]].append(club)
	_place_holders(career, out, extra.get("holders", {}))
	return out


## Holders: the UCL and UEL winners into the UCL league phase, the UECL winner
## into the UEL's, unless already there or somewhere better.
static func _place_holders(career: CareerState, out: Dictionary, hold: Dictionary) -> void:
	for pair in [["UCL", "UCL"], ["UEL", "UCL"], ["UECL", "UEL"]]:
		var club: String = hold.get(pair[0], "")
		if club == "" or career.club(club) == null or World.country(career.club(club).country).get("banned", false):
			continue
		var target: String = pair[1]
		var at := ["", ""]
		for id in IDS:
			if (out[id]["direct"] as Array).has(club):
				at = [id, ""]
			for key in out[id]["rounds"]:
				if (out[id]["rounds"][key] as Array).has(club):
					at = [id, key]
		if at[0] != "" and (IDS.find(at[0]) < IDS.find(target) or (at[0] == target and at[1] == "")):
			continue
		if at[0] != "":
			if at[1] == "":
				out[at[0]]["direct"].erase(club)
			else:
				out[at[0]]["rounds"][at[1]].erase(club)
		out[target]["direct"].append(club)


static func _table(tables: Dictionary, code: String) -> Array:
	var top := World.leagues_at(code, 1)
	return tables.get(top[0]["id"], []) if not top.is_empty() else []


static func _cups_of(code: String) -> Array:
	var ids: Array = HOME_CUPS.get(code, []).duplicate()
	if ids.is_empty():
		for cup in World.country(code).get("cups", []):
			ids.append(cup["id"])
	return ids.filter(func(x): return x != "")


static func _cup_winner(code: String, cups: Dictionary, which: int) -> String:
	var ids := _cups_of(code)
	if which >= ids.size():
		return ""
	return cups.get(ids[which], "")


## The first club at or below table index `from` that has no place yet.
static func _next_free(table: Array, used: Dictionary, from: int = 0) -> String:
	for i in range(from, table.size()):
		if not used.has(table[i]):
			return table[i]
	return ""


## "Last season" for a brand-new career: the real 2025/26 final places where
## known (SEASON_ONE), everyone else in reputation order.
static func starting_tables(career: CareerState) -> Dictionary:
	var out := {}
	for n in World.countries():
		var code: String = n["code"]
		for l in World.leagues_at(code, 1):
			var rest := []
			for d in l["defs"]:
				rest.append(d["id"])
			rest.sort_custom(func(a, b): return career.club(a).reputation > career.club(b).reputation if career.club(a).reputation != career.club(b).reputation else a < b)
			var real: Array = SEASON_ONE["tables"].get(code, [])
			var ids := []
			for abbr in real:
				var id := _club_id(code, abbr)
				if abbr != "" and rest.has(id):
					ids.append(id)
					rest.erase(id)
				else:
					ids.append("")
			# Unknown places are filled by reputation.
			for i in ids.size():
				if ids[i] == "" and not rest.is_empty():
					ids[i] = rest.pop_front()
			ids.append_array(rest)
			out[l["id"]] = ids.filter(func(x): return x != "")
	return out


## The real 2025/26 cup winners (cup id -> club id) where they're in the game.
static func starting_cups(career: CareerState) -> Dictionary:
	var out := {}
	for code in SEASON_ONE["cups"]:
		var ids := _cups_of(code)
		var id := _club_id(code, SEASON_ONE["cups"][code])
		if not ids.is_empty() and career.club(id) != null:
			out[ids[0]] = id
	return out


static func _club_id(code: String, abbr: String) -> String:
	return abbr if code == World.HOME else code + "_" + abbr


## The European entry for a brand-new career (the real 2026/27 one).
static func starting_entry(career: CareerState, tables: Dictionary) -> Dictionary:
	return allocate(career, tables, starting_cups(career), rank_2025(),
		{"holders": SEASON_ONE["holders"], "eps": SEASON_ONE["eps"]})


## Every club with a European place (direct or qualifying).
static func entrants(entry: Dictionary) -> Array:
	var out := []
	for id in IDS:
		out.append_array(entry[id]["direct"])
		for key in entry[id]["rounds"]:
			out.append_array(entry[id]["rounds"][key])
	return out


## Scottish clubs in Europe, topped up from the league table to five: they skip
## the League Cup group stage.
static func lc_byes(career: CareerState, entry: Dictionary, prem_table: Array) -> Array:
	var out := []
	for club in entrants(entry):
		if career.club(club).country == World.HOME and career.club(club).league == "PREM" and out.size() < 5:
			out.append(club)
	for club in prem_table:
		if out.size() >= 5:
			break
		if not out.has(club):
			out.append(club)
	return out


# --- building a season ---------------------------------------------------------------

## A competition's INFO with any pack's name, short name and finals.
static func info(id: String) -> Dictionary:
	var out: Dictionary = INFO[id].duplicate()
	out.merge(Packs.euro(id), true)
	return out


static func build(career: CareerState, entry: Dictionary, _rng_unused: RandomNumberGenerator) -> void:
	var s := career.season
	# Every entrant needs its players (a cup winner from a background division).
	var stack: Array = [entry]
	while not stack.is_empty():
		var v = stack.pop_back()
		if v is Dictionary:
			stack.append_array(v.values())
		elif v is Array:
			stack.append_array(v)
		elif v is String and career.clubs.has(v):
			Background.materialize(career, career.club(v))
	for id in IDS:
		var comp := Competition.new()
		comp.id = id
		comp.name = info(id)["name"]
		comp.short_name = info(id)["short"]
		comp.kind = "euro"
		comp.country = ""
		var direct: Array = entry[id]["direct"].duplicate()
		comp.club_ids = direct.duplicate()
		var finals: Array = info(id)["finals"]
		var fv: Array = finals[(s - 2025) % finals.size()]
		var wd: int = INFO[id]["wd"]
		# A fortnight apart, so a second leg never lands on the next round's first.
		var q1 := DateUtil.nth_weekday(s, 7, wd, 2)
		var first_legs := [q1, q1 + 14, q1 + 28, q1 + 42]
		var rounds := {}
		var order := []
		for q in QUAL[id]:
			var key: String = q[0]
			var path: String = q[1]
			var slot: int = q[2]
			var tag := "" if path == "MP" else (path + " ")
			var ids: Array = entry[id]["rounds"].get(key, []).duplicate()
			comp.club_ids.append_array(ids)
			rounds[key] = {
				"key": key, "path": path, "slot": slot, "round": slot + 1 + (4 if path == "LG" else 0),
				"label": tag + Q_SHORT[slot], "name": Q_NAMES[slot] + ("" if path == "MP" else " (%s)" % PATH_NAMES[path]),
				"d1": first_legs[slot], "d2": first_legs[slot] + 7, "enter": ids, "drop_in": [], "from_prev": [],
				"carry": [], "lose_to": q[4], "drawn": false, "done": false,
			}
			order.append(key)
		comp.data = {
			"direct": direct, "drop_in": [], "reserve": [], "qualifiers": [], "qual_done": order.is_empty(), "lp": [],
			"ko": 0, "ties": [], "winner": "", "venue": fv[0], "capacity": int(fv[1]), "qual": rounds, "qual_order": order,
		}
		career.comps[id] = comp
	_qual_step(career)


static func _strength(career: CareerState, id: String) -> float:
	return club_coeff(career, id) + career.club(id).reputation * 0.01


## Strongest first.
static func _by_strength(career: CareerState, ids: Array) -> Array:
	var out := ids.duplicate()
	out.sort_custom(func(a, b):
		var sa := _strength(career, a)
		var sb := _strength(career, b)
		return sa > sb if sa != sb else a < b)
	return out


## Seeded two-legged draw: the stronger half each meet one of the weaker half,
## avoiding clubs from the same country where possible.
static func _pair(career: CareerState, pool: Array, rng: RandomNumberGenerator) -> Array:
	var ids := _by_strength(career, pool)
	var half := ids.size() / 2
	var seeded := ids.slice(0, half)
	var unseeded := RoundRobin.shuffled(ids.slice(half, half * 2), rng)
	var pairs := []
	for s in seeded:
		var pick := 0
		for i in unseeded.size():
			if career.club(unseeded[i]).country != career.club(s).country:
				pick = i
				break
		pairs.append([s, unseeded[pick]])
		unseeded.remove_at(pick)
	return pairs


static func _two_leg(career: CareerState, comp: Competition, round_no: int, label: String, d1: int, d2: int, seeded: String, other: String) -> void:
	var l1 := career.add_fixture(comp, round_no, label + " 1ST LEG", d1, other, seeded)
	var l2 := career.add_fixture(comp, round_no, label + " 2ND LEG", d2, seeded, other)
	comp.data["ties"].append({"round": round_no, "legs": [l1.id, l2.id]})
	for id in [seeded, other]:
		if not comp.club_ids.has(id):
			comp.club_ids.append(id)
	if l1.involves(career.user_club):
		career.add_news("%s %s: %s V %s (%s & %s)" % [comp.name, label, career.club(other).short_name,
			career.club(seeded).short_name, DateUtil.format_short(d1), DateUtil.format_short(d2)])


static func _rng(career: CareerState, comp: Competition, key: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.season, comp.id, key])
	return rng


static func _ties(comp: Competition, round_no: int) -> Array:
	var out := []
	for t in comp.data["ties"]:
		if int(t["round"]) == round_no:
			out.append(t)
	return out


## Winners and losers of a round, or {} while it is still being played.
static func _results(career: CareerState, comp: Competition, round_no: int) -> Dictionary:
	var w := []
	var l := []
	for t in _ties(comp, round_no):
		var r := Playoffs.aggregate(career, t)
		if r["winner"] == "":
			return {}
		w.append(r["winner"])
		l.append(r["low"] if r["winner"] == r["high"] else r["high"])
	return {"w": w, "l": l}


# --- qualifying ------------------------------------------------------------------------

static func _comp_of(key: String) -> String:
	return key.split("_")[0]


static func _round(career: CareerState, key: String) -> Dictionary:
	var comp: Competition = career.comps.get(_comp_of(key))
	if comp == null:
		return {}
	return comp.data.get("qual", {}).get(key, {})


## The same path's previous round in a competition, or {}.
static func _prev(comp: Competition, r: Dictionary) -> Dictionary:
	for key in comp.data["qual_order"]:
		var o: Dictionary = comp.data["qual"][key]
		if o["path"] == r["path"] and int(o["slot"]) == int(r["slot"]) - 1:
			return o
	return {}


static func _next(comp: Competition, r: Dictionary) -> Dictionary:
	for key in comp.data["qual_order"]:
		var o: Dictionary = comp.data["qual"][key]
		if o["path"] == r["path"] and int(o["slot"]) == int(r["slot"]) + 1:
			return o
	return {}


## A round can be drawn once its path's previous round and every round that
## drops losers into it are finished.
static func _round_ready(career: CareerState, comp: Competition, r: Dictionary) -> bool:
	var prev := _prev(comp, r)
	if not prev.is_empty() and not prev["done"]:
		return false
	for id in IDS:
		var other: Competition = career.comps.get(id)
		if other == null:
			continue
		for key in other.data["qual_order"]:
			var o: Dictionary = other.data["qual"][key]
			if o["lose_to"] == r["key"] and not o["done"]:
				return false
	return true


## Draw and finish qualifying rounds until nothing more can happen today.
static func _qual_step(career: CareerState) -> void:
	var changed := true
	while changed:
		changed = false
		for id in IDS:
			var comp: Competition = career.comps.get(id)
			if comp == null or comp.data["qual_done"]:
				continue
			for key in comp.data["qual_order"]:
				var r: Dictionary = comp.data["qual"][key]
				if not r["drawn"] and _round_ready(career, comp, r):
					_draw_round(career, comp, r)
					changed = true
				elif r["drawn"] and not r["done"]:
					if _finish_round(career, comp, r):
						changed = true
			var all := true
			for key in comp.data["qual_order"]:
				if not comp.data["qual"][key]["done"]:
					all = false
			if all and not comp.data["qual_done"]:
				comp.data["qual_done"] = true
				changed = true


static func _draw_round(career: CareerState, comp: Competition, r: Dictionary) -> void:
	r["drawn"] = true
	var pool: Array = r["from_prev"] + r["enter"] + r["drop_in"]
	if pool.size() % 2 == 1:
		# The strongest club gets a bye.
		var best: String = _by_strength(career, pool)[0]
		r["carry"] = [best]
		pool.erase(best)
	for p in _pair(career, pool, _rng(career, comp, r["key"])):
		_two_leg(career, comp, int(r["round"]), r["label"], int(r["d1"]), int(r["d2"]), p[0], p[1])


## Once every tie is decided: winners move on, losers drop down. False while
## ties are still being played.
static func _finish_round(career: CareerState, comp: Competition, r: Dictionary) -> bool:
	var res := _results(career, comp, int(r["round"]))
	if res.is_empty():
		return false
	r["done"] = true
	var winners: Array = res["w"] + r["carry"]
	for club in res["w"] + res["l"]:
		Finance.add(career.club(club), "europe", QUAL_ROUND)
	var nxt := _next(comp, r)
	if nxt.is_empty():
		comp.data["qualifiers"].append_array(winners)
		for club in winners:
			if club == career.user_club:
				career.add_news("THROUGH TO THE %s LEAGUE PHASE!" % comp.name)
	else:
		nxt["from_prev"].append_array(winners)
	var to: String = r["lose_to"]
	for club in res["l"]:
		var where := "OUT OF EUROPE"
		if to.begins_with("LP:"):
			var target: Competition = career.comps.get(to.substr(3))
			if target != null:
				target.data["drop_in"].append(club)
				where = "INTO THE %s LEAGUE PHASE" % target.name
		elif to != "":
			var tr := _round(career, to)
			if not tr.is_empty():
				tr["drop_in"].append(club)
				where = "INTO THE %s %s" % [info(_comp_of(to))["name"], tr["name"]]
		else:
			comp.data["reserve"].append(club)
		if club == career.user_club:
			career.add_news("KNOCKED OUT OF THE %s %s - %s" % [comp.name, r["name"], where])
	return true


## Where a round's losers go, for the screens.
static func drop_text(r: Dictionary) -> String:
	var to: String = r.get("lose_to", "")
	if to.begins_with("LP:"):
		return "LOSERS DROP INTO THE %s LEAGUE PHASE" % info(to.substr(3))["name"]
	if to != "":
		var slot := ["Q1", "Q2", "Q3", "PO"].find(to.split("_")[2])
		return "LOSERS DROP INTO THE %s %s" % [info(_comp_of(to))["name"], Q_SHORT[slot]]
	return "LOSERS ARE OUT"


# --- the season ----------------------------------------------------------------------

static func is_euro(comp: Competition) -> bool:
	return comp.kind == "euro"


static func all_done(career: CareerState) -> bool:
	for id in IDS:
		var comp: Competition = career.comps.get(id)
		if comp != null and comp.data.get("winner", "") == "":
			return false
	return true


static func tie_of(comp: Competition, fid: int) -> Dictionary:
	for t in comp.data.get("ties", []):
		if (t["legs"] as Array).has(fid):
			return t
	return {}


static func match_opts(career: CareerState, comp: Competition, f: Fixture) -> Dictionary:
	if f.round == KO_BASE + KO_NAMES.size():
		return {"need_winner": true, "neutral": true, "venue": comp.data.get("venue", ""), "capacity": int(comp.data.get("capacity", 50000))}
	var t := tie_of(comp, f.id)
	if t.is_empty() or int(t["legs"][1]) != f.id:
		return {}
	var first: Fixture = career.fixtures[int(t["legs"][0])]
	return {"need_winner": true, "agg": [first.ag, first.hg]}


## Called after every matchday: draw whatever is ready.
static func after_day(career: CareerState) -> void:
	_qual_step(career)
	for id in IDS:
		var comp: Competition = career.comps.get(id)
		if comp == null or comp.data["winner"] != "":
			continue
		if comp.data["qual_done"] and comp.data["lp"].is_empty():
			if _feeders_done(career, id):
				_start_league_phase(career, comp)
		elif not comp.data["lp"].is_empty():
			_advance_knockouts(career, comp)


## A competition's league phase waits for the qualifying above it to finish.
static func _feeders_done(career: CareerState, id: String) -> bool:
	var feeders := {"UCL": [], "UEL": ["UCL"], "UECL": ["UCL", "UEL"]}
	for f in feeders[id]:
		var comp: Competition = career.comps.get(f)
		if comp != null and not comp.data["qual_done"]:
			return false
	return true

static func _start_league_phase(career: CareerState, comp: Competition) -> void:
	var direct: Array = comp.data["direct"]
	var seen := {}
	var lp := []
	for id in direct + comp.data["drop_in"] + comp.data.get("qualifiers", []):
		if not seen.has(id) and not _in_other_lp(career, comp.id, id):
			seen[id] = true
			lp.append(id)
	var below: Competition = career.comps.get(IDS[IDS.find(comp.id) + 1]) if comp.id != IDS[-1] else null
	# Keep it at exactly 36. Too many: the weakest qualifiers drop into the
	# next league phase down (or out).
	if lp.size() > LEAGUE_SIZE:
		var others := _by_strength(career, lp.filter(func(x): return not direct.has(x)))
		while lp.size() > LEAGUE_SIZE and not others.is_empty():
			var cut: String = others.pop_back()
			lp.erase(cut)
			if below != null:
				below.data["drop_in"].append(cut)
			else:
				comp.data["reserve"].append(cut)
			if cut == career.user_club:
				career.add_news("NO ROOM IN THE %s LEAGUE PHASE - YOU DROP INTO THE %s" % [comp.name, below.name if below != null else "WILDERNESS"])
	# Too few: the best club that dropped out of it steps up.
	if lp.size() < LEAGUE_SIZE:
		var pool: Array = comp.data["reserve"].duplicate()
		if below != null:
			pool.append_array(below.data["drop_in"])
		for id in _by_strength(career, pool):
			if lp.size() >= LEAGUE_SIZE:
				break
			if not seen.has(id) and not _in_other_lp(career, comp.id, id):
				lp.append(id)
				seen[id] = true
				if id == career.user_club:
					career.add_news("A PLACE HAS COME UP IN THE %s LEAGUE PHASE - AND IT'S YOURS!" % comp.name)
	comp.data["lp"] = lp
	for id in lp:
		if not comp.club_ids.has(id):
			comp.club_ids.append(id)
		Finance.add(career.club(id), "europe", PRIZE[comp.id]["lp"])
	if lp.has(career.user_club):
		career.add_news("YOU ARE IN THE %s LEAGUE PHASE! THAT PAYS %s FOR TAKING PART." % [comp.name, Fmt.money(PRIZE[comp.id]["lp"])])
	_draw_league_phase(career, comp)


static func _in_other_lp(career: CareerState, id: String, club: String) -> bool:
	for other in IDS:
		if other != id and career.comps.has(other) and (career.comps[other].data["lp"] as Array).has(club):
			return true
	return false


## League-phase dates: UCL Tuesdays, UEL / UECL the Thursday after.
static func lp_dates(career: CareerState, id: String) -> Array:
	var s := career.season
	var d := [DateUtil.nth_weekday(s, 9, TUE, 3), DateUtil.nth_weekday(s, 9, TUE, 3) + 14, DateUtil.nth_weekday(s, 10, TUE, 3),
		DateUtil.nth_weekday(s, 11, TUE, 1), DateUtil.nth_weekday(s, 11, TUE, 4), DateUtil.nth_weekday(s, 12, TUE, 2),
		DateUtil.nth_weekday(s + 1, 1, TUE, 3), DateUtil.nth_weekday(s + 1, 1, TUE, 4)]
	var shift: int = INFO[id]["wd"] - TUE
	var out := []
	for x in d:
		out.append(x + shift)
	return out


## Knockout first-leg dates (second legs a week later) and the final.
static func ko_dates(career: CareerState, id: String) -> Array:
	var s := career.season + 1
	var shift: int = INFO[id]["wd"] - TUE
	var out := [DateUtil.nth_weekday(s, 2, TUE, 3) + shift, DateUtil.nth_weekday(s, 3, TUE, 2) + shift,
		DateUtil.nth_weekday(s, 4, TUE, 1) + shift, DateUtil.nth_weekday(s, 4, TUE, 4) + shift]
	out.append(DateUtil.nth_weekday(s, 5, int(INFO[id]["final_wd"]), int(INFO[id]["final_n"])))
	return out


# --- league phase draw -----------------------------------------------------------------

static func _draw_league_phase(career: CareerState, comp: Competition) -> void:
	var rng := _rng(career, comp, "lp")
	var pots := make_pots(career, comp.data["lp"])
	var days := schedule(career, pots, rng)
	if days.is_empty():
		# Never stall a season: 8 rounds of a plain round robin always fit.
		push_warning("%s league phase: pot rules relaxed" % comp.id)
		var all: Array = []
		for pot in pots:
			all.append_array(pot)
		var rounds := FixtureOptimizer.season(all, 1, rng)
		days = rounds.slice(0, 8)
	var dates := lp_dates(career, comp.id)
	for d in 8:
		for e in days[d]:
			career.add_fixture(comp, LP_BASE + d + 1, "LEAGUE PHASE MD%d" % (d + 1), dates[d], e[0], e[1])
	comp.data["pots"] = pots


## Four pots of nine by strength, then evened out so no pot holds more than
## four clubs from one country (a pot's own games form a ring of nine, which
## can't keep five compatriots apart).
static func make_pots(career: CareerState, lp: Array) -> Array:
	var ids := _by_strength(career, lp)
	var pots := []
	for i in 4:
		pots.append(ids.slice(i * 9, i * 9 + 9))
	for _pass in 20:
		var changed := false
		for p in 4:
			var count := {}
			for id in pots[p]:
				var code: String = career.club(id).country
				count[code] = count.get(code, 0) + 1
			for code in count:
				if count[code] <= 4:
					continue
				# Swap this pot's weakest compatriot with the nearest other pot's
				# strongest club from a country this pot has room for.
				var out_id := ""
				for i in range(pots[p].size() - 1, -1, -1):
					if career.club(pots[p][i]).country == code:
						out_id = pots[p][i]
						break
				for q in [p + 1, p - 1, p + 2, p - 2, p + 3, p - 3]:
					if q < 0 or q > 3:
						continue
					var in_id := ""
					for cand in pots[q]:
						var cc: String = career.club(cand).country
						if cc != code and count.get(cc, 0) < 4:
							in_id = cand
							break
					if in_id != "":
						pots[p][pots[p].find(out_id)] = in_id
						pots[q][pots[q].find(in_id)] = out_id
						changed = true
						break
				break
		if not changed:
			break
	return pots


## Fixtures for the league phase split into 8 matchdays, or [] if it can't be
## done. Retries with fresh draws, relaxing the "at most two opponents from
## one country" rule if it has to.
static func schedule(career: CareerState, pots: Array, rng: RandomNumberGenerator) -> Array:
	for attempt in 600:
		var limit := 2 if attempt < 300 else (3 if attempt < 450 else 8)
		var edges := _lp_edges(career, pots, rng, limit)
		if edges.is_empty():
			continue
		var days := _colour(edges, 8, rng)
		if not days.is_empty():
			return days
	return []

## Every club: one home and one away game against each pot, no compatriots,
## at most two opponents from any one country.
static func _lp_edges(career: CareerState, pots: Array, rng: RandomNumberGenerator, limit: int = 2) -> Array:
	var edges := []
	for i in 4:
		for j in range(i, 4):
			var e := _pot_edges(career, pots[i], pots[j], rng)
			if e.is_empty():
				return []
			edges.append_array(e)
	var seen := {}
	for e in edges:
		for k in 2:
			var club: String = e[k]
			var other: String = e[1 - k]
			var key := club + "|" + career.club(other).country
			seen[key] = seen.get(key, 0) + 1
			if seen[key] > limit:
				return []
	return edges


## Pot against pot (or a pot against itself) as a set of [home, away] games.
static func _pot_edges(career: CareerState, a: Array, b: Array, rng: RandomNumberGenerator) -> Array:
	var n := a.size()
	for _t in 200:
		var perm := RoundRobin.shuffled(b, rng)
		var ok := true
		var e := []
		if a == b:
			# A directed cycle: each club hosts the next and visits the previous.
			for k in n:
				var h: String = perm[k]
				var v: String = perm[(k + 1) % n]
				if career.club(h).country == career.club(v).country:
					ok = false
					break
				e.append([h, v])
		else:
			for k in n:
				var x: String = a[k]
				var y1: String = perm[k]
				var y2: String = perm[(k + 1) % n]
				if career.club(x).country == career.club(y1).country or career.club(x).country == career.club(y2).country:
					ok = false
					break
				e.append([x, y1])
				e.append([y2, x])
		if ok:
			return e
	return []


## Split the games into `k` matchdays with every club playing once a day
## (edge colouring with Kempe-chain swaps). Returns [] if it gets stuck.
static func _colour(edges: Array, k: int, rng: RandomNumberGenerator) -> Array:
	for _attempt in 40:
		var colour := {}
		var at := {}
		var order := []
		for i in edges.size():
			order.append(i)
			for v in edges[i]:
				if not at.has(v):
					at[v] = {}
		order = RoundRobin.shuffled(order, rng)
		var stuck := false
		for ei in order:
			var u: String = edges[ei][0]
			var v: String = edges[ei][1]
			var fu := []
			var fv := []
			for c in k:
				if not at[u].has(c):
					fu.append(c)
				if not at[v].has(c):
					fv.append(c)
			var common := fu.filter(func(c): return fv.has(c))
			if not common.is_empty():
				var c: int = common[rng.randi() % common.size()]
				colour[ei] = c
				at[u][c] = ei
				at[v][c] = ei
				continue
			if fu.is_empty() or fv.is_empty():
				stuck = true
				break
			var a: int = fu[rng.randi() % fu.size()]
			var b: int = fv[rng.randi() % fv.size()]
			# Walk the a/b path from v and swap its colours; then a is free at both ends.
			var path := []
			var x := v
			var cur := a
			while at[x].has(cur):
				var pe: int = at[x][cur]
				path.append(pe)
				x = edges[pe][0] if edges[pe][1] == x else edges[pe][1]
				cur = b if cur == a else a
			if x == u:
				stuck = true
				break
			for pe in path:
				var c: int = colour[pe]
				for w in edges[pe]:
					at[w].erase(c)
			for pe in path:
				var c: int = b if colour[pe] == a else a
				colour[pe] = c
				for w in edges[pe]:
					at[w][c] = pe
			colour[ei] = a
			at[u][a] = ei
			at[v][a] = ei
		if stuck:
			continue
		var days := []
		for c in k:
			days.append([])
		for ei in colour:
			days[colour[ei]].append(edges[ei])
		return days
	return []


## League-phase standings.
static func table(career: CareerState, comp: Competition) -> Array:
	return LeagueTable.build_rounds(career, comp, comp.data["lp"], LP_BASE + 1, LP_BASE + 8)


static func _lp_finished(career: CareerState, comp: Competition) -> bool:
	for f in career.comp_fixtures(comp.id):
		if f.round > LP_BASE and f.round < KO_BASE and not f.played:
			return false
	return true


# --- knockouts --------------------------------------------------------------------------

static func _advance_knockouts(career: CareerState, comp: Competition) -> void:
	var stage := int(comp.data["ko"])
	if stage == 0:
		if not _lp_finished(career, comp):
			return
		var t := table(career, comp)
		var ids := []
		for r in t:
			ids.append(r["club"])
		comp.data["standing"] = ids
		for i in ids.size():
			if ids[i] == career.user_club:
				var fate := "THROUGH TO THE ROUND OF 16" if i < 8 else ("INTO THE KNOCKOUT PLAY-OFF" if i < 24 else "ELIMINATED")
				career.add_news("%s LEAGUE PHASE: %s - %s" % [comp.name, ordinal(i + 1), fate])
		var dates := ko_dates(career, comp.id)
		for k in 8:
			_two_leg(career, comp, KO_BASE + 1, KO_NAMES[0], dates[0], dates[0] + 7, ids[8 + k], ids[23 - k])
		_ko_prize(career, comp, 0, ids.slice(8, 24))
		comp.data["ko"] = 1
		return
	var res := _results(career, comp, KO_BASE + stage)
	if stage < KO_NAMES.size() and res.is_empty():
		return
	if stage == KO_NAMES.size():
		# The final (a single match) has been played.
		var f: Fixture = career.fixtures[int(comp.data["ties"][comp.data["ties"].size() - 1]["legs"][0])]
		if not f.played:
			return
		var w := f.winner()
		comp.data["winner"] = w
		Finance.add(career.club(w), "europe", PRIZE[comp.id]["champ"])
		career.add_news("%s WIN THE %s!" % [career.club(w).name, comp.name], w != career.user_club)
		return
	for club in res["l"]:
		if club == career.user_club:
			career.add_news("KNOCKED OUT OF THE %s IN THE %s" % [comp.name, KO_NAMES[stage - 1]])
	var pool: Array = res["w"]
	if stage == 1:
		pool = (comp.data["standing"] as Array).slice(0, 8) + res["w"]
	var dates := ko_dates(career, comp.id)
	if stage + 1 == KO_NAMES.size():
		# One-off final at the neutral venue; the better league-phase finisher is "home".
		var a: String = pool[0]
		var b: String = pool[1]
		var st: Array = comp.data["standing"]
		if st.find(b) < st.find(a):
			var tmp := a
			a = b
			b = tmp
		var f := career.add_fixture(comp, KO_BASE + KO_NAMES.size(), "FINAL", dates[4], a, b)
		comp.data["ties"].append({"round": KO_BASE + KO_NAMES.size(), "legs": [f.id]})
		if f.involves(career.user_club):
			career.add_news("%s FINAL: %s V %s AT %s" % [comp.name, career.club(a).short_name, career.club(b).short_name, str(comp.data["venue"]).to_upper()])
	else:
		var rng := _rng(career, comp, "ko%d" % stage)
		var st: Array = comp.data["standing"]
		var pairs := []
		if stage == 1:
			# The top eight each meet a play-off winner.
			var others := RoundRobin.shuffled(res["w"], rng)
			for i in 8:
				pairs.append([st[i], others[i]])
		else:
			var shuffled := RoundRobin.shuffled(pool, rng)
			for i in range(0, shuffled.size() - 1, 2):
				var a: String = shuffled[i]
				var b: String = shuffled[i + 1]
				pairs.append([a, b] if st.find(a) < st.find(b) else [b, a])
		for p in pairs:
			_two_leg(career, comp, KO_BASE + stage + 1, KO_NAMES[stage], dates[stage], dates[stage] + 7, p[0], p[1])
	_ko_prize(career, comp, stage, pool)
	comp.data["ko"] = stage + 1


static func _ko_prize(career: CareerState, comp: Competition, stage: int, clubs: Array) -> void:
	for id in clubs:
		Finance.add(career.club(id), "europe", PRIZE[comp.id]["ko"][stage])


## League-phase win / draw money (called from MatchResultApplier).
static func on_result(career: CareerState, comp: Competition, f: Fixture) -> void:
	if f.round <= LP_BASE or f.round >= KO_BASE:
		return
	var p: Dictionary = PRIZE[comp.id]
	if f.hg == f.ag:
		Finance.add(career.club(f.home), "europe", p["draw"])
		Finance.add(career.club(f.away), "europe", p["draw"])
	else:
		Finance.add(career.club(f.home if f.hg > f.ag else f.away), "europe", p["win"])


## Move domestic games that land on the same day as a club's European match
## (or any other double booking) to the nearest day both clubs are free.
## `clubs` (id -> true) limits it to those clubs' games: after a draw only the
## clubs in it can have a new clash, and checking the whole calendar every
## time was a good part of a day's work.
static func resolve_clashes(career: CareerState, from_day: int, clubs: Dictionary = {}) -> void:
	var busy := {}
	var moved := false
	# European, continental and international games keep their dates and go
	# first; everything else yields.
	var pool: Array = career.fixtures
	if not clubs.is_empty():
		# Just those clubs' games, from the per-club index, in fixture order.
		var seen := {}
		pool = []
		for id in clubs:
			for f in career.club_fixtures(id, true):
				if not seen.has(f.id):
					seen[f.id] = true
					pool.append(f)
		pool.sort_custom(func(a, b): return a.id < b.id)
	var fixed := []
	var rest := []
	for f in pool:
		if f.played or f.date < from_day:
			continue
		if career.comps[f.comp_id].kind in ["euro", "cont", "intl"]:
			fixed.append(f)
		else:
			rest.append(f)
	for f in fixed + rest:
		var d: int = f.date
		if busy.has(f.home + "|" + str(d)) or busy.has(f.away + "|" + str(d)):
			var nd := d + 1
			while busy.has(f.home + "|" + str(nd)) or busy.has(f.away + "|" + str(nd)) or _has_other(career, f, nd):
				nd += 1
			f.date = nd
			moved = true
		busy[f.home + "|" + str(f.date)] = true
		busy[f.away + "|" + str(f.date)] = true
	if moved:
		career.reindex()


## Does either club already have a (not yet seen) fixture on `day`?
static func _has_other(career: CareerState, f: Fixture, day: int) -> bool:
	for g in career.fixtures_on(day):
		if g != f and (g.involves(f.home) or g.involves(f.away)):
			return true
	return false


static func ordinal(n: int) -> String:
	var suffix := "TH"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1: suffix = "ST"
			2: suffix = "ND"
			3: suffix = "RD"
	return "%d%s" % [n, suffix]
