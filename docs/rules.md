# Code layout and core rules: selection, engine, discipline, fixtures, Scottish cups, play-offs, rollover, development, news

## Layout

| Folder | Contents |
|---|---|
| `autoload/` | `GameState` (career + matchday loop), `SaveManager` (JSON slots), `Router` (screen switching) |
| `core/model/` | `Player`, `Club`, `Selection`, `Fixture`, `Competition`, `CareerState`, `PlayerSeasonStats`. These are `RefCounted` classes with explicit `to_dict()`/`from_dict()` |
| `core/rules/` | Positions, position-fit penalties, formation layouts |
| `core/sim/` | `MatchEngine`, `QuickSim`, `RatingCalculator`, `MatchResultApplier`, `LineupAI`, `Injuries` |
| `core/comp/` | `RoundRobin` (balanced H/A), `SeasonScheduler`, `PremiershipSplit`, `LeagueTable` |
| `core/data/` | `World` (countries, leagues, clubs), `Nations` (name pools), the seeded player generator |
| `data/world/` | One JSON file per nation (listed in `index.json`) plus `names.json`. Edit these to fix any club, league or format |
| `ui/theme/` | Runtime bitmap pixel font, palette, drawing helpers, globe shader, Theme |
| `ui/widgets/` | Bevelled buttons, player rows / pitch tokens (tap slots), report rows, `Tap` (tells taps from scrolls in lists) |
| `ui/screens/` | Menu, club select, hub, squad, post-match, tables/leaderboards, fixtures |

### Key rules implemented
- **Selection**: slots 0–10 are the XI in formation-role order and 11–17 the bench, which the squad screen keeps in position order (GK first, best first within a position; the engine picks substitutes on merit, not by slot). Reserves are derived as "everyone else". Injured or suspended players can't enter the 18.
- **Position fit**: effective rating is `stars × fit(natural, role)`. Amber or red markers show out-of-position players.
- **Positions**: GK, RB, CB, LB, RM, CM, LM, AMC (the playmaker behind the strikers), RW, ST, LW. An AMC creates the most chances of any role, shoots more than a CM and defends less; a CM plays there at 0.85.
- **Formations** (14, `Formations.LIST`): 4-4-2, 4-3-3, 4-5-1, 5-3-2, 3-5-2, 5-4-1, 4-2-3-1, 3-4-3, and from SWOS 4-2-4 and 5-2-3, plus 4-1-2-1-2 (diamond), 4-1-4-1, 4-4-1-1 and 3-4-1-2. A holding midfielder is a CM placed deeper. The attacking shapes make for more open games (in testing, 4-2-4 sides' games averaged about 3.2 goals), so the top leagues average about 3.05 goals a game against 2.9 before they were added.
- **Engine**: attack, control and defence lines are built from role-weighted effective ratings, with a home boost of ×1.08. It runs minute by minute through stoppage time, with optional extra time and penalties via `opts.need_winner`/`opts.agg`, and AI substitutions (up to 5). Tuned to about 2.7 goals, 47% home wins, 26 shots, 11 corners, 23 fouls, 3.4 yellows and 0.19 reds per match.
- **Discipline**: a straight red is a 1–3 match ban and a second yellow is 1 match. Five league yellows is a 1-match ban; bookings that led to a red don't count toward it. Existing bans are served before new ones are added.
- **Injuries**: minor, moderate, severe and critical types with day ranges. They happen in matches and in training, and heal as calendar days pass.
- **Fixtures**: the Premiership plays a 33-round triple round robin (16 or 17 home games each). The split then produces 5 more rounds, oriented to bring every club as close as possible to 19H/19A. An exact 19/19 isn't always mathematically possible: each six-team group only has 15 home games to share out. The lower leagues are 4× round robin: 2H + 2A against every opponent, 18H/18A.
- **League Cup** (`core/comp/cups.gd`): last season's top five get byes to the last 16. The other 37 SPFL clubs plus 3 non-league invitees play 8 seeded groups of 5 in July, 2H/2A each. A win is 3 points; a drawn game goes straight to penalties (2 points to the winner, 1 to the loser). The 8 group winners and 3 best runners-up go through. Knockouts are single-leg with extra time and penalties, and the semi-finals and final are at Mount Florida.
- **Scottish Cup**: Division 4 plus 14 non-league clubs enter in Round 2 (Oct), Divisions 2 and 3 in Round 3 (Nov), and Division 1 in Round 4 (Jan). Then come Round 5, the quarter-finals, the semi-finals (Mount Florida) and the final in late May. Round 3 hands out 8 byes by draw so that Round 4 is a clean 32.
- **Cup dates** are Tuesdays, Sundays or after the league season ends, so they never clash with league fixtures. Each round is drawn as soon as the previous one finishes.
- **Fixture order** (`core/comp/fixture_optimizer.gd`): leagues are built from the canonical circle-method round robin S, laid out as S, mirror(S), S (Premiership) or S, mirror(S), S, mirror(S) (lower leagues), with S's rounds rotated by an odd offset of 3 or more. That guarantees no club ever plays 3 league games in a row at home or away, and the same two clubs are always a full round robin apart. The Premiership split picks, from the balanced options, the order with no 3-in-a-row runs across matchdays 32-38. Cup ties are separate: home/away comes from the draw, and semi-finals and finals are at Mount Florida (shown as "N").
- **Squads**: 25 players each, always with three goalkeepers. Every reserve is listed under the bench on the squad screen; just scroll down.
- **Team selection**: any player can be moved anywhere, but an injured or suspended player in the matchday 18 (XI or bench) blocks kick-off. PLAY MATCH takes you to the squad screen, where they're shown in red, until you move them to the reserves (or use AUTO PICK).
- **Knocks**: a player on a knock can play, at 93% effectiveness and about 3× the injury risk. Knocks come from shaking off a minor injury during a match, wear after 60+ minutes, or training, and clear after a few days. The squad screen shows them as an amber KNOCK tag and an icon on the pitch token.
- **Youth call-ups** (`core/sim/squad_cover.gd`): after every matchday, a club with fewer than 18 fit players or 2 fit keepers calls up 16–17-year-olds (marked YOUTH). They go back once the senior squad covers the numbers again, unless the manager has them in his matchday 18.
- **Emergency loan keeper**: if your club is ever left with no senior goalkeeper at all (sold, released), one joins on loan from a bigger club in your country.
  - He's rated a step or two (half to one star) below your squad's average, and you pay half his wage.
  - He's marked LOAN and can't be listed, sold or released.
  - He goes back as soon as you sign a keeper, and the news tells you both ways. CPU clubs call up youth keepers instead.
- **Play-offs** (`core/comp/playoffs.gd`): all SPFL play-off ladders plus the pyramid play-off. Every tie is two legs, with the better-placed club at home in the second leg, where a level aggregate goes to extra time and penalties. Each stage is drawn when its tables and earlier ties are final.
- **Season rollover** (`core/season_rollover.gd`): the SEASON REVIEW screen shows champions, cup and play-off winners, promotions, relegations and top scorers. START NEXT SEASON then moves clubs between divisions and takes next season's League Cup byes from the final Premiership top five. Players age a year and develop (below), retire from 34 onwards (certain by 37), and squads are topped back up to 25 with 17–19-year-olds. Your club's retirements and new youngsters appear in TEAM NEWS when the season starts; big names elsewhere (4+ stars, or your country's top flight) retiring appear in WORLD NEWS.
- **Wonderkids** (`PlayerGenerator.wonderkid`, `test_wonderkids`): each summer every club has a 10% chance of a 17–18-year-old who can walk into its first team. He's as good as the club's eleventh-best player or up to 0.3★ better (4.3 at most, and based on no more than 0.8★ above the club's usual level), with 1–2★ more to come (less the nearer the top he already is, but no squeeze above 4.3), so a small club's may be worth a fortune and a giant's may reach 5.0. In a 12-summer probe they made up about half the 4.5★+ players by the end and kept that number steady (about 155; without them it fell to 95), adding 0.04 to the world's average rating. He joins on top of a full squad, up to the 32 limit. Yours is picked out in gold in the summer popup; those at 4+ stars or in your country's top flight make WORLD NEWS, so you can try to buy them.
- **Potential and development**: every player has a hidden potential, a ceiling he can grow towards. It's never shown, as in SWOS, where you only ever saw the current rating.
  - **Rolled when a player is created:** about (25 − age) × 0.22 stars above his rating, give or take 0.55. A 17-year-old has about +1.8 on average, a 21-year-old +0.9. Players already near the top of the scale get less, anything above 4.3 is squeezed hard, and it's rounded down. Older saves get one rolled when they load.
  - **Up to 24:** each summer he closes a share of the gap to his potential (30% up to 20, 35% at 21–22, 50% at 23–24).
  - **Playing time matters:** 1,800+ minutes the season before makes him grow 30% faster; under 600 minutes, 35% slower.
  - **25–29:** he holds steady, catching up a little if he's still below his ceiling, and never more than 0.1 past it.
  - **30–32:** he fades a little each year; **33+:** he fades faster.
  - Tuned in a six-season probe so the world stays level: the average rating holds at about 2.45, about 150 players have 4.5-star potential at any time, and 95–110 are actually rated 4.5+. If your club drops out of the SPFL, the career ends.
- **Days without a match**: the hub lists what's on today. CONTINUE sims straight past days that only have games in competitions you're not in (a cup you're out of, a European competition you never entered, other countries), with the button counting the dates. It stops at the next day that matters:
  - Results in one of your competitions (shown on their own: YOUR RESULTS).
  - Your own match.
  - Something new to answer: a bid, counter-offer, personal terms or a job offer.
  - The end of the season.
  - You're still in a competition until it moves on to a round without you (waiting to enter, or for the next draw, counts), and in a league for the whole season.
  - Everything else is under TODAY'S GAMES and WORLD. Out of work, CONTINUE goes a day at a time and shows every game.
- **Music**: `audio/hero.mp3` plays on the menus at launch. It fades out when you press NEW CAREER or CONTINUE CAREER, or load a save (or ends on its own). Then `audio/theme.mp3` loops, or `audio/music.mp3` if there's no theme.mp3. Turn it on or off under SETTINGS (main menu or in game); the setting is saved.
- **Bottom bar**: the hub ends with SAVE | MENU | SETTINGS. SETTINGS has MUSIC and SCREEN LAYOUT. The hub's big button (GO TO MATCH / CONTINUE / SEASON REVIEW) sits just above the bar. The squad screen ends with BACK | PLAY MATCH.
- **News** on the hub switches between TEAM NEWS and WORLD NEWS. Each keeps its last 30 items.
  - **Team news**: your club's injuries, suspensions, bids, deals, draws and results.
  - **World news**: other clubs' transfers, managers sacked in your country, cup and European winners, play-off winners, and league champions. Cups and titles are followed for your country plus England, Spain, Germany, Italy and France (`World.NEWS_NATIONS`).
  - Items are tagged when they're written (`add_news(text, world)`).
- **Tables**: sorted by points, then goal difference, goals scored and head-to-head. After t5he split, the bottom six can never rank above 7th.
