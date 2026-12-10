extends Node
## The SaveService autoload: the one place the game saves and loads progress.
##
## Menus and missions only call this. It keeps the profile (the save) in memory
## and writes it through a backend: the local file now (local_save_backend.gd),
## the OCS server in phase 5. Swapping the backend changes nothing else.
##
## Finished missions are recorded on their own: this listens to the
## TrainingManager's module_completed signal.
##
## The save's shape (schema_version 2):
##   learner_uid   the OCS account it belongs to, or null when playing locally
##   free_play     task id -> {best_score, last_score, attempts, completions,
##                 best_time_s, completed_at}: results from Free Play only; the
##                 same ids the training API uses
##   story         chapter ("irl" / "cloud" / "bridge") -> {current, completed,
##                 results}: the task the roadmap is on, the tasks finished in
##                 Story (in order), and their results (same fields as above)
##
## Phase 9: Free Play and Story keep their own progress. Finishing a task in
## Free Play never ticks a Story step, and finishing it in Story never changes
## its Free Play best. The menu says which mode started a task
## (TrainingManager.play_mode and story_chapter), and the result is recorded
## under that mode. A task started any other way counts as Free Play.
##   open_world    {layout: [], unlocked_items: []} (phase 6)
##   settings      {input, comfort, pointer_hand}, plus reduce_motion and
##                 reduce_transparency ("on" or "off") once they are set

const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const SCHEMA_VERSION := 2
const StoryMapScript := preload("res://scripts/menus/story_map.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")

## The two modes a task can be played in.
const MODE_STORY := "story"
const MODE_FREE_PLAY := "free_play"
## The chapters a fresh save has.
const CHAPTERS := ["irl", "cloud", "bridge"]

## The profile changed (a task was recorded, a setting changed, a save loaded).
signal profile_changed

var backend = null
var profile: Dictionary = {}


func _ready() -> void:
	if backend == null:
		use_backend(LocalSaveBackend.new())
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
		"open_world": {"layout": [], "unlocked_items": []},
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
static func upgrade(data: Dictionary, chapter_tasks := {}) -> Dictionary:
	var fresh := new_profile()
	var out := data.duplicate(true)
	if int(out.get("schema_version", 1)) < 2:
		_upgrade_from_1(out, chapter_tasks)
	for key in fresh:
		if not out.has(key) or typeof(out[key]) != typeof(fresh[key]):
			out[key] = fresh[key]
		elif typeof(fresh[key]) == TYPE_DICTIONARY:
			for sub in fresh[key]:
				if not out[key].has(sub):
					out[key][sub] = fresh[key][sub]
	for chapter in out.story:
		if typeof(out.story[chapter]) != TYPE_DICTIONARY:
			out.story[chapter] = new_chapter()
		for key in new_chapter():
			if typeof(out.story[chapter].get(key)) != typeof(new_chapter()[key]):
				out.story[chapter][key] = new_chapter()[key]
	out.schema_version = SCHEMA_VERSION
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
	profile = upgrade(data, chapter_tasks() if int(data.get("schema_version", SCHEMA_VERSION)) < 2 else {})
	profile_changed.emit()


## Each Story chapter's task ids in roadmap order, from data/story.json.
static func chapter_tasks() -> Dictionary:
	var map = StoryMapScript.load_from(ModuleRegistry.load_from())
	var out := {}
	for c in map.chapters:
		out[c.id] = map.tasks_of(c.id).map(func(t) -> String: return t.id)
	return out


func save_profile() -> bool:
	profile.updated_at = Time.get_datetime_string_from_system(true) + "Z"
	return backend.save_data(profile) if backend else false


## Records one finished task under the mode it was played in: keeps the best
## score and fastest time, the last score, and adds up attempts and
## completions. A Story result also marks the task done in its chapter.
## Saves straight away.
func record_task_result(task_id: String, score: int, duration_s: int, attempts: int,
		mode := MODE_FREE_PLAY, chapter := "") -> void:
	var tasks: Dictionary = profile.free_play
	if mode == MODE_STORY and chapter != "":
		var progress := _chapter(chapter)
		tasks = progress.results
		if not progress.completed.has(task_id):
			progress.completed.append(task_id)
	var entry: Dictionary = tasks.get(task_id, {
		"best_score": 0, "last_score": 0, "attempts": 0, "completions": 0, "best_time_s": 0, "completed_at": ""})
	entry.best_score = maxi(int(entry.best_score), score)
	entry.last_score = score
	entry.attempts = int(entry.attempts) + attempts
	entry.completions = int(entry.completions) + 1
	entry.best_time_s = duration_s if int(entry.best_time_s) == 0 else mini(int(entry.best_time_s), duration_s)
	entry.completed_at = Time.get_datetime_string_from_system(true) + "Z"
	tasks[task_id] = entry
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


## Clears every chapter's Story progress (where the roadmap is, what's done).
## Free Play's results stay.
func reset_story() -> void:
	for chapter in profile.story:
		profile.story[chapter] = new_chapter()
	save_profile()
	profile_changed.emit()


## Clears every Free Play result. Story progress stays.
func reset_free_play() -> void:
	profile.free_play = {}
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


## Open World layout (phase 6): a list of {item, transform} entries.
func save_world_layout(layout: Array) -> void:
	profile.open_world.layout = layout.duplicate(true)
	save_profile()


func load_world_layout() -> Array:
	return profile.open_world.layout.duplicate(true)


func _on_module_completed(module_id: String, score: int, duration_s: int) -> void:
	var manager := get_node_or_null("/root/TrainingManager")
	var attempts: int = manager.attempts if manager else 1
	var mode: String = manager.play_mode if manager and manager.play_mode != "" else MODE_FREE_PLAY
	var chapter: String = manager.story_chapter if manager else ""
	record_task_result(module_id, score, duration_s, attempts, mode, chapter)
