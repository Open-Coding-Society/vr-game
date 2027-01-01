extends Node
## The SaveService autoload: the one place the game saves and loads progress.
##
## Menus and missions only call this. It keeps the profile (the save) in memory
## and writes it through a backend, the local file (local_save_backend.gd).
## Phase 16: when the player is signed in to their OCS account, `cloud`
## (cloud_sync.gd) keeps that file in step with vr-backend's /api/vr/profile,
## so the save follows them to any headset or laptop. The game still only
## reads and writes the local file, so it plays the same offline.
##
## Finished missions are recorded on their own: this listens to the
## TrainingManager's module_completed signal.
##
## The save's shape (schema_version 2). Times are UTC, as stamp() writes them:
##   updated_at    when it was last saved
##   learner_uid   the OCS account it belongs to, or null when playing locally
##   free_play     task id -> {best_score, last_score, attempts, completions,
##                 best_time_s, completed_at, hints}: results from Free Play
##                 only; the same ids the training API uses. hints adds up the
##                 "I'm stuck" presses, like attempts
##   story         chapter ("irl" / "cloud" / "bridge") -> {current, completed,
##                 results}: the task the roadmap is on, the tasks finished in
##                 Story (in order), and their results (same fields as above)
##
## Phase 9: Free Play and Story keep their own progress. Finishing a task in
## Free Play never ticks a Story step, and finishing it in Story never changes
## its Free Play best. The menu says which mode started a task
## (TrainingManager.play_mode and story_chapter), and the result is recorded
## under that mode. A task started any other way counts as Free Play.
##   open_world    {layout: [], unlocked_items: [], saved_at} (phase 6);
##                 saved_at is when the desk was last changed, so the newest of
##                 two devices' desks can be told apart
##   reset_at      {story, free_play}: when each was last reset, so results
##                 from before a reset never come back from another device
##   activity      {days, notes, seen}: sorted lists of the dates a task was
##                 finished (the player's own calendar, the newest 400), the lab
##                 notes found, and the endings watched ("finale_irl"). What they
##                 add up to is in scripts/progress/progress.gd. An older save's
##                 days are worked out from when its missions were finished, and
##                 then it has a list worked_out as well
##   settings      {input, comfort, pointer_hand}, plus reduce_motion and
##                 reduce_transparency ("on" or "off") once they are set

const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const CloudSync := preload("res://scripts/save/cloud_sync.gd")
const SCHEMA_VERSION := 2
const StoryMapScript := preload("res://scripts/menus/story_map.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")
const Progress := preload("res://scripts/progress/progress.gd")

## The two modes a task can be played in.
const MODE_STORY := "story"
const MODE_FREE_PLAY := "free_play"

## The profile changed (a task was recorded, a setting changed, a save loaded).
signal profile_changed
## Another save is in use now: one was loaded, or the account's came in.
signal profile_loaded
## The device stopped or started taking saves: why (for the player), or "".
signal problem_changed(why: String)

var backend = null
var profile: Dictionary = {}
## The cloud sync (Phase 16), a child node.
var cloud: Node
## Why the last save couldn't be written on this device, or "".
var problem := ""
## The task's result as it was before the one just recorded, in the same mode, or
## {} on a first finish. Only in memory: the success panel compares with it, and
## the best in the save is already the new one by then.
var last_before: Dictionary = {}
## Today on the player's own calendar ("2026-12-23"). Tests set their own.
var today: Callable = func() -> String: return Time.get_date_string_from_system()

## The desk as Open World last got or gave it, to tell a real change from a
## desk that was only looked at. Null before that.
var _desk_seen = null


func _ready() -> void:
	if backend == null:
		# A test or a tool (godot --script) never opens the player's own save.
		use_backend(LocalSaveBackend.new("user://test_ocsvr_save.json") if get_tree().get_script() else LocalSaveBackend.new())
	cloud = CloudSync.new()
	cloud.name = "CloudSync"
	add_child(cloud)
	var manager := get_node_or_null("/root/TrainingManager")
	if manager:
		manager.module_completed.connect(_on_module_completed)


## Switches the backend (tests use their own file) and loads its save.
func use_backend(new_backend) -> void:
	backend = new_backend
	load_profile()


## A fresh, empty profile in the current shape.
static func new_profile() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"learner_uid": null,
		"updated_at": "",
		"free_play": {},
		"story": {"irl": new_chapter(), "cloud": new_chapter(), "bridge": new_chapter()},
		"open_world": {"layout": [], "unlocked_items": [], "saved_at": ""},
		"reset_at": {},
		"activity": {"days": [], "notes": [], "seen": []},
		"settings": {"input": "controllers", "comfort": "standing", "pointer_hand": "right"},
	}


## A chapter's Story progress, empty.
static func new_chapter() -> Dictionary:
	return {"current": "", "completed": [], "results": {}}


## Brings an older or partly missing save up to the current shape, keeping what
## it has. Unknown keys are kept too, so a newer game's save isn't damaged.
##
## From schema 1 (one result per task, shared by both modes), nothing is lost:
## - every old result becomes a Free Play result (`tasks` -> `free_play`);
## - a chapter's Story progress is rebuilt from where its roadmap was: the
##   chapter's tasks up to and including `current` that have an old result
##   count as done in Story, with those results. `chapter_tasks` gives each
##   chapter's task ids in roadmap order (data/story.json).
##
## A value of the wrong kind (a damaged or hand edited file) is replaced on its
## own, so it never costs the rest of the save. A newer game's version stays.
static func upgrade(data: Dictionary, chapter_tasks := {}) -> Dictionary:
	var fresh := new_profile()
	var out := data.duplicate(true)
	var version := _version(out)
	if version < 2:
		_upgrade_from_1(out, chapter_tasks)
	for key in fresh:
		if key == "learner_uid":
			if typeof(out.get(key)) != TYPE_STRING:
				out[key] = null
		elif not _same_kind(out.get(key), fresh[key]):
			out[key] = fresh[key]
		elif typeof(fresh[key]) == TYPE_DICTIONARY:
			for sub in fresh[key]:
				if not _same_kind(out[key].get(sub), fresh[key][sub]):
					out[key][sub] = fresh[key][sub]
	out.free_play = _clean_results(out.free_play)
	for chapter in out.story:
		for key in new_chapter():
			if typeof(out.story[chapter]) != TYPE_DICTIONARY:
				out.story[chapter] = new_chapter()
			if not _same_kind(out.story[chapter].get(key), new_chapter()[key]):
				out.story[chapter][key] = new_chapter()[key]
		out.story[chapter].completed = out.story[chapter].completed.filter(func(id) -> bool: return typeof(id) == TYPE_STRING)
		out.story[chapter].results = _clean_results(out.story[chapter].results)
	for list in Progress.LISTS:
		out.activity[list] = Progress.tidy(list, out.activity[list])
	out.activity = Progress.with_days(out.activity, out)
	out.schema_version = maxi(SCHEMA_VERSION, version)
	return out


## The save's version. One that can't be read is told from its shape: only
## schema 1 has no free_play.
static func _version(data: Dictionary) -> int:
	if _same_kind(data.get("schema_version"), 1):
		return int(data.schema_version)
	return SCHEMA_VERSION if data.has("free_play") else 1


## The same kind of value. JSON reads every number as a float.
static func _same_kind(a, b) -> bool:
	var numbers := [TYPE_INT, TYPE_FLOAT]
	return typeof(a) == typeof(b) or (typeof(a) in numbers and typeof(b) in numbers)


## A task's result before it's been played.
static func new_result() -> Dictionary:
	return {"best_score": 0, "last_score": 0, "attempts": 0, "completions": 0, "best_time_s": 0, "completed_at": ""}


static func _clean_results(results: Dictionary) -> Dictionary:
	var out := {}
	for id in results:
		if typeof(results[id]) != TYPE_DICTIONARY:
			continue
		out[id] = results[id].duplicate()
		for key in new_result():
			if not _same_kind(out[id].get(key), new_result()[key]):
				out[id][key] = new_result()[key]
	return out


static func _upgrade_from_1(out: Dictionary, chapter_tasks: Dictionary) -> void:
	var old: Dictionary = out.get("tasks", {}) if typeof(out.get("tasks")) == TYPE_DICTIONARY else {}
	out.erase("tasks")
	if typeof(out.get("free_play")) != TYPE_DICTIONARY:
		out.free_play = {}
	for id in old:
		out.free_play[id] = old[id]
	if typeof(out.get("story")) != TYPE_DICTIONARY:
		out.story = {}
	for chapter in out.story.keys():
		var place = out.story[chapter]
		var current: String = str(place.get("current", "")) if typeof(place) == TYPE_DICTIONARY else ""
		var progress := new_chapter()
		progress.current = current
		var order: Array = chapter_tasks.get(chapter, [])
		var upto := order.find(current)
		if current != "" and upto >= 0:
			for id in order.slice(0, upto + 1):
				if old.has(id):
					progress.completed.append(id)
					progress.results[id] = old[id]
		out.story[chapter] = progress


func load_profile() -> void:
	var data: Dictionary = backend.load_data() if backend else {}
	profile = read(data)
	_desk_seen = null
	last_before = {}
	profile_changed.emit()
	profile_loaded.emit()


## Saved data in the current shape.
static func read(data: Dictionary) -> Dictionary:
	return upgrade(data, chapter_tasks() if not data.is_empty() and _version(data) < 2 else {})


## Each Story chapter's task ids in roadmap order, from data/story.json.
static func chapter_tasks() -> Dictionary:
	var map = StoryMapScript.load_from(ModuleRegistry.load_from())
	var out := {}
	for c in map.chapters:
		out[c.id] = map.tasks_of(c.id).map(func(t) -> String: return t.id)
	return out


## Now, as the save's updated_at: UTC to the millisecond, so the cloud sync
## tells two saves in the same second apart. Never earlier than `after`: that
## one was made first, whatever the clock said then.
static func stamp(after := "") -> String:
	var now := _stamp_of(Time.get_unix_time_from_system())
	if now > after:
		return now
	var ms := int(after.get_slice(".", 1).left(3)) if after.contains(".") else 0
	var next := _stamp_of(Time.get_unix_time_from_datetime_string(after.left(19)) + (ms + 1.5) / 1000.0)
	return next if next > after else now


static func _stamp_of(time: float) -> String:
	return "%s.%03dZ" % [Time.get_datetime_string_from_unix_time(int(time)), int(fmod(time, 1.0) * 1000)]


## The stamp for a change made now: later than every stamp in the save. One
## headset's clock can be wrong (a flat battery), and its stamps would win over
## everything done after them.
func _next_stamp() -> String:
	var last := str(profile.updated_at)
	for made in [profile.open_world.saved_at, profile.reset_at.get("story", ""), profile.reset_at.get("free_play", "")]:
		last = str(made) if str(made) > last else last
	return stamp(last)


## Writes the save on this device, then (signed in) sends it to the account,
## which can still take it when this device can't. `send` false only writes it
## (the cloud sync's own merges).
func save_profile(send := true) -> bool:
	profile.updated_at = _next_stamp()
	var ok := write()
	if send and cloud:
		cloud.pushed_save()
	return ok


## Writes the save as it is, and says so when the device won't take it (or
## takes it again).
func write() -> bool:
	var ok: bool = backend.save_data(profile) if backend else false
	var why := "" if ok else "This device can't save your game right now. Check that it has free space."
	if why != problem:
		problem = why
		problem_changed.emit(why)
	return ok


## Records one finished task under the mode it was played in: keeps the best
## score and fastest time, the last score, and adds up attempts and
## completions. A Story result also marks the task done in its chapter. Either
## way, today is a day they played. Saves straight away.
func record_task_result(task_id: String, score: int, duration_s: int, attempts: int,
		mode := MODE_FREE_PLAY, chapter := "", hints := 0) -> void:
	var tasks: Dictionary = profile.free_play
	if mode == MODE_STORY and chapter != "":
		var progress := _chapter(chapter)
		tasks = progress.results
		if not progress.completed.has(task_id):
			progress.completed.append(task_id)
	last_before = tasks.get(task_id, {}).duplicate()
	var entry: Dictionary = tasks.get(task_id, new_result())
	entry.best_score = maxi(int(entry.best_score), score)
	entry.last_score = score
	entry.attempts = int(entry.attempts) + attempts
	entry.hints = int(entry.get("hints", 0)) + hints
	entry.completions = int(entry.completions) + 1
	entry.best_time_s = duration_s if int(entry.best_time_s) == 0 else mini(int(entry.best_time_s), duration_s)
	entry.completed_at = _next_stamp()
	tasks[task_id] = entry
	_add_activity("days", today.call())
	save_profile()
	profile_changed.emit()


## A task's Free Play progress, or {} if it was never finished there.
func task_progress(task_id: String) -> Dictionary:
	return profile.free_play.get(task_id, {})


## True when the task was finished in Free Play.
func is_task_done(task_id: String) -> bool:
	return profile.free_play.has(task_id)


## True when the task was finished in Story Mode in this chapter.
func is_story_done(chapter: String, task_id: String) -> bool:
	return profile.story.get(chapter, {}).get("completed", []).has(task_id)


## A task's Story result in a chapter, or {} if it wasn't finished there.
func story_result(chapter: String, task_id: String) -> Dictionary:
	return profile.story.get(chapter, {}).get("results", {}).get(task_id, {})


## One of the save's activity lists ("days", "notes" or "seen"), sorted. A copy.
func activity(list: String) -> Array:
	return profile.activity.get(list, []).duplicate()


## Keeps an id in one of the activity lists: a lab note found ("notes"), an
## ending watched ("seen"). True, and saved, only when it wasn't there yet.
func mark(list: String, id: String) -> bool:
	if not _add_activity(list, id):
		return false
	save_profile()
	profile_changed.emit()
	return true


func _add_activity(list: String, id: String) -> bool:
	if list not in Progress.LISTS:
		push_error("SaveService: no activity list called %s" % list)
		return false
	var had: Array = profile.activity[list]
	if had.has(id):
		return false
	profile.activity[list] = Progress.tidy(list, had + [id])
	return profile.activity[list].has(id)


## Clears every chapter's Story progress (where the roadmap is, what's done) and
## the chapter endings watched. Free Play's results, the days played and the lab
## notes stay.
func reset_story() -> void:
	for chapter in profile.story:
		profile.story[chapter] = new_chapter()
	profile.activity.seen = profile.activity.seen.filter(func(id: String) -> bool: return not id.begins_with(Progress.FINALE))
	profile.reset_at.story = _next_stamp()
	save_profile()
	profile_changed.emit()


## Clears every Free Play result. Story progress stays.
func reset_free_play() -> void:
	profile.free_play = {}
	profile.reset_at.free_play = _next_stamp()
	save_profile()
	profile_changed.emit()


func _chapter(chapter: String) -> Dictionary:
	if typeof(profile.story.get(chapter)) != TYPE_DICTIONARY:
		profile.story[chapter] = new_chapter()
	return profile.story[chapter]


## Where the Story roadmap of a chapter is ("" when it hasn't started).
func story_current(chapter: String) -> String:
	return profile.story.get(chapter, {}).get("current", "")


func set_story_current(chapter: String, task_id: String) -> void:
	_chapter(chapter).current = task_id
	save_profile()
	profile_changed.emit()


func setting(key: String, default = null):
	return profile.settings.get(key, default)


func set_setting(key: String, value) -> void:
	profile.settings[key] = value
	save_profile()
	profile_changed.emit()


## Open World layout (phase 6): a list of {item, transform} entries. A changed
## desk is stamped, so the newest of two devices' desks wins. One that wasn't
## touched changes nothing: Open World saves as it closes, and the account's
## newer desk may have come in while an older one was on screen.
func save_world_layout(layout: Array) -> void:
	var desk := _tidy_desk(layout)
	if problem == "" and (_same_desk(desk, _desk_seen) or _same_desk(desk, profile.open_world.layout)):
		return
	_desk_seen = desk
	profile.open_world.layout = desk.duplicate(true)
	profile.open_world.saved_at = _next_stamp()
	save_profile()


func load_world_layout() -> Array:
	_desk_seen = profile.open_world.layout.duplicate(true)
	return profile.open_world.layout.duplicate(true)


## The desk with its numbers rounded to a tenth of a millimeter, about half the
## size (the account takes 256 KB). An item with no real place (a number that
## isn't one) is left out: the save couldn't be read back.
static func _tidy_desk(layout: Array) -> Array:
	return layout.map(_rounded).filter(_all_real)


static func _rounded(value):
	match typeof(value):
		TYPE_FLOAT:
			return roundf(value * 10000.0) / 10000.0
		TYPE_ARRAY:
			return value.map(_rounded)
		TYPE_DICTIONARY:
			var out := {}
			for key in value:
				out[key] = _rounded(value[key])
			return out
	return value


static func _all_real(value) -> bool:
	match typeof(value):
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_ARRAY:
			return value.all(_all_real)
		TYPE_DICTIONARY:
			return value.values().all(_all_real)
	return true


## The same desk, give or take what loading and rounding move things.
static func _same_desk(a, b) -> bool:
	if _same_kind(a, 1.0) and _same_kind(b, 1.0):
		return absf(a - b) < 0.001
	if typeof(a) != typeof(b):
		return false
	if typeof(a) == TYPE_ARRAY:
		return a.size() == b.size() and range(a.size()).all(func(i) -> bool: return _same_desk(a[i], b[i]))
	if typeof(a) == TYPE_DICTIONARY:
		return a.size() == b.size() and a.keys().all(func(key) -> bool: return b.has(key) and _same_desk(a[key], b[key]))
	return a == b


func _on_module_completed(module_id: String, score: int, duration_s: int) -> void:
	var manager := get_node_or_null("/root/TrainingManager")
	var attempts: int = manager.attempts if manager else 1
	var mode: String = manager.play_mode if manager and manager.play_mode != "" else MODE_FREE_PLAY
	var chapter: String = manager.story_chapter if manager else ""
	record_task_result(module_id, score, duration_s, attempts, mode, chapter, manager.hints if manager else 0)
