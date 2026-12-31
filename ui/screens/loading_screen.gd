class_name LoadingScreen
extends Screen
## The long jobs, on a worker thread while this screen animates, so the game
## never stops answering (Android offers to close an app that ignores input
## for five seconds, and on a phone these take longer than that). params:
##   job  - "new" (default): build a career (params club, manager) and save it
##          "load": save and let go of the career being played, then load
##          slot `slot` (back to `back` if it can't)
##          "season": the summer (SeasonRollover.run) and the save after it
## GameState.busy keeps everything else off the career until it's handed back.

var job: String
var _task := -1
var _career: CareerState
## The career being played when a load starts: saved and let go on the thread.
var _old: CareerState
var _old_slot := -1
var _failed := false
var _t := 0.0
var _box: DrawBox


func _ready() -> void:
	job = params.get("job", "new")
	var root := make_root(20, 6)
	spacer(root)
	_box = DrawBox.new(60, _paint)
	root.add_child(_box)
	spacer(root)
	# A browser build has no threads: the job runs right here, so get this
	# screen drawn first.
	if OS.has_feature("nothreads"):
		for i in 3:
			await get_tree().process_frame
	_start()


func _start() -> void:
	# Nothing may be mid-write when the thread takes over.
	SaveManager.wait()
	var save := GameState.autosave
	match job:
		"new":
			var club_id: String = params.get("club", "")
			var manager: Dictionary = params.get("manager", {})
			var seed := randi()
			# Here, on the main thread, not inside the job: the world data
			# may be rebuilt.
			Packs.refresh()
			# Busy too: pausing the app mustn't save a career in memory into
			# the slot the new one is about to take.
			GameState.busy = true
			var s := GameState.claim_new_slot()
			_task = WorkerThreadPool.add_task(func():
				_career = CareerFactory.create(club_id, seed, CareerFactory.START_SEASON, manager)
				if save:
					SaveManager.write_now(_career, s))
		"load":
			var s: int = params.get("slot", 0)
			_old = GameState.career
			_old_slot = GameState.slot
			GameState.career = null
			GameState.busy = true
			_task = WorkerThreadPool.add_task(_load.bind(s, save))
		"season":
			GameState.busy = true
			var c: CareerState = GameState.career
			var rev := GameState.season_review()
			var s := GameState.slot
			_task = WorkerThreadPool.add_task(func():
				SeasonRollover.run(c, rev)
				if save:
					SaveManager.write_now(c, s))


## (worker thread) Save the career being played and let it go, so two whole
## careers are never held at once, then load the other. If that fails, the
## old one comes back from its slot.
func _load(s: int, save: bool) -> void:
	if _old != null and save:
		SaveManager.write_now(_old, _old_slot)
	var keep: CareerState = null if save else _old
	_old = null
	var c := SaveManager.load_career(s)
	if c == null:
		_failed = true
		c = keep
		if c == null and _old_slot >= 0 and SaveManager.has_save(_old_slot):
			c = SaveManager.load_career(_old_slot)
	if c != null:
		GameState.prepare_loaded(c)
	_career = c


func _process(delta: float) -> void:
	_t += delta
	_box.queue_redraw()
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	match job:
		"new":
			GameState.adopt_new(_career)
			Router.goto("hub")
		"load":
			if _career == null:
				GameState.busy = false
				Router.goto(params.get("back", "menu"), params.get("back_params", {}))
			elif _failed:
				GameState.adopt_loaded(_career, _old_slot)
				Router.goto(params.get("back", "menu"), params.get("back_params", {}))
			else:
				GameState.adopt_loaded(_career, int(params.get("slot", 0)))
				Router.goto("hub")
		"season":
			GameState.summer_done()
			Router.goto("hub")


func _paint(ci: Control) -> void:
	var w := ci.size.x
	var dots := ".".repeat(1 + int(_t * 3.0) % 3)
	var title: String = {"new": "BUILDING THE WORLD", "load": "LOADING YOUR CAREER", "season": "THE SUMMER BREAK"}[job]
	var sub: String = {"new": "CLUBS, PLAYERS AND FIXTURES FOR THE WHOLE WORLD", "load": "PICKING UP WHERE YOU LEFT OFF",
		"season": "RETIREMENTS, CONTRACTS, PROMOTIONS AND NEW FIXTURES"}[job]
	Retro.text_in(ci, Rect2(0, 0, w, 20), title + dots, Pal.YELLOW, Retro.CENTER, 16, true, 0)
	Retro.text_in(ci, Rect2(0, 30, w, 12), sub, Pal.DIM, Retro.CENTER)
	var bw := w - 40
	var fill := fmod(_t * 0.6, 1.0)
	Retro.bevel(ci, Rect2(20, 46, bw, 10), Pal.PANEL_DARK, true)
	ci.draw_rect(Rect2(22 + fill * (bw - 30), 48, 26, 6), Pal.LIME)
