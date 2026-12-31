extends SceneTree
## One real round trip to running servers: somebody signs in with their OCS
## account the way a player does (OcsAccount), plays the "Identify components"
## result through the real TrainingManager and ScoreReporter, and it's read back
## from the progress API of the Flask backend (Open-Coding-Society/vr-backend).
##
##   OCSVR_API_URL=http://127.0.0.1:8587 OCSVR_OCS_URL=http://127.0.0.1:8597 \
##     OCSVR_UID=ocs_ada OCSVR_PASSWORD=... \
##     godot --headless --script res://tests/run_live_api_test.gd
##
## Use a test person. Only this test reads OCSVR_UID and OCSVR_PASSWORD, never the
## game. vr-backend's scripts/ocs_stand_in.py --with-backend runs both servers with
## invented people. Without all four variables it prints SKIPPED, so it never
## reaches the live servers by itself. It creates real sessions for that person.
##
## Then it reads what's assigned to them, plays the first one that isn't finished
## without a mistake, and waits for its status to become done (or late). With
## nothing left to do it says so and checks only the list.
##
## Identify components is also a level of a lesson, so its result has to be on OCS too
## (GET /api/activities/results). An OCS that doesn't take results yet is a 404: then
## it has to wait on the device, without a word to the player.
##
## For somebody with joined_uids (the stand-in's ana), what waits on the device
## under the old name has to arrive too. And with the stand-in as OCS, it's told to
## go down for a moment: vr-backend then answers 503, the player stays signed in,
## and the score goes later. That part takes about a minute.

const MISSION := "build_computer.identify_components"
const JOINED_MISSION := "setup_pc.unbox"
const LATER_MISSION := "build_computer.execute_task"
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")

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
	for needed in ["OCSVR_API_URL", "OCSVR_OCS_URL", "OCSVR_UID", "OCSVR_PASSWORD"]:
		if OS.get_environment(needed) == "":
			print("SKIPPED: set OCSVR_API_URL, OCSVR_OCS_URL, OCSVR_UID and OCSVR_PASSWORD to run against real servers")
			quit(0)
			return
	var manager := root.get_node("TrainingManager")
	var reporter := root.get_node("ScoreReporter")
	var account := root.get_node("OcsAccount")
	_use_throwaway_files(account, reporter)
	var reports := []
	reporter.report_finished.connect(func(ok, message, _id): reports.append([ok, message]))

	var why: String = await account.sign_in(OS.get_environment("OCSVR_UID"), OS.get_environment("OCSVR_PASSWORD"))
	check("the player signs in with their OCS account", why == "" and account.is_signed_in(), why)
	if account.is_signed_in():
		var me: Dictionary = await account.api.who_am_i()
		print("      %s on OCS is %s on vr-backend, uid_taken %s, joined_uids %s" % [account.ocs_uid, account.uid, account.uid_taken, account.joined_uids])
		check("the game has who they are as vr-backend says it", account.uid == me.get("uid") and account.uid_taken == me.get("uid_taken")
			and account.joined_uids == me.get("joined_uids"), me)
		check("the password isn't kept on this device", not FileAccess.get_file_as_string(account.account_path).contains(OS.get_environment("OCSVR_PASSWORD")))
		await _play_a_mission(manager, reporter, account, reports)
		await _play_an_assigned_mission(manager, account, reports)
		await _bring_a_joined_uid(reporter, account)
		await _play_while_ocs_is_down(manager, reporter, account, reports)
		account.sign_out()
		check("signing out puts the list away", account.assignments.items.is_empty())
	_remove_throwaway_files()

	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


## Nothing of the player's on this computer is used or changed.
func _use_throwaway_files(account: Node, reporter: Node) -> void:
	_remove_throwaway_files()
	var saves := root.get_node("SaveService")
	account.account_path = "user://test_ocsvr_live_account.cfg"
	account.assignments.list_path_format = "user://test_ocsvr_live_assigned_%s.json"
	reporter.queue_path_format = "user://test_ocsvr_live_scores_%s.json"
	saves.cloud.guest_path = "user://test_ocsvr_live_guest.json"
	saves.cloud.save_path_format = "user://test_ocsvr_live_save_%s.json"
	saves.cloud.sync_path_format = "user://test_ocsvr_live_sync_%s.cfg"
	# Whoever is signed in on this computer isn't, for this run (their file stays).
	account.sign_out()
	saves.use_backend(LocalSaveBackend.new(saves.cloud.guest_path))


func _remove_throwaway_files() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("test_ocsvr_live_"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))


func _play_a_mission(manager: Node, reporter: Node, account: Node, reports: Array) -> void:
	var before: Dictionary = await account.api.get_progress(account.uid)
	var completed_before: int = before.get("summary", {}).get("sessions_completed", 0)
	manager.now_ms = func() -> int: return 0
	manager.begin(MISSION)
	await _wait(func() -> bool: return reporter.session_id != "" or not reporter._run.get("starting", false), 10.0)
	check("starting the mission starts a session on the server", reporter.session_id.length() == 36, reporter.session_id)
	manager.note_grab()
	manager.note_mistake()
	manager.now_ms = func() -> int: return 123000
	manager.complete()
	var saved := func() -> bool: return reports.any(func(r) -> bool: return r[0])  # the line about its lesson can come first
	await _wait(saved, 15.0)
	check("completing it saves the score", saved.call(), reports)
	await _find_it_on_ocs(manager, reporter, account, reports)

	var after: Dictionary = await account.api.get_progress(account.uid)
	var latest: Dictionary = (after.get("recent_sessions", []) + [{}])[0]
	check("the progress API shows one more completed session",
		after.get("summary", {}).get("sessions_completed", -1) == completed_before + 1, after)
	check("and it's this run: same session, score 90, 123 s, 2 attempts, desktop",
		latest.get("session_id") == reporter.session_id and int(latest.get("score", -1)) == 90
			and int(latest.get("duration_s", -1)) == 123 and int(latest.get("attempts", -1)) == 2
			and latest.get("device") == "desktop" and latest.get("status") == "completed", latest)
	manager.leave()


## The same result, for the lesson on OCS.
func _find_it_on_ocs(manager: Node, reporter: Node, account: Node, reports: Array) -> void:
	var lesson: String = manager.mission.lesson_id
	var waits := func() -> bool: return reporter._waiting(account.uid).any(func(i) -> bool: return i.result.has("lesson_id"))
	await _wait(func() -> bool: return not reporter._sending.keys().any(func(k) -> bool: return k.ends_with("-ocs")), 20.0)
	var api: Node = account.api
	var reply: Dictionary = await api.transport.call(HTTPClient.METHOD_GET, api.ocs_url + "/api/activities/results?lesson_id=" + lesson,
		PackedStringArray(["Accept: application/json", "Authorization: Bearer " + api.token]), "")
	if reply.code == 404:
		print("      this OCS doesn't take results yet")
		check("the result waits, and the player isn't told", waits.call() and reports.size() == 1 and reports[0][1].begins_with("Score saved to "), reports)
		return
	var levels: Array = reply.body.get("activities", []) if reply.body is Dictionary else []
	print("      %s" % JSON.stringify(reply.body))
	check("the level is finished on OCS too: 90 points, 123 s, 1 mistake", levels.any(func(l) -> bool:
		return l.activity_id == MISSION and l.finished and int(l.best_score) == 90 and int(l.duration_s) == 123 and int(l.mistakes) == 1), reply)
	check("nothing waits for OCS, and the panel says to go back to the lesson", not waits.call() and reports[-1] == [true, "Result saved. Go back to your lesson on OCS."], reports)


func _play_an_assigned_mission(manager: Node, account: Node, reports: Array) -> void:
	var assignments: Node = account.assignments
	await _wait(func() -> bool: return assignments.checked_at > 0.0, 15.0)
	check("the server answers with what's assigned to them", assignments.checked_at > 0.0 and not assignments.is_old())
	for item in assignments.items:
		print("      %s | %s | %s" % [assignments.title_of(item), assignments.due_text(item), assignments.status_text(item)])
	var item: Dictionary = assignments.next_up()
	if item.is_empty():
		print("      nothing is left to do, so no result is played")
		return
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


## A score and a save left on this device under a uid that staff joined into this account.
func _bring_a_joined_uid(reporter: Node, account: Node) -> void:
	if account.joined_uids.is_empty():
		print("      no other uid is joined into theirs, so there's nothing to bring along")
		return
	var old: String = account.joined_uids[0]
	var saves := root.get_node("SaveService")
	account.sign_out()
	reporter._write_down(old, "live-1", {"module": JOINED_MISSION, "score": 70, "duration_s": 60, "attempts": 4, "device": "desktop", "mode": "free_play"})
	var save: Dictionary = saves.new_profile()
	save.learner_uid = old
	save.free_play[JOINED_MISSION] = {"best_score": 70, "last_score": 70, "attempts": 4, "completions": 1, "best_time_s": 60, "completed_at": "2026-12-20T10:00:00Z"}
	save.updated_at = "2026-12-20T10:00:00.000Z"
	LocalSaveBackend.new(saves.cloud.learner_path(old)).save_data(save)
	var why: String = await account.sign_in(OS.get_environment("OCSVR_UID"), OS.get_environment("OCSVR_PASSWORD"))
	check("they sign in again", why == "", why)
	await _wait(func() -> bool: return reporter.waiting_missions(old).is_empty() and reporter.waiting_missions(account.uid).is_empty() and not saves.cloud._busy, 20.0)
	var report: Dictionary = await account.api.get_progress(account.uid)
	var latest: Dictionary = (report.get("recent_sessions", []) + [{}])[0]
	check("a score that waited under %s is in their progress" % old, latest.get("module") == JOINED_MISSION and int(latest.get("score", -1)) == 70, latest)
	var kept: Dictionary = await account.api.get_profile()
	check("and the save from there is in their saved game", kept.get("data", {}).get("free_play", {}).has(JOINED_MISSION), kept)


## vr-backend can't ask OCS whose login it is (503): that never signs anybody out.
func _play_while_ocs_is_down(manager: Node, reporter: Node, account: Node, reports: Array) -> void:
	# Only the stand-in on this computer is ever told to go down.
	var here: bool = account.api.ocs_url.begins_with("http://")
	if not here or (await _stand_in(account, HTTPClient.METHOD_GET, "/stand-in")).code != 200:
		print("      OCS isn't the stand-in, so nothing is checked with it down")
		return
	var saves := root.get_node("SaveService")
	await _wait(func() -> bool: return not saves.cloud._busy and not account.assignments._busy, 15.0)
	var before: Dictionary = await account.api.get_progress(account.uid)
	# vr-backend keeps a good answer for a minute, so this needs a login it hasn't
	# seen: a new one from OCS. (The same second would give the same one.)
	var seen: String = account.api.token
	await create_timer(1.1).timeout
	await account.api.sign_in(OS.get_environment("OCSVR_UID"), OS.get_environment("OCSVR_PASSWORD"))
	check("OCS gives a new login", account.api.token != "" and account.api.token != seen)
	var down: Dictionary = await _stand_in(account, HTTPClient.METHOD_POST, "/stand-in/mode", {"mode": "down"})
	check("the stand-in goes down", down.code == 200, down)
	var me: Dictionary = await account.api.who_am_i()
	check("vr-backend then answers 503, in words for the player", me.get("code") == 503 and str(me.get("error")).contains("can't be checked right now"), me)
	reports.clear()
	manager.now_ms = func() -> int: return 0
	manager.begin(LATER_MISSION)
	manager.note_grab()
	manager.now_ms = func() -> int: return 60000
	manager.complete()
	await _wait(func() -> bool: return not reporter._sending and not reports.is_empty() and not saves.cloud._busy, 60.0)
	print("      the panel: %s" % [reports])
	check("the score is kept, and the panel says so", not reports.is_empty() and not reports[-1][0] and reports[-1][1].begins_with("Score kept on this device. It will be sent later.")
		and reporter.waiting_missions(account.uid).has(LATER_MISSION), reports)
	var kept := ConfigFile.new()
	kept.load(account.account_path)
	check("the player is still signed in, and their login is still kept", account.is_signed_in() and str(kept.get_value("account", "token", "")) != "", account.uid)
	check("and still has their game", saves.is_task_done(LATER_MISSION) and saves.is_task_done(MISSION), saves.cloud.status)
	manager.leave()
	var up: Dictionary = await _stand_in(account, HTTPClient.METHOD_POST, "/stand-in/mode", {"mode": "ok"})
	check("the stand-in is back", up.code == 200, up)
	await _wait(func() -> bool: return reporter.waiting_missions(account.uid).is_empty(), 90.0)
	var after: Dictionary = await account.api.get_progress(account.uid)
	check("then the score goes by itself, once", after.get("summary", {}).get("sessions_completed", -1) == before.get("summary", {}).get("sessions_completed", 0) + 1
		and after.recent_sessions[0].get("module") == LATER_MISSION, after.get("summary", after))


func _stand_in(account: Node, method: int, path: String, body := {}) -> Dictionary:
	return await account.api._http_transport(method, account.api.ocs_url.trim_suffix("/") + path, PackedStringArray(["Content-Type: application/json"]),
		"" if body.is_empty() else JSON.stringify(body))


func _wait(done: Callable, seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call() and Time.get_ticks_msec() < until:
		await process_frame
