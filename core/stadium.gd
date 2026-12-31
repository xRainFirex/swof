class_name Stadium
extends RefCounted
## The board's side of the ground: ticket prices and building. Managers don't
## decide any of it; every club's board (the user's included) runs the same
## rules, and the user hears about it in the news and on FINANCES.
##
## Ticket price = the league's price x the club's profile (reputation against
## the league average, PRICE_REP per point) x the country's price level
## (Standing "com" factor) x the club's own multiplier, which the board
## reviews every summer: most home games sold out -> up, half-empty -> down.
## Dearer tickets cost a few fans (crowd x (1 / multiplier) ^ ELASTICITY), and
## European nights are dearer still (EURO_PRICE).
##
## Every home game (neutral venues aside) is logged: games, sell-outs, fans
## turned away and the crowd. The world starts in balance: demand is judged
## relative to where it stood when the career began (scale), and only growth
## beyond what the ground holds raises prices or builds. A club that sells out
## SELL_SHARE of its home games with real growth (TURN_SHARE of capacity) for
## STREAK summers running asks its board to build for BUILD_SHARE of it (and
## not again for REST summers after a project opens, unless its crowd is still
## REST_WAIVE times the ground):
##   - a stand, sized to the demand (up to STAND_MAX more seats), built over
##     the season with STAND_CUT of the seats closed until it opens in January;
##   - or, for demand beyond that, a new stadium sized to the demand (at most
##     NEW_MAX times the old one or NEW_ADD seats more, and shrunk to what the
##     board can fund), open two
##     summers later: on a new site (NEW_SITE of the time, no disruption) or
##     rebuilt where it is (REBUILD_CUT of the seats lost meanwhile). It gets
##     a default name the user can change for their own club until it opens.
## Cost per seat is a multiple of the club's ticket price before the board's own
## multiplier (build_price), so payback is about the same everywhere. The board
## pays cash if it leaves RESERVE_WEEKS of wages and running costs in the bank.
## Otherwise it puts in what it can spare and borrows the rest if the weekly
## repayments stay within its appetite (a seeded share of weekly income, per club). A new stadium it can't fund falls
## back to the biggest stand it can (at least as many seats as building it
## closes); failing that it waits for a better balance.

const ELASTICITY := 0.3
const EURO_PRICE := {"UCL": 1.8, "UEL": 1.5, "UECL": 1.3}
const PRICE_REP := 0.03
const PRICE_MIN := 0.6
const PRICE_MAX := 2.5
## Summer price review: sell-out share -> change.
const RAISE_FULL := 0.8
const RAISE_FULL_BY := 0.08
const RAISE_MOST := 0.5
const RAISE_MOST_BY := 0.04
const CUT_BELOW_FILL := 0.7
const CUT_BY := -0.05

const SELL_SHARE := 0.6
const TURN_SHARE := 0.1
const STREAK := 2
## Boards build for this share of the extra demand (they don't chase the peak).
const BUILD_SHARE := 0.6
## Summers after a project opens before the board will start another.
const REST := 5
const STAND_MAX := 0.4
const STAND_MIN := 1000
const MAX_CAPACITY := 100000
## A new stadium is at most this many times the old one.
const NEW_MAX := 1.8
## ...or this many seats more, whichever is bigger: a small ground with a big
## club's crowd shouldn't need half a dozen moves to catch up.
const NEW_ADD := 10000
## A ground whose crowd is at least this many times what it holds doesn't wait
## out REST before building again.
const REST_WAIVE := 1.25
## Cost per seat, in multiples of build_price.
const STAND_COST := 110
const NEW_COST := 90
const STAND_CUT := 0.1
const REBUILD_CUT := 0.25
const NEW_SITE := 0.7
const RESERVE_WEEKS := 26
const LOAN_RATE := 0.05
const LOAN_YEARS := {"stand": 8, "new": 15}
## The board's appetite: the most of its weekly income it will give to repayments.
const APPETITE := [0.08, 0.22]
const NAME_MAX := 32
const COLOURS := ["Red", "Blue", "Green", "White", "Black", "Yellow", "Orange", "Claret", "Maroon", "Navy", "Violet", "Sky"]


# --- tickets -------------------------------------------------------------------------

## The price before the board's own multiplier.
static func base_ticket(club: Club) -> float:
	var profile := clampf(exp(PRICE_REP * (club.reputation - Finance.avg_rep(club.league))), 0.6, 2.0)
	return float(World.fin(club.league)["ticket"]) * profile * Standing.factor(club.country, "com")


## The ticket price building costs are worked out from: without the board's own
## multiplier. With it, every sold-out summer's price rise put the cost up too,
## and the ground a full club needed ran away from it for ever.
static func build_price(club: Club) -> float:
	return maxf(1.0, roundf(base_ticket(club)))


static func ticket(club: Club) -> int:
	return maxi(1, roundi(base_ticket(club) * club.ticket_mult))


## Price for a game in a competition (European nights cost more).
static func ticket_for(club: Club, comp_id: String) -> int:
	return roundi(ticket(club) * float(EURO_PRICE.get(comp_id, 1.0)))


## Crowd multiplier from the price: dearer tickets, fewer fans.
static func demand_factor(club: Club) -> float:
	return pow(1.0 / club.ticket_mult, ELASTICITY)


# --- the season's gates ---------------------------------------------------------------

## Log a home game (from Finance.gate). Neutral venues aren't the club's ground.
## Demand is logged in the club's own terms (scale), so "turned away" means
## fans beyond what the ground was built for.
static func record(home: Club, away: Club, attendance: int) -> void:
	var g := home.ground
	var demand := Finance.expected_crowd(home) * (1.0 + away.reputation / 300.0) * scale(home)
	g["g"] = int(g.get("g", 0)) + 1
	g["att"] = int(g.get("att", 0)) + attendance
	g["dem"] = int(g.get("dem", 0)) + roundi(demand)
	if attendance >= home.capacity:
		g["so"] = int(g.get("so", 0)) + 1
		g["ta"] = int(g.get("ta", 0)) + maxi(0, roundi(demand - home.capacity))


static func games(club: Club) -> int:
	return int(club.ground.get("g", 0))


static func sold_out(club: Club) -> int:
	return int(club.ground.get("so", 0))


## Average fans turned away on sold-out days.
static func turned_away(club: Club) -> int:
	return int(club.ground.get("ta", 0)) / maxi(sold_out(club), 1)


## The world starts in balance: big clubs' grounds are the size they are for a
## reason, however many more the crowd model says would come (it grows
## exponentially with reputation). So demand is judged relative to the start:
## a club that was oversubscribed counts its demand scaled down to its ground
## (capacity / starting demand), and only growth from there - in proportion -
## raises prices or builds. A club that wasn't full has a scale of 1 and must
## fill its ground first.
static func scale(club: Club) -> float:
	if not club.ground.has("scale"):
		var demand := Finance.expected_crowd(club) * (1.0 + Finance.avg_rep(club.league) / 300.0)
		club.ground["scale"] = snappedf(minf(1.0, club.capacity / maxf(demand, 1.0)), 0.0001)
	return float(club.ground["scale"])


## Average demand over every home game this season beyond capacity (in the
## club's own terms): real growth. Over all games, not just sell-outs (which
## would flatter any ground that was nearly full).
static func growth(club: Club) -> int:
	var n := games(club)
	if n == 0:
		return 0
	return maxi(0, int(club.ground.get("dem", 0)) / n - club.capacity)


## Fix every club's scale (a new career, before anything has changed).
static func init(career: CareerState) -> void:
	for club in career.clubs.values():
		club.ground.erase("scale")
		scale(club)

static func project(club: Club) -> Dictionary:
	return club.ground.get("proj", {})


static func debt(club: Club) -> int:
	return int(club.ground.get("debt", 0))


# --- the summer ------------------------------------------------------------------------

## Every board's summer: review ticket prices, then decide whether to build.
## Call after the new season has started (career.season is the new one) and
## before the summer's days are passed. Returns news lines for the user.
static func summer(career: CareerState) -> Array:
	var news := []
	for club in career.clubs.values():
		if not Finance.in_game(club):
			continue
		var mine: bool = club.id == career.user_club
		var g: Dictionary = club.ground
		var n := games(club)
		if n > 0:
			var before := ticket(club)
			_review_price(club)
			var after := ticket(club)
			if mine and after != before:
				news.append("SEASON TICKET PRICES %s %d%% (NOW £%d)" % ["RISE" if after > before else "FALL", absi(roundi((after - before) * 100.0 / before)), after])
			var full: bool = sold_out(club) >= n * SELL_SHARE and growth(club) >= club.capacity * TURN_SHARE
			g["streak"] = int(g.get("streak", 0)) + 1 if full else 0
		var rested: bool = career.season >= int(g.get("rest", 0)) or growth(club) >= club.capacity * (REST_WAIVE - 1.0)
		if project(club).is_empty() and int(g.get("streak", 0)) >= STREAK and rested:
			var line := _board(career, club)
			if mine and line != "":
				news.append(line)
			elif line != "" and project(club).get("kind", "") == "new" and club.country == career.club(career.user_club).country:
				career.add_news(line.replace("THE BOARD HAVE", "%s HAVE" % club.name.to_upper()), true)
		for k in ["g", "so", "ta", "att", "dem"]:
			g.erase(k)
	return news


static func _review_price(club: Club) -> void:
	var n := games(club)
	var share := sold_out(club) / float(n)
	var fill := float(club.ground.get("att", 0)) / (n * maxf(club.capacity, 1.0))
	var change := 0.0
	# Sold out with more fans than at the start: dearer. A club that was
	# already this full when the career began holds its price.
	var rising := growth(club) > 0
	if share >= RAISE_FULL and rising:
		change = RAISE_FULL_BY
	elif share >= RAISE_MOST and rising:
		change = RAISE_MOST_BY
	elif fill < CUT_BELOW_FILL:
		change = CUT_BY
	club.ticket_mult = clampf(snappedf(club.ticket_mult * (1.0 + change), 0.001), PRICE_MIN, PRICE_MAX)


static func _stand(career: CareerState, cap: int, seats: int, price: float) -> Dictionary:
	return {"kind": "stand", "seats": seats, "full": cap + seats, "cost": roundi(seats * STAND_COST * price),
		"opens": DateUtil.from_ymd(career.season + 1, 1, 1)}


## The board decides on a project. Returns the news line ("" if nothing to say).
static func _board(career: CareerState, club: Club) -> String:
	var cap := club.capacity
	var need := roundi(growth(club) * BUILD_SHARE)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, club.id, career.season, "ground"])
	var proj := {}
	var price := build_price(club)
	var biggest := maxi(STAND_MIN, roundi(cap * STAND_MAX / 500.0) * 500)
	var most := maxi(roundi(cap * NEW_MAX / 1000.0) * 1000, roundi((cap + NEW_ADD) / 1000.0) * 1000)
	var total := mini(mini(roundi((cap + need) * 0.95 / 1000.0) * 1000, most), MAX_CAPACITY)
	# A new ground no bigger than the old one plus a stand is money wasted.
	if need <= cap * STAND_MAX or total <= cap + biggest:
		var seats := mini(clampi(roundi(need / 500.0) * 500, STAND_MIN, biggest), MAX_CAPACITY - cap)
		if seats < STAND_MIN:
			return ""
		proj = _stand(career, cap, seats, price)
	else:
		var site := "new" if rng.randf() < NEW_SITE else "same"
		proj = {"kind": "new", "seats": total - cap, "full": total, "cost": roundi(total * NEW_COST * price), "site": site,
			"opens": DateUtil.from_ymd(career.season + 2, 7, 1), "name": default_name(career, club, site, rng)}
	var how := _fund(career, club, proj)
	if how == "" and proj["kind"] == "new":
		# Too dear: the biggest new ground it can fund, if that's still worth
		# more than a stand.
		var fits := int(_fundable(career, club, LOAN_YEARS["new"]) * 0.99 / (NEW_COST * price) / 1000.0) * 1000
		if fits < int(proj["full"]) and fits >= cap * (1.0 + STAND_MAX):
			var smaller := proj.duplicate()
			smaller["full"] = fits
			smaller["seats"] = fits - cap
			smaller["cost"] = roundi(fits * NEW_COST * price)
			how = _fund(career, club, smaller)
			if how != "":
				proj = smaller
	if how == "":
		# Still too dear: the biggest stand that will do the job, then the
		# biggest it can fund - if that's worth closing part of the ground for.
		var want: int = proj["seats"] if proj["kind"] == "stand" else mini(biggest, MAX_CAPACITY - cap)
		var least := mini(want, maxi(STAND_MIN, ceili(cap * STAND_CUT / 500.0) * 500))
		var fits := int(_fundable(career, club, LOAN_YEARS["stand"]) * 0.99 / (STAND_COST * price) / 500.0) * 500
		for seats in [want, mini(want, fits)]:
			if how == "" and seats >= least:
				var stand := _stand(career, cap, seats, price)
				how = _fund(career, club, stand)
				if how != "":
					proj = stand
		if how == "":
			# What it's really waiting for: the smallest stand worth building.
			return "THE BOARD WANT TO EXPAND %s BUT WILL WAIT UNTIL FUNDS ALLOW. A NEW STAND WOULD COST AT LEAST %s." % [
				club.stadium.to_upper(), Fmt.money(_stand(career, cap, least, price)["cost"])]
	var cost: int = proj["cost"]
	club.ground["proj"] = proj
	if proj["kind"] == "stand":
		club.capacity = roundi(cap * (1.0 - STAND_CUT))
		return "THE BOARD HAVE APPROVED A %s-SEAT EXPANSION AT %s (%s, %s). PART OF THE GROUND CLOSES UNTIL IT OPENS IN JANUARY." % [
			_thousands(proj["seats"]), club.stadium.to_upper(), Fmt.money(cost), how]
	var where := "ON A NEW SITE. THE CLUB STAYS AT %s UNTIL IT OPENS IN %d." % [club.stadium.to_upper(), career.season + 2]
	if proj["site"] == "same":
		club.capacity = roundi(cap * (1.0 - REBUILD_CUT))
		where = "ON THE SITE OF %s, WITH A REDUCED CAPACITY UNTIL IT OPENS IN %d." % [club.stadium.to_upper(), career.season + 2]
	return "THE BOARD HAVE APPROVED A NEW %s-SEAT STADIUM, %s (%s, %s), %s" % [
		_thousands(proj["full"]), str(proj["name"]).to_upper(), Fmt.money(cost), how, where]


## Pay for a project: from the funds above the reserve, borrowing whatever is
## left if the repayments suit the board (and it has no loan already).
## Returns how it was funded for the news, or "" (nothing spent) if it can't be.
static func _fund(career: CareerState, club: Club, proj: Dictionary) -> String:
	var cost: int = proj["cost"]
	var reserve := (Finance.weekly_wages(career, club) + Finance.weekly_running(club)) * RESERVE_WEEKS
	var cash := clampi(club.balance - reserve, 0, cost)
	if cash == cost:
		Finance.add(club, "stadium", -cost)
		return "PAID FROM THE CLUB'S FUNDS"
	var years: int = LOAN_YEARS[proj["kind"]]
	var weekly := repayment(cost - cash, years)
	if debt(club) > 0 or weekly > appetite(career, club) * Finance.expected_weekly_income(club):
		return ""
	if cash > 0:
		Finance.add(club, "stadium", -cash)
	club.ground["debt"] = weekly * years * 52
	club.ground["repay"] = weekly
	if cash > 0:
		return "%s FROM THE CLUB'S FUNDS AND A %d-YEAR LOAN AT %s A WEEK" % [Fmt.money(cash), years, Fmt.money(weekly)]
	return "FUNDED BY A %d-YEAR LOAN (%s A WEEK)" % [years, Fmt.money(weekly)]


## The most the board could spend: spare cash above the reserve, plus the
## biggest loan over `years` whose repayments suit it (none on top of a loan).
static func _fundable(career: CareerState, club: Club, years: int) -> float:
	var reserve := (Finance.weekly_wages(career, club) + Finance.weekly_running(club)) * RESERVE_WEEKS
	var cash := maxf(0.0, club.balance - reserve)
	if debt(club) > 0:
		return cash
	var r := LOAN_RATE / 52.0
	var weekly := appetite(career, club) * Finance.expected_weekly_income(club)
	return cash + weekly * (1.0 - pow(1.0 + r, -years * 52)) / r


## Weekly repayment of a loan of `amount` over `years` (annuity, LOAN_RATE a year).
static func repayment(amount: int, years: int) -> int:
	var r := LOAN_RATE / 52.0
	var n := years * 52
	return roundi(amount * r / (1.0 - pow(1.0 + r, -n)))


## The share of its weekly income this club's board will spend on repayments.
static func appetite(career: CareerState, club: Club) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, club.id, "appetite"])
	return rng.randf_range(APPETITE[0], APPETITE[1])


static func default_name(career: CareerState, club: Club, site: String, rng: RandomNumberGenerator) -> String:
	if site == "same":
		return ("New " + club.stadium).left(NAME_MAX)
	var words := club.name.split(" ")
	if words.size() > 1 and COLOURS.has(words[words.size() - 1]):
		words.remove_at(words.size() - 1)
	var town := " ".join(words)
	var taken := {}
	for c in career.clubs.values():
		taken[c.stadium] = true
	var patterns := ["%s Park", "%s Arena", "%s Stadium", "%s Community Stadium", "New %s Park"]
	var start := rng.randi() % patterns.size()
	for i in patterns.size():
		var n: String = (patterns[(start + i) % patterns.size()] % town).left(NAME_MAX)
		if not taken.has(n):
			return n
	return ("%s %s" % [town, club.id]).left(NAME_MAX)


## The user's chance to name their new stadium before it opens.
static func rename(club: Club, name: String) -> bool:
	var n := name.strip_edges().left(NAME_MAX)
	var proj := project(club)
	if n == "" or proj.get("kind", "") != "new":
		return false
	proj["name"] = n
	return true


# --- through the season ---------------------------------------------------------------

## Loan repayments for `days` days (from Finance.pass_days).
static func repay(club: Club, weeks: float) -> void:
	var owed := debt(club)
	if owed <= 0:
		return
	var pay := mini(owed, roundi(int(club.ground.get("repay", 0)) * weeks))
	Finance.add(club, "loan", -pay)
	club.ground["debt"] = owed - pay
	if club.ground["debt"] <= 0:
		club.ground.erase("debt")
		club.ground.erase("repay")


## Open any project that's due. Returns news lines for the user's club.
static func open_due(career: CareerState) -> Array:
	var news := []
	for club in career.clubs.values():
		var proj := project(club)
		if proj.is_empty() or career.date < int(proj["opens"]):
			continue
		club.capacity = int(proj["full"])
		var line := ""
		if proj["kind"] == "stand":
			line = "THE NEW STAND AT %s IS OPEN. CAPACITY NOW %s." % [club.stadium.to_upper(), _thousands(club.capacity)]
		else:
			club.stadium = proj["name"]
			line = "%s MOVE INTO THEIR NEW HOME, %s (%s)." % [club.name.to_upper(), club.stadium.to_upper(), _thousands(club.capacity)]
		club.ground.erase("proj")
		club.ground["rest"] = career.season + REST
		if club.id == career.user_club:
			news.append(line)
	return news


static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out
