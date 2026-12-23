extends SceneTree
## SaveService checks (Phase 1, step 3). Uses a throwaway save file under
## user://, never the real one.
##
##   godot --headless --script res://tests/run_save_tests.gd

const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const TrainingManagerScript := preload("res://scripts/training_manager.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")

const TEST_PATH := "user://test_ocsvr_save.json"
const MISSION := "build_computer.identify_components"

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
			_test_failed_save_says_so, _test_desk_is_stamped_when_it_changes, _test_untouched_desk_keeps_the_newer_one]:
		_clear()
		saves.use_backend(LocalSaveBackend.new(TEST_PATH))
		await test.call()
	_clear()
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
