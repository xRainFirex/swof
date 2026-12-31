# CLAUDE.md

## Project

"Unsensible Soccer" (in-game title Sensational World of Football, SWOF): a portrait-first, SWOS-styled football **management** game in
**Godot 4.7, GDScript only**. No arcade match: PLAY MATCH sims instantly and shows a retro report. 62 nations, ~1,400 clubs, ~35,000
generated players. Scotland has bespoke rules (split, SPFL play-offs, League Cup, Scottish Cup); every other nation runs on a generic
format from its `data/world/<CODE>.json`.

## Docs (`docs/`)

`docs/INDEX.md` lists every section and its file (2-28 KB each): `running.md`, `online.md`, `rules.md`, `world.md`, `players.md`,
`europe.md`, `club.md`, `roadmap.md`. **Find the section in the index (or grep `docs/`) and read only that file.**
When a change alters behaviour described there, update that file in the same style; new features get a section in the matching file
and a row or note in `roadmap.md`.

**Before implementing a requested fix, grep for it first** - the work may already be done. If it is, say so and change nothing.

## Running / verifying

- Godot: `& "C:\Program Files\Godot\Godot_console.exe" --headless --path . -s tests/run_tests.gd` (add `-- --only=<name>` to run one
  `test_<name>`). It ends `N checks, N failures` and exits 1 on failure; any runtime/engine error or `push_error` counts as a failure.
  Filter the output (`Select-Object -Last 40`); engine warnings are noisy.
- New behaviour gets a `test_<name>` in `tests/run_tests.gd` (`check(cond, msg)`, `section(name)`, `_new_career(seed)` helpers).
- Screenshot tour / layout previews: see `docs/running.md` (`--tour=`, `--shots=`, `--pc` / `--phone` / `--tablet`).
- Never kill every `Godot*` process; the user's editor may be one. Report what you actually ran.
- **Don't read or search `builds/`** (100+ MB exports) or `private/` (real-name data packs, kept out of the game via `.gdignore`).

## Architecture (big picture)

- **Autoloads:** `GameState` owns the `CareerState` and the matchday loop (`play_user_match` -> post-match -> `continue_after_match`,
  or `advance_day`); `match_opts()` sets each fixture's rules. `SaveManager` writes JSON slots (`SLOTS`); `Router.goto(name, params)`
  builds screens; `Music`.
- **Screens are built in code**, not `.tscn`: each extends `Screen` (`ui/screens/screen.gd`), builds in `_ready()` via `make_root()`,
  and is registered by name in `autoload/router.gd`. PC landscape layouts use `Screen.columns()` and check `Ui.pc`.
- **`core/model/`**: `RefCounted` classes with explicit `to_dict()` / `from_dict()` - a new field must be added to both.
- **Saves:** `CareerState.VERSION`; saves from an older version are **refused**, not migrated, so don't bump it unless the task asks.
  A new field with a default in `from_dict` needs no bump.
- **`core/sim/`** match engine and quick sim (tuned targets in `docs/rules.md` - re-check the stats tests after engine changes),
  **`core/comp/`** competitions and fixtures, **`core/`** transfers, finance, jobs, Europe, internationals, season rollover.
- **UI kit:** `ui/theme/` (`Pal` colours, runtime pixel font, `Ui` sizing incl. `Ui.h()`, `Retro` drawing) and `ui/widgets/`
  (`SwosButton`, `PlayerRow`, `Tap` to tell taps from scrolls). Use these rather than raw colours or stock Godot styling.
- Three layouts: tablet (360 wide), phone (270 wide), PC (640x360 landscape). Check a UI change in all that apply.
- **Online:** bug reports and cloud saves go through Cloudflare Workers in `cloudflare/`; never put a webhook URL or secret in the game.

## Conventions

- `##` doc comments explain the *why*; match the existing comment density.
- Edit source and doc files with the Edit/Write tools, not PowerShell `Get-Content`/`Set-Content` round trips (they can corrupt
  non-ASCII characters like `×` and `–` used throughout).
- When a task touches only certain files, follow the call sites rather than scanning the whole codebase.
