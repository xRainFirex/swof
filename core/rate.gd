class_name Rate
extends RefCounted
## Rating the game on itch.io: RATE THIS GAME on the main menu, and one prompt
## on the home screen after the manager's first trophy (HubScreen). It's asked
## once, whatever the answer. That's kept twice: in settings.cfg, so a new career
## on this device doesn't ask again, and in the career (manager["rate_asked"]),
## so the same one doesn't on another device or with its settings cleared.

const URL := "https://xrainfirex.itch.io/swof/rate"
## Shown if the page won't open (a browser that blocks new tabs).
const ADDRESS := "XRAINFIREX.ITCH.IO/SWOF"

## Tests point this at a file of their own.
static var settings := Ui.SETTINGS


static func asked() -> bool:
	var cfg := ConfigFile.new()
	return cfg.load(settings) == OK and cfg.get_value("rate", "asked", false)


static func mark_asked(career: CareerState = null) -> void:
	if career != null:
		career.manager["rate_asked"] = true
	var cfg := ConfigFile.new()
	cfg.load(settings)
	cfg.set_value("rate", "asked", true)
	cfg.save(settings)


## Time for the prompt: a trophy won, and never asked here or in this career.
static func due(career: CareerState) -> bool:
	return not career.manager.get("rate_asked", false) and not asked() and not ManagementRecord.trophy_list(career).is_empty()


## Open the rating page in the browser. False if it was blocked. Going there
## from the menu counts as asked.
static func open() -> bool:
	mark_asked()
	if Ui.is_web():
		# Answered in text: a JavaScript true doesn't come back equal to true.
		return JavaScriptBridge.eval("window.open('%s', '_blank') ? 'opened' : 'blocked'" % URL, true) == "opened"
	return OS.shell_open(URL) == OK


## A button that opens the page, or shows the address if that's blocked.
static func press(b: SwosButton) -> void:
	if not open():
		b.text = ADDRESS
