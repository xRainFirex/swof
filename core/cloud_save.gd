class_name CloudSave
extends RefCounted
## Cloud saves through a Cloudflare Worker with R2 storage
## (cloudflare/cloud-save-worker). No accounts: each player has a random
## cloud code, kept in user://cloud.cfg, which works like a password. Enter
## the same code on another device to reach the same saves.

## The deployed Worker's address ("" = not set up yet: the CLOUD screen says so).
const URL := "https://swof-cloud-save.rainfire.workers.dev"
## Matches APP_KEY in cloudflare/cloud-save-worker/wrangler.toml.
const APP_KEY := "swof-7f3c9a21"
const CFG := "user://cloud.cfg"
## Where the code is kept (tests point it elsewhere).
static var cfg_path := CFG
## 26 letters and digits with no lookalikes in the game's pixel font (no B/8,
## S/5, Z/2, G/6, V/U, O/0/Q/D, I/1/L): a 16-character code has 75 bits of
## randomness.
const ALPHABET := "ACDEFHJKLMNPRTUWXY23456789"
const LENGTH := 16
## What a misread or mistyped character is taken as (normalize).
const LOOKALIKE := {"B": "8", "S": "5", "Z": "2", "G": "6", "V": "U", "O": "D", "0": "D", "Q": "D", "I": "L", "1": "L"}


static func ready() -> bool:
	return URL != ""


## This device's cloud code, made on first use.
static func code() -> String:
	var cfg := ConfigFile.new()
	cfg.load(cfg_path)
	var c := normalize(str(cfg.get_value("cloud", "code", "")))
	if c.length() != LENGTH:
		c = new_code()
		_store(c)
	return c


static func new_code() -> String:
	# Bytes past the last whole multiple of the alphabet are skipped, so every
	# character is equally likely.
	var n := ALPHABET.length()
	var cap := 256 - 256 % n
	var out := ""
	while out.length() < LENGTH:
		for b in _random_bytes(LENGTH):
			if b < cap and out.length() < LENGTH:
				out += ALPHABET[b % n]
	return out


## Unguessable bytes: from the browser itself on the web, where Godot leaves
## its own Crypto out.
static func _random_bytes(n: int) -> PackedByteArray:
	if OS.has_feature("web"):
		var hex := str(JavaScriptBridge.eval("Array.from(crypto.getRandomValues(new Uint8Array(%d)), b => b.toString(16).padStart(2, '0')).join('')" % n, true))
		return hex.hex_decode()
	return Crypto.new().generate_random_bytes(n)


## Use another device's code (returns false if it isn't a valid code).
static func set_code(text: String) -> bool:
	var c := normalize(text)
	if c.length() != LENGTH or not Array(c.split("")).all(func(ch): return ALPHABET.contains(ch)):
		return false
	_store(c)
	return true


static func _store(c: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(cfg_path)
	cfg.set_value("cloud", "code", c)
	cfg.save(cfg_path)


## Upper case, letters and digits only (dashes and spaces dropped), with
## lookalikes read as the character the code really has (B as 8, O as D...).
static func normalize(text: String) -> String:
	var out := ""
	for ch in text.to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			out += LOOKALIKE.get(ch, ch)
	return out


## XXXX-XXXX-XXXX-XXXX.
static func pretty(c: String) -> String:
	var parts := []
	for i in range(0, c.length(), 4):
		parts.append(c.substr(i, 4))
	return "-".join(parts)


static func headers(extra: Array = []) -> PackedStringArray:
	return PackedStringArray(["X-SWOF-Key: " + APP_KEY, "X-SWOF-Cloud: " + code()] + extra)


static func list_url() -> String:
	return URL + "/saves"


static func slot_url(slot: int) -> String:
	return "%s/saves/%d" % [URL, slot]


## A slot's meta (club, season, date...) for the X-SWOF-Meta header: base64
## JSON, so any name survives the trip.
static func meta_header(meta: Dictionary) -> String:
	return "X-SWOF-Meta: " + Marshalls.utf8_to_base64(JSON.stringify(meta))


static func decode_meta(b64: String) -> Dictionary:
	if b64 == "":
		return {}
	var m = JSON.parse_string(Marshalls.base64_to_utf8(b64))
	return m if typeof(m) == TYPE_DICTIONARY else {}


## The X-SWOF-Meta value from a response's headers.
static func meta_from(response_headers: PackedStringArray) -> Dictionary:
	for h in response_headers:
		if h.to_lower().begins_with("x-swof-meta:"):
			return decode_meta(h.substr(h.find(":") + 1).strip_edges())
	return {}
