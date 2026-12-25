extends SceneTree
## One real round trip to a running Flask backend (Open-Coding-Society/vr-backend with the
## training API). Plays the "Identify components" result through the real
## TrainingManager and ScoreReporter, then reads it back from the progress API.
##
##   OCSVR_API_URL=http://127.0.0.1:8587 OCSVR_UID=hop OCSVR_PASSWORD=... \
##     godot --headless --script res://tests/run_live_api_test.gd
##
## Use an activated test account. Without the variables it prints SKIPPED.
## It creates real sessions for that account.
##
## Then it signs in as that account the way a player does (OcsAccount), reads
## what's assigned to it, plays the first one that isn't finished without a
## mistake, and waits for its status to become done (or late). With nothing left
## to do it says so and checks only the list.

const MISSION := "build_computer.identify_components"

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


func _run() -> void:
	var manager := root.get_node("TrainingManager")
	var reporter := root.get_node("ScoreReporter")
	reporter.load_settings()
	if not reporter.is_configured():
		print("SKIPPED: set OCSVR_API_URL, OCSVR_UID and OCSVR_PASSWORD to run against a backend")
		quit(0)
		return
	var reports := []
	reporter.report_finished.connect(func(ok, message, _id): reports.append([ok, message]))

	var before: Dictionary = await _progress(reporter)
	var completed_before: int = before.get("summary", {}).get("sessions_completed", 0)

	manager.now_ms = func() -> int: return 0
	manager.begin(MISSION)
	await _wait(func() -> bool: return reporter.session_id != "" or not reporter._run.get("starting", false), 10.0)
	check("starting the mission starts a session on the server", reporter.session_id.length() == 36, reporter.session_id)
	manager.note_grab()
	manager.note_mistake()
	manager.now_ms = func() -> int: return 123000
	manager.complete()
	await _wait(func() -> bool: return not reports.is_empty(), 15.0)
	check("completing it saves the score", reports.size() == 1 and reports[0][0], reports)

	var after: Dictionary = await _progress(reporter)
	var latest: Dictionary = after.get("recent_sessions", [{}])[0]
	check("the progress API shows one more completed session",
		after.get("summary", {}).get("sessions_completed", -1) == completed_before + 1, after.get("summary"))
	check("and it's this run: same session, score 90, 123 s, 2 attempts, desktop",
		latest.get("session_id") == reporter.session_id and int(latest.get("score", -1)) == 90
			and int(latest.get("duration_s", -1)) == 123 and int(latest.get("attempts", -1)) == 2
			and latest.get("device") == "desktop" and latest.get("status") == "completed", latest)

	await _play_an_assigned_mission(manager, reporter, reports)

	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func _play_an_assigned_mission(manager: Node, reporter: Node, reports: Array) -> void:
	var account := root.get_node("OcsAccount")
	var saves := root.get_node("SaveService")
	# Throwaway files: nothing of the player's on this computer is used or changed.
	account.account_path = "user://test_ocsvr_live_account.cfg"
	account.assignments.list_path_format = "user://test_ocsvr_live_assigned_%s.json"
	reporter.queue_path_format = "user://test_ocsvr_live_scores_%s.json"
	saves.cloud.guest_path = "user://test_ocsvr_live_guest.json"
	saves.cloud.save_path_format = "user://test_ocsvr_live_save_%s.json"
	saves.cloud.sync_path_format = "user://test_ocsvr_live_sync_%s.cfg"
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new(saves.cloud.guest_path))
	account.api.base_url = reporter.api.base_url
	manager.leave()
	var why: String = await account.sign_in(reporter.uid, reporter.password)
	check("the player signs in", why == "", why)
	var assignments: Node = account.assignments
	await _wait(func() -> bool: return assignments.checked_at > 0.0, 15.0)
	check("the server answers with what's assigned to them", assignments.checked_at > 0.0 and not assignments.is_old())
	for item in assignments.items:
		print("      %s | %s | %s" % [assignments.title_of(item), assignments.due_text(item), assignments.status_text(item)])
	var item: Dictionary = assignments.next_up()
	if item.is_empty():
		print("      nothing is left to do, so no result is played")
	else:
		reports.clear()
		manager.now_ms = func() -> int: return 0
		manager.begin(item.mission_id)
		manager.note_grab()
		manager.now_ms = func() -> int: return 60000
		manager.complete()
		await _wait(func() -> bool: return not reports.is_empty(), 20.0)
		check("its result is saved", not reports.is_empty() and reports[0][0], reports)
		var now := func() -> Dictionary:
			var same: Array = assignments.items.filter(func(i) -> bool: return i.id == item.id)
			return same[0] if same else {}
		await _wait(func() -> bool: return now.call().get("status", "") in assignments.FINISHED, 15.0)
		check("and the list then says it's done", now.call().get("status", "") == ("late" if item.due >= 0.0 and item.due < assignments.server_now() else "done"), now.call())
	account.sign_out()
	check("signing out puts the list away", assignments.items.is_empty())
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("test_ocsvr_live_"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))


func _progress(reporter: Node) -> Dictionary:
	if (await reporter._signed_in()).problem != "":
		return {}
	return await reporter.api.get_progress(reporter.uid)


func _wait(done: Callable, seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call() and Time.get_ticks_msec() < until:
		await process_frame
