extends Node
## The TrainingManager autoload (Mr. Mortensen's plan): runs one mission at a
## time through Intro -> Active -> Success, keeps the clock, the mistakes and the
## score, and announces the result with `module_completed`.
##
## It knows nothing about scenes, parts or the mouse. A mission scene (see
## scripts/missions/mission.gd) calls begin(), then tells it about grabs,
## installs and mistakes. Step 5 listens to `module_completed` to send the
## result to the Flask training API (POST /api/sessions/complete).

const ModuleRegistry := preload("res://scripts/module_registry.gd")

enum State { IDLE, INTRO, ACTIVE, SUCCESS }

## A mission was loaded and is waiting for the student's first grab.
signal mission_started(module_id: String)
## The student left a mission before finishing it ("Back to menu"). Nothing is
## scored or saved for it.
signal mission_left(module_id: String)
signal state_changed(state: State)
## A mistake was counted: how many there are in this mission now. Wrong parts,
## steps done too early, the wrong tool and no wrist strap all come through here,
## once each.
signal mistake_noted(count: int)
## The plan's success signal. `attempts` and `mistakes` are on the manager too.
signal module_completed(module_id: String, score: int, duration_s: int)

var registry = null
var state := State.IDLE
## The mission being played, from the registry (empty when IDLE).
var mission: Dictionary = {}
var mistakes := 0
## Extra points a mission has given on top of its score (see add_bonus).
var bonus := 0
var score := 0
var duration_s := 0
## Tries the student needed: 1 plus the mistakes. The API's `attempts` field.
var attempts := 1
## Times the player pressed "I'm stuck" in this mission. Saved with the
## result and sent with the score; it doesn't change the score.
var hints := 0
## Overridable clock (milliseconds), so tests can control time.
var now_ms: Callable = play_ms
## The computer's own clock, which play_ms() is made from. Tests swap it too.
var ticks_ms: Callable = Time.get_ticks_msec
## Longer than this between two frames (ms), the laptop slept or was closed.
const LONGEST_FRAME_MS := 5000
var _last_tick_ms := -1
var _asleep_ms := 0
## After a mission ends, open the next one in the registry's order on its own.
## Tests turn this off.
var auto_advance := true
var advance_delay_s := 6.0
## Set by the menu when it starts a mission (Free Play, Story Mode): when the
## mission ends, go back to this scene instead of on to the next mission.
## return_page is the menu page to reopen (e.g. "free_play:computer") and
## return_label what the success panel calls it ("Free Play").
var return_scene := ""
var return_page := ""
var return_label := ""
## Which mode started the mission (Phase 9): "story" (with its chapter, e.g.
## "irl") or "free_play". Set by the menu with return_scene; "" for a mission
## opened any other way, which counts as Free Play. SaveService records the
## result under it, and ScoreReporter sends it along.
var play_mode := ""
var story_chapter := ""
## Opens a scene by path. Tests swap it so nothing really changes scene.
## The change waits for the end of the frame: a scene is often opened from a
## click, and changing it while that click is still being handled took the
## menu's screen out of the tree under it (the `!is_inside_tree()` error).
var scene_opener: Callable = func(path: String) -> void: get_tree().change_scene_to_file.call_deferred(path)
var _started_ms := 0
## Why the clock is stopped right now (PlayerSession's reasons: the app in the
## background, the headset off), and since when.
var _breaks := {}
var _break_ms := 0


func _process(_delta: float) -> void:
	play_ms()


## The computer's clock without the time it was asleep: ticks go on then, but
## no frames are drawn and nobody plays.
func play_ms() -> int:
	var tick: int = ticks_ms.call()
	if _last_tick_ms >= 0 and tick - _last_tick_ms > LONGEST_FRAME_MS:
		_asleep_ms += tick - _last_tick_ms
	_last_tick_ms = tick
	return tick - _asleep_ms


func _ready() -> void:
	if registry == null:
		use_registry(ModuleRegistry.load_from())


## Swaps in a registry (tests use their own). Problems in it are printed as
## errors, so a typo in data/modules.json is the first thing you see.
func use_registry(new_registry) -> void:
	registry = new_registry
	for problem in registry.errors:
		push_error("modules.json: " + problem)


## Loads a mission by its full id ("module.mission") and goes to Intro.
## Returns the mission's registry entry, or {} if there's no such mission.
func begin(full_id: String) -> Dictionary:
	if registry == null:
		use_registry(ModuleRegistry.load_from())
	mission = registry.mission(full_id)
	if mission.is_empty():
		push_error("TrainingManager: no mission %s in data/modules.json" % full_id)
		_set_state(State.IDLE)
		return {}
	mistakes = 0
	bonus = 0
	attempts = 1
	hints = 0
	duration_s = 0
	score = mission.scoring.full
	_set_state(State.INTRO)
	mission_started.emit(full_id)
	return mission


## The mission after `full_id` in its module, by registry order, or "" if it's the last.
func next_mission_id(full_id: String) -> String:
	for module in registry.modules:
		var at: int = module.mission_ids.find(full_id)
		if at != -1:
			return module.mission_ids[at + 1] if at + 1 < module.mission_ids.size() else ""
	return ""


## The student picked something up. The first grab starts the mission's clock.
func note_grab() -> void:
	if state == State.INTRO:
		_started_ms = _clock()
		_set_state(State.ACTIVE)


## Stops the mission's clock for a break, so it only counts playing. Breaks can
## overlap (the headset off, then the app in the background): the clock runs
## again once resume_clock() has been called for each `why`.
func pause_clock(why := "break") -> void:
	if _breaks.is_empty():
		_break_ms = now_ms.call()
	_breaks[why] = true


func resume_clock(why := "break") -> void:
	if _breaks.erase(why) and _breaks.is_empty():
		# The break is taken off by starting that much later.
		_started_ms += now_ms.call() - _break_ms


## The time now, or when the break began during one.
func _clock() -> int:
	return now_ms.call() if _breaks.is_empty() else _break_ms


## A part went in the wrong place. Each one costs `per_mistake` points.
func note_mistake() -> void:
	if state != State.ACTIVE:
		return
	mistakes += 1
	attempts = mistakes + 1
	_update_score()
	mistake_noted.emit(mistakes)


## The player asked for a hint ("I'm stuck"), before the end.
func note_hint() -> void:
	if state == State.INTRO or state == State.ACTIVE:
		hints += 1


## A mission gives extra points for something done well (e.g. a balanced PC
## build). They are added on top of what the mistakes leave.
func add_bonus(points: int) -> void:
	if state != State.ACTIVE:
		return
	bonus += points
	_update_score()


func _update_score() -> void:
	score = maxi(0, mission.scoring.full - mission.scoring.per_mistake * mistakes) + bonus


## Every slot is filled: stop the clock and announce the result.
func complete() -> void:
	if state != State.ACTIVE:
		return
	duration_s = roundi((_clock() - _started_ms) / 1000.0)
	_set_state(State.SUCCESS)
	module_completed.emit(mission.full_id, score, duration_s)


## The student leaves the mission early: it ends with no result. Nothing
## listens to `module_completed` for it, so nothing is scored or saved.
func leave() -> void:
	if state == State.IDLE:
		return
	var left_id: String = mission.get("full_id", "")
	mission = {}
	_set_state(State.IDLE)
	mission_left.emit(left_id)


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit(state)


## Opens a scene (a mission or the menu) through scene_opener.
func open_scene(path: String) -> void:
	scene_opener.call(path)
