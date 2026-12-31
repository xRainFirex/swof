# Bug reports, messages and cloud saves (Cloudflare Workers)

## Bug reports and messages
SETTINGS (main menu or in game) has **REPORT A BUG** and **MESSAGE CREATOR**: a name (pre-filled with the manager's) and a message box, sent to Discord.
- Bug reports also carry the platform and device, layout, memory use, club, date, season and save version.
- **The route:** the game (`core/feedback.gd`, `ui/screens/feedback_screen.gd`) POSTs JSON to a Cloudflare Worker (`cloudflare/feedback-worker`). The Worker forwards it to the **swof-bugs** or **swof-messages** Discord webhook.
- **The Discord webhook URLs are never in the game**, only in the Worker's secrets, so nobody can pull them out of the APK or exe and spam the channels.
- **What the Worker does to each message:**
  - It checks the `X-SWOF-Key` header.
  - It allows 5 sends per 10 minutes per IP.
  - It cuts messages to 1,500 characters.
  - It defuses `@everyone` and other mentions.
- **Setting it up** (once, from `cloudflare/feedback-worker`):
  ```
  npx wrangler login
  npx wrangler deploy
  npx wrangler secret put BUGS_WEBHOOK
  npx wrangler secret put MESSAGES_WEBHOOK
  ```
  Paste each Discord webhook URL when asked. The Worker is live at `https://swof-feedback.rainfire.workers.dev` (`Feedback.URL`). With `Feedback.URL` empty, SEND stays disabled.
- Android needs the INTERNET permission, which is on in the export preset.

## Rating the game (`core/rate.gd`)
**RATE THIS GAME** on the main menu opens the game's rating page on itch.io (`Rate.URL`) in the browser; rating needs a free itch.io account.
- **After a first trophy**, the home screen asks once whether you'd like to rate it (RATE THIS GAME / NOT NOW). It waits its turn if the summer popup is showing. A career that already has a trophy is asked the next time its home screen opens.
- It's asked once, whatever the answer, and not at all if RATE THIS GAME has been pressed on the menu. That's kept in `settings.cfg`, so a new career on the device doesn't ask again, and in the career itself (`manager["rate_asked"]`), so the same career doesn't ask again on another device or after its browser data is cleared.
- If a browser blocks the new tab, the address is shown instead.
- The tour, `--shots`, `--store` and the tests run with autosave off, so they never show it (`test_rate`).

## Cloud saves
SAVE GAME / LOAD CAREER → **CLOUD SAVES** uploads a save slot to the cloud or downloads one, so a career can move between phone and PC.
- **No accounts.** Each device makes a random **cloud code** on first use (16 letters and digits, shown as `XXXX-XXXX-XXXX-XXXX`, kept in `user://cloud.cfg`). Typing that code on another device (USE CODE) reaches the same saves. The code works like a password: 75 random bits, and the Worker only ever stores its SHA-256 hash.
	- Codes use only characters with no lookalike in the pixel font (`CloudSave.ALPHABET`: no B, S, Z, G, V, O, Q, I, 0 or 1), and typing is forgiving: B is read as 8, S as 5, Z as 2, G as 6, V as U, O / 0 / Q as D, I / 1 as L (`CloudSave.LOOKALIKE`). A misread character can't silently give a different code.
	- LOAD CAREER on the main menu opens even with no saves on the device, so a new phone can reach CLOUD SAVES.
- **UPLOAD** sends a slot's last save (the career in play is saved first). **DOWNLOAD** replaces the slot on this device. Both ask before replacing anything, and warn when what's being replaced is newer. The career being played can't be replaced from inside the game; download it from LOAD CAREER on the main menu.
- Downloads are checked (a real save, this version) and written like any save (`SaveManager.install`).
- **The route:** `core/cloud_save.gd` and `ui/screens/cloud_screen.gd` talk to a Cloudflare Worker (`cloudflare/cloud-save-worker`), which keeps the files in an R2 bucket under `<hash of code>/slot_<n>.sav`, with the slot's details (club, season, date) as metadata. It checks the `X-SWOF-Key` header, caps saves at 24 MB, refuses anything that isn't a save, and allows 60 requests per 10 minutes per IP.
- **Setting it up** (once, from `cloudflare/cloud-save-worker`):
  ```
  npx wrangler r2 bucket create swof-saves
  npx wrangler deploy
  ```
  Then put the address it prints into `CloudSave.URL` in `core/cloud_save.gd`. With `CloudSave.URL` empty, the CLOUD SAVES screen just says it isn't set up. The Worker is live at `https://swof-cloud-save.rainfire.workers.dev`. R2 has to be enabled once in the Cloudflare dashboard (Storage & Databases → R2) before the bucket can be created.
- **Cost:** R2's free tier is 10 GB of storage and a million uploads a month; a save is 2–4 MB.
