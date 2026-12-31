# Players, clubs and managers

## Players, clubs and managers
- **Easter egg:** a manager named JON HARE (SWOS's designer) starts with every player at his club rated 5.0, whatever the club (`CareerFactory.jon_hare`).
- **Ratings** are one global scale, 0.5 to 5.0 in 0.1 steps; stars show the nearest half and profiles show the number. A club's average follows its reputation: Liverpool / Madrid White about 4.5 in the first XI, Glasgow Green about 3.6, Edinburgh Maroon 3.0, League Two about 1.7. The match engine judges shooting accuracy and player ratings relative to the level of the match, so every division plays like football at its own level.
- **How much quality counts** (`MatchEngine.edge`, shared by the full engine and the quick sim): one side's edge comes from the star difference between the lines, `exp(EDGE_K × gap)` with the gap tapered (`EDGE_TAPER`). So a 0.5★ gap counts the same between top sides as between part-timers, and huge mismatches level off. Home advantage is a fixed ×1.08. The constants (K 0.55, taper 0.85) were tuned over two full seasons against real top-flight figures:

	| Top five leagues | Before (ratio) | Now | Real |
	|---|---|---|---|
	| Home / draw / away | 45 / 23 / 32% | 44 / 23 / 33% | 45 / 25 / 30% |
	| Goals a game | 2.8 | 2.9 | 2.75 |
	| Champions' points a game | 2.04 | 2.22 | 2.3 |
	| Bottom club's points a game | 0.64 | 0.54 | 0.6 |
	| Spread of points a game | 0.375 | 0.445 | 0.45 |
	| Top three at home to the bottom three | 74% | 79% | 75–80% |
	| Europe's best v the other continents' best (neutral, one-off) | 55–74% | 77–87% | about 75–80% |
- **South America and Asia** (`PlayerGenerator.club_mean`): their big clubs keep the reputation, crowds and money their standing gives, but their squads sit 0.2★ lower: in full from reputation 72, tapering to nothing at 60. Their best XIs are about 3.8★ (South America) and 3.65★ (Asia) against Europe's 4.55–4.6★, so Europe's champion wins about four Intercontinental Cup finals in five. This covers new squads, youth top-ups and the level the clubs' managers sign at, so new careers get it from the start. Older saves keep the squads they have; only players who join from now on follow it.
- **New career**: you set up your manager first (name, nationality, sex), then pick a country, league and club. The manager's name appears on the hub and the management record.
- **Player profiles** (`ui/screens/player_profile_screen.gd`): number, age, nationality (with flag), position, star rating, value and wage, and status. They also show this season's stats by competition and a career table: an invented pre-game record (EARLIER), one row per season played in the game, and LIFETIME totals. Seasons are archived into `Player.history` at every rollover. Open a profile from other clubs' squads, the top-scorer lists or match-report lineups. On your own squad screen, select a player and press PROFILE.
- **Nationalities** (`data/world/names.json`): first and last name pools for every UEFA nation plus the main footballing nations elsewhere, folded to plain ASCII for the pixel font. Players are mostly from the club's own country; the foreign share rises with the league's wealth (about 12% in small leagues up to about 60% in the English Division 1; 20% in Scotland).
- **Hard-coded players** (`data/world/fixed_players.json`): real players by club id, each with first and last name, position, star rating, age and nationality. Chad Gillespie (LB) and Matthew Galbraith (ST) are at Domagnano in San Marino: 18, Scottish, 1.5 stars.
  - Each one replaces the weakest generated player in his position and keeps that shirt number.
  - They are added to new careers and, on load, to older saves (never twice: anyone already in the game is skipped, wherever he plays now).
  - After that they age, develop and move like everyone else.
- **Away kits** (`core/data/kits.gd`): every club has a change kit. It comes from the world data where given (a club row's optional 9th and 10th entries: shirt and trim colours, e.g. Glasgow Blue white and red, Kilmarnock white). Otherwise it is white trimmed in the home colour, or the trim colour for clubs that play in white.
  - The home side always wears its home kit. The visitors change when their shirts are too alike (RGB distance under 0.3, or both very dark), and fall back to a third kit if the change kit clashes too.
  - Results and fixture rows, the hub's next match (with little shirts) and the match report (header, stats bars, line-ups, events) all show the kits worn on the day.
- **Other clubs**: a team page shows the ground, league (with flag) and position, form, squad value and full squad, with a link to that club's fixtures. Tapping a team in any league table also opens it.
- **Management record** (`core/management_record.gd`): the SWOS-style end-of-season page shows the following. The ◀ ▶ arrows browse earlier seasons.
  - Trophies.
  - Each competition's outcome (CHAMPIONS / WINNERS / RUNNERS-UP / round reached / league position).
  - The all-matches record.
  - The season's best for goals, assists, clean sheets and man of the match awards.
  - The longest runs of wins, draws and defeats, and your career total.
  - **ALL-TIME** lists the top 10 scorers, assist-makers, clean-sheet keepers, man of the match winners and appearance-makers across every season under this manager, plus the best runs and total trophies.
  - **TROPHY ROOM** (TROPHIES on a phone; `ManagementRecord.trophy_list`, `trophy_groups`) shows everything the manager has won, with every club and national team: a cabinet (gold cups for league titles, silver for cups, stars for play-offs), then each competition with the seasons and clubs, newest first. On PC the cabinet sits beside the list. It's built from the stored season records, so older careers fill it straight away.
	- Changing clubs mid-season keeps the trophies already won that season (`manager["rec_left"]`) and leaves out those the new club won before he came (`rec_start`). After a sacking, what the club goes on to win isn't his (`rec_end`).
  - Only club games under the manager count: national-team games are left out (`ManagementRecord.club_row`), and when he takes over a club, or signs a player, mid-season, the season so far is noted (`ManagementRecord.mark_joined`, `manager["rec_base"]`) and left out. Clean sheets count for goalkeepers only.
	- Each table shows appearances next to the stat.
	- Scorers and assists also show goals / assists per 90 minutes. Clean sheets and man of the match show a share per game; appearances show total minutes.
  - **CLUB | NATIONAL TEAM** tabs (once you've had a national job) switch to the national team's own record, with the same season pages and ALL-TIME tables. The national team's home has its own RECORD button, which opens on that tab.
	- Only the internationals you picked the team for count: the ones with a match report (`ManagementRecord.compute_national`). A season with two national jobs gets a page for each.
	- Competitions show the group place (qualifying or finals), the round reached or WINNERS; friendlies show how many were played.
	- Stored at each rollover in `history[]["nat_records"]`, from the match reports' lines (caps, goals, assists, keepers' clean sheets, man of the match, minutes).
	- Minutes are counted per player (stats key `mi`). Appearances from before that change (older saves) count as 75 minutes.
  - Every match (full engine or quick sim) names a man of the match, and players' profiles and stats count the awards.
