extends SceneTree
## SaveService checks (Phase 1, step 3). Uses a throwaway save file under
## user://, never the real one.
##
##   godot --headless --script res://tests/run_save_tests.gd

const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const TrainingManagerScript := preload("res://scripts/training_manager.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")
const StoryMap := preload("res://scripts/menus/story_map.gd")
const Progress := preload("res://scripts/progress/progress.gd")

const TEST_PATH := "user://test_ocsvr_save.json"
const MISSION := "build_computer.identify_components"

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node
var saves: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	manager = root.get_node_or_null("TrainingManager")
	if manager == null:
		manager = TrainingManagerScript.new()
		manager.name = "TrainingManager"
		root.add_child(manager)
	manager.use_registry(ModuleRegistry.load_from())
	manager.auto_advance = false
	saves = root.get_node_or_null("SaveService")
	if saves == null:
		saves = SaveServiceScript.new()
		saves.name = "SaveService"
		root.add_child(saves)
	for test in [_test_fresh_profile, _test_record_keeps_best, _test_saved_and_reloaded,
			_test_bad_file_kept_and_fresh, _test_old_save_upgraded, _test_mission_end_recorded,
			_test_story_and_settings_saved, _test_world_layout_saved,
			_test_modes_kept_apart, _test_mission_end_records_its_mode, _test_v1_save_rebuilds_story,
			_test_v2_save_not_upgraded_again, _test_each_reset_clears_its_own_mode,
			_test_game_closed_while_saving, _test_odd_values_inside_a_save, _test_newer_save_keeps_its_version,
			_test_failed_save_says_so, _test_desk_is_stamped_when_it_changes, _test_untouched_desk_keeps_the_newer_one,
			_test_stars_come_from_the_best_score, _test_acts_say_how_far_they_are, _test_the_last_chapter_played,
			_test_a_streak_counts_school_days, _test_a_streak_over_new_year_and_clock_changes,
			_test_the_days_played_are_kept, _test_an_old_save_gets_the_lists, _test_an_old_save_has_its_days, _test_notes_and_endings_are_kept_once,
			_test_resets_keep_days_and_notes, _test_the_result_before_this_one,
			_test_assigned_work_is_not_in_the_save, _test_a_crash_fails_a_suite]:
		_clear()
		saves.use_backend(LocalSaveBackend.new(TEST_PATH))
		await test.call()
	_clear()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


func _clear() -> void:
	for suffix in ["", ".tmp", ".bak", ".bad"]:
		if FileAccess.file_exists(TEST_PATH + suffix):
			DirAccess.remove_absolute(TEST_PATH + suffix)


func _test_fresh_profile() -> void:
	var p: Dictionary = saves.profile
	check("a new player gets a fresh profile in the current shape",
		p.schema_version == 2 and p.learner_uid == null and p.free_play.is_empty()
		and p.story.has("irl") and p.story.has("cloud") and p.open_world.layout.is_empty())
	check("nothing is done yet", not saves.is_task_done(MISSION) and saves.task_progress(MISSION).is_empty())


func _test_record_keeps_best() -> void:
	saves.record_task_result(MISSION, 70, 120, 4)
	saves.record_task_result(MISSION, 90, 150, 2)
	saves.record_task_result(MISSION, 80, 95, 3)
	var t: Dictionary = saves.task_progress(MISSION)
	check("the best score is kept", t.best_score == 90, t)
	check("the last score is the newest", t.last_score == 80, t)
	check("attempts and completions add up", t.attempts == 9 and t.completions == 3, t)
	check("the fastest time is kept", t.best_time_s == 95, t)
	check("the task counts as done", saves.is_task_done(MISSION))


func _test_saved_and_reloaded() -> void:
	saves.record_task_result(MISSION, 85, 60, 1)
	check("recording a task writes the save file", FileAccess.file_exists(TEST_PATH))
	check("no half-written .tmp file is left", not FileAccess.file_exists(TEST_PATH + ".tmp"))
	var again = SaveServiceScript.new()
	again.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a restarted game loads the same progress", again.task_progress(MISSION).get("best_score") == 85,
		again.task_progress(MISSION))
	again.free()


func _test_bad_file_kept_and_fresh() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string("{ this is not json")
	f.close()
	saves.load_profile()
	check("a broken save starts a fresh profile", saves.profile.free_play.is_empty())
	check("the broken file is kept as .bad", FileAccess.file_exists(TEST_PATH + ".bad"))


func _test_old_save_upgraded() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"tasks": {MISSION: {"best_score": 50}}, "future_field": 7}))
	f.close()
	saves.load_profile()
	var p: Dictionary = saves.profile
	check("an older save keeps its progress (as Free Play)", p.free_play[MISSION].best_score == 50, p.free_play)
	check("missing parts are filled in", p.schema_version == 2 and p.story.has("bridge") and p.settings.has("input"), p)
	check("unknown keys from a newer game are kept", p.get("future_field") == 7)


func _test_mission_end_recorded() -> void:
	manager.begin(MISSION)
	manager.note_grab()
	manager.note_mistake()
	manager.complete()
	var t: Dictionary = saves.task_progress(MISSION)
	check("finishing a mission records it on its own", t.get("completions") == 1 and t.get("attempts") == 2, t)
	check("its score is the mission's score", t.get("best_score") == manager.score, [t, manager.score])


func _test_story_and_settings_saved() -> void:
	saves.set_story_current("irl", MISSION)
	saves.set_setting("input", "hands")
	var again = SaveServiceScript.new()
	again.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("the Story roadmap position is saved", again.story_current("irl") == MISSION)
	check("settings are saved", again.setting("input") == "hands")
	check("an unknown chapter has no position", again.story_current("nope") == "")
	again.free()


func _test_world_layout_saved() -> void:
	saves.save_world_layout([{"item": "tool_rack", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.4, 0, -1.2]}])
	var again = SaveServiceScript.new()
	again.use_backend(LocalSaveBackend.new(TEST_PATH))
	var layout: Array = again.load_world_layout()
	check("the Open World layout is saved", layout.size() == 1 and layout[0].item == "tool_rack", layout)
	again.free()


# --- Phase 9: Story and Free Play keep their own progress --------------------

const STORY_TASK := "setup_pc.unbox"


func _test_modes_kept_apart() -> void:
	saves.record_task_result(STORY_TASK, 70, 60, 2)
	check("a Free Play finish is a Free Play result", saves.is_task_done(STORY_TASK) and saves.task_progress(STORY_TASK).best_score == 70)
	check("and doesn't tick the Story step", not saves.is_story_done("irl", STORY_TASK))
	saves.record_task_result(STORY_TASK, 95, 40, 1, "story", "irl")
	check("a Story finish ticks the Story step", saves.is_story_done("irl", STORY_TASK)
		and saves.story_result("irl", STORY_TASK).best_score == 95, saves.profile.story.irl)
	check("and doesn't change the Free Play best", saves.task_progress(STORY_TASK).best_score == 70
		and saves.task_progress(STORY_TASK).completions == 1, saves.task_progress(STORY_TASK))
	saves.record_task_result(STORY_TASK, 80, 40, 1, "story", "irl")
	check("a step done twice is listed once", saves.profile.story.irl.completed == [STORY_TASK], saves.profile.story.irl.completed)
	check("a Story finish in one chapter isn't done in another", not saves.is_story_done("cloud", STORY_TASK))


func _test_mission_end_records_its_mode() -> void:
	manager.play_mode = "story"
	manager.story_chapter = "irl"
	manager.begin(STORY_TASK)
	manager.note_grab()
	manager.complete()
	check("a mission started from the roadmap is saved in Story Mode",
		saves.is_story_done("irl", STORY_TASK) and not saves.is_task_done(STORY_TASK), saves.profile)
	manager.play_mode = "free_play"
	manager.story_chapter = ""
	manager.begin(MISSION)
	manager.note_grab()
	manager.complete()
	check("one started from Free Play is saved in Free Play", saves.is_task_done(MISSION) and not saves.is_story_done("irl", MISSION))
	manager.play_mode = ""
	manager.begin("setup_pc.power_on")
	manager.note_grab()
	manager.complete()
	check("one opened any other way counts as Free Play", saves.is_task_done("setup_pc.power_on"))


## A schema 1 save: one result per task, shared by both modes.
func _test_v1_save_rebuilds_story() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"schema_version": 1,
		"tasks": {"setup_pc.unbox": {"best_score": 80}, "setup_pc.connect_peripherals": {"best_score": 90},
			"setup_pc.power_on": {"best_score": 60}, MISSION: {"best_score": 50}},
		"story": {"irl": {"current": "setup_pc.connect_peripherals"}, "cloud": {"current": ""}, "bridge": {"current": ""}}}))
	f.close()
	saves.load_profile()
	var p: Dictionary = saves.profile
	check("an old save becomes schema 2", p.schema_version == 2 and not p.has("tasks"), p.keys())
	check("every old result is kept as a Free Play result", p.free_play.size() == 4 and p.free_play["setup_pc.power_on"].best_score == 60, p.free_play)
	check("Story is rebuilt from where the roadmap was: done up to and including the current step",
		p.story.irl.completed == ["setup_pc.unbox", "setup_pc.connect_peripherals"] and p.story.irl.current == "setup_pc.connect_peripherals",
		p.story.irl)
	check("with their results", p.story.irl.results["setup_pc.connect_peripherals"].best_score == 90, p.story.irl.results)
	check("a step after the current one isn't done in Story, even with an old result",
		not saves.is_story_done("irl", "setup_pc.power_on"))
	check("a chapter that hadn't started has nothing done", p.story.cloud.completed.is_empty())


func _test_v2_save_not_upgraded_again() -> void:
	saves.record_task_result(STORY_TASK, 90, 30, 1, "story", "irl")
	saves.set_story_current("irl", "setup_pc.connect_peripherals")
	var again = SaveServiceScript.new()
	again.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a new save loads as it was: Story stays Story, Free Play stays empty",
		again.is_story_done("irl", STORY_TASK) and not again.is_task_done(STORY_TASK) and again.story_current("irl") == "setup_pc.connect_peripherals")
	again.free()


func _test_each_reset_clears_its_own_mode() -> void:
	saves.record_task_result(MISSION, 90, 30, 1)
	saves.record_task_result(STORY_TASK, 90, 30, 1, "story", "irl")
	saves.set_story_current("irl", STORY_TASK)
	saves.reset_story()
	check("Reset Story clears the roadmap", not saves.is_story_done("irl", STORY_TASK) and saves.story_current("irl") == "")
	check("and keeps Free Play", saves.is_task_done(MISSION))
	saves.record_task_result(STORY_TASK, 90, 30, 1, "story", "irl")
	saves.reset_free_play()
	check("Reset Free Play clears Free Play's scores", not saves.is_task_done(MISSION))
	check("and keeps Story", saves.is_story_done("irl", STORY_TASK))
	var again = SaveServiceScript.new()
	again.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("a reset is saved", not again.is_task_done(MISSION) and again.is_story_done("irl", STORY_TASK))
	again.free()


# --- the save file itself: closed mid-save, damaged, odd, or a full disk ----------

## Closing the game (or a flat battery) in the middle of a save leaves the new
## save as .tmp with the old one moved aside, or half a file: neither may cost
## the player their progress.
func _test_game_closed_while_saving() -> void:
	saves.record_task_result(MISSION, 85, 60, 1)
	saves.record_task_result(STORY_TASK, 90, 30, 1, "story", "irl")
	DirAccess.rename_absolute(TEST_PATH, TEST_PATH + ".tmp")
	saves.load_profile()
	check("only the .tmp is left: it's loaded", saves.is_task_done(MISSION) and saves.is_story_done("irl", STORY_TASK), saves.profile.free_play.keys())
	saves.record_task_result("setup_pc.power_on", 70, 30, 1)
	var text := FileAccess.get_file_as_string(TEST_PATH)
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string(text.left(text.length() / 2))
	f.close()
	saves.load_profile()
	check("half a save file: the save before it is loaded", saves.is_task_done(MISSION) and saves.is_story_done("irl", STORY_TASK), saves.profile.free_play.keys())
	check("and the broken one is kept as .bad", FileAccess.file_exists(TEST_PATH + ".bad"))
	saves.save_profile()
	f = FileAccess.open(TEST_PATH + ".tmp", FileAccess.WRITE)
	f.store_string("{\"free_play\": {")
	f.close()
	saves.load_profile()
	check("a cut off .tmp beside a good save is ignored", saves.is_task_done(MISSION))


## Values of the wrong kind inside a save (a damaged or hand edited file) cost
## only that value, never the task or the rest of the save.
func _test_odd_values_inside_a_save() -> void:
	for text in ['{"schema_version":2,"free_play":{"setup_pc.unbox":5}}', '{"schema_version":2,"free_play":{"setup_pc.unbox":{}}}',
			'{"schema_version":2,"free_play":{"setup_pc.unbox":{"best_score":"high"}},"story":{"irl":{"completed":[3],"results":{"setup_pc.unbox":7}}}}',
			'{"schema_version":2,"free_play":null,"story":[],"settings":3,"open_world":{"layout":"no"}}']:
		var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		saves.load_profile()
		var odd: Dictionary = saves.profile.free_play.duplicate(true)
		if typeof(saves.profile.open_world.layout) == TYPE_ARRAY and not odd.values().any(func(r) -> bool: return typeof(r) != TYPE_DICTIONARY or typeof(r.get("best_score")) not in [TYPE_INT, TYPE_FLOAT]) \
				and typeof(saves.profile.story.irl.results.get(STORY_TASK, {})) == TYPE_DICTIONARY:
			saves.record_task_result(STORY_TASK, 50, 5, 1)
			saves.record_task_result(STORY_TASK, 60, 5, 1, "story", "irl")
		check("an odd save still records the task: " + text.left(70), typeof(saves.profile.free_play.get(STORY_TASK)) == TYPE_DICTIONARY
			and saves.task_progress(STORY_TASK).get("best_score", 0) == 50 and saves.story_result("irl", STORY_TASK).get("best_score", 0) == 60, odd)
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string('{"schema_version":"x","story":{"irl":{"current":"","completed":["setup_pc.unbox"],"results":{"setup_pc.unbox":{"best_score":90}}}},"free_play":{}}')
	f.close()
	saves.load_profile()
	check("a save whose version can't be read keeps its Story progress", saves.is_story_done("irl", STORY_TASK), saves.profile.story)


func _test_newer_save_keeps_its_version() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string('{"schema_version":3,"free_play":{},"badges":{"first":1}}')
	f.close()
	saves.load_profile()
	saves.set_setting("comfort", "seated")
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_PATH))
	check("an older game doesn't stamp a newer game's save as its own version", int(kept.schema_version) == 3 and kept.has("badges"), kept.schema_version)


## The device can't write the save (full, or not allowed): the player is told,
## and told again when it works.
func _test_failed_save_says_so() -> void:
	var said := []
	if saves.has_signal("problem_changed"):
		saves.connect("problem_changed", func(why: String) -> void: said.append(why))
	saves.use_backend(LocalSaveBackend.new("user://no_such_folder/save.json"))
	var ok: bool = saves.save_profile()
	check("a save the device can't write says so", not ok and said.size() == 1 and said[0].contains("can't save"), [ok, said])
	saves.use_backend(LocalSaveBackend.new(TEST_PATH))
	saves.save_profile()
	check("and the message goes away once it can", said.size() == 2 and said[1] == "", said)


## The desk is stamped when it's changed, so the newest of two devices' desks
## can be told apart. Looking at it isn't a change.
func _test_desk_is_stamped_when_it_changes() -> void:
	var cpu := {"item": "cpu", "uid": "i1", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.123456789, 0.9, -0.5]}
	saves.save_world_layout([cpu])
	var first: String = str(saves.profile.open_world.get("saved_at", ""))
	check("a changed desk is stamped", first != "", saves.profile.open_world)
	await create_timer(0.02).timeout
	saves.save_world_layout(saves.load_world_layout())
	check("the same desk again keeps its stamp", first != "" and str(saves.profile.open_world.get("saved_at")) == first, [first, saves.profile.open_world.get("saved_at")])
	check("places are kept to a tenth of a millimeter", saves.load_world_layout()[0].transform[9] == 0.1235, saves.load_world_layout()[0].transform)
	saves.save_world_layout([cpu, {"item": "ssd", "transform": [NAN, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]}])
	check("an item with no real place is left out, not the rest of the desk", saves.load_world_layout().size() == 1, saves.load_world_layout())


## Open World opened with the old desk while the account's newer one was still
## on its way: leaving without touching anything keeps the newer one.
func _test_untouched_desk_keeps_the_newer_one() -> void:
	saves.save_world_layout([{"item": "power_strip", "uid": "i1", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.1, 0.92, -0.3]}])
	var world: Node = load("res://scenes/open_world/open_world.tscn").instantiate()
	root.add_child(world)
	for i in 4:
		await physics_frame
	# What the cloud sync does when the account's save comes in.
	var three := []
	for i in 3:
		three.append({"item": "power_strip", "uid": "i%d" % (i + 1), "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.3 * i, 0.92, -0.3]})
	saves.profile.open_world = {"layout": three, "unlocked_items": [], "saved_at": "2999-01-01T00:00:00.000Z"}
	var had: int = world.items().size()
	world.save_layout()
	check("an untouched desk doesn't replace the newer one that came in meanwhile", had == 1 and saves.load_world_layout().size() == 3, [had, saves.load_world_layout().size()])
	world.queue_free()
	await process_frame


# --- progress: stars, acts and days, worked out from the save ----------------

func _test_stars_come_from_the_best_score() -> void:
	var got := [100, 90, 80, 79, 70, 0].map(func(score) -> int: return Progress.stars({"best_score": score}))
	check("100 is three stars, 80 and up two, any finish one", got == [3, 2, 2, 1, 1, 1], got)
	check("a task that was never finished has none", Progress.stars({}) == 0)
	saves.record_task_result(STORY_TASK, 100, 60, 1, "story", "irl")
	saves.record_task_result("setup_pc.power_on", 80, 60, 1, "story", "irl")
	saves.record_task_result("setup_pc.go_online", 100, 60, 1)
	check("a chapter adds up its Story stars, out of three for each of its 22 tasks", Progress.star_total(saves.profile, "irl") == [5, 66], Progress.star_total(saves.profile, "irl"))
	check("planned tasks aren't counted", Progress.star_total(saves.profile, "cloud") == [0, 15], Progress.star_total(saves.profile, "cloud"))
	check("a chapter that doesn't exist has none", Progress.star_total(saves.profile, "nope") == [0, 0])
	# A save from before stars has them at once: they're only read from the scores.
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string('{"schema_version":2,"free_play":{},"story":{"irl":{"current":"","completed":["setup_pc.unbox"],"results":{"setup_pc.unbox":{"best_score":90}}}}}')
	f.close()
	saves.load_profile()
	check("an old save shows its stars", Progress.star_total(saves.profile, "irl") == [2, 66], Progress.star_total(saves.profile, "irl"))


func _test_acts_say_how_far_they_are() -> void:
	var map = StoryMap.load_from(ModuleRegistry.load_from())
	var acts := Progress.acts(map, saves.profile)
	check("there are six acts to play: four in IRL, two in the Cloud", acts.map(func(a) -> Array: return [a.chapter, a.number]) ==
		[["irl", 1], ["irl", 2], ["irl", 3], ["irl", 4], ["cloud", 1], ["cloud", 2]], acts)
	check("none is done in a new save", not acts.any(func(a) -> bool: return a.done or a.date != "" or a.stars != 0) and acts[0].out_of == 12, acts[0])
	var tasks: Array = map.chapter("irl").acts[0].tasks.map(func(t) -> String: return t.id)
	for id in tasks:
		saves.record_task_result(id, 100, 60, 1)
	check("Free Play never finishes an act", not Progress.acts(map, saves.profile)[0].done)
	for id in tasks.slice(0, 3):
		saves.record_task_result(id, 100, 60, 1, "story", "irl")
	acts = Progress.acts(map, saves.profile)
	check("one task short isn't done, but has its stars", not acts[0].done and acts[0].stars == 9, acts[0])
	saves.record_task_result(tasks[3], 90, 60, 1, "story", "irl")
	saves.profile.story.irl.results[tasks[1]].completed_at = "2027-03-04T12:00:00.000Z"
	for id in [tasks[0], tasks[2], tasks[3]]:
		saves.profile.story.irl.results[id].completed_at = "2027-03-02T12:00:00.000Z"
	acts = Progress.acts(map, saves.profile)
	check("the last task finishes the act, with its stars and the newest day", acts[0].done and acts[0].stars == 11 and acts[0].out_of == 12
		and acts[0].title == "Act 1: Set up a pre-built PC" and acts[0].date == Progress.local_date("2027-03-04T12:00:00.000Z"), acts[0])
	check("the other acts stay as they were", not acts[1].done and acts[1].date == "")
	# The save's times are UTC; the badge shows the player's own day.
	check("an evening in California is still that day", Progress.local_date("2026-12-24T04:30:00.000Z", -480) == "2026-12-23", Progress.local_date("2026-12-24T04:30:00.000Z", -480))
	check("a morning in India is already the next", Progress.local_date("2026-12-31T20:00:00Z", 330) == "2027-01-01", Progress.local_date("2026-12-31T20:00:00Z", 330))
	check("no time gives no day", Progress.local_date("") == "" and Progress.local_date("yesterday, at noon") == "")


func _test_the_last_chapter_played() -> void:
	check("nobody has played a chapter yet", Progress.last_chapter(saves.profile) == "")
	saves.record_task_result(MISSION, 100, 60, 1)
	check("Free Play isn't a chapter", Progress.last_chapter(saves.profile) == "")
	saves.record_task_result(STORY_TASK, 100, 60, 1, "story", "irl")
	saves.record_task_result("cloud_internet.follow_a_packet", 100, 60, 1, "story", "cloud")
	saves.profile.story.irl.results[STORY_TASK].completed_at = "2026-12-22T10:00:00.000Z"
	check("it's the one with the newest finished task", Progress.last_chapter(saves.profile) == "cloud")
	saves.profile.story.irl.results[STORY_TASK].completed_at = "2999-12-22T10:00:00.000Z"
	check("whichever comes first in the save", Progress.last_chapter(saves.profile) == "irl")


## December 23, 2026 is a Wednesday.
func _test_a_streak_counts_school_days() -> void:
	for t in [
		["no days", [], "2026-12-23", 0],
		["only today", ["2026-12-23"], "2026-12-23", 1],
		["the same day twice", ["2026-12-23", "2026-12-23"], "2026-12-23", 1],
		["three days in a row, in any order", ["2026-12-23", "2026-12-21", "2026-12-22"], "2026-12-23", 3],
		["today not played yet", ["2026-12-21", "2026-12-22"], "2026-12-23", 2],
		["yesterday missed", ["2026-12-20", "2026-12-21"], "2026-12-23", 0],
		["Friday then Monday", ["2026-12-18", "2026-12-21"], "2026-12-21", 2],
		["Thursday then Monday", ["2026-12-17", "2026-12-21"], "2026-12-21", 1],
		["Friday, looked at on Sunday", ["2026-12-17", "2026-12-18"], "2026-12-20", 2],
		["Friday, looked at on Monday before playing", ["2026-12-17", "2026-12-18"], "2026-12-21", 2],
		["Friday, looked at on Tuesday", ["2026-12-17", "2026-12-18"], "2026-12-22", 0],
		["a Saturday that was played counts", ["2026-12-18", "2026-12-19", "2026-12-21"], "2026-12-21", 3],
		["a day from a wrong clock", ["2026-12-22", "2026-12-23", "2099-01-01"], "2026-12-23", 2],
		["things that aren't dates", ["2026-12-23", "2026-13-40", "soon", 7, null, "2026-12-2x"], "2026-12-23", 1],
		["a today that isn't a date", ["2026-12-23"], "", 0],
	]:
		var got: int = Progress.streak(t[1], t[2])
		check("streak, %s: %d" % [t[0], t[3]], got == t[3], got)


## Counted in calendar days: a new year, a leap day, or the 23 and 25 hour days
## of a clock change neither break a streak nor add to it.
func _test_a_streak_over_new_year_and_clock_changes() -> void:
	for t in [
		["New Year on a Friday, then Monday", ["2026-12-30", "2026-12-31", "2027-01-01", "2027-01-04"], "2027-01-04", 4],
		["Friday December 31, then Monday January 3", ["2027-12-31", "2028-01-03"], "2028-01-03", 2],
		["the weekend clocks go forward (March 14, 2027)", ["2027-03-12", "2027-03-15"], "2027-03-15", 2],
		["the weekend clocks go back (November 7, 2027)", ["2027-11-05", "2027-11-08"], "2027-11-08", 2],
		["the weekend European clocks go forward (March 28, 2027)", ["2027-03-26", "2027-03-29"], "2027-03-29", 2],
		["a leap day", ["2028-02-28", "2028-02-29", "2028-03-01"], "2028-03-01", 3],
		["a Thursday missed over New Year", ["2026-12-30", "2027-01-01"], "2027-01-01", 1],
	]:
		var got: int = Progress.streak(t[1], t[2])
		check("streak over %s: %d" % [t[0], t[3]], got == t[3], got)
	check("each day is one more than the last, for 800 days", range(800).all(func(i) -> bool:
		return Progress.day_number(Time.get_date_string_from_unix_time((20000 + i) * 86400)) == 20000 + i))
	check("a day that never was isn't a date", Progress.day_number("2027-02-29") == 0 and Progress.day_number("2026-00-10") == 0 and Progress.day_number("2028-02-29") > 0)


# --- the save's activity: days played, lab notes, endings seen ---------------

func _test_the_days_played_are_kept() -> void:
	var real: Callable = saves.today
	check("today is this computer's own date", real.call() == Time.get_date_string_from_system(), real.call())
	check("a new save has no days", saves.activity("days") == [])
	saves.today = func() -> String: return "2026-12-22"
	saves.record_task_result(MISSION, 70, 60, 1)
	saves.record_task_result(STORY_TASK, 70, 60, 1, "story", "irl")
	saves.today = func() -> String: return "2026-12-21"
	saves.record_task_result(MISSION, 70, 60, 1)
	saves.set_setting("comfort", "seated")
	var again = SaveServiceScript.new()
	again.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("finishing a task in either mode keeps the day, once, and it's saved", again.activity("days") == ["2026-12-21", "2026-12-22"], again.activity("days"))
	again.free()
	saves.today = func() -> String: return "1970-01-01"
	saves.record_task_result(MISSION, 70, 60, 1)
	check("a headset whose clock was never set adds no day", saves.activity("days").size() == 2, saves.activity("days"))
	saves.profile.activity.days = range(500).map(func(i) -> String: return Time.get_date_string_from_unix_time((20000 + i) * 86400))
	saves.today = func() -> String: return Time.get_date_string_from_unix_time(20500 * 86400)
	saves.record_task_result(MISSION, 70, 60, 1)
	check("only the newest 400 days are kept", saves.activity("days").size() == 400 and saves.activity("days")[-1] == saves.today.call()
		and saves.activity("days")[0] == Time.get_date_string_from_unix_time(20101 * 86400), [saves.activity("days").size(), saves.activity("days")[0]])
	saves.today = real


## A save from before days were kept has no list of them, but it does say when each
## task was last finished. Those are its days, so the days line and an ending
## agree with the badges beside them.
func _test_an_old_save_has_its_days() -> void:
	var load_it := func(text: String) -> void:
		var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		saves.load_profile()
	var old := '{"schema_version":2,"updated_at":"2026-12-15T20:00:00.000Z","free_play":{"build_computer.install_ram":{"completed_at":"2026-12-03T20:00:00.000Z"},"setup_pc.go_online":{"completed_at":""}},' \
		+ '"story":{"irl":{"current":"","completed":["setup_pc.unbox","setup_pc.power_on"],"results":{"setup_pc.unbox":{"completed_at":"2026-12-06T20:00:00.000Z"},"setup_pc.power_on":{"completed_at":"2026-12-06T20:10:00.000Z"},"setup_pc.go_online":{"completed_at":"1970-01-01T20:00:00Z"}}}}%s}'
	var want := ["2026-12-03T20:00:00.000Z", "2026-12-06T20:00:00.000Z"].map(func(at) -> String: return Progress.local_date(at))
	load_it.call(old % "")
	check("a save from before days were kept has the days its missions were finished, each once", saves.activity("days") == want, saves.activity("days"))
	load_it.call(old % ',"activity":{"days":[],"notes":["two_ways"],"seen":[]}')
	check("also when an update gave it the empty list first", saves.activity("days") == want and saves.activity("notes") == ["two_ways"], saves.profile.activity)
	var real: Callable = saves.today
	saves.today = func() -> String: return "2026-12-24"
	saves.record_task_result(MISSION, 70, 60, 1)
	saves.record_task_result("build_computer.install_ram", 70, 60, 1)
	saves.today = real
	saves.load_profile()
	check("today comes after them, and a replay doesn't take its old day away", saves.activity("days") == want + ["2026-12-24"], saves.activity("days"))
	load_it.call(old % ',"activity":{"days":["2026-12-23"],"notes":[],"seen":[]}')
	check("a save that keeps its days stays as it is", saves.profile.activity == {"days": ["2026-12-23"], "notes": [], "seen": []}, saves.profile.activity)


func _test_an_old_save_gets_the_lists() -> void:
	for text in ['{"schema_version":2,"free_play":{"setup_pc.unbox":{"best_score":90}}}',
			'{"schema_version":1,"tasks":{"setup_pc.unbox":{"best_score":90}}}',
			'{"schema_version":2,"free_play":{"setup_pc.unbox":{"best_score":90}},"activity":[1]}',
			'{"schema_version":2,"free_play":{"setup_pc.unbox":{"best_score":90}},"activity":{"days":"2026-12-23","notes":null}}']:
		var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		saves.load_profile()
		check("an older or odd save loads with empty lists: " + text.right(50), saves.profile.get("activity") == {"days": [], "notes": [], "seen": []}
			and saves.is_task_done(STORY_TASK), saves.profile.get("activity"))
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string('{"schema_version":2,"free_play":{},"activity":{"days":["2026-12-23",5,"soon","2026-12-21","2026-12-23"],"notes":["same_switch",null],"seen":[],"stickers":["one"]}}')
	f.close()
	saves.load_profile()
	check("odd entries go, the rest stays, and so does a newer game's list", saves.profile.get("activity") ==
		{"days": ["2026-12-21", "2026-12-23"], "notes": ["same_switch"], "seen": [], "stickers": ["one"]}, saves.profile.get("activity"))


func _test_notes_and_endings_are_kept_once() -> void:
	check("a note is new the first time", saves.mark("notes", "two_ways") and saves.mark("notes", "no_router"))
	var stamped: String = saves.profile.updated_at
	await create_timer(0.02).timeout
	check("and only then: marking it again changes and saves nothing", not saves.mark("notes", "two_ways") and saves.profile.updated_at == stamped)
	check("an ending seen is kept in its own list", saves.mark("seen", "finale_irl"))
	var list: Array = saves.activity("notes")
	list.append("made_up")
	var again = SaveServiceScript.new()
	again.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("both are saved, and the list given out is a copy", again.activity("notes") == ["no_router", "two_ways"] and again.activity("seen") == ["finale_irl"]
		and saves.activity("notes").size() == 2, again.profile.activity)
	again.free()
	check("an empty id isn't kept", not saves.mark("notes", "") and saves.activity("notes").size() == 2)


func _test_resets_keep_days_and_notes() -> void:
	saves.record_task_result(STORY_TASK, 90, 30, 1, "story", "irl")
	saves.mark("notes", "two_ways")
	saves.mark("seen", "finale_irl")
	saves.mark("seen", "something_else")
	saves.reset_free_play()
	check("Reset Free Play touches none of the lists", saves.activity("days").size() == 1 and saves.activity("notes") == ["two_ways"] and saves.activity("seen").size() == 2, saves.profile.activity)
	saves.reset_story()
	check("Reset Story forgets the endings that were seen", saves.activity("seen") == ["something_else"], saves.activity("seen"))
	check("and keeps the days and the notes", saves.activity("days").size() == 1 and saves.activity("notes") == ["two_ways"], saves.profile.activity)
	var again = SaveServiceScript.new()
	again.use_backend(LocalSaveBackend.new(TEST_PATH))
	check("and that's saved", again.activity("seen") == ["something_else"], again.activity("seen"))
	again.free()


## The success panel compares a run with the best before it, which is gone from
## the save by the time the panel is drawn.
func _test_the_result_before_this_one() -> void:
	check("nothing before the first result", saves.last_before == {})
	saves.record_task_result(MISSION, 70, 60, 1)
	check("a first run has nothing before it", saves.last_before == {}, saves.last_before)
	saves.record_task_result(MISSION, 90, 41, 1)
	check("a faster run still knows the old best", saves.last_before.get("best_time_s") == 60 and saves.last_before.get("best_score") == 70, saves.last_before)
	saves.record_task_result(MISSION, 90, 80, 1)
	check("a slower one too", saves.last_before.get("best_time_s") == 41 and saves.task_progress(MISSION).best_time_s == 41, saves.last_before)
	saves.record_task_result(MISSION, 90, 30, 1, "story", "irl")
	check("Story and Free Play each have their own", saves.last_before == {}, saves.last_before)
	saves.record_task_result(MISSION, 90, 20, 1)
	check("and Free Play's is still there", saves.last_before.get("best_time_s") == 41, saves.last_before)
	var seen := []
	var look := func(_id: String, _score: int, _time: int) -> void: seen.append(saves.last_before.get("best_time_s"))
	manager.play_mode = "free_play"
	manager.module_completed.connect(look)
	manager.begin(MISSION)
	manager.note_grab()
	manager.complete()
	manager.module_completed.disconnect(look)
	check("a mission that ends can read it as it draws its panel", seen == [20], seen)
	saves.load_profile()
	check("another save doesn't inherit it", saves.last_before == {}, saves.last_before)


## A test that crashes prints a script error and stops. The suite it's in must
## fail, not say ALL PASSED.
## What's assigned and what waits to be sent have files of their own: the saved
## game, which syncs, never has them. The practice mission still counts as any
## other in the save.
func _test_assigned_work_is_not_in_the_save() -> void:
	var list: Node = root.get_node("OcsAccount").assignments
	list.list_path_format = "user://test_ocsvr_assigned_%s.json"
	list._uid = "a/b:c"
	list.checked_at = 1798142400.0
	list.items = list.read_list([{"id": 3, "mission_id": "build_computer.install_ram", "class_name": "Period 3", "note": "Before Friday", "min_score": 80,
		"due_at": "2026-12-25T23:00:00Z", "status": "below", "best_score": 60},
		{"id": 4, "mission_id": MISSION, "class_name": "Period 3", "min_score": 80, "status": "todo", "best_score": null}], manager.registry)
	check("a mission that was never played has no best score", list.items[1].best_score == -1, list.items[1])
	var had: Array = list.items
	list._keep()
	saves.record_task_result("build_computer.install_ram", 85, 30, 2)
	var text := FileAccess.get_file_as_string(TEST_PATH)
	check("the save has the practice mission's result and stars", saves.task_progress("build_computer.install_ram").best_score == 85
		and Progress.stars(saves.task_progress("build_computer.install_ram")) == 2, saves.task_progress("build_computer.install_ram"))
	check("and nothing of what's assigned", text.contains("install_ram") and not text.contains("Before Friday") and not text.contains("Period 3"))
	list.items = []
	list.checked_at = 0.0
	list._load()
	check("the list is read back as it was, for a user ID that can't be a file name too", list.items == had and list.checked_at == 1798142400.0, list.items)
	list._uid = "a/b_c"
	list.items = []
	list._load()
	check("and never for another one", list.items.is_empty(), list.items)
	list._uid = "a/b:c"
	list._forget()
	check("a list that's put away leaves no file", not Array(DirAccess.get_files_at("user://")).any(func(f) -> bool: return f.begins_with("test_ocsvr_assigned_")))
	list._uid = ""
	list.items = []
	list.checked_at = 0.0


func _test_a_crash_fails_a_suite() -> void:
	var said := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/broken_on_purpose.gd"], said, true)
	check("a suite with a test that crashes fails", code == 1 and str(said).contains("1 FAILED") and not str(said).contains("ALL PASSED"), [code, str(said).right(300)])
	var suites := Array(DirAccess.get_files_at("res://tests")).filter(func(f: String) -> bool: return f.begins_with("run_") and f.ends_with(".gd"))
	var without := suites.filter(func(f: String) -> bool:
		var text := FileAccess.get_file_as_string("res://tests/" + f)
		return not text.contains("ScriptErrors.watch()") or not text.contains("add_to(_failures)"))
	check("every suite counts its script errors", suites.size() >= 11 and without.is_empty(), without)
