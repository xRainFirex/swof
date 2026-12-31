# Jobs, transfers, club finances, standing, stadiums and tickets

## Jobs (`core/jobs.gd`, JOBS on the hub)
There are no managers at other clubs, as in SWOS, but clubs still change them and offer you the job.
- **Board confidence** (0–100, shown on JOBS as SECURE / UNDER PRESSURE / ON THE BRINK):
  - It moves after every match: a result beating or missing the expectation set by the two clubs' reputations. A cup exit to a lower-division side costs extra.
  - Once 8 league games are played, it drifts towards where your position says it should be. Your target is your club's reputation rank in the league.
  - Trophies add 20 and promotion resets it high.
- **The sack**:
  - Mid-season, after 10+ league games, when confidence falls below 15 and the side is 3+ places below target.
  - At the end of the season, for relegation when you were expected to stay up, or finishing 6+ places below target.
  - **Taking over mid-season** (`Jobs.record`): you're judged on your own games, not the last manager's. The game counts above include only yours, and your position is your place in a table of the games since you arrived (or the real one, if that's better). With fewer than 10 league games by the end of the season, you can't be sacked or marked down for where the club finished.
- **When sacked**: you are out of work. The career carries on, your old club plays on as a CPU side, and the hub says UNEMPLOYED. Squad and transfers are locked until you take a job; offers come often, and one is guaranteed within a few weeks.
- **Job offers**:
  - A CPU club well below its target may sack its manager: sometimes after a bad start, far more often at the end of the season. A new manager then gets 120 days before that club can sack again.
  - The job is offered to you if the club suits your **manager reputation**. It starts at your first club's level, rises with trophies, promotion and beating targets, and falls with relegation, missing targets and sackings.
  - **While you're in a job**, offers are rare and mostly come in the summer:
	- Only clubs at least as big as yours come for you. Clubs abroad only come from their top division, and less often.
	- During the season there are none in your first 4 months at a club, then at most one every 8 weeks. They're likelier when the board rates you.
	- In testing, that's 0–2 offers during a season and 1–3 in the summer.
  - Offers last 14 days (up to 3 at once), and the JOBS button flashes while one is waiting.
  - ACCEPT takes you straight to the new club, with a fresh board. JOBS also lists every club you've managed.

## Transfers (`core/transfers.gd`, TRANSFERS on the hub)
The TRANSFERS button flashes while a counter-offer, personal terms or a bid for one of your players is waiting for your answer. Inside, the BIDS and OFFERS tabs show the count and flash too (phones show the tabs in two rows of three).
- **Windows**: summer (from the end of the season to 31 August) and January. The hub shows how many days are left. Outside a window you can still search and shortlist.
- **Will he come?** A player judges a club by its *pull*: its *stature*, plus 4 if it won its league last season, plus 4 if it's in Europe this season (8 from a league phase), plus up to 6 for your manager reputation above the club's stature. Pull is at most 15 above stature.
  - **Stature** (`Transfers.stature`) is the club's reputation, but never less than the lowest reputation of the other clubs in its league. Reputation only moves 2 a season, so without this a club promoted twice still looked like a bottom-division side. Stature is also what decides "a smaller club" for not-for-sale.
  - Good players (half a star above the club's usual level) at a club more than 20 points above your pull refuse. Between 12 and 20 points above, they'll come for 6% more wages per point.
  - Players outside their club's best 11, and listed players, want games more than status: only half the gap counts (`Transfers.FRINGE_GAP`).
  - A refusal shows on the player's profile ("WON'T DROP DOWN TO ...") and MAKE BID is greyed out, so you find out before bidding, not after paying over the odds.
  - In a test Dumbarton career (before these changes) upgrades for the squad were mostly blocked by refusals, 70–150 targets each window.
- **Deadline day** (31 August / 31 January): the sim always stops on it, even with no match that day, and the hub and news flag it.
  - Clubs answer bids the same day instead of thinking overnight.
  - They ask 15% more for players who aren't on the transfer list.
  - No new bids come in for your players that night (nobody could answer them). Deals not confirmed by the end of the day fall through.
- **Buying** (live talks on the bid screen):
  - Profiles show other clubs' players' **asking price** ("ABOUT", since deadline day and talks move it). The bid screen shows it with your budget and starts the fee at 85% of it (`Transfers.opening_bid`), which gets an instant counter. It used to start at the player's value, which is under 70% of the asking price for every club's best player and most young starters. In a Scottish career that was 133 players, and each such bid got "we'll think about it", a rejection and a 30-day block.
  - Press MAKE BID on any player's profile and set the fee with the buttons: -1M -100K -10K -1K and +1K +10K +100K +1M, exactly as labelled (never below 1K). Most answers come straight back.
  - The SEARCH / LISTED **FEE** filter steps through levels scaled to your budget: 1, 2, 5, 10, 15, 25... of its size (36K budget: 5K 10K 15K 25K 36K; 36M: 1M ... 25M 36M), then ANY. Nothing below 5K, the lowest any player is worth.
  - At or above their asking price: **accepted**, and personal terms follow on the same screen.
  - Within 70% of it: an instant **counter** a quarter of the way down from their price.
  - **Haggling:** raise your offer and they come down another 35% of the gap, but never below 85% of their price (75% if they're in the red). The third counter is their final offer.
  - Pay their figure, keep talking, or walk away. Offering less than last time ends the talks.
  - **STALL** leaves their counter standing for two more days (`Transfers.STALL_DAYS`, never longer than it already had). The deal waits under TRANSFERS → BIDS with the days left, and then lapses like any expired offer. If the player is sold elsewhere in the meantime, the deal is off. Selling works the same way: STALL on the counter-offer screen keeps a club's bid for your player standing two more days at most (`Transfers.stall_offer`), and the offers list shows the days left.
  - Lowball bids, and bids for a club's best player, get **"we'll think about it"**: the answer comes after that day's games, usually a rejection.
  - The asking price is the player's value adjusted: about ×1.8 for their best player, ×1.4 for a regular starter, more for under-23s, less for over-31s, and less if the seller is in the red.
- **Transfer list** (the LISTED tab):
  - Players clubs want to sell, each at an asking price.
  - CPU clubs list their surplus when each window opens: squad players outside their best 18, older players on big wages, and a regular if the club is in the red.
  - **At your level:** clubs ranked near yours (reputation within `Transfers.NEAR_REP`, 12) also list one or two players from outside their XI who'd suit you: rated from 0.4★ under your squad's usual level to 0.6★ over it (`_list_for_user`). In testing that took the list from about 860 to 1,375 players, about 650 of them at your level.
  - SEARCH and LISTED have a button for each position (ALL, GK, RB, CB, LB, RM, CM, LM, AMC, RW, ST, LW). LEAGUE opens a picker (`CountryPicker`): type to search, or narrow by region, then click a country (Enter picks the only match; ALL LEAGUES clears it). It lists only countries whose clubs are in the market. CALL UPS uses the same picker, listing the leagues your nationals play in.
  - Listed players are never "not for sale", and a bid at the price is accepted on the spot.
  - CPU buyers look at the list first.
  - List your own players (with a price) from their profile.
- **Not for sale**: a club won't sell if it would be left with under 18 players or 2 keepers, or if the player is its best and your club's stature is smaller than its reputation.
- **Personal terms**: once the fee is agreed, the player names a weekly wage (at least 10% more than now, and at least the going rate at your club). Nothing happens until you press CONFIRM TRANSFER.
- **30-day block**: any failed bid stops you bidding for that player for 30 days. That covers a rejection, walking away, declining terms, the player refusing, or an offer expiring. The block shows on his profile.
- **Budget**: your bank balance minus 8 weeks of wages.
- **Wage room** (shown as WAGE ROOM; `Transfers.max_wage_bill` / `wage_room`): how much more a week the board lets the wage bill grow. It is worked out fresh whenever it's shown or used, from the bigger of:
  - 75% of the club's typical income, as a cap on the whole wage bill;
  - the current bill plus enough that 35% of the spare budget would pay a year of the extra. With £96M in the bank and £662K a week in wages, that's about £610K a week of room.
  - Spending on a fee uses the room up: personal terms are checked against the room left after the fee.
- **Topping up from the budget**: if a player's wage is over the room, you can still sign him while the budget left after the fee covers a year of the difference. The SIGN button shows how much a week comes out of the budget. Nothing is set aside; the extra simply comes out of the bank with the wages each week.
- **Selling**: listed players attract bids (often, and close to the price); unlisted players get the odd bid too. Offers appear under OFFERS; accept, reject, or counter.
  - Every sale needs confirming. ACCEPT turns into CONFIRM SALE. If a club agrees to your counter, the offer shows PRICE AGREED and waits for CONFIRM SALE (or CALL IT OFF).
  - Tap the player's name (in OFFERS or on the bid screen) for his profile; BACK returns to where you were.
  - After a bid, DONE and CANCEL return you to TRANSFERS with your search filters as you left them.
  - A counter is answered at once: at or under their hidden limit they pay.
  - A little over the limit, they go part-way as a final offer.
  - Further over, they walk away.
  - A club only bids if it could pay his wage (its wage room). If it has spent its money since bidding, it can't go any higher: its bid stands as a final offer, and it never goes lower. If it can no longer afford him at all, CONFIRM SALE calls the deal off (`Transfers.sale_wage`, `accept_offer`).
  - A youth call-up in your squad no longer stops bids for the players listed after him.
  - RELEASE lets a player go for 26 weeks' wages.
  - Squads range from 18 to 32 players.
- **AI market**: on every matchday in a window, CPU clubs strengthen their weakest starting position, from the transfer list first, then by buying from clubs no bigger than themselves, within budget and wage room (the same room your board gives you; without it, small CPU clubs bought their way into the red). That comes to about 350 deals a season. The biggest moves (and any in your country) make the news, and the DEALS tab lists them all.
- **Money**: fees and pay-offs go into the TRANSFERS line of the ledger, kept separate from operating profit. The FINANCES screen shows the net figure and your transfer budget.

## Club finances (`core/finance.gd`)
Every club (Scottish non-league excepted) has a bank balance and a season ledger by category. Each league's `fin` profile in `data/world` sets its ticket price, TV money (with `tv_spread` giving bigger clubs a bigger share), running costs, prize band, and wage, value, sponsorship and crowd factors.
- **Gate receipts**: attendance × ticket price for home games. Neutral-venue semi-finals and finals share 40% of the gate each. Crowds grow with reputation (about 60K Glasgow Green, 17K Edinburgh Maroon, 800 League Two) times the league's crowd factor, capped by capacity. Bigger visitors on a European or continental night draw far more (`Finance.euro_draw`: +5% per reputation point they're above you, compounding, up to ×20), so a giant all but fills a tiny club's ground. Boards don't count those extra fans when deciding whether to build.
- **Weekly**: player wages, staff and running costs (a fixed amount plus a share of the club's typical income), TV/league distributions and sponsorship. Sponsorship grows with reputation, twice as fast for the global superclubs (Glasgow Green about £250K a week, Brentford about £700K, Liverpool about £6M). These continue over the summer.
- **Season end**: league prize money by position, cup prize money by round reached (other nations' cups pay a share of the national title prize), and play-off winners' money.
- **Wages follow income:** every summer, before players are repriced, each club's pay level (yours included) moves toward the level that makes its wage bill 60% of its income. In leagues with high running costs the target is lower: never more than what's left after running costs and a 5% margin, and never below 30% of income. Income is averaged over this season and last, so one cup run doesn't swing it. Rises close 25% of the gap; cuts close only 10%, because contracts are sticky. A club in the red gives no rises and cuts 30% of the gap.
- **Wage room for signings** is 75% of the club's typical income, or of what it actually earned over the last two seasons (European money included) if that's more. A club whose pay rose after a European run still has room to sign players.
- **In the red:** CPU clubs list a regular for sale, and two more at a discount if they're more than 13 weeks' wages in the red. Your board warns you after 13 weeks in the red, gives a final warning at 26, and sacks you at 39 (FINANCES shows the count). The clock stops the moment the club is back in the black, and starts afresh at a new club. Clubs that earn more pay more, so surpluses don't pile up in the bank year after year. In a 10-season simulation the world's total bank levels off, where before it grew by about £6bn a season.
- **Wages** follow the global rating, times the league's wage factor, times a club-size factor (big clubs pay more for the same player), times the club's pay level, capped at £1M a week. However rich the club, pay stops at 1.7 times the going rate, which follows the league's transfer value factor (`PlayerGenerator.WAGE_OVER`, `top_wage_level`, `test_wage_ceiling`): reputation, country ranking and income all multiply, and 14 seasons of winning had put a £14M Rangers right back on £209K a week. Now he'd earn about £90K. The pay level stops there too, so it comes down as soon as income does. Under-21s earn 40% less and 21–23s 15% less. Typical top earners: Liverpool / Madrid White £450–500K, Brentford £150K, Glasgow Green about £50K, Glasgow Blue £30–40K, Scottish lower leagues part-time.
- **Opening balance**: twelve weeks of the club's typical income.
- **Opening pay** (`Finance.calibrate_wages`): a club whose generated wage bill is over its target (60% of typical income, less after running costs) starts on the pay level that meets it. Before this, Scottish Division 3 and 4 clubs started paying 85–100% of income in wages, lost money every week, and took about five summers of pay cuts to recover. In a test, two seasons in, six lower-league clubs were in the red and most had no transfer budget. Now none are, and Dumbarton's budget grows from about £130K to £500K. Clubs under their target are left alone.
- The FINANCES screen shows the balance, wage bill, this season's income and spending, top earners and previous seasons. The board warns you when the club goes into the red.
- In the first simulated season the biggest clubs make large surpluses, because their wages haven't caught up with their income yet. Within about five seasons wages reach roughly 60% of income and most clubs hover around break-even: a good season (a title, a European run) makes money and a bad one loses it.

## Club and country standing (`core/standing.gd`)
- **Country money:** each country's money follows its place in the European ranking. A country's standing is the starting coefficient of whichever country held its new rank when the career began. It's based on rank, not the raw coefficient, so the simulated seasons' overall drift can't inflate or starve everyone, and one nation rising pushes another down. The factor is (standing ÷ the country's own starting coefficient) raised to a power for each kind of money:
  - TV money: power 1.0
  - Sponsorship: power 0.5
  - Crowds: power 0.25
  - Wages: power 0.25

  Factors stay between ×0.5 and ×2.5. Every career starts at ×1.0. Each summer a country's standing closes 35% of the gap to its new rank's level, like TV deals renegotiated over a few years. The ranking itself comes from a five-season coefficient, so a real change takes 3–5 strong (or weak) seasons. Wages rise more slowly than income, so a rising nation's clubs are genuinely better off, and a falling nation's clubs are worse off.
- **Club reputation** moves every summer:
  - Each club gets a target: the reputation of the club that "should" finish where it did (the league's reputations ranked, best first). European points above the country's usual add a bonus.
  - The club closes 30% of the gap each summer, at least 1 point once the gap is 1 or more, and at most 2 points.
  - Finishing where your reputation predicts changes nothing. A shock title gains points and a shock collapse loses them.
  - **Breaking into Europe** (`Standing.QUALIFY_REP`): a club that qualifies for a European or continental competition, having not played in one this season, aims 2 higher, which is usually +1. Clubs that qualify every year don't get it again, or they'd creep up a point every summer all the way to the ceiling. Their finishing position keeps them where they are.
  - **Catching up** (`Standing.CATCH_UP_*`): a promoted club whose reputation is below the floor of its new league aims at least for that floor and closes half the gap, up to 4 a season. The floor is the lowest reputation among the clubs staying in that league or coming down into it. So does a club still 3 or more below its league's floor. Relegated clubs fall at the usual rate. Without this, winning the bottom division earned nothing (its champions are usually its biggest club already), and a club that went up three times kept a fourth-tier reputation for most of a decade. In a test, a Dumbarton side that kept winning went 21, 23, 27, 31, 35, 39, 43, 45 over seven summers (top flight from the third), and the world's average reputation barely moved (51.8 to 52.0).
  - Reputation drives sponsorship, crowds, the share of TV money, wage levels, youth quality, transfer pull and job offers.
- **Ceiling:** a club can't grow beyond its country's ceiling. The ceiling is the best reputation in that country at the start, plus 3, and it moves with the country's standing along the world's own reputation-vs-coefficient curve (fitted from the data). A Scottish club can't become a superclub unless it lifts Scotland up the rankings. When a country falls, its ceiling falls too.
- **A club's own lift:** a club that does clearly better in Europe than its own recent record (its previous four seasons' average, plus 2 points) raises its own ceiling by up to 4 a season, at most 15 in all. Any season that doesn't fades the lift by 1. A giant-killer from a tiny nation can then outgrow its country's ceiling while the run lasts.
- **Where you see it:** news at the rollover (your country rising or falling in the rankings, your club's standing growing or slipping). FINANCES has a CLUB AND COUNTRY STANDING block. Team pages show REP with last summer's change.

## Stadiums and tickets (`core/stadium.gd`)
The board runs the ground, not the manager. Every club's board, yours included, follows the same rules. You hear about it in the news and see it on FINANCES.
- **Ticket prices** are the league's price × the club's profile (about 3% per reputation point above or below the league average) × the country's price level × the board's own multiplier.
  - The board reviews the multiplier every summer: +8% if 80% of home games sold out, +4% at 50%, and −5% if grounds were under 70% full. It stays between ×0.6 and ×2.5.
  - Dearer tickets cost a few fans (crowd × (1 / multiplier)^0.3).
  - European nights cost more: Champions Cup ×1.8, European Trophy ×1.5, European Shield ×1.3.
- **Gates are logged** for every home game: sell-outs, fans turned away and the crowd.
- **Demand is judged relative to the career start.** The world starts in balance. The crowd model grows exponentially with reputation, so it says hundreds of thousands would watch a superclub. Instead, a club that started oversubscribed has its demand scaled down to its ground, and only growth from there, in proportion, counts. A club that wasn't full has to fill its ground first.
- **Building:** a board builds after two summers running of selling out 60% of home games, with average demand at least 10% above capacity. It builds for 60% of the extra demand, and doesn't start another project for 5 summers after one opens, unless the crowd is still at least 25% bigger than the ground (`Stadium.REST_WAIVE`).
  - **A stand**, if that's up to 40% more seats (at least 1,000 seats). It's built during the season with 10% of the seats closed until it opens in January.
  - **A new stadium**, if more is needed and it would end up bigger than the old ground plus the biggest stand. It's sized to the demand and opens two summers later. It can be at most 1.8× the old ground or 10,000 seats more, whichever is bigger (`Stadium.NEW_ADD`, so a small ground with a big crowd isn't stuck doubling every few years), and never over 100,000. 70% of the time it's on a new site and the old ground stays full until the move. Otherwise it's rebuilt in place, with 25% fewer seats in the meantime.
  - **Naming:** a new stadium gets a default name, such as "<Town> Park" or "New <old name>". You can rename your own club's new stadium on FINANCES until it opens.
- **Paying for it:** a stand costs 110 × the ticket price per seat; a new stadium costs 90 × per seat for the whole ground. Tying cost to ticket price makes payback about the same everywhere. It's the price before the board's own multiplier (`Stadium.build_price`), so a sold-out club's price rises don't push the cost of building out of reach.
  - The board pays cash if it still leaves 26 weeks of wages and running costs in the bank.
  - Otherwise it puts in whatever cash it has above that reserve and borrows the rest (8 years for a stand, 15 for a new stadium, 5% interest), if the weekly repayments stay within its appetite: a fixed share of weekly income, between 8% and 22%, set per club. A club already repaying a loan won't take another.
  - If a new stadium is out of reach that way, it builds the biggest new stadium it can fund, as long as that's still over 40% bigger than the old ground. Failing that, it builds the biggest stand it can fund instead (up to 40% more seats, and at least 10%, as building closes that much of the ground).
  - A Dumbarton that has climbed to reputation 60 in the Premiership draws about 25,000 fans to a 2,020-seat ground. Money is what holds it back: the ground grows by a stand or a new stadium most summers, to 10,000 seats after about 8 summers and 18,500 after 11 (`tests/_dum_ground_probe.gd -- --grow=60`).
  - Failing all that, it waits and tries again next summer. The news gives the cost of the smallest stand it would build.
  - Repayments show as LOAN REPAYMENTS in spending; cash builds show as STADIUM BUILDING beside transfers.
