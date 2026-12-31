class_name Feedback
extends RefCounted
## Bug reports and messages to the creator. The game POSTs them to a
## Cloudflare Worker (cloudflare/feedback-worker), which forwards them to the
## Discord channels; the Discord webhook URLs never ship in the game.

## The deployed Worker's address ("" = not set up yet: SEND is disabled).
const URL := "https://swof-feedback.rainfire.workers.dev"
## Matches APP_KEY in cloudflare/feedback-worker/wrangler.toml.
const APP_KEY := "swof-7f3c9a21"
const MAX_TEXT := 1500
const MAX_NAME := 40


static func ready() -> bool:
	return URL != ""


## The request body. Bug reports carry details that help track the bug down.
static func payload(kind: String, name: String, text: String) -> String:
	var body := {"kind": kind, "name": name.strip_edges().left(MAX_NAME), "text": text.strip_edges().left(MAX_TEXT)}
	if kind == "bug":
		body["info"] = info()
	return JSON.stringify(body)


static func headers() -> PackedStringArray:
	return PackedStringArray(["Content-Type: application/json", "X-SWOF-Key: " + APP_KEY])


## Platform, layout and where the career is.
static func info() -> Dictionary:
	var out := {
		"Platform": "%s (%s)" % [OS.get_name(), OS.get_model_name()],
		"Godot": Engine.get_version_info()["string"],
		"Layout": "PC" if Ui.pc else ("PHONE" if Ui.phone else "TABLET"),
		"Save version": str(CareerState.VERSION),
		"Memory": "%d MB" % int(OS.get_static_memory_usage() / 1048576),
	}
	var c: CareerState = GameState.career
	if c != null:
		var club := c.club(c.user_club)
		out["Club"] = club.name if club != null else c.user_club
		out["Date"] = DateUtil.format(c.date)
		out["Season"] = "%d/%02d" % [c.season, (c.season + 1) % 100]
		out["Manager"] = str(c.manager.get("name", ""))
	return out
