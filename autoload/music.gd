extends Node
## Background music. At launch res://audio/hero.mp3 plays on the menus; it
## fades out when a career starts or loads (end_intro), or ends on its own,
## and then the theme loops (res://audio/theme.mp3, or music.mp3 if there's no
## theme.mp3). Muting stops it; unmuting goes straight to the loop. Mute
## state is saved in user://settings.cfg alongside the screen mode.

const INTRO := "res://audio/hero.mp3"
const THEME := "res://audio/theme.mp3"
const TRACK := "res://audio/music.mp3"
const FADE := 1.5
const VOLUME_DB := -6.0

var muted := false
var _player := AudioStreamPlayer.new()
var _loop: AudioStream
## True while the intro is the stream loaded.
var _intro := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	if cfg.load(Ui.SETTINGS) == OK:
		muted = cfg.get_value("audio", "muted", false)
	# Tests, the screenshot tour and `-- --mute` run silently (without saving it).
	var args := " ".join(OS.get_cmdline_user_args())
	if args.contains("--mute") or args.contains("--tour=") or DisplayServer.get_name() == "headless":
		muted = true
	add_child(_player)
	_player.volume_db = VOLUME_DB
	_player.finished.connect(_on_finished)
	_loop = _load(THEME, true)
	if _loop == null:
		_loop = _load(TRACK, true)
	var intro := _load(INTRO, false)
	if intro != null and not muted:
		_intro = true
		_player.stream = intro
	else:
		_player.stream = _loop
	_apply()


static func _load(path: String, looping: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream = load(path)
	if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		stream.loop = looping
	return stream


## The intro ends: on to the loop. (The loop itself shouldn't finish, but if a
## stream type ignores `loop`, start it again.)
func _on_finished() -> void:
	if _intro:
		_intro = false
		_player.stream = _loop
	if not muted and _player.stream != null:
		_player.play()


## Into the game: fade the intro out, then start the loop. Does nothing once
## the loop is already on.
func end_intro() -> void:
	if not _intro:
		return
	_intro = false
	if muted or not _player.playing:
		_player.stream = _loop
		_apply()
		return
	var t := create_tween()
	t.tween_property(_player, "volume_db", -40.0, FADE)
	t.tween_callback(func():
		_player.stop()
		_player.volume_db = VOLUME_DB
		_player.stream = _loop
		_apply())


func toggle() -> void:
	muted = not muted
	var cfg := ConfigFile.new()
	cfg.load(Ui.SETTINGS)
	cfg.set_value("audio", "muted", muted)
	cfg.save(Ui.SETTINGS)
	_apply()


func label() -> String:
	return "MUSIC: OFF" if muted else "MUSIC: ON"


func _apply() -> void:
	if muted:
		_player.stop()
		if _intro:
			# Turned off during the intro: next time it's straight to the loop.
			_intro = false
			_player.stream = _loop
		return
	if _player.stream != null and not _player.playing:
		_player.play()
