# Future features, milestones and notes

## Future features
- **Transfers, next steps**: contracts (expiry, free agents, renewals), loans, release clauses, sell-on clauses and scouting fog.
- **Europe, next steps**: a European Shield champions path, UEFA's exact rebalancing when a holder has already qualified, real club coefficients, 2026/27 memberships for the remaining leagues, and Atert Bissen (Luxembourg's champions, missing from the data).
- **Finances, next steps**: ticket prices you set yourself, and board consequences for sustained losses.
- **Small clubs climbing (balancing note)**: after a tester's Dumbarton career, small clubs start on affordable wages (`Finance.calibrate_wages`), CPU signings respect the wage room, a club's transfer pull counts its league (`Transfers.stature`), fringe players step down more readily, and refusals show before a bid (`test_small_club_market`), and promoted clubs' reputation catches up with their new division (`Standing.CATCH_UP_*`, `test_promoted_rep`). Still open: the top Scottish clubs pile up tens of millions in the bank.
## Milestones
| Phase | Scope | Status |
|---|---|---|
| 1 | Project setup, pixel font, theme, router, menu, club select | done |
| 2 | Data model, 42 clubs, 840 generated players, tests | done |
| 3 | Squad screen: pitch, tap-to-swap, double-tap for the profile, formations, auto pick | done |
| 4 | Match engine, ratings, post-match report, applier, discipline and injuries, tables, hub, saves | done |
| 5 | Premiership split + balancing, 4× RR lower leagues, leaderboards | done (pulled forward) |
| 6 | League Cup (groups with shootout points, byes, knockouts), Scottish Cup (staggered entry) | done |
| 7 | Promotion/relegation play-offs (two-legged ties), season rollover, youth call-ups, knocks | done (finances still to do) |
| 8 | The world: 54 nations, global ratings, generic leagues / cups / play-offs, quick sim, compressed saves | done |
| 9 | Transfers: bids, counters, 30-day blocks, personal terms, windows, offers for your players, AI market | done |
| 10 | European competitions: access list, qualifying, 36-club league phases, knockouts, coefficients, prize money | done |
| 11 | Transitions, SFX, Android export preset, balancing | |

`GameState.match_opts()` is where each fixture's rules (draws allowed, group shootouts, extra time and penalties, aggregate, neutral venue) are chosen.

When you add an export preset, include `data/*.json` and `data/world/*.json` under the non-resource files filter.
