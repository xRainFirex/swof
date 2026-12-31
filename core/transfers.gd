class_name Transfers
extends RefCounted
## The transfer market. State lives in CareerState.transfers (see blank()).
##
## Buying: during a window the user bids a fee for any player at another club,
## and most answers come straight back on the bid screen:
##   fee >= asking price          -> clubs agree, then personal terms at once
##   fee >= THINK_SHARE of ask    -> a counter part-way between the two; raise
##                                   your offer and they come down part of the
##                                   remaining gap (never below their floor);
##                                   the MAX_ROUNDS-th counter is final
##   lower, or their best player  -> "we'll think about it": answered after the
##                                   day's games (usually a rejection)
## Some players are NOT FOR SALE (the seller would be short of numbers or
## keepers, or he's their star and the buyer is a smaller club). A player won't
## talk at all to a club that looks much smaller (pull: its stature - its
## reputation, or its league's floor - plus being champions, in Europe, and the
## manager's name; fringe and listed players mind less), and cant_bid says so
## before any bid; a little smaller and he'll come for extra wages; otherwise
## he names a wage once the clubs agree.
## Any failure (rejected, walked away, lower re-offer, terms declined, refused,
## expired) stops the user bidding for that player for BLOCK_DAYS.
##
## The transfer list (transfers["list"], pid -> asking price) holds players the
## user or CPU clubs want rid of. A listed player's price is his asking price,
## he's never "not for sale", CPU buyers look there first, and a bid at his
## price is accepted on the spot. CPU clubs list their surplus when a window
## opens.
##
## Selling: CPU clubs bid for the user's players (far more often, and close to
## the price, for listed ones). Accept, reject or counter: a counter gets an
## instant answer. Nothing is final until the manager confirms it: a price
## agreed in talks still needs CONFIRM TRANSFER / CONFIRM SALE.
##
## Deadline day (the window's last day): the sim always stops on it, clubs
## answer bids the same day instead of overnight, and they ask DEADLINE_PREMIUM
## more for players who aren't listed.
##
## The AI market: on every matchday in a window CPU clubs strengthen their
## weakest position, from the transfer list first, from clubs no bigger than
## themselves, within their budget and wage room.
##
## Fees go through the ledger's TRANSFERS category, kept apart from operating
## profit. The user's budget is the bank balance minus RESERVE_WEEKS of wages;
## the board also caps the wage bill (max_wage_bill: WAGE_SHARE of typical
## income, raised for clubs with spare cash), and the manager can top wages up
## beyond that from the fee budget (top_up_needed).

const BLOCK_DAYS := 30
const THINK_SHARE := 0.7
## Each counter comes down this share of the gap to your offer (first / later).
const FIRST_GIVE := 0.25
const GIVE := 0.35
## The lowest a club will go, as a share of its asking price (in the red: lower).
const FLOOR := 0.85
const FLOOR_BROKE := 0.75
const MAX_ROUNDS := 3
const OFFER_DAYS := 7
## STALL: the seller holds its counter this many more days, then calls it off.
const STALL_DAYS := 2
## Asking prices go up this much on deadline day.
const DEADLINE_PREMIUM := 1.15
const MAX_SQUAD := 32
const MIN_SQUAD := 18
## A selling CPU club keeps at least this many players.
const AI_MIN_SQUAD := 21
## A buying CPU club stops at this many players.
const AI_MAX_SQUAD := 30
const RESERVE_WEEKS := 8
const WAGE_SHARE := 0.75
## Share of spare cash the board will commit to a year of extra wages.
const BANK_WAGE_SHARE := 0.35
## A CPU club this many weeks' wages in the red sells harder (ai_list).
const RED_DEEP_WEEKS := 13
## Releasing a player costs this many weeks of his wage.
const SEVERANCE_WEEKS := 26
const AI_ATTEMPTS_PER_DAY := 40
const AI_SAMPLE := 250
const MAX_DEALS := 300
## Biggest AI deals reported in the news each day.
const NEWS_PER_DAY := 4


static func blank() -> Dictionary:
	return {"bids": [], "offers": [], "blocks": {}, "shortlist": [], "list": {}, "list_window": 0, "deals": [], "next": 1}


static func from_dict(d: Dictionary) -> Dictionary:
	var t := blank()
	for k in ["bids", "offers", "deals"]:
		t[k] = CareerState._restore_ints(d.get(k, []))
	for pid in d.get("shortlist", []):
		t["shortlist"].append(int(pid))
	var lst: Dictionary = d.get("list", {})
	for pid in lst:
		t["list"][str(pid)] = int(lst[pid])
	for pid in d.get("listed", []):
		# Saves from before asking prices: 0 = listed at his value.
		t["list"][str(pid)] = 0
	for pid in d.get("blocks", {}):
		t["blocks"][str(pid)] = int(d["blocks"][pid])
	t["list_window"] = int(d.get("list_window", 0))
	t["next"] = int(d.get("next", 1))
	return t


# --- windows ---------------------------------------------------------------------

## Summer (from the end of the season to 31 August) and January.
static func window_open(career: CareerState) -> bool:
	var m: int = DateUtil.to_dict(career.date)["month"]
	return m == 1 or (m >= 6 and m <= 8)


static func window_end(career: CareerState) -> int:
	var d := DateUtil.to_dict(career.date)
	var y: int = d["year"]
	if d["month"] == 1:
		return DateUtil.from_ymd(y, 1, 31)
	return DateUtil.from_ymd(y, 8, 31)


## The window's last day: the sim stops on it, clubs answer bids the same
## day, and they want DEADLINE_PREMIUM more for their players.
static func deadline_day(career: CareerState) -> bool:
	return window_open(career) and career.date == window_end(career)


## Where the sim should stop next: the deadline day if it comes before the
## next matchday (so the manager always gets it), else the matchday.
static func next_stop(career: CareerState, next_matchday: int) -> int:
	if window_open(career) and career.date < window_end(career) and next_matchday > window_end(career):
		return window_end(career)
	return next_matchday


static func days_left(career: CareerState) -> int:
	return maxi(0, window_end(career) - career.date) if window_open(career) else 0


## Identifies the current window (so CPU clubs list their surplus once per window).
## The first time a window is seen open: CPU clubs put their surplus (and
## players at the manager's level) on the list. Called at the end of each
## matchday and when a career starts, so the list is full from day one.
static func open_window(career: CareerState, rng: RandomNumberGenerator) -> void:
	var t := career.transfers
	if window_open(career) and int(t["list_window"]) != _window_key(career):
		t["list_window"] = _window_key(career)
		ai_list(career, rng)


static func _window_key(career: CareerState) -> int:
	var d := DateUtil.to_dict(career.date)
	return int(d["year"]) * 10 + (1 if d["month"] == 1 else 2)


# --- the transfer list ----------------------------------------------------------------

## A listed player's asking price (0 = not listed).
static func list_price(career: CareerState, pid: int) -> int:
	var lst: Dictionary = career.transfers["list"]
	if not lst.has(str(pid)):
		return 0
	var v := int(lst[str(pid)])
	if v <= 0:
		var p := career.player(pid)
		v = p.value if p != null else 0
	return v


static func is_listed(career: CareerState, pid: int) -> bool:
	return (career.transfers["list"] as Dictionary).has(str(pid))


static func set_listed(career: CareerState, pid: int, price: int) -> void:
	var lp := career.player(pid)
	if lp != null and not lp.loan_from.is_empty():
		return  # Loan players aren't yours to sell.
	career.transfers["list"][str(pid)] = maxi(1000, price)


static func unlist(career: CareerState, pid: int) -> void:
	(career.transfers["list"] as Dictionary).erase(str(pid))


## Every listed player id, best first.
static func listed_ids(career: CareerState) -> Array:
	var out := []
	for k in career.transfers["list"]:
		var p := career.player(int(k))
		if p != null:
			out.append(p.id)
	out.sort_custom(func(a, b): return career.player(a).rating > career.player(b).rating)
	return out


## CPU clubs put their surplus on the list when a window opens: players outside
## their best 18, older players on big wages, a regular if they're in the red,
## and two more at a discount if they're deep in it.
static func ai_list(career: CareerState, rng: RandomNumberGenerator) -> void:
	var lst: Dictionary = career.transfers["list"]
	for k in lst.keys():
		var p := career.player(int(k))
		if p == null or p.club_id != career.user_club:
			lst.erase(k)
	for club in career.clubs.values():
		if club.id == career.user_club or not Finance.in_game(club):
			continue
		var squad := career.club_players(club.id)
		if squad.size() <= AI_MIN_SQUAD:
			continue
		squad.sort_custom(func(a, b): return a.rating > b.rating)
		var surplus := squad.slice(18).filter(func(p): return not p.youth and p.position != "GK")
		var n := rng.randi_range(0, 2) + (1 if squad.size() > 28 else 0)
		for p in RoundRobin.shuffled(surplus, rng).slice(0, n):
			set_listed(career, p.id, nice_fee(p.value * rng.randf_range(0.85, 1.15)))
		for p in squad.slice(11, 18):
			if p.age >= 31 and p.wage > squad[0].wage * 0.4 and rng.randf() < 0.3:
				set_listed(career, p.id, nice_fee(p.value * rng.randf_range(0.8, 1.0)))
		if club.balance < 0 and squad.size() > 1:
			var star: Player = squad[rng.randi_range(1, mini(10, squad.size() - 1))]
			set_listed(career, star.id, nice_fee(star.value * 1.2))
			# Deep in the red (over RED_DEEP_WEEKS of wages): a fire sale.
			if club.balance < -Finance.weekly_wages(career, club) * RED_DEEP_WEEKS:
				for p in squad.slice(1, mini(14, squad.size())).filter(func(x): return not is_listed(career, x.id)).slice(0, 2):
					set_listed(career, p.id, nice_fee(p.value * rng.randf_range(0.8, 1.0)))
	_list_for_user(career, rng)


## Clubs ranked near the manager's (reputation within NEAR_REP) list a
## player or two from outside their XI who'd suit him: rated from LEVEL_BELOW
## under his squad's usual level to LEVEL_ABOVE over it. So the list always
## has players he might realistically sign, wherever his club stands.
const NEAR_REP := 12
const LEVEL_BELOW := 0.4
const LEVEL_ABOVE := 0.6
const NEAR_LISTED := [1, 2]


static func _list_for_user(career: CareerState, rng: RandomNumberGenerator) -> void:
	var user := career.club(career.user_club)
	if user == null or not Jobs.managing(career):
		return
	var level := PlayerGenerator.club_mean(user)
	for club in career.clubs.values():
		if club.id == user.id or not Finance.in_game(club) or absi(club.reputation - user.reputation) > NEAR_REP:
			continue
		var squad := career.club_players(club.id)
		if squad.size() <= AI_MIN_SQUAD:
			continue
		squad.sort_custom(func(a, b): return a.rating > b.rating)
		var fits := squad.slice(11).filter(func(p): return not p.youth and p.loan_from.is_empty() and not is_listed(career, p.id) \
			and p.rating >= level - LEVEL_BELOW and p.rating <= level + LEVEL_ABOVE)
		for p in RoundRobin.shuffled(fits, rng).slice(0, rng.randi_range(NEAR_LISTED[0], NEAR_LISTED[1])):
			set_listed(career, p.id, nice_fee(p.value * rng.randf_range(0.9, 1.2)))

# --- money and numbers --------------------------------------------------------------

## What the club can spend on fees: the bank balance less a wage reserve.
static func budget(career: CareerState, club: Club) -> int:
	return maxi(0, club.balance - Finance.weekly_wages(career, club) * RESERVE_WEEKS)


## The wage bill the board will stand: WAGE_SHARE of its income - typical, or
## what it actually earned over the last two seasons if that's more (European
## money counts, as it does for the pay review in Finance.review_wages) - or more
## for a club with money in the bank - as much again as BANK_WAGE_SHARE of its
## spare cash (the fee budget, less `spend` about to go on a fee) would pay
## for a year. So a rich club always has room, and spending on fees uses it up.
static func max_wage_bill(career: CareerState, club: Club, spend: int = 0) -> int:
	var income_cap := roundi(WAGE_SHARE * maxf(Finance.expected_weekly_income(club), Finance.recent_weekly_income(club)))
	var spare := maxi(0, budget(career, club) - spend)
	return maxi(income_cap, Finance.weekly_wages(career, club) + roundi(spare * BANK_WAGE_SHARE / 52.0))


## How much more a week the board will let the wage bill grow.
static func wage_room(career: CareerState, club: Club, spend: int = 0) -> int:
	return maxi(0, max_wage_bill(career, club, spend) - Finance.weekly_wages(career, club))


## Beyond the wage room, the manager can ask to fund the difference from the
## transfer budget: allowed while what's left after the fee covers a year of
## the extra. Returns the extra a week it would take (0 = fits the room
## anyway, -1 = can't be done).
static func top_up_needed(career: CareerState, club: Club, fee: int, wage: int) -> int:
	var room := wage_room(career, club, fee)
	if wage <= room:
		return 0
	var extra := wage - room
	return extra if extra * 52 <= budget(career, club) - fee else -1


static func _is_best(career: CareerState, p: Player) -> bool:
	for q in career.club_players(p.club_id):
		if q.rating > p.rating:
			return false
	return true


static func _starter(career: CareerState, p: Player) -> bool:
	var better := 0
	for q in career.club_players(p.club_id):
		if q.rating > p.rating:
			better += 1
	return better < 11


## What the selling club wants for a player (his list price if he's listed).
static func asking_price(career: CareerState, p: Player) -> int:
	if is_listed(career, p.id):
		return list_price(career, p.id)
	var seller := career.club(p.club_id)
	var f := float(p.value)
	if _is_best(career, p):
		f *= 1.8
	elif _starter(career, p):
		f *= 1.4
	if p.age < 23:
		f *= 1.15
	elif p.age > 31:
		f *= 0.85
	if seller.balance < 0:
		f *= 0.8
	if deadline_day(career):
		f *= DEADLINE_PREMIUM
	return nice_fee(f)


## Where the bid screen starts: OPEN_SHARE of the asking price, which gets an
## instant counter. It used to start at his value, and the asking price
## (shown nowhere) is up to 1.8x that: a club's best player or a young
## starter got "we'll think about it", a rejection and a 30-day block.
const OPEN_SHARE := 0.85


static func opening_bid(career: CareerState, p: Player) -> int:
	return nice_fee(asking_price(career, p) * OPEN_SHARE)


## The least a club will take after haggling.
static func floor_price(career: CareerState, p: Player) -> int:
	var ask := asking_price(career, p)
	return nice_fee(ask * (FLOOR_BROKE if career.club(p.club_id).balance < 0 else FLOOR))


## Round a fee to a sensible figure.
static func nice_fee(v: float) -> int:
	if v >= 10000000.0:
		return snappedi(int(v), 250000)
	if v >= 1000000.0:
		return snappedi(int(v), 50000)
	if v >= 100000.0:
		return snappedi(int(v), 5000)
	return maxi(1000, snappedi(int(v), 1000))


## Why the seller won't sell at any price ("" = he's available).
static func not_for_sale(career: CareerState, p: Player, buyer: Club) -> String:
	if is_listed(career, p.id):
		return ""
	var seller := career.club(p.club_id)
	var squad := career.club_players(seller.id)
	if squad.size() <= MIN_SQUAD:
		return "%s WON'T SELL: THEIR SQUAD IS TOO SMALL" % seller.short_name
	if p.position == "GK":
		var keepers := 0
		for q in squad:
			if q.position == "GK":
				keepers += 1
		if keepers <= 2:
			return "%s WON'T SELL: THEY NEED THEIR KEEPERS" % seller.short_name
	if _is_best(career, p) and stature(career, buyer) < seller.reputation:
		return "%s WON'T SELL THEIR BEST PLAYER TO A SMALLER CLUB" % seller.short_name
	return ""


## How big a club looks in the market: its reputation, but never less than
## the smallest of the other clubs in its league. Reputation only creeps up
## (Standing.MAX_STEP a season), so a club promoted twice would otherwise
## still look like a bottom-division side to sellers and players: playing in
## a division counts for something on its own.
static func stature(career: CareerState, club: Club) -> int:
	var lg := career.league_of(club.id)
	if lg == null:
		return club.reputation
	var floor_rep := 999
	for id in lg.club_ids:
		if id != club.id and career.clubs.has(id):
			floor_rep = mini(floor_rep, career.club(id).reputation)
	return club.reputation if floor_rep == 999 else maxi(club.reputation, floor_rep)


## How a club looks to a player thinking of joining, on the reputation scale:
## its stature (reputation, or its league's floor), plus CHAMPION_PULL if it
## won its league last season, EURO_PULL if it's in Europe this season
## (EURO_LP_PULL from a league phase), and for the user's club the manager's
## own name (MANAGER_PULL per point above the club, up to MANAGER_PULL_MAX).
## At most PULL_MAX above its stature.
const CHAMPION_PULL := 4
const EURO_PULL := 4
const EURO_LP_PULL := 8
const MANAGER_PULL := 0.3
const MANAGER_PULL_MAX := 6
const PULL_MAX := 15
## A player's club this far above the buyer's pull: he refuses. Between
## RELUCTANT_GAP and REFUSE_GAP he'll come for more money (RELUCTANT_PAY a
## point of the gap, on top of his wage demand).
const RELUCTANT_GAP := 12
const REFUSE_GAP := 20
const RELUCTANT_PAY := 0.06


static var _pull_cache := {}
static var _pull_day := -1


static func pull(career: CareerState, club: Club) -> int:
	# The AI market asks this for every player it looks at: once a day per club.
	# Keyed by the career's id, not the career itself: holding it here kept a
	# whole career in memory after another one was loaded.
	if _pull_day != career.date or _pull_cache.get("_career", 0) != career.get_instance_id():
		_pull_cache = {"_career": career.get_instance_id()}
		_pull_day = career.date
	if _pull_cache.has(club.id):
		return _pull_cache[club.id]
	var v := _pull(career, club)
	_pull_cache[club.id] = v
	return v


static func _pull(career: CareerState, club: Club) -> int:
	var base := stature(career, club)
	var bonus := 0
	if not career.history.is_empty() and club.id in (career.history[career.history.size() - 1].get("champions", {}) as Dictionary).values():
		bonus += CHAMPION_PULL
	var euro := 0
	for id in Europe.IDS + Continental.IDS:
		var comp: Competition = career.comps.get(id)
		if comp == null:
			continue
		if club.id in comp.data.get("lp", []):
			euro = maxi(euro, EURO_LP_PULL)
		elif club.id in comp.club_ids or career.club_fixtures(club.id).any(func(f): return f.comp_id == id):
			euro = maxi(euro, EURO_PULL)
	bonus += euro
	if club.id == career.user_club and Jobs.managing(career):
		bonus += mini(MANAGER_PULL_MAX, roundi(maxf(0.0, Jobs.rep(career) - base) * MANAGER_PULL))
	return base + mini(bonus, PULL_MAX)


## How far below a player's club the buyer looks to him (0 = no gap), if he's
## good enough for that to matter (well above the buyer's usual level). A
## player outside his club's best XI, or one it has put on the list, wants
## games more than status: only FRINGE_GAP of the gap counts.
const FRINGE_GAP := 0.5


static func pull_gap(career: CareerState, p: Player, buyer: Club) -> int:
	var seller := career.club(p.club_id)
	var looks := pull(career, buyer)
	if p.rating < PlayerGenerator.mean_rating(looks) + 0.5:
		return 0
	var gap := maxi(0, seller.reputation - looks)
	if gap > 0 and (is_listed(career, p.id) or not _starter(career, p)):
		gap = roundi(gap * FRINGE_GAP)
	return gap


## A player at a much bigger club won't drop down to a small one; one a little
## bigger will, for more money (wage_demand).
static func refuses(career: CareerState, p: Player, buyer: Club) -> bool:
	return pull_gap(career, p, buyer) > REFUSE_GAP


## The line shown when he won't come (cant_bid, personal terms).
static func refusal(career: CareerState, p: Player, buyer: Club) -> String:
	return "%s WON'T DROP DOWN TO %s" % [p.display_name(), buyer.name.to_upper()]


static func wage_demand(career: CareerState, p: Player, buyer: Club, rng: RandomNumberGenerator) -> int:
	var w := maxf(p.wage * 1.1, PlayerGenerator.wage_for(p.rating, p.age, buyer)) * rng.randf_range(1.0, 1.2)
	var gap := pull_gap(career, p, buyer)
	if gap > RELUCTANT_GAP:
		w *= 1.0 + (gap - RELUCTANT_GAP) * RELUCTANT_PAY
	if w >= 10000:
		return snappedi(int(w), 500)
	return maxi(10, snappedi(int(w), 100 if w >= 1000 else 10))


static func blocked_until(career: CareerState, pid: int) -> int:
	var until := int(career.transfers["blocks"].get(str(pid), 0))
	return until if until > career.date else 0


static func _block(career: CareerState, pid: int) -> void:
	career.transfers["blocks"][str(pid)] = career.date + BLOCK_DAYS


## The user's live bid for a player (pending, countered or at terms), or {}.
static func active_bid(career: CareerState, pid: int) -> Dictionary:
	for b in career.transfers["bids"]:
		if int(b["pid"]) == pid and b["status"] in ["pending", "countered", "terms"]:
			return b
	return {}


## Why the user can't bid for a player right now ("" = he can).
## Can this club's players be bought? League clubs, and the home-based pools
## of nations without a league (cheap, mostly modest, the odd gem); not the
## Scottish non-league clubs.
static func in_market(club: Club) -> bool:
	return Finance.in_game(club) or HomePools.is_pool(club)


static func cant_bid(career: CareerState, pid: int) -> String:
	var p := career.player(pid)
	if p == null:
		return "PLAYER NOT FOUND"
	if not Jobs.managing(career):
		return "YOU'RE OUT OF WORK"
	if p.club_id == career.user_club:
		return "HE'S ALREADY YOUR PLAYER"
	if not in_market(career.club(p.club_id)):
		return "NON-LEAGUE PLAYERS AREN'T IN THE MARKET"
	# Said before any bid (it used to come only once the fee was agreed, so an
	# overpaying manager found out last and was blocked for his trouble).
	if active_bid(career, pid).is_empty() and refuses(career, p, career.club(career.user_club)):
		return refusal(career, p, career.club(career.user_club))
	if not window_open(career):
		return "THE TRANSFER WINDOW IS CLOSED"
	if blocked_until(career, pid) > 0:
		return "NO BIDS FOR HIM UNTIL %s" % DateUtil.format_short(blocked_until(career, pid))
	if not active_bid(career, pid).is_empty():
		return "YOU ALREADY HAVE A BID IN"
	if career.club_players(career.user_club).size() >= MAX_SQUAD:
		return "YOUR SQUAD IS FULL (%d)" % MAX_SQUAD
	return ""


# --- the user buying: live negotiation --------------------------------------------

static func find(list: Array, id: int) -> Dictionary:
	for b in list:
		if int(b["id"]) == id:
			return b
	return {}


static func _fail(career: CareerState, b: Dictionary, note: String) -> void:
	b["status"] = "failed"
	b["note"] = note
	_block(career, int(b["pid"]))


static func _reply(result: String, b: Dictionary, message: String) -> Dictionary:
	return {"result": result, "bid": int(b.get("id", -1)), "counter": int(b.get("ask", 0)), "message": message}


## Place a bid. Returns {result, bid, counter, message} where result is
## "error", "accepted" (now at personal terms), "counter", "think" (reply after
## today's games) or "refused".
static func bid(career: CareerState, pid: int, fee: int) -> Dictionary:
	var why := cant_bid(career, pid)
	if why == "" and fee <= 0:
		why = "ENTER A FEE"
	var user := career.club(career.user_club)
	if why == "" and fee > budget(career, user):
		why = "THAT'S MORE THAN YOUR BUDGET (%s)" % Fmt.money(budget(career, user))
	if why != "":
		return {"result": "error", "bid": -1, "counter": 0, "message": why}
	var p := career.player(pid)
	var seller := career.club(p.club_id)
	var b := {"id": int(career.transfers["next"]), "pid": pid, "fee": fee, "ask": 0, "status": "pending",
		"day": career.date, "exp": career.date + OFFER_DAYS, "wage": 0, "note": "", "round": 0, "last": fee, "from": seller.id}
	career.transfers["next"] = int(career.transfers["next"]) + 1
	career.transfers["bids"].push_front(b)
	var nfs := not_for_sale(career, p, user)
	if nfs != "":
		_fail(career, b, nfs)
		return _reply("refused", b, nfs)
	var ask := asking_price(career, p)
	if fee >= ask:
		b["fee"] = ask
		return _terms_reply(career, b)
	var thinks := fee < ask * THINK_SHARE or (_is_best(career, p) and not is_listed(career, pid))
	if thinks and deadline_day(career):
		# No time to sleep on it: they answer now.
		_answer(career, b)
		match b["status"]:
			"terms":
				return _reply("accepted", b, "DEADLINE DAY: %s ACCEPT - FEE AGREED AT %s. HE WANTS %s A WEEK" % [seller.name.to_upper(), Fmt.money(int(b["fee"])), Fmt.money(int(b["wage"]))])
			"countered":
				return _reply("counter", b, "DEADLINE DAY: %s WANT %s" % [seller.name.to_upper(), Fmt.money(int(b["ask"]))])
		return _reply("refused", b, b["note"])
	if thinks:
		return _reply("think", b, "%s WILL THINK ABOUT IT - YOU'LL HAVE AN ANSWER AFTER TODAY'S GAMES" % seller.name.to_upper())
	b["status"] = "countered"
	b["round"] = 1
	b["ask"] = maxi(floor_price(career, p), nice_fee(ask - FIRST_GIVE * (ask - fee)))
	return _reply("counter", b, "%s WANT %s" % [seller.name.to_upper(), Fmt.money(int(b["ask"]))])


## Raise your offer during talks.
static func negotiate(career: CareerState, bid_id: int, fee: int) -> Dictionary:
	var b := find(career.transfers["bids"], bid_id)
	if b.is_empty() or b["status"] != "countered":
		return {"result": "error", "bid": bid_id, "counter": 0, "message": "NO TALKS IN PROGRESS"}
	var p := career.player(int(b["pid"]))
	var seller := career.club(p.club_id)
	if fee > budget(career, career.club(career.user_club)):
		return _reply("error", b, "THAT'S MORE THAN YOUR BUDGET")
	if fee < int(b["last"]):
		_fail(career, b, "YOU OFFERED LESS - THEY WALKED AWAY")
		return _reply("refused", b, "%s HAVE ENDED TALKS: YOU OFFERED LESS THAN BEFORE" % seller.name.to_upper())
	b["last"] = fee
	if fee >= int(b["ask"]):
		b["fee"] = b["ask"]
		return _terms_reply(career, b)
	if int(b["round"]) >= MAX_ROUNDS:
		return _reply("counter", b, "%s'S FINAL OFFER: %s" % [seller.name.to_upper(), Fmt.money(int(b["ask"]))])
	var c := int(b["ask"])
	b["ask"] = maxi(floor_price(career, p), nice_fee(c - GIVE * (c - fee)))
	b["round"] = int(b["round"]) + 1
	var final := " - FINAL OFFER" if int(b["round"]) >= MAX_ROUNDS else ""
	return _reply("counter", b, "%s COME DOWN TO %s%s" % [seller.name.to_upper(), Fmt.money(int(b["ask"])), final])


static func _terms_reply(career: CareerState, b: Dictionary) -> Dictionary:
	_to_terms(career, b)
	if b["status"] == "failed":
		return _reply("refused", b, b["note"])
	return _reply("accepted", b, "FEE AGREED AT %s. HE WANTS %s A WEEK - CONFIRM THE TRANSFER" % [Fmt.money(int(b["fee"])), Fmt.money(int(b["wage"]))])


## The clubs have agreed a fee: will the player come, and for what wage?
static func _to_terms(career: CareerState, b: Dictionary) -> void:
	var p := career.player(int(b["pid"]))
	var user := career.club(career.user_club)
	if refuses(career, p, user):
		# Only if things changed since the bid (cant_bid says so up front).
		_fail(career, b, refusal(career, p, user))
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, int(b["id"]), "terms"])
	b["status"] = "terms"
	b["wage"] = wage_demand(career, p, user, rng)
	b["exp"] = career.date + OFFER_DAYS


## Overnight reply to a bid the club took time over.
static func _answer(career: CareerState, b: Dictionary) -> void:
	var p := career.player(int(b["pid"]))
	if p == null or p.club_id == career.user_club:
		b["status"] = "failed"
		b["note"] = "THE PLAYER HAS LEFT"
		return
	var seller := career.club(p.club_id)
	var ask := asking_price(career, p)
	var fee := int(b["fee"])
	b["ask"] = ask
	if fee >= ask:
		_to_terms(career, b)
		career.add_news("%s ACCEPT YOUR BID FOR %s" % [seller.name, p.display_name()] if b["status"] == "terms" else b["note"])
	elif fee >= ask * THINK_SHARE or (seller.balance < 0 and fee >= ask * 0.6):
		b["status"] = "countered"
		b["round"] = 1
		b["ask"] = maxi(floor_price(career, p), nice_fee(ask - FIRST_GIVE * (ask - fee)))
		b["exp"] = career.date + OFFER_DAYS
		career.add_news("%s WANT %s FOR %s" % [seller.name, Fmt.money(int(b["ask"])), p.display_name()])
	else:
		_fail(career, b, "%s REJECTED YOUR %s BID FOR %s" % [seller.name, Fmt.money(fee), p.display_name()])
		career.add_news(b["note"])


## Pay the club's latest counter.
static func accept_counter(career: CareerState, bid_id: int) -> String:
	var b := find(career.transfers["bids"], bid_id)
	if b.is_empty() or b["status"] != "countered":
		return "NO SUCH OFFER"
	if _moved(career, b):
		_fail(career, b, "HE JOINED ANOTHER CLUB")
		return "TOO LATE - HE'S JOINED ANOTHER CLUB"
	if int(b["ask"]) > budget(career, career.club(career.user_club)):
		return "THAT'S MORE THAN YOUR BUDGET"
	b["fee"] = b["ask"]
	_to_terms(career, b)
	return "" if b["status"] == "terms" else b["note"]


## Sleep on their counter: it stands for STALL_DAYS (never longer than it
## already had), then lapses like any expired offer. Returns the reply.
static func stall(career: CareerState, bid_id: int) -> String:
	var b := find(career.transfers["bids"], bid_id)
	if b.is_empty() or b["status"] != "countered":
		return "NO TALKS IN PROGRESS"
	b["exp"] = mini(int(b["exp"]), career.date + STALL_DAYS)
	var seller := career.club(career.player(int(b["pid"])).club_id)
	if deadline_day(career):
		return "%s WILL WAIT UNTIL THE WINDOW SHUTS TONIGHT" % seller.name.to_upper()
	return "%s WILL HOLD %s FOR %s" % [seller.name.to_upper(), Fmt.money(int(b["ask"])), days_left_text(career, b)]


## The player has left the club the bid was made to (sold while you thought
## about it). Older saves' bids have no "from": never.
static func _moved(career: CareerState, b: Dictionary) -> bool:
	var p := career.player(int(b["pid"]))
	return p == null or (b.has("from") and p.club_id != str(b["from"]))


## "LAST DAY", "1 MORE DAY" or "N MORE DAYS" until a bid or offer lapses.
static func days_left_text(career: CareerState, b: Dictionary) -> String:
	var n := int(b["exp"]) - career.date
	if n <= 0:
		return "LAST DAY"
	return "1 MORE DAY" if n == 1 else "%d MORE DAYS" % n


static func walk_away(career: CareerState, bid_id: int) -> void:
	var b := find(career.transfers["bids"], bid_id)
	if not b.is_empty() and b["status"] in ["countered", "terms", "pending"]:
		_fail(career, b, "YOU WALKED AWAY")


## Agree the player's wage: the deal goes through now.
## `top_up`: the manager agreed to fund wages beyond the room from the budget.
static func accept_terms(career: CareerState, bid_id: int, top_up: bool = false) -> String:
	var b := find(career.transfers["bids"], bid_id)
	if b.is_empty() or b["status"] != "terms":
		return "NO SUCH DEAL"
	if not window_open(career):
		return "THE TRANSFER WINDOW IS CLOSED"
	if _moved(career, b):
		_fail(career, b, "HE JOINED ANOTHER CLUB")
		return "TOO LATE - HE'S JOINED ANOTHER CLUB"
	var user := career.club(career.user_club)
	var p := career.player(int(b["pid"]))
	var fee := int(b["fee"])
	var wage := int(b["wage"])
	if fee > budget(career, user):
		return "THAT'S MORE THAN YOUR BUDGET"
	var extra := top_up_needed(career, user, fee, wage)
	if extra < 0 or (extra > 0 and not top_up):
		var room := wage_room(career, user, fee)
		if extra > 0:
			return "OVER YOUR WAGE ROOM (%s) - TOP IT UP FROM THE BUDGET TO SIGN HIM" % Fmt.money(room)
		return "THE BOARD WON'T SANCTION %s A WEEK (ROOM %s)" % [Fmt.money(wage), Fmt.money(room)]
	if career.club_players(user.id).size() >= MAX_SQUAD:
		return "YOUR SQUAD IS FULL (%d)" % MAX_SQUAD
	b["status"] = "done"
	complete(career, p, user, fee, wage)
	if extra > 0:
		career.add_news("THE BOARD LETS %s A WEEK MORE IN WAGES COME OUT OF THE TRANSFER BUDGET" % Fmt.money(extra))
	return ""


# --- the user selling ---------------------------------------------------------------

static func toggle_shortlist(career: CareerState, pid: int) -> void:
	var l: Array = career.transfers["shortlist"]
	if l.has(pid):
		l.erase(pid)
	else:
		l.append(pid)


static func accept_offer(career: CareerState, offer_id: int) -> String:
	var o := find(career.transfers["offers"], offer_id)
	if o.is_empty() or o["status"] != "open":
		return "NO SUCH OFFER"
	if not window_open(career):
		return "THE TRANSFER WINDOW IS CLOSED"
	var p := career.player(int(o["pid"]))
	if p == null or p.club_id != career.user_club:
		o["status"] = "failed"
		return "HE'S NO LONGER YOUR PLAYER"
	if not p.loan_from.is_empty():
		o["status"] = "failed"
		return "HE'S ONLY HERE ON LOAN"
	if career.club_players(career.user_club).size() <= MIN_SQUAD:
		return "YOU CAN'T GO BELOW %d PLAYERS" % MIN_SQUAD
	var buyer := career.club(o["club"])
	var wage := sale_wage(career, o, p, buyer)
	# They may have spent the money elsewhere since they bid.
	if int(o["fee"]) > budget(career, buyer) or wage > wage_room(career, buyer, int(o["fee"])):
		o["status"] = "failed"
		o["note"] = "THEY CAN NO LONGER AFFORD IT"
		return "%s CAN NO LONGER AFFORD %s - THE DEAL IS OFF" % [buyer.name.to_upper(), p.display_name()]
	o["status"] = "done"
	complete(career, p, buyer, int(o["fee"]), wage)
	return ""


## What a CPU buyer pays your player (the same figure when the bid is made
## and when the sale is confirmed).
static func sale_wage(career: CareerState, o: Dictionary, p: Player, buyer: Club) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, int(o["id"]), "sale"])
	return wage_demand(career, p, buyer, rng)


## Keep a club waiting on its bid for your player: it stands for STALL_DAYS
## (never longer than it already had), then they withdraw. Returns the reply.
static func stall_offer(career: CareerState, offer_id: int) -> String:
	var o := find(career.transfers["offers"], offer_id)
	if o.is_empty() or o["status"] != "open":
		return "NO SUCH OFFER"
	o["exp"] = mini(int(o["exp"]), career.date + STALL_DAYS)
	var buyer := career.club(o["club"])
	if deadline_day(career):
		return "%s WILL WAIT UNTIL THE WINDOW SHUTS TONIGHT" % buyer.name.to_upper()
	return "%s WILL WAIT %s FOR AN ANSWER" % [buyer.name.to_upper(), days_left_text(career, o)]


static func reject_offer(career: CareerState, offer_id: int) -> void:
	var o := find(career.transfers["offers"], offer_id)
	if not o.is_empty() and o["status"] == "open":
		o["status"] = "failed"
		o["note"] = "YOU REJECTED IT"


## Ask the bidding club for more. Answered at once: at or under their limit
## they agree (the offer is marked "agreed" and the manager confirms the sale
## with accept_offer); a little over and they meet you in the middle (their
## final offer); further over and they walk away. Returns {result, message}.
static func counter_offer(career: CareerState, offer_id: int, fee: int) -> Dictionary:
	var o := find(career.transfers["offers"], offer_id)
	if o.is_empty() or o["status"] != "open":
		return {"result": "error", "message": "NO SUCH OFFER"}
	if fee <= int(o["fee"]):
		return {"result": "error", "message": "ASK FOR MORE THAN THEY OFFERED"}
	var buyer := career.club(o["club"])
	var p := career.player(int(o["pid"]))
	var top := mini(int(o["max"]), budget(career, buyer))
	if top <= int(o["fee"]):
		# Spent since they bid: they can't go higher (but the bid stands).
		o["final"] = true
		return {"result": "counter", "message": "%s CAN'T GO ABOVE %s - THEIR FINAL OFFER" % [buyer.name.to_upper(), Fmt.money(int(o["fee"]))]}
	if fee <= top:
		# Price agreed; the sale waits for the manager to confirm it.
		o["fee"] = fee
		o["agreed"] = true
		return {"result": "accepted", "message": "%s AGREE TO PAY %s FOR %s - CONFIRM THE SALE" % [buyer.name.to_upper(), Fmt.money(fee), p.display_name()]}
	if fee <= top * 1.2 and not o.get("final", false):
		var was := int(o["fee"])
		# Up from their bid, never past their limit (top > was here).
		o["fee"] = clampi(nice_fee(was + (top - was) * 0.5 + (fee - top) * 0.25), was, top)
		o["final"] = true
		return {"result": "counter", "message": "%s GO UP TO %s - THEIR FINAL OFFER" % [buyer.name.to_upper(), Fmt.money(int(o["fee"]))]}
	o["status"] = "failed"
	o["note"] = "THEY WALKED AWAY"
	return {"result": "refused", "message": "%s WON'T PAY %s AND HAVE WALKED AWAY" % [buyer.name.to_upper(), Fmt.money(fee)]}


## Let a player go; costs SEVERANCE_WEEKS of his wage.
static func release(career: CareerState, pid: int) -> String:
	var p := career.player(pid)
	var user := career.club(career.user_club)
	if p == null or p.club_id != user.id:
		return "HE'S NOT YOUR PLAYER"
	if not p.loan_from.is_empty():
		return "HE'S ONLY HERE ON LOAN"
	if career.club_players(user.id).size() <= MIN_SQUAD:
		return "YOU CAN'T GO BELOW %d PLAYERS" % MIN_SQUAD
	Finance.add(user, "transfers", -p.wage * SEVERANCE_WEEKS)
	user.player_ids.erase(pid)
	for s in Selection.SIZE:
		if user.selection.slots[s] == pid:
			user.selection.slots[s] = -1
	career.drop_player(pid)
	unlist(career, pid)
	career.add_news("%s RELEASED (%s PAY-OFF)" % [p.display_name(), Fmt.money(p.wage * SEVERANCE_WEEKS)])
	LineupAI.fill_gaps(career, user)
	return ""


# --- moving a player ----------------------------------------------------------------

## Pay the fee and move the player.
static func complete(career: CareerState, p: Player, buyer: Club, fee: int, wage: int) -> void:
	var seller := career.club(p.club_id)
	Finance.add(buyer, "transfers", -fee)
	Finance.add(seller, "transfers", fee)
	seller.player_ids.erase(p.id)
	for s in Selection.SIZE:
		if seller.selection.slots[s] == p.id:
			seller.selection.slots[s] = -1
	var used := {}
	for pid in buyer.player_ids:
		used[career.players[pid].shirt] = true
	var no := p.shirt if not used.has(p.shirt) and p.shirt > 0 else 12
	while used.has(no):
		no += 1
	p.shirt = no
	buyer.player_ids.append(p.id)
	p.club_id = buyer.id
	p.youth = false
	p.wage = wage
	p.value = PlayerGenerator.value_for(p.rating, p.age, buyer)
	unlist(career, p.id)
	(career.transfers["shortlist"] as Array).erase(p.id)
	var deals: Array = career.transfers["deals"]
	deals.push_front({"d": career.date, "pid": p.id, "name": p.display_name(), "from": seller.id, "to": buyer.id, "fee": fee})
	if deals.size() > MAX_DEALS:
		deals.resize(MAX_DEALS)
	if buyer.id == career.user_club:
		career.add_news("%s SIGNS FROM %s FOR %s" % [p.display_name(), seller.name, Fmt.money(fee)])
		# His games for his old club this season aren't the manager's.
		ManagementRecord.mark_joined(career, p)
		if p.position == "GK":
			# A keeper of your own: the loan keeper goes home.
			SquadCover.end_loans(career, buyer, "GK")
	elif seller.id == career.user_club:
		career.add_news("%s SOLD TO %s FOR %s" % [p.display_name(), buyer.name, Fmt.money(fee)])
		LineupAI.fill_gaps(career, seller)


# --- the daily market -------------------------------------------------------------

## Called at the end of every matchday (before the date moves on).
static func after_day(career: CareerState) -> void:
	var open := window_open(career)
	var t := career.transfers
	for b in t["bids"]:
		match b["status"]:
			"pending":
				if open:
					_answer(career, b)
				else:
					_fail(career, b, "THE WINDOW CLOSED")
			"countered", "terms":
				var p := career.player(int(b["pid"]))
				if _moved(career, b):
					_fail(career, b, "HE JOINED ANOTHER CLUB")
					if p != null:
						career.add_news("%s HAS JOINED %s - YOUR DEAL IS OFF" % [p.display_name(), career.club(p.club_id).name])
				elif not open or career.date >= int(b["exp"]):
					_fail(career, b, "THE OFFER EXPIRED")
					career.add_news("THE DEAL FOR %s HAS FALLEN THROUGH" % p.display_name())
	for o in t["offers"]:
		if o["status"] == "open" and (not open or career.date >= int(o["exp"])):
			o["status"] = "failed"
			o["note"] = "EXPIRED"
	_trim(t)
	if not open:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([career.seed, career.date, "market"])
	open_window(career, rng)
	if not deadline_day(career):
		# (Offers made tonight could never be answered.)
		_generate_offers(career, rng)
	ai_market(career, rng)


## Keep only live items and the most recent finished ones.
static func _trim(t: Dictionary) -> void:
	for k in ["bids", "offers"]:
		var keep := []
		var done := 0
		for b in t[k]:
			if b["status"] in ["done", "failed"]:
				done += 1
				if done > 20:
					continue
			keep.append(b)
		t[k] = keep


## CPU clubs bid for the user's players (listed players attract bids near their price).
static func _generate_offers(career: CareerState, rng: RandomNumberGenerator) -> void:
	if not Jobs.managing(career):
		return
	var user := career.club(career.user_club)
	var squad := career.club_players(user.id)
	if squad.size() <= MIN_SQUAD:
		return
	var avg := 0.0
	for p in squad:
		avg += p.rating
	avg /= squad.size()
	var buyers := []
	for c in career.clubs.values():
		if c.id != user.id and Finance.in_game(c) and c.reputation >= user.reputation - 5 and c.reputation <= user.reputation + 25:
			buyers.append(c)
	if buyers.is_empty():
		return
	var made := 0
	for p in squad:
		if made >= 2:
			break
		# (A youth call-up is skipped, not the end: it used to `break`, and
		# everyone after him in the squad - often later signings - got no bids.)
		if p.youth or not p.loan_from.is_empty() or not find_offer_for(career, p.id).is_empty():
			continue
		var listed := is_listed(career, p.id)
		var chance := 0.012 + (0.15 if listed else 0.0) + (0.02 if p.rating >= avg + 0.3 else 0.0)
		if rng.randf() >= chance:
			continue
		var buyer: Club = buyers[rng.randi() % buyers.size()]
		var fee := nice_fee(list_price(career, p.id) * rng.randf_range(0.85, 1.05) if listed else p.value * rng.randf_range(0.75, 1.15))
		if fee > budget(career, buyer) or career.club_players(buyer.id).size() >= AI_MAX_SQUAD:
			continue
		var o := {"id": int(career.transfers["next"]), "pid": p.id, "club": buyer.id, "fee": fee, "status": "open",
			"exp": career.date + OFFER_DAYS, "max": nice_fee(fee * rng.randf_range(1.1, 1.35)), "note": ""}
		if sale_wage(career, o, p, buyer) > wage_room(career, buyer, fee):
			continue  # Couldn't pay him: no bid (as for the CPU market).
		career.transfers["next"] = int(career.transfers["next"]) + 1
		career.transfers["offers"].push_front(o)
		career.add_news("%s HAVE BID %s FOR %s" % [buyer.name, Fmt.money(fee), p.display_name()])
		made += 1


static func find_offer_for(career: CareerState, pid: int) -> Dictionary:
	for o in career.transfers["offers"]:
		if int(o["pid"]) == pid and o["status"] == "open":
			return o
	return {}


## CPU clubs strengthen their weakest position, from the transfer list first,
## from clubs no bigger than themselves.
static func ai_market(career: CareerState, rng: RandomNumberGenerator) -> void:
	var clubs: Array = career.clubs.values().filter(func(c): return c.id != career.user_club and Finance.in_game(c))
	var pids: Array = career.players.keys()
	if clubs.is_empty() or pids.is_empty():
		return
	var listed: Array = []
	for k in career.transfers["list"]:
		listed.append(int(k))
	var reported := []
	for _i in AI_ATTEMPTS_PER_DAY:
		var buyer: Club = clubs[rng.randi() % clubs.size()]
		if career.club_players(buyer.id).size() >= AI_MAX_SQUAD:
			continue
		var money := budget(career, buyer)
		if money <= 0:
			continue
		var weakest := _weakest_starter(career, buyer)
		if weakest == null:
			continue
		var lo := weakest.rating + 0.2
		var hi := PlayerGenerator.club_mean(buyer) + 0.7
		if lo > hi:
			continue
		var best: Player = null
		var best_fee := 0
		# The transfer list first, then a sample of everyone.
		var pool: Array = []
		for _j in mini(120, listed.size()):
			pool.append(listed[rng.randi() % listed.size()])
		for _j in AI_SAMPLE:
			pool.append(pids[rng.randi() % pids.size()])
		for pid in pool:
			var p: Player = career.players.get(pid)
			if p == null or p.position != weakest.position or p.rating < lo or p.rating > hi or p.youth:
				continue
			if p.club_id == buyer.id or p.club_id == career.user_club:
				continue
			var seller := career.club(p.club_id)
			var on_list := is_listed(career, p.id)
			if not in_market(seller) or (seller.reputation > buyer.reputation + 3 and not on_list):
				continue
			if career.club_players(seller.id).size() <= AI_MIN_SQUAD or not not_for_sale(career, p, buyer).is_empty():
				continue
			if refuses(career, p, buyer) or not active_bid(career, p.id).is_empty():
				continue
			var fee := asking_price(career, p)
			if fee > money:
				continue
			if best == null or p.rating > best.rating:
				best = p
				best_fee = fee
		if best == null:
			continue
		var wage := wage_demand(career, best, buyer, rng)
		if wage > wage_room(career, buyer, best_fee):
			# The user's board holds him to the wage room; CPU boards too, or
			# small clubs bought their way deep into the red.
			continue
		var from := career.club(best.club_id)
		complete(career, best, buyer, best_fee, wage)
		if from.country == career.club(career.user_club).country or best_fee >= 20000000:
			reported.append([best_fee, best, buyer, from])
	reported.sort_custom(func(a, b): return a[0] > b[0])
	for r in reported.slice(0, NEWS_PER_DAY):
		career.add_news("%s SIGN %s FROM %s FOR %s" % [r[2].name, r[1].display_name(), r[3].name, Fmt.money(r[0])], true)


static func _weakest_starter(career: CareerState, club: Club) -> Player:
	var worst: Player = null
	for i in Selection.XI:
		var pid: int = club.selection.slots[i]
		if pid < 0 or not career.players.has(pid):
			continue
		var p: Player = career.players[pid]
		if worst == null or p.rating < worst.rating:
			worst = p
	return worst

# --- fee controls (the transfer screens) ---------------------------------------------

## FEE filter steps, as multiples of the budget's size unit.
const FEE_STEPS := [1, 2, 5, 10, 15, 25, 50, 100, 250, 500]
## The lowest player value (PlayerGenerator.value_for): no filter level below it.
const MIN_FEE_LEVEL := 5000


## FEE filter levels for a budget: ANY (0), then 1, 2, 5, 10, 15, 25... of the
## budget's size unit while they're under it (and at least 5K), then the
## budget itself. 36K -> 5K 10K 15K 25K 36K; 36M -> 1M 2M 5M 10M 15M 25M 36M.
static func fee_levels(budget: int) -> Array:
	var out := [0]
	var unit := 1000
	while unit * 100 <= budget:
		unit *= 10
	for m in FEE_STEPS:
		if m * unit < budget and m * unit >= MIN_FEE_LEVEL:
			out.append(m * unit)
	if budget >= MIN_FEE_LEVEL:
		out.append(budget)
	return out


## "+1K", "-100K", "+1M".
static func step_label(step: int) -> String:
	var n := absi(step)
	var t := "%dM" % (n / 1000000) if n >= 1000000 else "%dK" % (n / 1000)
	return ("+" if step > 0 else "-") + t
