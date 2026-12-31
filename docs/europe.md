# European competitions

## European competitions (`core/comp/europe.gd`)
The Champions Cup, European Trophy and European Shield in the modern format. Find them at the top of WORLD, and their nights on TODAY'S GAMES.
- **The game starts in 2026/27, as it really is.**
  - Country coefficients are the real ones at the end of 2025/26 (21/22 to 25/26, from [kassiesa](https://kassiesa.net/uefa/data/method5/crank2026.html)).
  - The first season's entry is the real 2026/27 entry: the 2025 ranking, the real 2025/26 final tables and cup winners where the clubs are in the game, and the holders (PSG, Aston Villa, Crystal Palace). The data is `SEASON_ONE` and `COEFF_2026` in `europe.gd`.
  - So Glasgow Green go into the Champions Cup play-off, Edinburgh Maroon into its league path Q2, Glasgow Blue into European Trophy Q3, and Motherwell and Edinburgh Green into European Shield Q2.
  - The top flights of Scotland, England, Spain, Germany, Italy and France are the real 2026/27 ones (2025/26's promotions and relegations, from Wikipedia). Other leagues are still the data's own.
- **Places** (the real 2024–27 access list; tables `DIRECT` and `QUAL` in `europe.gd`):
  - **One-year lag, as UEFA does it:** the ranking at the end of the season before the one just finished decides the places. The end-of-25/26 ranking sets the 2027/28 places.
  - Ranks count only nations that can enter (Russia is suspended, Liechtenstein has no league). Further down the list they run one or two below UEFA's own numbers.
  - **Champions Cup league phase:**
	- Ranks 1–4: four clubs. Rank 5: three. Rank 6: two. Ranks 7–10: the champions.
	- The UCL and UEL holders.
	- Two European Performance Spots, for the two nations with the best season just gone.
	- 5 champions-path and 2 league-path qualifiers.
  - **European Trophy league phase:** cup winners of ranks 1–7, the 5th-placed club of ranks 1–5, and the UECL holders.
  - **European Shield:** everyone qualifies, from the play-off (6th of ranks 1–5, or England's EFL Cup winners) down to Q1.
  - Holders who already qualified for that competition or better through their league don't take a second place.
  - A cup winner who has already qualified hands the place to the highest league finisher who hasn't. A league place taken by someone better placed passes down the table.
  - Each nation's WORLD page lists what the champions, 2nd, 3rd and so on, and the cup winners, get next season.
- **Qualifying** (July–August): two-legged Q1, Q2, Q3 and play-off rounds.
  - **Champions Cup:**
	- Champions path: champions of ranks 11–14 enter at the play-off, 15–24 at Q2 and 25–53 at Q1. It produces 5 places.
	- League path: runners-up of ranks 10–15 enter at Q2; the 4th of rank 5, the 3rd of rank 6 and the runners-up of ranks 7–9 at Q3. It produces 2 places.
  - **European Trophy and Shield:** a main path each.
  - If a league phase comes out short (after a bye, or a holder who had already qualified), the best club that dropped out of it steps up. If it comes out long, the weakest qualifier drops to the next competition down.
  - **Knocked-out clubs drop down, as in real life:**

	| Losers of | Go to |
	|---|---|
	| Champions Cup champions-path Q1 | European Shield Q2 |
	| Champions Cup Q2 (both paths) | European Trophy Q3 |
	| Champions Cup champions-path Q3 | European Trophy play-off |
	| Champions Cup play-offs and league-path Q3 | European Trophy league phase |
	| European Trophy Q1, Q2, Q3 | European Shield Q2, Q3, play-off |
	| European Trophy play-off | European Shield league phase |

  - Each round is drawn once every round feeding it has finished, seeded by club coefficient with no same-country ties where possible.
  - The Champions Cup champions path needs byes: the strongest club in an odd-sized pool gets one.
  - The competition screen shows every round with its path and where its losers go.
- **League phase** (September–January): 36 clubs in four pots by club coefficient. Each club plays 8 different opponents, two from each pot, one at home and one away. There are no compatriots and at most two from any one country.
  - The draw is built pot by pot, then split into 8 matchdays with an edge-colouring search. 450 random draws in testing all scheduled.
  - 1st–8th reach the round of 16, 9th–24th a two-legged knockout play-off, and 25th–36th are out.
- **Knockouts**: R16, quarter-finals and semi-finals over two legs, then a one-off final at a neutral venue that rotates each season (San Blas Stadium hosts the 2027 Champions Cup final).
- **Dates**: the Champions Cup plays Tuesdays; the European Trophy and Shield play Thursdays. Domestic games that land on a club's European night are moved to the next free day. Scotland's European entrants get the League Cup group-stage byes, as in real life.
- **Money** (booked as EUROPEAN PRIZE MONEY):
  - £250K for every qualifying round played.
  - A league-phase place: £16M in the Champions Cup, £3.9M in the European Trophy, £2.7M in the European Shield. It is paid when the league phase is drawn, and the news says how much.
  - Win and draw bonuses in the league phase, money for every knockout round, and a winner's bonus.
- **Coefficients** (UEFA's method, WORLD → COUNTRY / CLUB COEFFICIENTS):
  - Clubs earn 2 points a win and 1 a draw, half in qualifying.
  - Bonuses:
	- Reaching a league phase: UCL 6, UEL 3, UECL 2.
	- League-phase position: UCL 6 for 1st, down to 0.25 for 24th. UEL gets half that, UECL a quarter.
	- Each knockout round from the round of 16: UCL 1.5, UEL 1, UECL 0.5.
  - A country's season score is its clubs' points divided by the number of clubs it entered, and the last five seasons are added up.
  - A club's coefficient is its own five-season total or 20% of its country's, whichever is higher. It seeds the draws, and * marks clubs on that floor.
  - Each nation's page shows its five seasons, this season so far, and what it would total once the oldest season drops off.
  - Existing saves keep their old seeded coefficients; the new access list and scoring apply from their next season.
