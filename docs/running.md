# Running, tests, screenshot tour, phone/tablet/PC modes, Windows build, Android build, iPhone test build

## Running

Open the folder in Godot 4.7 and press F5. On desktop the window is sized to the largest whole-number multiple of the 360×640 base resolution that fits the screen.

Headless tests (fixtures, tiebreaks, engine statistics, discipline, a full season with the split, save round-trip):

```
godot --headless --path . -s tests/run_tests.gd
godot --headless --path . -s tests/run_tests.gd -- --only=world_cup
```

`--only=name` runs a single `test_<name>`; `--only=a,b,c` runs several. For the whole suite, `powershell -ExecutionPolicy Bypass -File tests\run_parallel.ps1` splits it across processes and takes 2–3 minutes instead of 10. The run ends with `N checks, N failures` and exits 1 if anything failed.

Every error raised during the run counts as a failure, as well as failed checks. That covers runtime script errors (which abort the test they happen in, so they'd otherwise go unnoticed), engine errors such as a bad sort, and `push_error` from the game. Each is listed with the test it happened in and the script line. Warnings are listed but don't fail the run.

Screenshot tour. It clicks through every screen and writes PNGs. It uses a throwaway career and never touches your save. `--shots=<dir>` is a quicker set: the main screens of a career a few games in, without playing a season. Add `--pc`, `--phone` or `--tablet` to pick the layout:

```
godot --path . --resolution 360x640 -- --tour=C:/some/dir
godot --path . --resolution 1920x1080 -- --shots=C:/some/dir --pc
```

Store page images. `--store=<dir>` takes the itch.io and README screenshots (menu, home, squad, a home win's match report, world, league tables, transfers, a player, finances, Champions Cup) with data packs off, so only the built-in names show; it takes a minute or two, as it plays until there's a good win. They come out at the game's own size, so enlarge them by a whole number with nearest-neighbour. `godot --headless --path . -s tests/_cover.gd` redraws the cover, banner, background and download button. The finished images are in `itch/`, which Godot ignores.

## Phone, tablet and PC modes

`ui/theme/ui.gd` picks the presentation at startup:

- **Tablet**: 360-wide logical screen, the original layout.
- **Phone**: 270-wide logical screen. The same pixel art is drawn a third bigger (a 1080px-wide phone gets a clean 4x scale), rows and buttons are about a third taller (`Ui.h()`), and a few screens switch to compact layouts: tables drop F/A, leaderboards drop AVG, and fixtures and club select use short names.

- **PC** (Windows, Mac, Linux only; never on a phone or tablet): a 640×360 landscape screen, a clean 3x on a 1080p monitor, so the pixels are chunky like SWOS's 320×200. It runs fullscreen by default (SETTINGS → WINDOW, or F11 / Alt+Enter, for a window).
  - SWOS-style layouts:
	- **Hub** (the HOME screen): a header strip (manager | club | date), the club banner and form, then the whole season's fixture list in a scrolling list, opened at the next match (on a purple bar) with the last two results above it; click a result for its report. The news is on the right. Under it, a big CONTINUE / GO TO MATCH and a grid of chunky buttons (TRANSFERS, SQUAD in teal, COMPETITIONS, JOBS, CLUB BUSINESS, TODAY'S GAMES, VIEW WORLD, RECORD, SAVE, SETTINGS, EXIT). There's no FIXTURES button on PC: the list replaces it (team pages still open any club's fixtures).
	- **Club Business**: two columns, the season's accounts and the ground on the left, standing, top earners and past seasons on the right.
	- **Start of season**: a popup on the home screen shows the summer at your club: its news (pay, ticket prices, the Euro ranking, reputation, the ground: everything the rollover reported, caught by `CareerState.news_capture`), who retired, and who came up from the youth team (`manager["summer"]`). It's shown once, only when there's something to show, and scrolls if it's long. On every platform.
	- **Squad**: the list fills the left, shaded as in SWOS: the XI from teal to blue, the bench from purple to pink (`PlayerRow.swos_colour`). On the right, the pitch, a button for every formation (the current one lit), AUTO PICK, then PLAY MATCH, EXIT and VIEW OPPO (your next opponent's squad).
	- **Match report**: STATS always on the left, LINEUPS / EVENTS on the right. The team bars and scores are kept to a centred 360px (`ScoreHeader.MAX_BARS`), so the score is close to the names.
	- **Main menu**: a double-size logo with the buttons in a grid under it.
  - Every other screen fills the frame (`Screen.make_root`; `wide` / `column` override it).
  - The background globe is sized by the shorter side, so on PC it sits inside the screen with its lettering ring, like the SWOS emblem.
  - Code checks `Ui.pc`; `Screen.columns()` builds the side-by-side layouts.
On computers the mouse pointer is an old-school pixel hand (`ui/theme/pixel_cursor.gd`) whose finger presses down while a button is held, drawn at the game's pixel scale (re-made when the window changes size). Phones and tablets keep no pointer.

AUTO means PC on a computer, otherwise treats screens under 7" as phones. SETTINGS → SCREEN LAYOUT (from the main menu or in game) cycles AUTO / PHONE / TABLET (and PC on a computer) and is saved in `user://settings.cfg`. On desktop, `-- --phone`, `-- --tablet` or `-- --pc` forces a mode for previewing (for example `godot --path . -- --phone`).

## Windows build
The **Windows Desktop** export preset builds one self-contained file, `builds/windows/UnsensibleSoccer.exe` (about 117 MB, with the game data packed inside):
```
godot --headless --path . --export-release "Windows Desktop" builds/windows/UnsensibleSoccer.exe
```
Copy the .exe anywhere and run it. Saves and settings go in `%APPDATA%\Godot\app_userdata\Unsensible Soccer`. The screenshot tour runs through the exe too: `UnsensibleSoccer.exe --resolution 1920x1080 -- --pc --tour=C:/some/dir`.

## Android build
The **Android** preset makes a plain APK (`gradle_build/use_gradle_build=false`, arm64 only), so it needs no Android build template (an `android/` folder from Project → Install Android Build Template is only for Gradle builds; it has a `.gdignore` and the tests skip it). On a fresh machine:
1. Godot's **Android export templates** (Editor → Manage Export Templates).
2. **JDK 17**, for example `winget install Microsoft.OpenJDK.17`.
3. The **Android SDK**: install Android Studio (its default SDK folder is `%LOCALAPPDATA%\Android\Sdk`), then in its SDK Manager add Platform-Tools, Build-Tools, an SDK Platform and the Command-line Tools (latest), at the versions Godot's "Exporting for Android" page lists for this Godot version.
4. **Editor → Editor Settings → Export → Android**: Java SDK Path (the JDK folder) and Android SDK Path.
5. **Keys**: Godot makes the debug keystore itself. A release build needs your own key (the preset has `package/signed=true`). Make it once with the JDK's `keytool`, keep it **outside the project and backed up**, and enter it under Project → Export → Android → Keystore → Release (path, alias, password; Godot keeps these in `.godot/export_credentials.cfg`, not the preset). An APK signed with a different key won't install over the old one: the old app has to be uninstalled first, and that wipes its local saves (cloud saves survive).
6. **Never change the app ID** (`package/unique_name`, `com.swofgame.swof` since v22): Android treats a different ID as a different app, so players couldn't update and their local saves would stay behind in the old one. Builds up to v21 used Godot's placeholder `com.example.sensationalworldoffootball`, so v22 installs beside them; saves move across with CLOUD SAVES.
7. Raise `version/code` for each build you install over the last, then export:
```
godot --headless --path . --export-release "Android" builds/SWOFv17.apk
```

## iPhone test build (GitHub Actions)
Only a Mac can build an iPhone app, so `.github/workflows/ios.yml` borrows one of GitHub's. The **iOS** preset stops at the Xcode project (`export_project_only`), then the workflow builds that without signing and packs an `.ipa`. Its team ID is a placeholder, as Godot won't export with it empty. It only runs when started by hand, because Mac minutes are limited on a private repository:
1. On GitHub: **Actions → iPhone test build → Run workflow**.
2. When it finishes, open the run and download **SWOF-iphone** (kept for 14 days). Unzip it for `SWOF-unsigned.ipa`.
3. Install it from Windows with Sideloadly, which signs it with an Apple ID. With a free one it stops working after 7 days and needs installing again.

Raise `application/version` in the preset along with the Android `version/code`, and change `GODOT` in the workflow when the project moves to a new Godot version (it downloads that version and checks it against Godot's published checksums).

`Ui.safe_margins` brings the screens in from the notch and home bar, on iPhones only; the globe still fills the whole display. `--notch` fakes one for previews: `godot --path . --resolution 540x1170 -- --shots=C:/some/dir --phone --notch`.

`.gitignore` keeps `builds/`, `private/`, `.godot/` (which holds the export passwords), signing keys and Cloudflare's local account cache off GitHub. Check any new folder with secrets in it is listed there before pushing.

## Web build
The **Web** preset makes the browser version for itch.io (iPhone players too, as they can't install an app file). It needs Godot's `web_nothreads_release.zip` export template. Export it to an empty folder, copy `audio/hero.mp3` and `audio/music.mp3` in beside `index.html`, and zip the folder's **contents**, so `index.html` is at the top as itch.io wants:
```
godot --headless --path . --export-release Web C:/some/dir/index.html
```
To try it, serve the folder (`python -m http.server 8765 --bind 127.0.0.1`), as it won't run from a file. What's different in a browser (`Ui.is_web()`):
- **No threads** (they need page headers that Safari and itch.io don't handle well), so building the world and the summer hold up the page; `LoadingScreen` draws itself first.
- **Layout** follows the window's shape: landscape gets PC, portrait phone or tablet, and it swaps when the window turns (`Ui.web_layout`, `_web_reshape` in `main.gd`).
- **Even pixels:** a script in the preset's `html/head_include` picks the canvas size. If a whole-number scale would leave more than an eighth of the page empty, the game is drawn at the next scale up and the browser shrinks it smoothly. Stretching by a fraction instead makes the font's strokes uneven.
- **Typing** on a phone goes through hidden text boxes Godot puts on the page. `head_include` makes their text 16px, as Safari zooms in on anything smaller when it's tapped, and doesn't zoom back out.
- **Music** is played by the page from the two mp3s (`Music.WEB_PLAYER`), not packed in the game.
- **Saves** are in the browser's storage, which Safari may clear after a week or so without a visit. The game also saves when its tab is hidden.
- **Cloud saves and feedback** need the CORS headers in both Workers, so deploy them again after changing those (`docs/online.md`).
