# The world: nations, leagues, background leagues, international football, data packs

## The world (`data/world/`, `core/data/world.gd`)
- **Nations**: all 54 UEFA members that run a league (Liechtenstein's clubs play in Switzerland), in 2025/26 UEFA ranking order. The data was written from memory: top divisions should be right, but lower tiers and smaller nations are worth checking.
- **Depth**:
  - England has 4 divisions.
  - Germany, Spain, Italy and France have 3 national tiers. Serie C has three groups and Spain's Primera Federacion two.
  - The nations ranked about 6–16 have 2 divisions and the rest their top flight.
  - Scotland keeps all 4 plus the Highland/Lowland non-league clubs.
- **League format** (per league in the country file):
  - `rounds` is the number of round robins (2 by default, 3 for most 12-club leagues, 4 for 10-club leagues).
  - `up` is the number of automatic promotion places.
  - `po` is the number of play-off places after them (semi-finals and final, or just a final for 2). `po_venue` makes the final a one-off, like the Wembley finals.
  - `down` is the number of relegation places.
  - Relegated clubs join whichever lower group is smallest.
  - Leagues with more rounds than Saturdays (England's 24-club divisions, Spain's Segunda) add Wednesday rounds.
- **Split leagues** (`core/comp/league_split.gd`): a league's `split` block gives its real format.
  - `groups` are the table bands after the base round robin; `rounds` is each band's round robins; `halve` halves points at the split, rounded up.
  - The bands never mix in the final table. Dates are reserved when the season is built.
  - The formats:

	| League | Format |
	|---|---|
	| Belgium | 30 + 1–6 / 7–12 / 13–16 ×2, halved |
	| Austria | 22 + 6/6 ×2, halved |
	| Denmark (both divisions), Slovakia, Wales | 22 + 6/6 ×2 |
	| Switzerland, Northern Ireland | 33 + 6/6 ×1 |
	| Czechia | 30 + 1–6 ×2 / 7–10 ×2 / 11–16 ×1 |
	| Greece | 26 + 1–4 ×2 / 5–8 ×2 / 9–14 ×1 |
	| Cyprus, Israel | 26 + 1–6 ×2 / 7–14 ×1 |
	| Romania | 30 + 1–6 ×2 / 7–16 ×1, halved |
	| Bulgaria | 30 + 1–4 ×2 / 5–8 ×2 / 9–16 ×1 |
	| Serbia | 30 + 1–8 / 9–16 ×1 |
	| Iceland, Finland | 22 + 6/6 ×1 |
	| Andorra | 18 + 5/5 ×2 |
	| Moldova | 14 + 4/4 ×2 |
	| Gibraltar | 18 + 5/5 ×1 |

  - These were written from memory, so they are worth checking.
  - Scotland keeps its own split with 19/19 home balancing.
- **Cups**: every nation has a knockout cup. The weakest clubs play a first round so that a power of two remain, and the final is at the national stadium. England also has the EFL Cup.
- **Simplifications**: everyone plays August–May (including Scandinavia and Ireland). Belgium's and Greece's post-split play-offs for European places are plain groups. Germany's and France's relegation play-offs are straight swaps.
- **Speed**: the user's match uses the full minute-by-minute engine. All other matches use `QuickSim`, which uses the same line strengths and shot/finishing formulas with sampled results, calibrated against the engine in a probe. These run in parallel on worker threads.
  - CPU sides keep their formation for four weeks and re-pick only when a selected player is unavailable (or every three weeks).
  - A full world season simulates in about 45 s on desktop.
  - **Memory:** with the whole world a new career is about 235 MB and grows to about 275 MB by the end of a season. A save adds about 120 MB while it's being copied, so the peak is about 400 MB, late in a season while autosaving (see Background leagues).
	- Player stats and history rows are plain lists in a fixed order (`PlayerSeasonStats.G` and so on), not dictionaries, which cost three times as much with 35,000 players.
	- Loading empties the parsed save as it rebuilds the career.
	- Switching saves releases the career being played first, so two are never held at once.
	- Nothing static keeps hold of a career: the transfer market's daily cache is keyed by the career's id. It used to hold the career itself, so a loaded-over career stayed in memory until the next day was played.
  - **Autosave** happens once a game week (`GameState.AUTOSAVE_DAYS`), not on every CONTINUE: each save copies the whole career first, which took most of a day's time. MENU, closing the app and the phone sending it to the background always save, so only a crash can lose anything, and then at most a week.
  - Saves are JSON compressed with Zstandard in 1 MB chunks (`SaveManager.MAGIC`), about 1.6–2 MB, with a small meta file for the menu. Godot's own compressed files use 4 KB blocks and came out about twice the size; saves in that format still load.
  - To stay small, a save leaves out fields at their default, stores history and season stats as plain lists, and skips computer clubs' squad lists and line-ups. The squads are rebuilt from the players on load, and computer teams re-pick before every match anyway.
  - **When it saves:**
	- After every matchday.
	- Straight after a decision between matchdays: accepting, rejecting or countering a transfer, bidding, listing or unlisting a player, taking or turning down a job.
	- On MENU, and when the window closes or the phone sends the app to the background.
  - **Long careers stay small** (`SeasonRollover.trim`, every summer and when a save loads): players who never played under you keep their last 3 seasons on their own, with older ones folded into EARLIER (totals unchanged). Club accounts keep 5 seasons (your clubs 10). Before this, a career grew about 2.5 MB of save text and 25 MB of memory a season and crashed phones around 2035; now it levels off after about four seasons (about 21 MB of save text, 5 MB on disk).
  - **Saves are written piece by piece** (`SaveManager._store_json`): never as one giant string, which needed 4 bytes a character in memory.
  - **How it saves:** `GameState.commit()` copies the career on the spot (about 0.6 s) and writes it on a worker thread (about 1 s), so the screen doesn't freeze. Loading, quitting and the next save wait for a write that's still going.
  - **The long jobs run behind a loading screen** (`LoadingScreen`, on a worker thread): building a new career, loading a save, and the summer (START NEXT SEASON). Each of these takes 3–6 s on a PC and longer on a phone, and Android offers to close an app that ignores input for five seconds. The screen keeps drawing throughout; the longest frame gap measured was 69 ms.
	- Each job saves on the thread too. `GameState.busy` keeps everything else, such as the save when the app is paused, off the career until it's handed back.
	- Loading another save first saves and releases the career in play. If the load fails, that career comes back and you return to the saves screen.
	- `GameState.load_game` and `start_next_season` still do the same work in one go, for the tests and the screenshot tour.
  - **Five save slots** (`SaveManager.SLOTS`). Each career lives in its own slot and autosaves there.
	- NEW CAREER asks which slot to use (straight in if there are no saves). Replacing a career asks twice.
	- LOAD CAREER lists the slots with club, manager, league and date. DELETE asks twice.
	- The in-game SAVE button saves to the career's slot, or to another one to keep a copy. That slot becomes its home from then on.
	- CONTINUE CAREER carries on with the career in memory (after MENU), otherwise the slot played last.
- **WORLD** (hub button, and the WORLD button on every competition screen), a region at a time (`World.REGIONS`):
  - **Top:** your country (and your national team, if you have one), then the regions: EUROPE, SOUTH AMERICA, NORTH & CENTRAL AMERICA, ASIA, AFRICA, OCEANIA and WORLD.
  - **A region:** its club competitions (Europe adds COUNTRY and CLUB COEFFICIENTS), its international competitions, then its nations. Europe lists them by UEFA rank with their coefficient; elsewhere they show national-team strength. Nations without a league in the game are listed under NATIONAL TEAMS ONLY.
  - **WORLD** holds the Intercontinental Cup, the international friendlies and the World Cup with its intercontinental play-off. Each zone's World Cup qualifying is in its own region.
  - **HOME:** the world-browsing screens (regions, nations, leagues, tables, teams, coefficients, national teams) have a HOME button next to BACK, to jump straight back to the hub however deep you are. Player profiles and fixture lists just have BACK, since they're always one step from where you opened them.
  - **Player profiles** have a slim ▲ / ▼ pair at the right end of the name header (and the Up / Down keys) to step through the team, wrapping round at the ends, with "N / of" beside the nationality. From SQUAD they follow its order (XI, bench, reserves); from CALL UPS, a TRANSFERS list (search, listed, shortlist), a club's team page or a national team page in the world view, the list as shown; from anywhere else, the player's club squad, keepers first through to strikers (`ids` param, else `PlayerProfileScreen._team`).
  - **A nation's page** shows its rank, coefficient and next season's European places, then NATIONAL TEAM, then its leagues, cups and play-offs.
  - **NATIONAL TEAM** shows any nation's squad, or its likely squad before one is named, and this season's matches. Tap a player for their profile.
  - **A league opens its table**; tap a team for its page, and BACK walks back up the same way.
  - **The coefficients screen** lists countries (this season so far, the five-season total, and the places it earns) and the top 100 clubs. Team pages show the club's coefficient and rank.
- **Other browsing**: NEW CAREER goes region → country → league → club. TODAY'S GAMES steps through Europe and each country with games that day. The season review lists your country's honours plus every nation's champions.
- **Old saves**: saves from before the world update can't be loaded. The menu says so.

### The rest of the world
A country file's `"conf"` (`CONMEBOL`, `CONCACAF`, `AFC`, …; `UEFA` if missing) says where it plays. Phase 1 adds the top divisions of Brazil (20 clubs), Argentina (30, one round robin), the USA (30, one round robin), Mexico (18), Japan (20), Saudi Arabia (18), South Korea (12, triple round robin) and Australia (12). Each has a national cup. Everyone shares the European calendar.
- **Outside Europe** they have no coefficient, no European places and no country money factor. The WORLD screen lists them in their own region.
- **Playable:** you can manage there, and the clubs and players are part of the transfer market everywhere.
- **No promotion or relegation in these eight**, because they have no second tiers. The background countries below have two divisions each.
- **Older saves get the new clubs when loaded** (`CareerFactory.add_missing_clubs`), with generated squads. Their leagues and cups start the next season.
- **Continental competitions** (`core/comp/continental.gd`) use their real formats, scaled to the nations in the game. All have generic names:
  - **South American Champions Cup** (the Libertadores): 3 each from Brazil and Argentina, 2 each from Uruguay and Colombia, 1 each from the other six (cup winners first). 4 groups of 4, home and away. The top two go to two-legged quarter-finals and semi-finals, then a one-off final at a neutral venue. Third place drops into the South American Cup.
  - **South American Cup** (the Sudamericana): the next clubs from the same ten nations. Same groups. Group winners go straight to the quarter-finals; runners-up play the Champions Cup's thirds in a two-legged knockout play-off.
  - **North American Champions Cup:** 5 each from the USA and Mexico, 1 each from Costa Rica, Honduras, Panama, Guatemala, Jamaica and Canada. A straight two-legged knockout from the round of 16, with a one-off final at the better-seeded club's ground.
  - **Asian Champions Cup** (the Champions League Elite): 3 each from Japan and Saudi Arabia, 2 each from Korea and Iran, 1 each from Australia, Qatar, the UAE, China, Uzbekistan and Thailand. A league stage of 8 games against 8 different opponents. The top 8 play a finals tournament of single matches in Jeddah in late April.
  - **African Champions Cup:** 2 each from Egypt, Morocco, Tunisia, Algeria and South Africa, 1 each from Nigeria, Ghana, Senegal, Ivory Coast, Cameroon and DR Congo. Groups and knockouts as in South America.
  - **Intercontinental Cup:** last season's winners in December, in one-off matches in Doha. Africa v Asia, the winner v North America, then South America, then the European champions in the final. The first season uses the real 2025 winners.
  - **Money and reputation:** prize money is at real levels, much less than Europe's. Results count toward club reputation like European ones, against each country's own entrants. There's no country standing outside Europe, as in real life.

### Background leagues (`core/background.gd`)
Every nation has two divisions and a cup: the 148 countries added last (all but Liechtenstein, whose clubs play in Switzerland) have 3,386 clubs with place-based names, sized from 8 + 8 (the smallest islands) to 16 + 16 clubs.

**Where the players are** (`Background.background_league`, decided league by league each season): your own country (every division) and Europe's top divisions, where nearly all national-team players and transfer targets play. Everything else runs in the background, the way SWOS kept the rest of the world: on disk, not in memory. That covers Europe's lower divisions, the other continents' leagues and the 148 new countries.
- **A background club has no players**: just a name and a strength from its reputation. Its matches are settled from the two sides' strength (Poisson goals, the engine's tapered star gap, fitted to the engine's win rates by quality gap: within 3 points). Tables, titles, promotion and relegation, cups and continental places all happen as usual.
- **Compact schedules:** a background league keeps its season as a packed list of numbers (round, date, home, away, score) instead of fixture objects. That's about 24 bytes a match instead of 1,800. `comp_fixtures` and `club_fixtures` hand out stand-in fixtures when asked, so tables and fixture lists read them as usual.
- **Players arrive when needed** (`Background.materialize`, seeded per club and season): when you open a club's page, when it enters a European or continental competition, when it's promoted into a full league, or when you take a job in its country. A job converts the whole country to real fixtures mid-season, keeping the results so far.
- **And leave again** (`Background.settle_clubs`, each summer): a club that drops into a background league loses its players, unless it's your club or in a European or continental cup. So relegated squads don't pile up season after season. If it comes back later it gets a fresh squad.
- **Out of the economy while in the background** (`Finance.in_game` is false): no books, transfers, job offers, squad cover or summer top-ups.
- **National teams:** every nation without a full top division (everyone outside Europe, and the nations without a league) has a home-based pool. Brazil's home pool is 3.4★, the USA's 3.0★ and Australia's 2.6★, alongside their players abroad.
- **Cost:** a new career is about 235 MB with 4,943 clubs (about 860 with players) and 25,400 players, built in about 5 s. It reaches about 275 MB by the end of a season. The late-season autosave peaks at about 400 MB, and saves are about 2.4 MB. Before the world leagues it was 250 MB with 1,549 clubs and 38,700 players, with a peak of about 440 MB. The player count stays steady from season to season.

### International football (`core/intl.gd`, NATIONAL TEAM on the hub)
All three stages are built: national teams, the calendar, friendlies and the job; qualifiers and continental championships; and the 48-team World Cup.
- **A national team for all 211 FIFA members:** Europe 55, Africa 54, Asia 46, North & Central America 35, Oceania 11, South America 10. They're kept apart from the club game (`career.nations`, ids `NAT_<code>`), so finances, transfers and the rest never see them; `career.club()` still finds them for matches. `data/world/names.json` holds each nation's name pool and, for nations without a league, its confederation, kit, flag, national stadium, talent and home-based level.
- **Home-based players** (`core/home_pools.gd`): every nation without a full top division in the game (everyone outside Europe, plus Liechtenstein) has a squad of 25 home-based players at its usual level. Iran's are about 3.5★, Fiji's 1.5★ and American Samoa's 0.5★.
  - Each pool is a club of its own (`<code>_LOC`, league `World.POOL`) that plays in nothing and has no money (`Finance.in_game` is false). Its players age, retire and are topped up each summer.
  - The national team picks from it as well as from the nation's players abroad.
  - The players are in the transfer market (`Transfers.in_market`): cheap, mostly modest, with the odd gem. Find them on a nation's WORLD page under HOME-BASED PLAYERS.
  - New careers have 38,700 players in all (3,700 home-based). Older saves get the new nations and pools when loaded.
- **Squads:** the best fit players of that nationality, wherever they play: 26 including 3 keepers. A nation needs 16 fit players and two keepers to play.
- **Strength:** 1–99 on a national scale, from the best XI's average rating (1.9★ = 1, 4.75★ = 99). The bottom is stretched so the minnows don't all share 1: from strength 10 (about 2.2★) down, 0.75★ is 1 and the rest rises evenly, so American Samoa is about 2, Samoa 5 and Fiji 9. Nothing above 10 changes. Every nation is rated when a career starts or loads, at each new season, and again when it names a squad.
- **Talent:** the better a generated player, the likelier they come from a strong football nation (`Nations.TALENT`). The elite are concentrated where they really come from, so national strengths look right: England and Spain at the top, Scotland mid-table, San Marino near the bottom. This applies to new careers.
- **Windows:** four a season (September, October, November, March), with Friday and Monday matches. The Saturday between has no league football; leagues fit their rounds around it. Three weeks before a window every nation names a squad and the matches are drawn: friendlies between nations of similar strength.
- **Rules:** international bans don't carry into club football. Injuries do, with team news if one of your club's players is hurt on international duty.
- **The job:** each summer, nations that suit your manager reputation may offer you their job (JOBS). You run it alongside your club, or on its own while you're out of work.
  - **National view:** NATIONAL TEAM on the home screen switches the whole home screen to your nation (`HubScreen.view`): its banner and strength, its fixtures, the squad's status, and its own buttons. CALL UPS replaces TRANSFERS, SQUAD sets the national side's tactics, COMPETITIONS opens its next tournament or qualifying group, and CLUB TEAM switches back. CONTINUE moves the one calendar on for both jobs.
	- The buttons sit exactly where their club counterparts do, on PC and phone: CALL UPS in TRANSFERS' place, CLUB TEAM in NATIONAL TEAM's, RESIGN in CLUB BUSINESS's (FINANCES on phones), and SQUAD, COMPETITIONS, JOBS, RECORD and the rest unmoved.
	- RESIGN leaves the job; it asks first ("SURE? PRESS AGAIN").
	- The club's fixture lists (the PC home screen and FIXTURES) show the national team's games too, in date order on a blue bar marked INTERNATIONAL (INTL on FIXTURES), with results from the national side's view.
  - **CALL UPS** (`ui/screens/callups_screen.gd`), the national team's transfer market:
	- SEARCH lists every player of your nationality, wherever he plays, filtered by position, rating, age and league.
	- SQUAD shows the players called up and the keeper count. AUTO PICK fills it with the best squad (once named, only the empty places).
	- STARRED is your scouting list.
	- Click a player for his profile: CALL UP / DROP and STAR are there, and his NATIONAL TEAM line says whether he's in your squad.
	- Team pages in the world view mark your country's players: yellow names with his flag, green when he's called up.
  - **Squads lock when named** (`Intl.lock`): from three weeks before a window, or before a tournament's finals, until that window's or tournament's last match. In that time only an injured or suspended player can be dropped, and a replacement can only fill a place that frees up. Outside those times you pick your next squad freely. At the naming, whatever you've picked is kept and any empty places are filled with the best fit players, keepers included (`Intl._complete`).
  - The old NATIONAL TEAM screen is now view-only for every nation, reached from the world view; for your own nation it has a CALL UPS button.
  - On match days, GO TO MATCH takes you to whichever side is playing.
- **Older saves** get the national teams when loaded. Windows already past aren't played.

#### Qualifiers and championships (`core/intl_comps.gd`, stage 2)
Finals are played in June after the club season, at the host's grounds (neutral venues). Knockouts need a winner. A June tournament belongs to the season before it (Euro 2028 is season 2027/28).
- **European Championship** (from 2028, every 4 years):
  - **Preliminary round:** if the UEFA nations don't split into groups of four, the weakest play two-legged ties in the previous season's March window.
  - **Qualifying:** groups of four, in the September–November windows.
  - **Who goes through:** group winners and the 7 best runners-up go straight to the finals. The other runners-up and the best thirds play single-match play-off paths in March (semi-final Friday, final Monday) for the last places.
  - **Finals:** 24 teams in 6 groups. The top two and the 4 best thirds go to the round of 16.
- **African Championship** (from 2027, every 2 years) and **Asian Cup** (from 2027, every 4 years): qualifying and 24-team finals as for the Euros. Africa sends 7 runners-up straight through, Asia 10.
- **Gold Cup** (North & Central America, from 2027, every 2 years): qualifying in groups of four (the winners and 6 best runners-up go straight through, then play-offs), and 16-team finals: 4 groups, quarter-finals on.
- **South American Championship** (from 2028, every 4 years): all ten South American nations plus two invited guests, with no qualifying. 12 teams in 3 groups; the top two and the 2 best thirds go to the quarter-finals.
- **Oceania Nations Cup** (from 2028, every 4 years): the best 8 of the 11, in 2 groups, then semi-finals and a final.
- **Every finals field is exact:** if play-offs can't fill every place, the best of the rest of the confederation make it up.
- **The job is on the line:** going out in the preliminary round, failing to qualify, losing a play-off, or going out at least two stages earlier than your strength suggests gets you sacked (manager reputation −4). Winning a tournament adds +6.
- **Where to see them:** the INTERNATIONAL section of each WORLD region, and international winners in the season review.
- **Play-off clashes:** play-off ties drawn after a window's friendlies (path finals, the intercontinental play-off) have those days kept free for the sides that might play them (`IntlComps.hold`), so no nation is booked twice.

#### The World Cup (stage 3)
48 teams, from 2030 and every 4 years after, with the real shares. Each confederation qualifies in the season of the finals (2029/30 for 2030). Hosts are top seeds and count in their confederation's places. 2030 is Spain, Portugal and Morocco, 2034 Saudi Arabia, and later editions rotate (`WC_HOSTS`, `HOST_ROTATION`).

| | Places | Qualifying |
|---|---|---|
| Europe | 16 (incl. hosts) | groups of four, Sep–Nov: the winners, then March play-off paths for the rest, as for the Euros (with a preliminary round the season before if the nations don't split into fours) |
| Africa | 9 (incl. hosts) + 1 to the play-off | nine groups of up to six, single round robin, Sep–Nov |
| Asia | 8 + 1 | eight groups of up to six |
| South America | 6 + 1 | two groups of five |
| North & Central America | 6 + 2 | six groups of up to six |
| Oceania | 1 + 1 | two groups |
| Intercontinental play-off | 2 | the six play-off sides in two paths of three, in March at the hosts' grounds: in each path the top seed waits while the other two play on the Friday, and the path final is on the Monday |

- **Qualifying groups:** up to 6 nations each (`ZONE_MAX`), so every zone is done by November. Places go to the group winners first, then the runners-up and so on, by points per game across the groups.
- **Play-off sides** already booked that March (another tournament's preliminary round) give way to the next best.
- **Building the finals:** each zone hands over its qualifiers as it finishes; the finals are drawn once all of them have (`career.intl["q"]`). If a zone ever has too few nations, the best of the rest make up the 48.
- **Finals:** June, at eight host grounds. 12 groups of four, with the top two and the 8 best thirds going to the round of 32. Then the round of 16, quarter-finals, semi-finals and the final on 29 June.
- **The job:** failing to qualify, losing the play-off or a poor finals costs a national manager the job, and winning it lifts their reputation, as for the other tournaments.

### Data packs (`core/data/packs.gd`, SETTINGS → DATA PACKS)
Players can install their own club names, kits, stadiums and competition names. A pack is a sparse JSON patch kept in `user://packs/`. It renames and recolours what's already there, and never changes league sizes, splits, play-offs or club strength:

```json
{
  "pack": "My Names",
  "clubs":   {"CEL": {"name": "...", "short": "...", "stadium": "...", "capacity": 60000, "kit1": "0a8a3e", "kit2": "ffffff", "away1": "...", "away2": "..."},
			  "ENG_LIV": {"name": "..."}},
  "leagues": {"PREM": {"name": "...", "short": "...", "po_venue": "..."}},
  "cups":    {"SC": {"name": "...", "short": "...", "venue": "..."}, "ENGFA": {"name": "..."}},
  "euro":    {"UCL": {"name": "...", "short": "...", "finals": [["Stadium", 70000]]}},
  "cont":    {"SACL": {"name": "...", "short": "...", "venues": [["Stadium", 60000]]}},
  "intl":    {"WC": {"name": "...", "short": "...", "venues": [["Stadium", 80000]]}}
}
```

- **Ids:** Scottish clubs use their abbreviation. Everyone else uses `<country>_<abbr>`, for example `ENG_LIV`. Scotland's cups are `LC` and `SC`. `cont` takes the other continents' club cups (`SACL`, `SAC`, `NACC`, `ASCC`, `CAFCL`, `ICC`), and `intl` takes the national-team tournaments (`EURO`, `COPA`, `AFCON`, `ASIA`, `GOLD`, `OFC`, `WC`; their qualifying and play-offs take the tournament's name). Every field is optional. Unknown ids and fields are ignored, and a pack can't change a competition's format.
- **The real names pack** (`private/real_names_2026.json`, not shipped with the game) covers every European club, the eight full leagues outside Europe, all 148 background countries' league and cup names, and the continental and international competitions. Background divisions are named strongest first, so the biggest real club lands on the strongest slot. About two-thirds of background clubs have real names (2,197 of 3,384). Where the real clubs weren't known for certain, mostly second divisions and the smallest nations, the slots keep their generated names. The test suite checks that every id in the pack still exists in the world.
- **IMPORT FILE** opens the system's file picker (Windows, Android) and installs the chosen file, with no storage permission needed. Android's picker shows every file type, because phones often don't recognise `.json`, and the import checks what was picked. **IMPORT FROM CLIPBOARD** checks the JSON and installs it. **COPY TEMPLATE** copies the full built-in data as a pack to start from. On PC, **OPEN FOLDER** opens `user://packs/`, so you can drop files in. Files load in name order, and later ones win.
- **When packs apply:** clubs take their names when a career starts, so an existing career is never renamed. Competitions are rebuilt each season and pick up pack names from the next season.
- **Tests** run with packs off (`Packs.enabled = false`).
