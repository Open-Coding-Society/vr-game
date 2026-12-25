extends SceneTree
## Step 5 checks against a fake server: no backend or network needed.
##
##   godot --headless --script res://tests/run_api_tests.gd
##
## The fake replaces TrainingApi.transport, records every request, and answers
## from a script of replies, so sign-in, sessions, retries and failures can
## each be checked exactly. tests/run_live_api_test.gd does one real round trip.
## Set `delay` and it answers that many seconds late, like the real server over
## Wi-Fi, so a save or sign-out can happen while a request is on its way.

const TrainingManagerScript := preload("res://scripts/training_manager.gd")
const ScoreReporterScript := preload("res://scripts/net/score_reporter.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")
const TrainingApi := preload("res://scripts/net/training_api.gd")
const IdentifyComponents := preload("res://scenes/build_computer/identify_components.tscn")

const MISSION := "build_computer.identify_components"
const OTHER_MISSION := "build_computer.execute_task"
const PRACTICE := "build_computer.install_ram"
const LOGIN_OK := {"code": 200, "headers": ["Content-Type: application/json", "Set-Cookie: jwt_python_flask=TOKEN123; Expires=Thu, 26 Nov 2026 00:00:00 GMT; HttpOnly; Path=/"], "body": {"message": "ok"}}

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node
var reporter: Node
var requests: Array = []
var replies: Array = []
var reports: Array = []
## Seconds the fake server waits before it answers (0: at once).
var delay := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Missions finished here would be recorded in the player's real save; use a
	# throwaway file instead.
	var saves := root.get_node_or_null("SaveService")
	if saves:
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_save.json"))
	# Use the project's autoloads (loaded for --script runs too), adding them
	# at the same paths only if they're missing.
	manager = root.get_node_or_null("TrainingManager")
	if manager == null:
		manager = TrainingManagerScript.new()
		manager.name = "TrainingManager"
		root.add_child(manager)
	manager.use_registry(ModuleRegistry.load_from())
	reporter = root.get_node_or_null("ScoreReporter")
	if reporter == null:
		reporter = ScoreReporterScript.new()
		reporter.name = "ScoreReporter"
		root.add_child(reporter)
	reporter.api.transport = _fake_server
	reporter.retry_wait_s = 0.0
	reporter.report_finished.connect(func(ok, message, _id): reports.append([ok, message]))
	for test in [_test_jwt_from_cookie, _test_full_round_trip, _test_retries_when_unreachable,
			_test_no_retry_on_client_error, _test_not_configured, _test_practice_is_sent_when_signed_in, _test_practice_panel_says_it_is_saving,
			_test_sign_in_refused, _test_start_failed_still_completes, _test_panel_shows_save_status, _test_a_late_result_stays_off_the_next_panel,
			_test_story_result_says_its_mode, _test_account_sign_in, _test_account_sign_in_refused, _test_account_kept_login_expired,
			_test_scores_go_to_the_signed_in_account, _test_merge_keeps_both_devices, _test_sync_first_time_sends_the_save,
			_test_sync_takes_the_accounts_save, _test_sync_merges_two_devices, _test_sync_after_a_save, _test_sync_offline,
			_test_sign_out_goes_back_to_playing_locally, _test_default_server_is_the_live_backend,
			_test_slow_save_made_while_one_goes_up, _test_slow_save_made_while_the_accounts_comes_down,
			_test_slow_sign_out_while_the_save_comes_down, _test_slow_sign_out_while_a_save_goes_up,
			_test_scores_go_back_to_this_computers_account_after_sign_out,
			_test_a_slow_start_never_lands_on_the_next_mission, _test_a_result_is_read_when_the_mission_ends,
			_test_a_retry_never_goes_to_another_account, _test_desk_line_up_stays_on_its_headset,
			_test_sync_refused_says_why,
			_test_a_damaged_save_never_reaches_the_account, _test_a_reply_that_is_not_a_save, _test_a_full_device_still_saves_online,
			_test_first_sign_in_on_a_used_headset, _test_guest_progress_goes_to_one_account, _test_an_old_headset_has_given_its_guest_save,
			_test_the_newest_desk_wins, _test_a_reset_stays, _test_two_headsets_in_the_same_second,
			_test_a_very_big_desk,
			_test_merge_joins_the_activity, _test_two_headsets_join_their_days_and_notes, _test_a_reset_forgets_the_endings_everywhere,
			_test_a_guests_activity_goes_along, _test_an_older_game_cannot_drop_the_activity,
			_test_a_big_desk_leaves_room_for_progress, _test_sound_and_vibration_stay_on_their_device,
			_test_odd_user_ids_save_on_this_device, _test_the_sync_tries_again_by_itself,
			_test_a_run_out_login_keeps_playing, _test_bob_signs_in_after_adas_login_ran_out, _test_sign_in_pressed_twice,
			_test_a_late_answer_about_the_old_login, _test_the_login_is_not_sent_on,
			_test_a_web_page_is_not_an_answer, _test_a_wrong_clock_does_not_win, _test_an_older_game_keeps_new_fields,
			_test_a_full_device_keeps_your_settings, _test_a_desk_left_behind_is_always_said, _test_a_late_score_is_not_the_replays,
			_test_unsent_scores_go_later, _test_a_score_is_never_sent_twice, _test_a_score_survives_quitting,
			_test_scores_wait_for_the_learner, _test_a_result_says_when_it_was_played,
			_test_an_old_waiting_list_still_goes]:
		_reset()
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


func _reset() -> void:
	requests.clear()
	replies.clear()
	reports.clear()
	delay = 0.0
	asked.clear()
	assigned.clear()
	assigned_else = {"code": 404, "body": {"message": "Not Found"}}
	assigned_delay = 0.0
	reporter.api.token = ""
	reporter.api.transport = _fake_server
	reporter.api.base_url = "http://test.local:8587"
	reporter.uid = "hop"
	reporter.password = "test-password"
	reporter.session_id = ""
	reporter.set("queue_path_format", "user://test_ocsvr_scores_%s.json")
	reporter.set("now", Time.get_unix_time_from_system)
	_clear_files()


## The fake transport: records the request, returns the next scripted reply.
func _fake_server(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	if url.ends_with("/api/vr/assignments"):
		return await _assignments_server(headers)
	requests.append({"method": method, "path": url.replace("http://test.local:8587", ""), "headers": headers, "body": JSON.parse_string(body), "raw": body})
	if delay > 0.0:
		await create_timer(delay).timeout
	var reply: Dictionary = replies.pop_front() if not replies.is_empty() else {"code": 500, "headers": [], "body": null}
	return {"code": reply.code, "headers": PackedStringArray(reply.headers), "body": reply.body}


## GET /api/vr/assignments on both fake servers, apart from the scripted replies:
## who asked (their logins), and what each gets. A learner who isn't in
## `assigned` gets `assigned_else`, an older server's 404 to begin with.
var asked: Array = []
var assigned := {}
var assigned_else := {"code": 404, "body": {"message": "Not Found"}}
var assigned_delay := 0.0


func _assignments_server(headers: PackedStringArray) -> Dictionary:
	var token := ""
	for h in headers:
		if h.begins_with("Authorization: Bearer "):
			token = h.trim_prefix("Authorization: Bearer ")
	asked.append(token)
	# What it answers is settled when it's asked, however late that comes.
	var reply: Dictionary = assigned.get(token.trim_prefix("T-"), assigned_else)
	if assigned_delay > 0.0:
		await create_timer(assigned_delay).timeout
	return {"code": reply.code, "headers": PackedStringArray(), "body": reply.body}


func _session(extra := {}) -> Dictionary:
	var body := {"session_id": "abc-123", "learner_id": "hop", "module": MISSION, "status": "started"}
	body.merge(extra, true)
	return {"code": 201, "headers": [], "body": body}


## Plays a mission through the TrainingManager: start, grab, optional mistakes, finish.
func _play(mission_id := MISSION, mistakes := 0) -> void:
	manager.now_ms = func() -> int: return 0
	manager.begin(mission_id)
	await process_frame
	manager.note_grab()
	for i in mistakes:
		manager.note_mistake()
	manager.now_ms = func() -> int: return 184000
	manager.complete()
	for i in 5:
		await process_frame


## The headset's clock, for ScoreReporter: these times in turn, then the last.
func _clock_says(times: Array) -> void:
	var left := times.duplicate()
	reporter.set("now", func() -> float:
		return Time.get_unix_time_from_datetime_string(left.pop_front() if left.size() > 1 else left[0]))


func _paths() -> Array:
	return requests.map(func(r): return r.path)


func _test_jwt_from_cookie() -> void:
	check("the JWT is read from the login cookie",
		TrainingApi._jwt_from(PackedStringArray(LOGIN_OK.headers)) == "TOKEN123")
	check("no cookie means no token", TrainingApi._jwt_from(PackedStringArray(["Content-Type: text/html"])) == "")


func _test_full_round_trip() -> void:
	_clock_says(["2026-12-24T22:59:05"])
	replies = [LOGIN_OK, _session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed", "score": 90}}]
	await _play(MISSION, 1)
	check("it signs in, starts a session, then completes it",
		_paths() == ["/api/authenticate", "/api/sessions/start", "/api/sessions/complete"], _paths())
	check("sign-in sends the configured account", requests[0].body == {"uid": "hop", "password": "test-password"}, requests[0].body)
	check("later requests carry the JWT as a Bearer token",
		"Authorization: Bearer TOKEN123" in requests[1].headers and "Authorization: Bearer TOKEN123" in requests[2].headers)
	check("start sends the mission and device", requests[1].body == {"module": MISSION, "device": "desktop"}, requests[1].body)
	var expected := {"session_id": "abc-123", "module": MISSION, "score": 90, "duration_s": 184, "attempts": 2, "device": "desktop",
		"mode": "free_play", "played_at": "2026-12-24T22:59:05Z", "sent_at": "2026-12-24T22:59:05Z"}
	# Parsed JSON numbers come back as floats, so compare through JSON both ways.
	check("complete sends the API's fields with the session_id",
		requests[2].body == JSON.parse_string(JSON.stringify(expected)), requests[2].body)
	check("numbers go out as whole numbers (the API rejects 90.5)",
		'"score":90' in requests[2].raw and '"attempts":2' in requests[2].raw and '"duration_s":184' in requests[2].raw, requests[2].raw)
	check("and reports success", reports == [[true, "Score saved to hop's progress."]], reports)


func _test_retries_when_unreachable() -> void:
	reporter.api.token = "TOKEN123"
	replies = [_session(), {"code": 0, "headers": [], "body": null}, {"code": 502, "headers": [], "body": null},
		{"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	await _play()
	check("an unreachable server and a 502 are retried, with the same session_id",
		_paths() == ["/api/sessions/start", "/api/sessions/complete", "/api/sessions/complete", "/api/sessions/complete"]
			and requests.slice(1).all(func(r): return r.body.session_id == "abc-123"), _paths())
	check("the third try succeeds", reports.size() == 1 and reports[0][0], reports)


func _test_no_retry_on_client_error() -> void:
	reporter.api.token = "TOKEN123"
	replies = [_session(), {"code": 400, "headers": [], "body": {"message": "score is required and must be a whole number from 0 to 100"}}]
	await _play()
	check("a 400 isn't retried", _paths().count("/api/sessions/complete") == 1, _paths())
	check("and the server's reason is reported",
		reports.size() == 1 and not reports[0][0] and "score is required" in reports[0][1], reports)


func _test_not_configured() -> void:
	reporter.uid = ""
	reporter.password = ""
	await _play()
	check("with no account set up, nothing is sent", requests.is_empty(), _paths())
	# The score is in the save on this device, so the panel never says it's lost.
	check("and the panel says it's saved on this device, and that signing in keeps it in their OCS account", reports.size() == 1
		and reports[0][1].contains("saved on this device") and reports[0][1].contains("Sign in") and reports[0][1].contains("OCS account")
		and not reports[0][1].contains("not saved"), reports)


## Install the RAM can be assigned like any other mission, and the game may not
## know yet that it is.
func _test_practice_is_sent_when_signed_in() -> void:
	replies = [LOGIN_OK, _session({"module": PRACTICE}), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	await _play(PRACTICE)
	check("signed in, the practice mission sends its score like the others",
		_paths() == ["/api/authenticate", "/api/sessions/start", "/api/sessions/complete"] and requests[-1].body.get("module") == PRACTICE
		and reports == [[true, "Score saved to hop's progress."]], [_paths(), reports])
	requests.clear()
	reports.clear()
	reporter.uid = ""
	reporter.password = ""
	await _play(PRACTICE)
	check("signed out, it sends nothing and says nothing", requests.is_empty() and reports.is_empty(), [_paths(), reports])


## The panel of the practice mission says how the saving went when there is any.
func _test_practice_panel_says_it_is_saving() -> void:
	for signed_in in [true, false]:
		reporter.api.token = "TOKEN123"
		reporter.uid = "hop" if signed_in else ""
		reporter.password = "pw" if signed_in else ""
		replies = [_session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
		delay = 0.2
		var mission: Node = load(manager.registry.mission(PRACTICE).scene).instantiate()
		root.add_child(mission)
		for i in 3:
			await physics_frame
		manager.note_grab()
		manager.complete()
		await process_frame
		var early: String = mission.panel.text()
		await create_timer(0.8).timeout
		var late: String = mission.panel.text()
		delay = 0.0
		check("the practice mission's panel, %s" % ("signed in: saving, then saved" if signed_in else "signed out: nothing about a score"),
			(early.contains("Saving your score...") and late.contains("Score saved to hop's progress.")) if signed_in
			else not early.contains("Saving") and not late.contains("Sav") and not late.contains("Score saved"), [early, late])
		mission.queue_free()
		await process_frame


func _test_sign_in_refused() -> void:
	replies = [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}},
		{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	await _play()
	check("a refused sign-in sends no scores", not _paths().has("/api/sessions/complete"), _paths())
	check("and says sign-in failed", reports.size() == 1 and not reports[0][0] and "Sign-in failed (HTTP 401)" in reports[0][1], reports)


func _test_start_failed_still_completes() -> void:
	reporter.api.token = "TOKEN123"
	replies = [{"code": 0, "headers": [], "body": null}, _session({"session_id": "new-1"}),
		{"code": 200, "headers": [], "body": {"session_id": "new-1", "learner_id": "hop", "status": "completed"}}]
	await _play()
	# Without a session, a lost answer would make a second score when it's sent again.
	check("if starting failed, it starts one at the end, then completes it",
		_paths() == ["/api/sessions/start", "/api/sessions/start", "/api/sessions/complete"] and requests[2].body.get("session_id") == "new-1", requests.map(func(r): return r.body))
	check("and reports success", reports.size() == 1 and reports[0][0], reports)


func _test_panel_shows_save_status() -> void:
	reporter.api.token = "TOKEN123"
	replies = [_session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	var mission := IdentifyComponents.instantiate()
	root.add_child(mission)
	for i in 3:
		await physics_frame
	manager.note_grab()
	manager.complete()
	for i in 5:
		await process_frame
	check("the success panel ends with the save result",
		mission.panel.lines[-1] == "Score saved to hop's progress." and not mission.panel.lines.has("Saving your score..."), mission.panel.text())
	mission.queue_free()


## A slow score from the last mission, answered while the player is in the
## next one, doesn't show on the next one's panel.
func _test_a_late_result_stays_off_the_next_panel() -> void:
	reporter.api.token = "TOKEN123"
	replies = [_session()]
	var mission := IdentifyComponents.instantiate()
	root.add_child(mission)
	for i in 3:
		await physics_frame
	manager.note_grab()
	reporter.report_finished.emit(false, "Score not saved. The last mission's.", OTHER_MISSION)
	replies = [{"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	check("another mission's save result isn't kept for this one's panel", mission._save_message == "", mission._save_message)
	manager.complete()
	for i in 5:
		await process_frame
	check("this mission's own result still shows", mission.panel.lines[-1] == "Score saved to hop's progress.", mission.panel.text())
	mission.queue_free()


## Phase 9: a result says which mode it was played in, as an extra field.
func _test_story_result_says_its_mode() -> void:
	replies = [LOGIN_OK, _session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	manager.play_mode = "story"
	manager.story_chapter = "irl"
	await _play(MISSION, 0)
	manager.play_mode = ""
	manager.story_chapter = ""
	check("a mission played in Story Mode is sent with mode \"story\"",
		requests.size() == 3 and requests[2].body.get("mode") == "story", requests.map(func(r): return r.body))


# --- Phase 16: the player's own OCS account and the saved game ------------------

const CloudSync := preload("res://scripts/save/cloud_sync.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const ME := {"code": 200, "headers": [], "body": {"uid": "ada", "name": "Ada Lovelace", "role": "User"}}
const TEST_ACCOUNT := "user://test_ocsvr_account.cfg"
const TEST_GUEST := "user://test_ocsvr_guest.json"
const TEST_LEARNER_SAVE := "user://test_ocsvr_save_%s.json"
const TEST_SYNC := "user://test_ocsvr_sync_%s.cfg"


## The account and the cloud sync, signed out, on throwaway files and the fake server.
func _account() -> Node:
	var account := root.get_node("OcsAccount")
	account.account_path = TEST_ACCOUNT
	account.assignments.list_path_format = "user://test_ocsvr_assigned_%s.json"
	account.api.transport = _fake_server
	account.api.base_url = "http://test.local:8587"
	var saves := root.get_node("SaveService")
	saves.cloud.guest_path = TEST_GUEST
	saves.cloud.save_path_format = TEST_LEARNER_SAVE
	saves.cloud.sync_path_format = TEST_SYNC
	if account.is_signed_in():
		account.sign_out()
	account.api.token = ""
	account.uid = ""
	_clear_files()
	saves.use_backend(LocalSaveBackend.new(TEST_GUEST))
	requests.clear()
	return account


## Every file these tests make, except the save the whole suite plays on.
func _clear_files() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("test_ocsvr_") and f != "test_ocsvr_save.json":
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))


## Signs in as ada through the fake server, with `then` the replies the cloud
## sync gets after the sign-in.
func _sign_in(account: Node, then: Array) -> void:
	replies = [LOGIN_OK, ME] + then
	await account.sign_in("ada", "secret-pass")
	for i in 8:
		await process_frame


func _profile_reply(data: Dictionary, updated_at: String, code := 200) -> Dictionary:
	return {"code": code, "headers": [], "body": {"learner_id": "ada", "schema_version": 2, "data": data, "updated_at": updated_at}}


func _test_account_sign_in() -> void:
	var account := await _account()
	replies = [LOGIN_OK, ME, {"code": 404, "headers": [], "body": {"message": "none"}}, _profile_reply({}, "2026-12-10T10:00:00Z")]
	var why: String = await account.sign_in(" ada ", "secret-pass")
	check("signing in asks the server who you are, and keeps your uid and name", why == "" and account.is_signed_in()
		and account.uid == "ada" and account.display_name == "Ada Lovelace", [why, account.uid])
	check("it's /api/authenticate, then /api/id", _paths().slice(0, 2) == ["/api/authenticate", "/api/id"], _paths())
	check("the uid is sent trimmed", requests[0].body.uid == "ada")
	var kept := FileAccess.get_file_as_string(TEST_ACCOUNT)
	check("the login is kept on this device, but never the password", kept.contains("TOKEN123") and kept.contains("ada")
		and not kept.contains("secret-pass"), kept)
	for i in 8:
		await process_frame
	await _account()


func _test_account_sign_in_refused() -> void:
	var account := await _account()
	replies = [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	var why: String = await account.sign_in("ada", "wrong")
	check("a refused sign-in says why and isn't signed in", why.contains("Invalid user id or password") and not account.is_signed_in(), why)
	why = await account.sign_in("", "")
	check("an empty form asks for both", why.contains("user ID and password") and requests.size() == 1, why)


func _test_account_kept_login_expired() -> void:
	var account := await _account()
	var file := ConfigFile.new()
	file.set_value("account", "uid", "ada")
	file.set_value("account", "name", "Ada")
	file.set_value("account", "token", "OLD")
	file.save(TEST_ACCOUNT)
	replies = [{"code": 401, "headers": [], "body": {"message": "Token expired"}}]
	await account.restore()
	check("a kept login the server no longer takes isn't used, but whose game it is stays", not account.is_signed_in() and account.uid == "ada"
		and account.api.token == "" and not FileAccess.get_file_as_string(TEST_ACCOUNT).contains("OLD"), [account.uid, account.api.token])
	await _account()


func _test_scores_go_to_the_signed_in_account() -> void:
	var account := await _account()
	await _sign_in(account, [{"code": 404, "headers": [], "body": {}}, _profile_reply({}, "2026-12-10T10:00:00Z")])
	reporter.uid = ""
	reporter.password = ""
	requests.clear()
	replies = [_session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "ada", "status": "completed"}}]
	await _play(MISSION, 0)
	for i in 6:
		await process_frame
	var sessions := requests.filter(func(r) -> bool: return r.path.begins_with("/api/sessions"))
	check("with nobody configured, a signed-in player's score is sent on their own login",
		sessions.size() == 2 and sessions.all(func(r) -> bool: return "Authorization: Bearer TOKEN123" in r.headers)
		and not _paths().has("/api/authenticate"), _paths())
	check("and the panel says it went to their progress", reports.back() == [true, "Score saved to ada's progress."], reports)
	await _account()


func _test_merge_keeps_both_devices() -> void:
	var laptop := {"free_play": {"a": {"best_score": 70, "last_score": 70, "attempts": 3, "completions": 1, "best_time_s": 90, "completed_at": "2026-12-10T10:00:00Z"}},
		"story": {"irl": {"current": "setup_pc.power_on", "completed": ["setup_pc.unbox"], "results": {}}},
		"settings": {"comfort": "seated"}}
	var headset := {"free_play": {"a": {"best_score": 95, "last_score": 60, "attempts": 5, "completions": 2, "best_time_s": 120, "completed_at": "2026-12-10T11:00:00Z"},
		"b": {"best_score": 80}}, "story": {"irl": {"current": "setup_pc.connect_peripherals", "completed": ["setup_pc.unbox", "setup_pc.connect_peripherals"], "results": {}}},
		"settings": {"comfort": "standing"}}
	var m := CloudSync.merge(laptop, headset)
	var a: Dictionary = m.free_play.a
	check("a task done on both keeps the best score, fastest time, and the newer last score",
		a.best_score == 95 and a.best_time_s == 90 and a.last_score == 60 and a.completions == 2, a)
	check("a task done on only one side is kept", m.free_play.has("b"))
	check("a Story chapter has every step done on either side, in order",
		m.story.irl.completed == ["setup_pc.unbox", "setup_pc.connect_peripherals"], m.story.irl.completed)
	check("the roadmap's place and the settings are this device's", m.story.irl.current == "setup_pc.power_on" and m.settings.comfort == "seated")


func _test_sync_first_time_sends_the_save() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	saves.record_task_result(MISSION, 88, 60, 1)
	await _sign_in(account, [{"code": 404, "headers": [], "body": {"message": "No saved game"}}, _profile_reply({}, "2026-12-10T10:00:00Z")])
	var puts := requests.filter(func(r) -> bool: return r.path == "/api/vr/profile" and r.method == HTTPClient.METHOD_PUT)
	check("signing in the first time sends the game's save to the account", puts.size() == 1
		and puts[0].body.data.free_play.has(MISSION) and puts[0].body.schema_version == 2 and not puts[0].body.has("updated_at"), puts)
	check("progress made before signing in comes along (the learner's save starts from it)",
		FileAccess.file_exists(TEST_LEARNER_SAVE % "ada") and saves.task_progress(MISSION).get("best_score") == 88,
		[FileAccess.file_exists(TEST_LEARNER_SAVE % "ada"), saves.backend.path, saves.task_progress(MISSION), saves.profile.free_play.keys()])
	check("the save says whose it is", saves.profile.learner_uid == "ada")
	check("and the Log in page can say it's saved", saves.cloud.status.contains("saved to your OCS account"), saves.cloud.status)
	await _account()


func _test_sync_takes_the_accounts_save() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	var remote: Dictionary = saves.new_profile()
	remote.free_play = {"build_computer.install_ram": {"best_score": 99, "completed_at": "2026-12-09T10:00:00Z"}}
	remote.updated_at = "2026-12-09T10:00:00.000Z"
	await _sign_in(account, [_profile_reply(remote, "2026-12-09T10:00:01Z")])
	check("on a new device, the account's save becomes this one", saves.task_progress("build_computer.install_ram").get("best_score") == 99
		and not requests.any(func(r) -> bool: return r.method == HTTPClient.METHOD_PUT), _paths())
	check("and it's kept on this device too", JSON.parse_string(FileAccess.get_file_as_string(TEST_LEARNER_SAVE % "ada")).free_play.has("build_computer.install_ram"))
	await _account()


func _test_sync_merges_two_devices() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	saves.record_task_result(MISSION, 70, 60, 1)
	var remote: Dictionary = saves.new_profile()
	remote.free_play = {MISSION: {"best_score": 90, "completed_at": "2026-12-09T10:00:00Z"}, "setup_pc.unbox": {"best_score": 100}}
	# Both changed since they last matched (never): merge, keep and send it.
	await _sign_in(account, [_profile_reply(remote, "2026-12-09T10:00:01Z"), _profile_reply({}, "2026-12-10T12:00:00Z")])
	var puts := requests.filter(func(r) -> bool: return r.method == HTTPClient.METHOD_PUT)
	check("both changed: the merged save is kept here", saves.task_progress(MISSION).get("best_score") == 90 and saves.is_task_done("setup_pc.unbox"),
		[saves.profile.free_play, _paths(), saves.cloud.status])
	check("and sent on top of the account's copy", puts.size() == 1 and puts[0].body.get("updated_at") == "2026-12-09T10:00:01Z"
		and puts[0].body.data.free_play.has("setup_pc.unbox"), puts)
	# A newer save came in meanwhile (409): merge that one too and send again.
	var newer: Dictionary = remote.duplicate(true)
	newer.free_play["build_network.connect_two"] = {"best_score": 77}
	requests.clear()
	replies = [_profile_reply(remote, "2026-12-10T12:00:00Z"), {"code": 409, "headers": [], "body": _profile_reply(newer, "2026-12-10T12:30:00Z").body},
		_profile_reply({}, "2026-12-10T12:31:00Z")]
	saves.record_task_result("setup_pc.power_on", 60, 30, 1)
	for i in 10:
		await process_frame
	puts = requests.filter(func(r) -> bool: return r.method == HTTPClient.METHOD_PUT)
	check("a newer save from another device (409) is merged in and sent again", puts.size() == 2
		and puts[1].body.get("updated_at") == "2026-12-10T12:30:00Z" and saves.is_task_done("build_network.connect_two")
		and saves.is_task_done("setup_pc.power_on"), _paths())
	await _account()


func _test_sync_after_a_save() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	await _sign_in(account, [{"code": 404, "headers": [], "body": {}}, _profile_reply({}, "2026-12-10T10:00:00Z")])
	requests.clear()
	replies = [_profile_reply({}, "2026-12-10T10:00:00Z"), _profile_reply({}, "2026-12-10T10:05:00Z")]
	saves.set_setting("comfort", "seated")
	for i in 8:
		await process_frame
	var puts := requests.filter(func(r) -> bool: return r.method == HTTPClient.METHOD_PUT)
	check("every save goes up to the account, on top of the copy it last matched", puts.size() == 1
		and puts[0].body.data.settings.comfort == "seated" and puts[0].body.updated_at == "2026-12-10T10:00:00Z", _paths())
	await _account()


func _test_sync_offline() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	await _sign_in(account, [{"code": 0, "headers": [], "body": null}])
	check("can't reach the server: the game plays on its local save and says so", account.is_signed_in()
		and saves.cloud.status.contains("can't reach"), saves.cloud.status)
	saves.record_task_result(MISSION, 50, 10, 1)
	check("and still saves on this device", JSON.parse_string(FileAccess.get_file_as_string(TEST_LEARNER_SAVE % "ada")).free_play.has(MISSION))
	for i in 6:
		await process_frame
	await _account()


func _test_sign_out_goes_back_to_playing_locally() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	await _sign_in(account, [{"code": 404, "headers": [], "body": {}}, _profile_reply({}, "2026-12-10T10:00:00Z")])
	saves.record_task_result("setup_pc.unbox", 90, 30, 1)
	for i in 6:
		await process_frame
	var guest_had: bool = saves.is_task_done("setup_pc.unbox")
	account.sign_out()
	await process_frame
	check("signing out goes back to the save of playing without an account", saves.backend.path == TEST_GUEST
		and not saves.is_task_done("setup_pc.unbox") and guest_had)
	check("and forgets the login on this device", not FileAccess.file_exists(TEST_ACCOUNT))




## With no setting, the game talks to the team's live backend over HTTPS, so a
## headset needs no cable; a laptop's own backend is still one setting away.
func _test_default_server_is_the_live_backend() -> void:
	check("the default server is the live vr-backend, over HTTPS", ScoreReporterScript.DEFAULT_URL == "https://vr-backend.opencodingsociety.com")
	check("and a laptop's own backend is still named for testing", ScoreReporterScript.LOCAL_URL == "http://127.0.0.1:8587")
	var file := ConfigFile.new()
	if OS.get_environment("OCSVR_API_URL") == "" and file.load(ScoreReporterScript.CONFIG_PATH) != OK:
		check("with nothing set on this computer, that's the server the game uses", ScoreReporterScript.server_url() == ScoreReporterScript.DEFAULT_URL,
			ScoreReporterScript.server_url())
	var preset := ConfigFile.new()
	check("the Quest build may use the network (Android's INTERNET permission), or sign-in and saving can't work there",
		preset.load("res://export_presets.cfg") == OK and preset.get_value("preset.0.options", "permissions/internet", false) == true)


# --- Phase 16 fixes: a slow server, signing out mid-sync, two headsets ----------
# The tests above answer at once, so a save or a sign-out never lands while a
# request is on its way. These wait SLOW seconds per reply, as a server over
# Wi-Fi does.

const DeskAnchor := preload("res://scripts/desk_anchor.gd")
const SLOW := 0.3
const CLASS_LOGIN := {"code": 200, "headers": ["Set-Cookie: jwt_python_flask=CLASS456; Path=/"], "body": {"message": "ok"}}


## Waits (up to `seconds`) until `done` is true.
func _until(done: Callable, seconds := 5.0) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame


## Waits until a request with this method has gone out (its reply still on its way).
func _until_sent(method: int) -> void:
	await _until(func() -> bool: return requests.any(func(r) -> bool: return r.method == method))


## Waits until the cloud sync has nothing left to do.
func _until_synced() -> void:
	var cloud: Node = root.get_node("SaveService").cloud
	await _until(func() -> bool: return not cloud._busy)


## A save file's data, or {} when it's missing or not JSON.
func _read_json(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if typeof(data) == TYPE_DICTIONARY else {}


func _puts() -> Array:
	return requests.filter(func(r) -> bool: return r.method == HTTPClient.METHOD_PUT)


func _kept_local(uid: String) -> String:
	var file := ConfigFile.new()
	file.load(TEST_SYNC % uid)
	return str(file.get_value("sync", "local", ""))


func _signed_in_and_synced(account: Node) -> void:
	await _sign_in(account, [{"code": 404, "headers": [], "body": {}}, _profile_reply({}, "2026-12-10T10:00:00Z")])
	await _until_synced()
	requests.clear()


func _test_slow_save_made_while_one_goes_up() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	await _signed_in_and_synced(account)
	delay = SLOW
	replies = [_profile_reply({}, "2026-12-10T10:00:00Z"), _profile_reply({}, "2026-12-10T10:05:00Z"),
		_profile_reply({}, "2026-12-10T10:05:00Z"), _profile_reply({}, "2026-12-10T10:06:00Z")]
	saves.set_setting("comfort", "seated")
	await _until_sent(HTTPClient.METHOD_PUT)
	saves.set_setting("pointer_hand", "left")
	await _until_synced()
	var puts := _puts()
	check("slow server: a save made while one is going up goes up next", puts.size() == 2
		and puts[1].body.data.settings.get("pointer_hand") == "left" and puts[1].body.get("updated_at") == "2026-12-10T10:05:00Z", _paths())
	check("slow server: the sync file remembers the save that went up, not a newer one",
		_kept_local("ada") == str(saves.profile.updated_at), [_kept_local("ada"), saves.profile.updated_at])
	await _account()


func _test_slow_save_made_while_the_accounts_comes_down() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	await _signed_in_and_synced(account)
	var remote: Dictionary = saves.profile.duplicate(true)
	remote.free_play["setup_pc.unbox"] = {"best_score": 50, "completed_at": "2026-12-11T00:00:00Z"}
	remote.updated_at = "2026-12-11T00:00:00.000Z"
	delay = SLOW
	replies = [_profile_reply(remote, "2026-12-11T00:00:00Z"), _profile_reply({}, "2026-12-11T00:01:00Z"),
		_profile_reply({}, "2026-12-11T00:01:00Z"), _profile_reply({}, "2026-12-11T00:02:00Z")]
	saves.cloud.sync_now()
	await _until_sent(HTTPClient.METHOD_GET)
	saves.record_task_result(MISSION, 90, 60, 1)
	await _until_synced()
	var on_disk := _read_json(TEST_LEARNER_SAVE % "ada")
	check("slow server: a save made while the account's save comes down isn't overwritten", saves.is_task_done(MISSION)
		and on_disk.get("free_play", {}).has(MISSION), [saves.profile.free_play.keys(), _paths()])
	check("slow server: it's merged with the account's save and sent", saves.is_task_done("setup_pc.unbox")
		and _puts().any(func(r) -> bool: return r.body.data.free_play.has(MISSION) and r.body.data.free_play.has("setup_pc.unbox")), _paths())
	await _account()


func _test_slow_sign_out_while_the_save_comes_down() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	await _signed_in_and_synced(account)
	var remote: Dictionary = saves.profile.duplicate(true)
	remote.free_play["setup_pc.unbox"] = {"best_score": 99, "completed_at": "2026-12-12T00:00:00Z"}
	remote.updated_at = "2026-12-12T00:00:00.000Z"
	delay = SLOW
	replies = [_profile_reply(remote, "2026-12-12T00:00:00Z")]
	saves.cloud.sync_now()
	await _until_sent(HTTPClient.METHOD_GET)
	account.sign_out()
	await _until_synced()
	var guest := _read_json(TEST_GUEST)
	check("slow server: signing out while the account's save comes down keeps it out of the guest save",
		saves.backend.path == TEST_GUEST and not saves.is_task_done("setup_pc.unbox") and saves.profile.learner_uid == null
		and not guest.get("free_play", {}).has("setup_pc.unbox"), [saves.backend.path, saves.profile.free_play.keys(), guest.get("learner_uid")])
	check("slow server: and writes no sync file for nobody", not FileAccess.file_exists(TEST_SYNC % ""))
	await _account()


func _test_slow_sign_out_while_a_save_goes_up() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	await _signed_in_and_synced(account)
	delay = SLOW
	replies = [_profile_reply({}, "2026-12-10T10:00:00Z"), _profile_reply({}, "2026-12-10T10:05:00Z")]
	saves.set_setting("comfort", "seated")
	await _until_sent(HTTPClient.METHOD_PUT)
	account.sign_out()
	await _until_synced()
	check("slow server: signing out while a save goes up writes no sync file for nobody", not FileAccess.file_exists(TEST_SYNC % ""))
	check("slow server: and the signed-out page doesn't say it saved", saves.cloud.status == "", saves.cloud.status)
	await _account()


func _test_scores_go_back_to_this_computers_account_after_sign_out() -> void:
	var account := await _account()
	await _signed_in_and_synced(account)
	replies = [_session({"learner_id": "ada"}), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "ada", "status": "completed"}}]
	await _play(MISSION, 0)
	account.sign_out()
	await process_frame
	requests.clear()
	reports.clear()
	replies = [CLASS_LOGIN, _session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	await _play(MISSION, 0)
	check("after signing out, scores go to the account set up on this computer, signed in as it",
		_paths() == ["/api/authenticate", "/api/sessions/start", "/api/sessions/complete"] and requests[0].body.get("uid") == "hop"
		and "Authorization: Bearer CLASS456" in requests[2].headers, _paths())
	check("and the panel names that account", reports == [[true, "Score saved to hop's progress."]], reports)
	await _account()


## Leaving a mission while its "start" is still on its way, and playing another:
## the late answer is for the first one, so the second isn't saved into it.
func _test_a_slow_start_never_lands_on_the_next_mission() -> void:
	reporter.api.token = "TOKEN123"
	# The first request is answered late, so the second takes the first reply.
	replies = [_session({"session_id": "second", "module": OTHER_MISSION}), _session({"session_id": "first"})]
	manager.now_ms = func() -> int: return 0
	delay = SLOW
	manager.begin(MISSION)
	await process_frame
	manager.leave()
	delay = 0.0
	manager.begin(OTHER_MISSION)
	await create_timer(SLOW * 2.0).timeout
	replies = [{"code": 200, "headers": [], "body": {"session_id": "second", "learner_id": "hop", "status": "completed"}}]
	manager.note_grab()
	manager.complete()
	await _until(func() -> bool: return not reports.is_empty())
	var sent: Dictionary = requests.back().body
	check("a late answer for the last mission isn't used for this one", _paths().back() == "/api/sessions/complete"
		and sent.module == OTHER_MISSION and sent.get("session_id") == "second", sent)


## A mission that ends while its "start" is still on its way is sent with its
## own mistakes and mode, though the player is in the next one by then.
func _test_a_result_is_read_when_the_mission_ends() -> void:
	reporter.api.token = "TOKEN123"
	replies = [_session(), _session({"session_id": "second"}),
		{"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	delay = SLOW
	manager.play_mode = "story"
	manager.begin(MISSION)
	manager.note_grab()
	manager.note_mistake()
	manager.note_mistake()
	manager.complete()
	manager.play_mode = "free_play"
	manager.begin(OTHER_MISSION)
	await _until(func() -> bool: return not reports.is_empty())
	manager.play_mode = ""
	manager.leave()
	var sent: Dictionary = requests.filter(func(r) -> bool: return r.path == "/api/sessions/complete")[0].body
	check("a result is sent as it was when the mission ended", sent.module == MISSION and sent.attempts == 3
		and sent.mode == "story" and sent.get("session_id") == "abc-123", sent)


## A score still being retried when the player signs out is dropped, not sent
## as whoever is there next.
func _test_a_retry_never_goes_to_another_account() -> void:
	var account := await _account()
	await _signed_in_and_synced(account)
	replies = [_session({"learner_id": "ada"}), {"code": 0, "headers": [], "body": null}, {"code": 0, "headers": [], "body": null}]
	reporter.retry_wait_s = 0.1
	await _play(MISSION, 0)
	var before: int = _paths().count("/api/sessions/complete")
	account.sign_out()
	await _until(func() -> bool: return not reports.is_empty())
	reporter.retry_wait_s = 0.0
	check("signing out while a score is retried stops the retries", before >= 1
		and _paths().count("/api/sessions/complete") == before, _paths())
	check("and the panel says it's kept for her", reports == [[false, "Score kept on this device. ada signed out, so it will be sent when they sign in again."]], reports)
	await _account()


## Two desk line-ups with the same corners (a saved one is read back as floats).
func _same_anchor(a, b) -> bool:
	var x := DeskAnchor.corners(a)
	var y := DeskAnchor.corners(b)
	return x.size() == 2 and y.size() == 2 and x[0].is_equal_approx(y[0]) and x[1].is_equal_approx(y[1])


## The desk line-up is two points in this headset's own tracking space, so it
## means nothing on another headset.
func _test_desk_line_up_stays_on_its_headset() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	await _signed_in_and_synced(account)
	var here := DeskAnchor.to_setting(Vector3(-0.6, 0.75, -0.4), Vector3(0.6, 0.75, -0.4))
	replies = [_profile_reply({}, "2026-12-10T10:00:00Z"), _profile_reply({}, "2026-12-10T10:01:00Z")]
	saves.set_setting(DeskAnchor.SETTING, here)
	await _until_synced()
	var remote: Dictionary = saves.profile.duplicate(true)
	remote.settings[DeskAnchor.SETTING] = DeskAnchor.to_setting(Vector3(1.0, 0.8, 2.0), Vector3(2.0, 0.8, 2.5))
	remote.settings.comfort = "seated"
	remote.free_play["setup_pc.unbox"] = {"best_score": 80, "completed_at": "2026-12-11T00:00:00Z"}
	remote.updated_at = "2026-12-11T00:00:00.000Z"
	replies = [_profile_reply(remote, "2026-12-11T00:00:00Z")]
	await saves.cloud.sync_now()
	var on_disk := _read_json(TEST_LEARNER_SAVE % "ada")
	check("another headset's save comes in, but this headset keeps its own desk line-up", saves.is_task_done("setup_pc.unbox")
		and _same_anchor(saves.setting(DeskAnchor.SETTING), here) and _same_anchor(on_disk.get("settings", {}).get(DeskAnchor.SETTING), here),
		[saves.profile.settings, on_disk.get("settings")])
	check("the player's other settings come along", saves.setting("comfort") == "seated", saves.profile.settings)
	await _account()
	await _sign_in(account, [_profile_reply(remote, "2026-12-11T00:00:00Z")])
	check("a headset that was never lined up doesn't take another's line-up", saves.is_task_done("setup_pc.unbox")
		and saves.setting(DeskAnchor.SETTING) == null, saves.profile.settings)
	await _account()


func _test_sync_refused_says_why() -> void:
	var account := await _account()
	var saves := root.get_node("SaveService")
	await _sign_in(account, [{"code": 403, "headers": [], "body": {"message": "Forbidden"}}])
	check("an account the server won't keep a saved game for (403, a guest account) is told so",
		saves.cloud.status.contains("can't save progress online") and not saves.cloud.status.contains("can't reach"), saves.cloud.status)
	await _account()
	await _sign_in(account, [{"code": 401, "headers": [], "body": {"message": "Token expired"}}])
	check("a sign-in the server no longer takes (401) says to sign in again",
		saves.cloud.status.contains("sign in again") and not saves.cloud.status.contains("can't reach"), saves.cloud.status)
	await _account()


# --- a server that keeps vr-backend's rules, and a second headset ----------------
# The tests above script each reply. These use one server with accounts, a
# clock in whole seconds, 404, 409 and the 256 KB limit, as vr-backend has, so
# whole stories (two headsets, a week later, a damaged file) can be played.

const Account := preload("res://scripts/net/ocs_account.gd")
const SaveServiceScript := preload("res://scripts/save/save_service.gd")
## uid -> {version, data (JSON text), t}: the profiles the server keeps.
var school := {}
## The scores the server keeps: [uid, module, session_id].
var school_scores: Array = []
## The server's clock, in seconds.
var school_t := 1000
## What's wrong with the server: "", "down", "401", "403", "not a save",
## "wifi page" (HTML for every GET), or "lost reply" (it does it, but the answer is lost).
var school_says := ""


func _school_time(t: int) -> String:
	return Time.get_datetime_string_from_unix_time(1766500000 + t) + "Z"


func _school_read(uid: String) -> Dictionary:
	return {"learner_id": uid, "schema_version": school[uid].version, "data": JSON.parse_string(school[uid].data), "updated_at": _school_time(school[uid].t)}


## The account's saved game, as the server has it.
func _on_server(uid: String) -> Dictionary:
	return JSON.parse_string(school[uid].data) if school.has(uid) else {}


func _school_server(method: int, url: String, headers: PackedStringArray, text: String) -> Dictionary:
	if url.ends_with("/api/vr/assignments"):
		return await _assignments_server(headers)
	var path := url.replace("http://test.local:8587", "")
	var token := ""
	for h in headers:
		if h.begins_with("Authorization: Bearer "):
			token = h.trim_prefix("Authorization: Bearer ")
	var body = JSON.parse_string(text) if text != "" else {}
	requests.append({"method": method, "path": path, "token": token, "body": body})
	var says := school_says
	if delay > 0.0:
		await create_timer(delay).timeout
	if says == "down":
		return _answer(0, null)
	if says == "wifi page" and method == HTTPClient.METHOD_GET:
		return _answer(404, null)
	if says == "not a save":
		return _answer(200, {"message": "Welcome to the Wi-Fi"})
	var out := _school_answer(method, path, token, body, says)
	return _answer(0, null) if says == "lost reply" and method != HTTPClient.METHOD_GET else out


func _school_answer(method: int, path: String, token: String, body, says: String) -> Dictionary:
	if path == "/api/authenticate":
		if body.password != "pw":
			return _answer(401, {"message": "Invalid user id or password"})
		return {"code": 200, "headers": PackedStringArray(["Set-Cookie: jwt_python_flask=T-%s; Path=/" % body.uid]), "body": {"message": "ok"}}
	if says == "401" or not token.begins_with("T-"):
		return _answer(401, {"message": "Token has expired!"})
	if says == "403":
		return _answer(403, {"message": "This type of account is not allowed to do that."})
	var uid := token.trim_prefix("T-")
	match path:
		"/api/id":
			return _answer(200, {"uid": uid, "name": uid.capitalize()})
		"/api/sessions/start":
			return _answer(201, {"session_id": "s%d-%s" % [requests.size(), uid], "learner_id": uid})
		"/api/sessions/complete":
			var id := str(body.get("session_id", ""))
			if id != "" and not id.ends_with("-" + uid):
				return _answer(404, {"message": "No training session with that session_id for this account"})
			if id == "" or not school_scores.any(func(s) -> bool: return s[2] == id):
				school_scores.append([uid, body.module, id])
			return _answer(200, {"learner_id": uid})
	if path != "/api/vr/profile":
		return _answer(200, {"summary": {}})
	if method == HTTPClient.METHOD_GET:
		return _answer(200, _school_read(uid)) if school.has(uid) else _answer(404, {"message": "No saved game for this account yet"})
	var size: int = JSON.stringify(body.data).to_utf8_buffer().size()
	if size > 256 * 1024:
		return _answer(400, {"message": "data is %d bytes; a profile can be at most 262144" % size})
	if school.has(uid) and body.has("updated_at") and _school_time(school[uid].t) > str(body.updated_at):
		return _answer(409, _school_read(uid))
	school[uid] = {"version": int(body.schema_version), "data": JSON.stringify(body.data), "t": school_t}
	return _answer(200, _school_read(uid))


func _answer(code: int, body) -> Dictionary:
	return {"code": code, "headers": PackedStringArray(), "body": body}


## Everybody signed out, no test files, an empty server.
func _school() -> Node:
	var account := await _account()
	school.clear()
	school_scores.clear()
	school_says = ""
	school_t += 100
	account.api.transport = _school_server
	reporter.api.transport = _school_server
	reporter.uid = ""
	reporter.password = ""
	return account


## Signs `uid` in on this headset (or on `there`, a second one).
func _school_in(uid := "ada", there := []) -> void:
	var account: Node = there[1] if there else root.get_node("OcsAccount")
	await account.sign_in(uid, "pw")
	await _settled(there)


## Waits until the cloud sync has nothing left to do.
func _settled(there := []) -> void:
	var cloud: Node = there[0].cloud if there else root.get_node("SaveService").cloud
	var quiet := [0]
	await _until(func() -> bool:
		quiet[0] = 0 if cloud._busy else quiet[0] + 1
		return quiet[0] > 3)


## The game started again: the learner's file is read from the disk, then synced.
func _start_again() -> void:
	var saves := root.get_node("SaveService")
	saves.use_backend(LocalSaveBackend.new(TEST_GUEST))
	await saves.cloud._on_account_changed()
	await _settled()


## A second headset: [its SaveService, its OcsAccount], with its own files.
func _second_headset() -> Array:
	var account: Node = Account.new()
	account.account_path = "user://test_ocsvr_b_account.cfg"
	root.add_child(account)
	account.assignments.list_path_format = "user://test_ocsvr_b_assigned_%s.json"
	var saves: Node = SaveServiceScript.new()
	# Its own files from the start: with the first headset signed in, it would
	# open that learner's save among the real ones, and sync it.
	saves.use_backend(LocalSaveBackend.new("user://test_ocsvr_b_guest.json"))
	root.add_child(saves)
	saves.cloud.guest_path = saves.backend.path
	saves.cloud.save_path_format = "user://test_ocsvr_b_save_%s.json"
	saves.cloud.sync_path_format = "user://test_ocsvr_b_sync_%s.cfg"
	manager.module_completed.disconnect(saves._on_module_completed)
	# Connected already, so the cloud sync doesn't start on the first headset's account.
	root.get_node("OcsAccount").changed.connect(saves.cloud._on_account_changed)
	for i in 2:
		await process_frame
	root.get_node("OcsAccount").changed.disconnect(saves.cloud._on_account_changed)
	account.changed.connect(saves.cloud._on_account_changed)
	account.api.transport = _school_server
	account.api.base_url = "http://test.local:8587"
	saves.cloud._account = account
	return [saves, account]


func _put_away(there: Array) -> void:
	for n in there:
		n.queue_free()
	await process_frame


const DESK_SPOT := [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.9, 0]


## A desk with `n` items.
func _desk(n: int, item := "cpu") -> Array:
	return range(n).map(func(i) -> Dictionary: return {"item": item, "uid": "i%d" % i, "transform": DESK_SPOT})


## Ada, signed in, with a task, a Story step and a desk, all on the server.
func _ada_with_progress() -> void:
	var saves := root.get_node("SaveService")
	await _school_in()
	saves.record_task_result(MISSION, 100, 50, 1)
	saves.record_task_result("setup_pc.unbox", 90, 50, 1, "story", "irl")
	saves.save_world_layout(_desk(2))
	await _settled()
	school_t += 100


## What of Ada's progress the server has: [the task, the Story step, the desk's size].
func _ada_on_server() -> Array:
	var d := _on_server("ada")
	return [d.free_play.has(MISSION), d.story.irl.completed.has("setup_pc.unbox"), d.open_world.layout.size()]


## The learner's file on this device is damaged or gone. The account has the
## good copy: it comes back, and nothing empty is ever sent up over it.
func _test_a_damaged_save_never_reaches_the_account() -> void:
	var account := await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	var path := TEST_LEARNER_SAVE % "ada"
	var text := FileAccess.get_file_as_string(path)
	var server: Dictionary = school.ada.duplicate()
	var sync := FileAccess.get_file_as_string(TEST_SYNC % "ada")
	for how in ["empty", "half", "a list", "missing", "missing, with a .tmp"]:
		for old in [".tmp", ".bak"]:
			DirAccess.remove_absolute(path + old)
		match how:
			"empty": FileAccess.open(path, FileAccess.WRITE).close()
			"half": FileAccess.open(path, FileAccess.WRITE).store_string(text.left(text.length() / 2))
			"a list": FileAccess.open(path, FileAccess.WRITE).store_string("[]")
			"missing": DirAccess.remove_absolute(path)
			"missing, with a .tmp": DirAccess.rename_absolute(path, path + ".tmp")
		# The first save lands before the server has answered, as a quick player's does.
		saves.use_backend(LocalSaveBackend.new(TEST_GUEST))
		delay = 0.05
		saves.cloud._on_account_changed()
		saves.set_setting("comfort", "seated")
		await _settled()
		delay = 0.0
		check("damaged save (%s): the account keeps everything" % how, _ada_on_server() == [true, true, 2], _ada_on_server())
		check("damaged save (%s): and it's back on this device" % how, saves.is_task_done(MISSION) and saves.is_story_done("irl", "setup_pc.unbox")
			and saves.load_world_layout().size() == 2, saves.profile.free_play.keys())
		school.ada = server.duplicate()
		FileAccess.open(path, FileAccess.WRITE).store_string(text)
		FileAccess.open(TEST_SYNC % "ada", FileAccess.WRITE).store_string(sync)
	account.sign_out()
	await _account()


## A sign-in page on school Wi-Fi, or anything else that isn't a saved game,
## never becomes one, here or in the account.
func _test_a_reply_that_is_not_a_save() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	for odd in ["not a save", "wifi page"]:
		school_says = odd
		await saves.cloud.sync_now()
		await _settled()
		var here: bool = saves.is_task_done(MISSION)
		check("%s: nothing here changes, and it doesn't say it saved" % odd, here and not saves.cloud.status.contains("is saved to")
			and not saves.cloud.status.contains("came from"), [here, saves.cloud.status])
		school_says = ""
		school_t += 5
		saves.set_setting("comfort", "seated" if saves.setting("comfort") == "standing" else "standing")
		await _settled()
		check("%s: and the account keeps everything" % odd, _ada_on_server() == [true, true, 2], _ada_on_server())
	await _account()


## This device can't write its file (full): the account still gets the save,
## and the old file left here never goes up over it at the next start.
func _test_a_full_device_still_saves_online() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	var path: String = saves.backend.path
	saves.backend.path = "user://no_such_folder/save.json"
	saves.record_task_result("setup_pc.power_on", 70, 5, 1)
	await _settled()
	check("a device that can't save still sends the save to the account", _on_server("ada").free_play.has("setup_pc.power_on"), _on_server("ada").free_play.keys())
	check("and says which one has it", saves.cloud.status.contains("this device couldn't"), saves.cloud.status)
	saves.backend.path = path
	school_t += 5
	await _start_again()
	saves.set_setting("comfort", "seated")
	await _settled()
	check("its old file never replaces the account's newer save", _on_server("ada").free_play.has("setup_pc.power_on") and saves.is_task_done("setup_pc.power_on"),
		[_on_server("ada").free_play.keys(), saves.profile.free_play.keys()])
	await _account()


## Ada signs in for the first time on a headset somebody has already played on:
## her desk, settings and place in the Story stay hers, and she gains the results.
func _test_first_sign_in_on_a_used_headset() -> void:
	var account := await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	saves.set_setting("comfort", "seated")
	saves.set_setting("reduce_motion", "on")
	saves.set_story_current("irl", "setup_pc.connect_peripherals")
	await _settled()
	school_t += 100
	var there := await _second_headset()
	there[0].record_task_result("setup_pc.power_on", 40, 50, 1)
	there[0].set_setting("pointer_hand", "left")
	there[0].set_setting(DeskAnchor.SETTING, DeskAnchor.to_setting(Vector3(-0.6, 0.75, -0.4), Vector3(0.6, 0.75, -0.4)))
	there[0].set_story_current("irl", "setup_pc.unbox")
	there[0].save_world_layout(_desk(1, "ssd"))
	await _school_in("ada", there)
	var d := _on_server("ada")
	check("a used headset: her Open World desk stays hers", d.open_world.layout.size() == 2 and d.open_world.layout[0].item == "cpu", d.open_world.layout.size())
	check("a used headset: so do her settings", d.settings.comfort == "seated" and d.settings.get("reduce_motion") == "on" and d.settings.pointer_hand == "right", d.settings)
	check("a used headset: and her place in the Story", d.story.irl.current == "setup_pc.connect_peripherals", d.story.irl.current)
	check("a used headset: she gains what was played there", d.free_play.has("setup_pc.power_on") and d.free_play.has(MISSION), d.free_play.keys())
	check("a used headset: the desk line-up is still this headset's", there[0].setting(DeskAnchor.SETTING) != null)
	await _put_away(there)
	account.sign_out()
	await _account()


## What was played without an account goes into the first account that signs in
## on this device, once. Nobody else gets it, and the guest save starts fresh.
func _test_guest_progress_goes_to_one_account() -> void:
	var account := await _school()
	var saves := root.get_node("SaveService")
	saves.record_task_result(MISSION, 100, 5, 1, "story", "irl")
	saves.save_world_layout(_desk(3))
	await _school_in("ada")
	check("the first account to sign in gets what was played before", _on_server("ada").story.irl.completed == [MISSION]
		and _on_server("ada").open_world.layout.size() == 3, _on_server("ada").get("story"))
	account.sign_out()
	await _settled()
	check("the guest save then starts fresh", not saves.is_story_done("irl", MISSION) and saves.load_world_layout().is_empty(), saves.profile.story.irl)
	check("with a copy kept on the device", FileAccess.get_file_as_string(TEST_GUEST + ".moved").contains(MISSION))
	await _school_in("bob")
	check("the next account doesn't get it", not _on_server("bob").story.irl.completed.has(MISSION), _on_server("bob").story.irl.completed)
	account.sign_out()
	await _settled()
	saves.record_task_result("setup_pc.power_on", 60, 5, 1)
	await _school_in("cleo")
	check("nor does anyone get what a later guest played", not _on_server("cleo").free_play.has("setup_pc.power_on"), _on_server("cleo").free_play.keys())
	account.sign_out()
	await _settled()
	check("which stays in the guest save", saves.is_task_done("setup_pc.power_on"))
	await _account()


## A headset that had accounts on it before this rule: its guest save was
## already copied into the first of them.
func _test_an_old_headset_has_given_its_guest_save() -> void:
	var account := await _school()
	var saves := root.get_node("SaveService")
	await _school_in("ada")
	account.sign_out()
	await _settled()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_GUEST + ".moved"))
	saves.record_task_result(MISSION, 100, 5, 1)
	await _school_in("bob")
	check("a headset with an account's save on it already gives the guest's to nobody", not _on_server("bob").free_play.has(MISSION), _on_server("bob").free_play.keys())
	account.sign_out()
	await _settled()
	check("and the guest keeps it", saves.is_task_done(MISSION))
	await _account()


## Two headsets with different desks: the one changed last wins, whichever
## headset merges.
func _test_the_newest_desk_wins() -> void:
	var old := {"open_world": {"layout": _desk(1), "saved_at": "2026-12-10T10:00:00.000Z"}}
	var new := {"open_world": {"layout": _desk(3), "saved_at": "2026-12-11T10:00:00.000Z"}}
	var unstamped := {"open_world": {"layout": _desk(2)}}
	check("merging keeps the desk changed last, either way round", CloudSync.merge(old, new).open_world.layout.size() == 3
		and CloudSync.merge(new, old).open_world.layout.size() == 3)
	check("a desk from before desks were stamped loses to a stamped one", CloudSync.merge(unstamped, old).open_world.layout.size() == 1
		and CloudSync.merge(old, unstamped).open_world.layout.size() == 1)
	await _school()
	var saves := root.get_node("SaveService")
	await _school_in()
	saves.save_world_layout(_desk(1))
	await _settled()
	school_t += 5
	var there := await _second_headset()
	await _school_in("ada", there)
	school_says = "down"
	saves.record_task_result(MISSION, 80, 5, 1)
	await _settled()
	school_says = ""
	school_t += 5
	await create_timer(0.02).timeout
	there[0].save_world_layout(_desk(3))
	await _settled(there)
	school_t += 5
	await saves.cloud.sync_now()
	await _settled()
	check("a headset that was offline doesn't put its old desk over the newer one", _on_server("ada").open_world.layout.size() == 3
		and saves.load_world_layout().size() == 3 and _on_server("ada").free_play.has(MISSION), _on_server("ada").open_world.layout.size())
	await _put_away(there)
	await _account()


## A reset stays a reset, though another copy of the save still has the results.
func _test_a_reset_stays() -> void:
	var account := await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	saves.set_story_current("irl", "setup_pc.power_on")
	await _settled()
	school_says = "lost reply"
	saves.record_task_result("setup_pc.power_on", 70, 5, 1)
	await _settled()
	school_says = ""
	school_t += 5
	await create_timer(0.02).timeout
	saves.reset_free_play()
	saves.reset_story()
	await _settled()
	check("a reset stays after a save whose reply was lost", saves.profile.free_play.is_empty() and saves.profile.story.irl.completed.is_empty()
		and saves.story_current("irl") == "" and _on_server("ada").free_play.is_empty(), [saves.profile.free_play.keys(), saves.profile.story.irl.completed, saves.story_current("irl")])
	saves.record_task_result(MISSION, 55, 5, 1)
	await _settled()
	check("what's played after it is kept", _on_server("ada").free_play.has(MISSION))
	school_t += 5
	var there := await _second_headset()
	await _school_in("ada", there)
	school_says = "down"
	there[0].set_setting("comfort", "seated")
	await _settled(there)
	school_says = ""
	school_t += 5
	await create_timer(0.02).timeout
	saves.reset_free_play()
	await _settled()
	school_t += 5
	await there[0].cloud.sync_now()
	await _settled(there)
	school_t += 5
	await saves.cloud.sync_now()
	await _settled()
	check("another headset's unsent setting doesn't bring the results back", saves.profile.free_play.is_empty() and _on_server("ada").free_play.is_empty()
		and there[0].profile.free_play.is_empty(), saves.profile.free_play.keys())
	check("and the setting still arrives", _on_server("ada").settings.comfort == "seated")
	await _put_away(there)
	account.sign_out()
	await _account()
	# A guest who reset their own scores must not reset the account they sign in to.
	await _school()
	await _ada_with_progress()
	account.sign_out()
	there = await _second_headset()
	there[0].record_task_result("setup_pc.power_on", 40, 5, 1)
	there[0].reset_free_play()
	there[0].reset_story()
	await _school_in("ada", there)
	check("a guest's reset never clears the account they sign in to", _ada_on_server() == [true, true, 2], _ada_on_server())
	await _put_away(there)
	await _account()


## vr-backend's stamps are whole seconds, so two headsets saving in the same
## second get the same one. Neither may lose a task.
func _test_two_headsets_in_the_same_second() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _school_in()
	var there := await _second_headset()
	await _school_in("ada", there)
	school_t += 5
	saves.record_task_result(MISSION, 80, 5, 1)
	await _settled()
	there[0].record_task_result("setup_pc.unbox", 80, 5, 1)
	await _settled(there)
	school_t += 5
	saves.record_task_result("setup_pc.power_on", 80, 5, 1)
	await _settled()
	school_t += 5
	await there[0].cloud.sync_now()
	await _settled(there)
	check("two headsets saving in the same second keep both tasks", _on_server("ada").free_play.size() == 3
		and there[0].profile.free_play.size() == 3 and saves.profile.free_play.size() == 3, [_on_server("ada").free_play.keys(), there[0].profile.free_play.keys()])
	# Even a save that was overwritten on the server comes back from the headset that made it.
	there[0].record_task_result("build_network.switch", 80, 5, 1)
	await _settled(there)
	school.ada = {"version": 2, "data": JSON.stringify(saves.profile), "t": school_t + 1}
	school_t += 5
	await there[0].cloud.sync_now()
	await _settled(there)
	check("a task lost from the account comes back from the headset that has it", _on_server("ada").free_play.has("build_network.switch"), _on_server("ada").free_play.keys())
	await _put_away(there)
	await _account()


## A desk too big for the server (256 KB) stays on this device; everything else
## still goes up, and the account keeps the desk it had.
func _test_a_very_big_desk() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	var cables := []
	for i in 900:
		var spot := range(12).map(func(_x) -> float: return randf())
		cables.append({"item": "cable_ethernet", "uid": "i%d" % i, "transform": spot, "ends": [{"transform": spot, "in": {"uid": "i1", "port": "Port1"}}, {"transform": spot}]})
	saves.save_world_layout(cables.slice(0, 500))
	await _settled()
	check("a desk with 500 cables fits (places are rounded)", _on_server("ada").open_world.layout.size() == 500, saves.cloud.status.left(120))
	school_t += 5
	saves.save_world_layout(cables)
	await _settled()
	school_t += 5
	saves.record_task_result("setup_pc.power_on", 60, 5, 1)
	await _settled()
	check("with a desk too big to send, a finished task still goes up", _on_server("ada").free_play.has("setup_pc.power_on"), saves.cloud.status.left(120))
	check("and the page says the desk didn't", saves.cloud.status.contains("desk is too big"), saves.cloud.status.left(120))
	check("the account keeps the desk it had", _on_server("ada").open_world.layout.size() == 500, _on_server("ada").open_world.layout.size())
	var there := await _second_headset()
	await _school_in("ada", there)
	school_t += 5
	there[0].record_task_result("build_network.switch", 60, 5, 1)
	await _settled(there)
	school_t += 5
	await _start_again()
	check("and this device keeps its big one when the account's save comes in", saves.load_world_layout().size() == 900
		and saves.is_task_done("build_network.switch"), saves.load_world_layout().size())
	await _put_away(there)
	await _account()


## Each list of the activity is everything on either side, whichever device merges.
func _test_merge_joins_the_activity() -> void:
	var a := {"activity": {"days": ["2026-12-21", "2026-12-22"], "notes": ["two_ways"], "seen": []}}
	var b := {"activity": {"days": ["2026-12-20", "2026-12-22"], "notes": ["no_router", "two_ways"], "seen": ["finale_irl"], "stickers": ["one"]}}
	var all := {"days": ["2026-12-20", "2026-12-21", "2026-12-22"], "notes": ["no_router", "two_ways"], "seen": ["finale_irl"], "stickers": ["one"]}
	for account_first in [false, true]:
		check("merging joins the lists, a newer game's too, either way round", CloudSync.merge(a, b, account_first).get("activity") == all
			and CloudSync.merge(b, a, account_first).get("activity") == all, [CloudSync.merge(a, b, account_first).get("activity"), CloudSync.merge(b, a, account_first).get("activity")])
	check("and leaves both saves as they were", a.activity.days.size() == 2 and b.activity.notes.size() == 2 and not a.activity.has("stickers"), [a, b])
	check("a save without them takes the other's", CloudSync.merge({}, b).get("activity") == b.activity and CloudSync.merge(b, {}).get("activity") == b.activity)
	var one := {"activity": {"races": [{"id": "a"}, 7.0]}}
	var two := {"activity": {"races": [{"id": "b"}, {"id": "a"}]}}
	var races: Array = CloudSync.merge(one, two).activity.races
	check("a newer game's list keeps entries that aren't text, in the same order on both devices", races.size() == 3 and races.has({"id": "a"})
		and races.has({"id": "b"}) and races.has(7.0) and races == CloudSync.merge(two, one).activity.races, races)
	var day := func(i) -> String: return Time.get_date_string_from_unix_time((20000 + i) * 86400)
	var many: Dictionary = CloudSync.merge({"activity": {"days": range(0, 300).map(day)}}, {"activity": {"days": range(200, 500).map(day)}})
	check("500 days between them become the newest 400", many.activity.days == range(100, 500).map(day), many.activity.days.size())


## Two headsets that were apart: what each one added is on both, and once they
## match nothing more is sent.
func _test_two_headsets_join_their_days_and_notes() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _school_in()
	var there := await _second_headset()
	await _school_in("ada", there)
	school_says = "down"
	saves.today = func() -> String: return "2026-12-21"
	there[0].today = func() -> String: return "2026-12-22"
	saves.record_task_result(MISSION, 80, 5, 1)
	saves.mark("notes", "two_ways")
	there[0].record_task_result(MISSION, 90, 5, 1)
	there[0].mark("notes", "no_router")
	await _settled()
	await _settled(there)
	school_says = ""
	for i in 2:
		school_t += 5
		await saves.cloud.sync_now()
		school_t += 5
		await there[0].cloud.sync_now()
	var joined := [["2026-12-21", "2026-12-22"], ["no_router", "two_ways"]]
	var got := [saves, there[0]].map(func(s) -> Array: return [s.activity("days"), s.activity("notes")])
	check("both headsets have both days and both notes", got == [joined, joined], got)
	check("and so does the account", [_on_server("ada").activity.days, _on_server("ada").activity.notes] == joined, _on_server("ada").get("activity"))
	check("on the disk too", _read_json(TEST_LEARNER_SAVE % "ada").get("activity", {}).get("days") == joined[0])
	requests.clear()
	await saves.cloud.sync_now()
	await there[0].cloud.sync_now()
	check("once they match, nothing more is sent", _puts().is_empty(), _paths())
	saves.today = func() -> String: return Time.get_date_string_from_system()
	await _put_away(there)
	await _account()


## The endings go with the Story they belong to: a reset forgets them on every
## device, and one watched after playing the Story again stays.
func _test_a_reset_forgets_the_endings_everywhere() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _school_in()
	saves.record_task_result("setup_pc.unbox", 90, 5, 1, "story", "irl")
	saves.mark("seen", "finale_irl")
	saves.mark("notes", "two_ways")
	await _settled()
	school_t += 5
	var there := await _second_headset()
	await _school_in("ada", there)
	check("an ending watched on one headset is known on the other", there[0].activity("seen") == ["finale_irl"], there[0].activity("seen"))
	school_says = "down"
	there[0].mark("notes", "no_router")
	await _settled(there)
	school_says = ""
	school_t += 5
	await create_timer(0.02).timeout
	saves.reset_story()
	await _settled()
	school_t += 5
	await there[0].cloud.sync_now()
	school_t += 5
	await saves.cloud.sync_now()
	check("a headset that hadn't heard of the reset doesn't bring the ending back", saves.activity("seen") == [] and there[0].activity("seen") == []
		and _on_server("ada").activity.seen == [], [saves.activity("seen"), there[0].activity("seen"), _on_server("ada").activity.seen])
	check("and its note still arrives", saves.activity("notes") == ["no_router", "two_ways"], saves.activity("notes"))
	await create_timer(0.02).timeout
	there[0].record_task_result("setup_pc.unbox", 90, 5, 1, "story", "irl")
	there[0].mark("seen", "finale_irl")
	await _settled(there)
	school_t += 5
	await saves.cloud.sync_now()
	check("watched again after the reset, it stays", saves.activity("seen") == ["finale_irl"] and there[0].activity("seen") == ["finale_irl"], [saves.activity("seen"), there[0].activity("seen")])
	await _put_away(there)
	await _account()
	# Played after the reset by somebody who hadn't heard of it (a guest, say).
	var reset := {"reset_at": {"story": "2026-12-10T00:00:00.000Z"}, "activity": {"seen": []}}
	var guest := {"story": {"irl": {"current": "", "completed": ["setup_pc.unbox"], "results": {"setup_pc.unbox": {"best_score": 90, "completed_at": "2026-12-11T00:00:00.000Z"}}}},
		"activity": {"seen": ["finale_irl"]}}
	check("an ending whose whole Story is newer than the reset stays", CloudSync.merge(reset, guest, true).get("activity", {}).get("seen") == ["finale_irl"]
		and CloudSync.merge(guest, reset).get("activity", {}).get("seen") == ["finale_irl"], CloudSync.merge(reset, guest, true).get("activity"))


## What a guest did goes into the first account with the rest of their save, once.
func _test_a_guests_activity_goes_along() -> void:
	var account := await _school()
	var saves := root.get_node("SaveService")
	school.ada = {"version": 2, "t": school_t, "data": JSON.stringify({"schema_version": 2, "updated_at": "2026-12-01T00:00:00.000Z",
		"activity": {"days": ["2026-12-01"], "notes": ["two_ways"], "seen": []}})}
	saves.today = func() -> String: return "2026-12-21"
	saves.record_task_result(MISSION, 80, 5, 1)
	saves.mark("notes", "no_router")
	saves.set_setting("comfort", "seated")
	school_t += 5
	await _school_in("ada")
	check("the first account gets the guest's days and notes beside its own", saves.activity("days") == ["2026-12-01", "2026-12-21"]
		and saves.activity("notes") == ["no_router", "two_ways"] and _on_server("ada").activity.days == ["2026-12-01", "2026-12-21"], [saves.profile.activity, _on_server("ada").activity])
	account.sign_out()
	await _settled()
	check("the guest save starts fresh", saves.activity("days") == [] and saves.activity("notes") == [], saves.profile.activity)
	await _school_in("bob")
	check("and the next account gets none of it", saves.activity("days") == [] and _on_server("bob").activity.notes == [], saves.profile.activity)
	saves.today = func() -> String: return Time.get_date_string_from_system()
	account.sign_out()
	await _account()


## A headset with an older game saves without these lists: the headset that has
## them puts them back.
func _test_an_older_game_cannot_drop_the_activity() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _school_in()
	saves.record_task_result(MISSION, 80, 5, 1)
	saves.mark("notes", "two_ways")
	await _settled()
	school_t += 5
	var older := _on_server("ada")
	older.erase("activity")
	older.free_play["setup_pc.unbox"] = {"best_score": 70, "completed_at": "2026-12-22T00:00:00.000Z"}
	older.updated_at = "2999-01-01T00:00:00.000Z"
	school.ada = {"version": 2, "data": JSON.stringify(older), "t": school_t}
	school_t += 5
	await saves.cloud.sync_now()
	await _settled()
	check("a save from an older game doesn't lose the days and notes", saves.activity("notes") == ["two_ways"] and saves.activity("days").size() == 1
		and saves.is_task_done("setup_pc.unbox"), saves.profile.activity)
	check("and the account has them again", _on_server("ada").get("activity", {}).get("notes") == ["two_ways"], _on_server("ada").get("activity"))
	await _account()


## A desk that only just fits must not fill the account: days and scores are
## added long after it, and they would stop going up.
func _test_a_big_desk_leaves_room_for_progress() -> void:
	var sync: Script = CloudSync
	var full: Dictionary = SaveServiceScript.new_profile()
	for task in ModuleRegistry.load_from().missions.keys():
		var result := {"best_score": 100, "last_score": 100, "attempts": 100, "completions": 100, "best_time_s": 1000, "completed_at": "2026-12-23T00:00:00.000Z"}
		full.free_play[task] = result
		for chapter in ["irl", "cloud"]:
			full.story[chapter].results[task] = result
			full.story[chapter].completed.append(task)
	full.activity.days = range(400).map(func(i) -> String: return Time.get_date_string_from_unix_time((20000 + i) * 86400))
	full.activity.notes = range(40).map(func(i) -> String: return "a_lab_note_%d" % i)
	var rest := JSON.stringify(full).to_utf8_buffer().size()
	var room: int = CloudSync.MAX_BYTES - sync.get_script_constant_map().get("MAX_DESK_BYTES", CloudSync.MAX_BYTES)
	check("everything but the desk has room beside the biggest desk", full.free_play.size() >= 30 and rest < room, [full.free_play.size(), rest, room])
	await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	var desk := []
	while JSON.stringify(desk).length() < CloudSync.MAX_BYTES - 3000:
		for i in 10:
			desk.append({"item": "cpu", "uid": "i%d" % desk.size(), "transform": range(12).map(func(_x) -> float: return roundf(randf() * 10000.0) / 10000.0)})
	saves.save_world_layout(desk)
	await _settled()
	for i in 300:
		saves.profile.activity.days.append(Time.get_date_string_from_unix_time((19000 + i) * 86400))
	school_t += 5
	saves.record_task_result("setup_pc.power_on", 60, 5, 1)
	await _settled()
	check("a desk that just fits doesn't stop later progress", _on_server("ada").free_play.has("setup_pc.power_on") and _on_server("ada").activity.days.size() == 301,
		[_on_server("ada").open_world.layout.size(), saves.cloud.status.left(140)])
	check("and it's still whole on this device", saves.load_world_layout().size() == desk.size())
	await _account()


## A loud laptop must not make a headset loud: sound and vibration belong to the
## device, whichever way the save travels.
func _test_sound_and_vibration_stay_on_their_device() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _school_in()
	var there := await _second_headset()
	there[0].set_setting("sound", "low")
	there[0].set_setting("volume", "15")
	await _school_in("ada", there)
	school_t += 5
	saves.set_setting("sound", "loud")
	saves.set_setting("volume", "100")
	saves.set_setting("vibration", "off")
	saves.set_setting("comfort", "seated")
	await _settled()
	school_t += 5
	await there[0].cloud.sync_now()
	check("one device's sound and vibration don't change the other's", there[0].setting("sound") == "low" and there[0].setting("vibration") == null, there[0].profile.settings)
	check("nor does the volume slider", there[0].setting("volume") == "15", there[0].profile.settings)
	check("the player's other settings do", there[0].setting("comfort") == "seated", there[0].profile.settings)
	there[0].record_task_result(MISSION, 60, 5, 1)
	await _settled(there)
	school_t += 5
	await saves.cloud.sync_now()
	check("nor the other way round", saves.is_task_done(MISSION) and saves.setting("sound") == "loud" and saves.setting("vibration") == "off"
		and saves.setting("volume") == "100", saves.profile.settings)
	await _put_away(there)
	await _account()


## A user ID that can't be a file name still gets its own save on this device.
func _test_odd_user_ids_save_on_this_device() -> void:
	var seen := {}
	for uid in ["a/b", "a:b", "x".repeat(255), "..", "a%sb"]:
		var account := await _school()
		var saves := root.get_node("SaveService")
		await _school_in(uid)
		saves.record_task_result(MISSION, 60, 5, 1)
		await _settled()
		var here := _read_json(saves.backend.path)
		check("user ID \"%s\" saves on this device" % uid.left(12), here.get("free_play", {}).has(MISSION) and saves.backend.path != TEST_GUEST
			and not seen.has(saves.backend.path), saves.backend.path.left(80))
		seen[saves.backend.path] = true
		account.sign_out()
		await _settled()
	var account := await _school()
	await _school_in("Ada-Lovelace_1")
	check("an ordinary user ID keeps the file name it had", root.get_node("SaveService").backend.path == TEST_LEARNER_SAVE % "Ada-Lovelace_1")
	account.sign_out()
	await _account()


## A save that couldn't go up is tried again after a while, without waiting for
## the next save.
func _test_the_sync_tries_again_by_itself() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	saves.cloud.set("retry_first_s", 0.1)
	await _school_in()
	school_says = "down"
	saves.record_task_result(MISSION, 60, 5, 1)
	await _settled()
	school_says = ""
	school_t += 5
	await _until(func() -> bool: return _on_server("ada").free_play.has(MISSION), 2.0)
	check("once the server is back, the save goes up by itself", _on_server("ada").free_play.has(MISSION), saves.cloud.status)
	saves.cloud.set("retry_first_s", 30.0)
	await _account()


## A week later the kept login has run out. The learner keeps playing in their
## own save, is told, and what they play goes up once they sign in again.
func _test_a_run_out_login_keeps_playing() -> void:
	var account := await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	school_says = "401"
	account.api.token = ""
	account.uid = ""
	saves.use_backend(LocalSaveBackend.new(TEST_GUEST))
	await account.restore()
	await _settled()
	check("a login that ran out: their own progress is still there", saves.is_task_done(MISSION) and saves.backend.path == TEST_LEARNER_SAVE % "ada", saves.backend.path)
	check("a login that ran out: the game says to sign in again", saves.cloud.status.contains("sign in again"), saves.cloud.status)
	saves.record_task_result("setup_pc.power_on", 95, 50, 1)
	await _settled()
	await _start_again()
	check("a login that ran out: the same after a restart", saves.is_task_done("setup_pc.power_on") and not account.is_signed_in() and account.uid == "ada", account.uid)
	school_says = ""
	school_t += 5
	await _school_in("ada")
	check("what was played meanwhile goes up after signing in again", _on_server("ada").free_play.has("setup_pc.power_on") and _on_server("ada").free_play.has(MISSION),
		_on_server("ada").free_play.keys())
	# It can run out in the middle of playing, too.
	school_says = "401"
	saves.record_task_result("build_network.switch", 95, 50, 1)
	await _settled()
	check("a login that runs out while playing says so", not account.is_signed_in() and account.uid == "ada" and saves.cloud.status.contains("sign in again"), saves.cloud.status)
	school_says = ""
	account.sign_out()
	await _settled()
	check("signing out then goes back to the guest save", account.uid == "" and saves.backend.path == TEST_GUEST and not saves.is_task_done(MISSION), saves.backend.path)
	await _account()


## Ada's login has run out and Bob signs in on her headset: nothing of hers may
## go out on his login, not even in between the sign-in's two replies.
func _test_bob_signs_in_after_adas_login_ran_out() -> void:
	var account := await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	school_says = "401"
	await saves.cloud.sync_now()
	await _settled()
	school_says = ""
	delay = 0.1
	account.sign_in("bob", "pw")
	await create_timer(0.15).timeout
	saves.record_task_result("setup_pc.power_on", 95, 50, 1)
	await _until(func() -> bool: return account.is_signed_in() and account.uid == "bob")
	await _settled()
	delay = 0.0
	check("bob's account has none of ada's progress", school.has("bob") and _on_server("bob").free_play.is_empty(), _on_server("bob").get("free_play"))
	account.sign_out()
	school_t += 5
	await _school_in("ada")
	check("ada's is there when she signs in", _on_server("ada").free_play.has("setup_pc.power_on"), _on_server("ada").free_play.keys())
	await _account()


## Sign in pressed twice, with the second reply lost: still signed in, and
## Sign out still works.
func _test_sign_in_pressed_twice() -> void:
	var account := await _school()
	var saves := root.get_node("SaveService")
	delay = 0.1
	account.sign_in("ada", "pw")
	await create_timer(0.15).timeout
	account.sign_in("ada", "pw")
	await create_timer(0.1).timeout
	school_says = "down"
	await create_timer(0.3).timeout
	school_says = ""
	await _settled()
	delay = 0.0
	check("pressing Sign in twice is one sign-in", requests.filter(func(r) -> bool: return r.path == "/api/authenticate").size() == 1, _paths())
	check("pressing it twice never leaves you half signed out", account.is_signed_in() == (saves.backend.path != TEST_GUEST), [account.uid, account.api.token, saves.backend.path])
	account.sign_out()
	await _settled()
	check("and Sign out still goes back to the guest save", saves.backend.path == TEST_GUEST, saves.backend.path)
	await _account()


## The launch check of an old login answers late, after somebody has signed in.
func _test_a_late_answer_about_the_old_login() -> void:
	var account := await _school()
	var file := ConfigFile.new()
	file.set_value("account", "uid", "old")
	file.set_value("account", "name", "old")
	file.set_value("account", "token", "T-old")
	file.save(TEST_ACCOUNT)
	delay = 0.4
	school_says = "401"
	account.restore()
	await process_frame
	delay = 0.0
	school_says = ""
	account.sign_out()
	await _school_in("ada")
	await create_timer(0.6).timeout
	check("a late answer about the old login doesn't sign out the new one", account.uid == "ada" and account.is_signed_in(), [account.uid, account.api.token])
	await _account()


## The login never follows a redirect to another address.
func _test_the_login_is_not_sent_on() -> void:
	var here := TCPServer.new()
	var there := TCPServer.new()
	here.listen(0, "127.0.0.1")
	there.listen(0, "127.0.0.1")
	var api := TrainingApi.new()
	root.add_child(api)
	api.base_url = "http://127.0.0.1:%d" % here.get_local_port()
	api.token = "SECRET"
	var reply := []
	var ask := func() -> void: reply.append(await api.who_am_i())
	ask.call()
	await _until(func() -> bool: return here.is_connection_available())
	var peer := here.take_connection()
	await create_timer(0.1).timeout
	peer.put_data(("HTTP/1.1 302 Found\r\nLocation: http://127.0.0.1:%d/api/id\r\nContent-Length: 0\r\nConnection: close\r\n\r\n" % there.get_local_port()).to_utf8_buffer())
	await _until(func() -> bool: return not reply.is_empty() or there.is_connection_available(), 3.0)
	check("a redirect to another address doesn't get the login", not there.is_connection_available() and reply.size() == 1 and reply[0].has("error"), reply)
	api.queue_free()
	await process_frame


## Plays a mission to its end and waits for what the panel is told.
func _play_and_wait(id := MISSION) -> void:
	reports.clear()
	await _play(id)
	await _until(func() -> bool: return not reports.is_empty())
	await _settled()


## A score that can't be sent is kept on this device and sent later, once, to
## the learner who earned it.
func _test_unsent_scores_go_later() -> void:
	var account := await _school()
	await _school_in("ada")
	school_says = "down"
	await _play_and_wait()
	check("offline: the panel says the score is kept, not lost", reports.size() == 1 and not reports[0][0] and reports[0][1].contains("kept on this device"), reports)
	school_says = ""
	await _play_and_wait(OTHER_MISSION)
	await _until(func() -> bool: return school_scores.size() >= 2, 1.0)
	var modules := school_scores.map(func(s) -> String: return s[0] + " " + s[1])
	modules.sort()
	check("back online: both scores are in ada's progress, once each", modules == ["ada " + OTHER_MISSION, "ada " + MISSION], school_scores)
	# Offline again, then somebody else signs in.
	school_says = "down"
	await _play_and_wait()
	school_says = ""
	account.sign_out()
	await _settled()
	school_scores.clear()
	await _school_in("bob")
	await _play_and_wait(OTHER_MISSION)
	check("another learner never gets it", school_scores.map(func(s) -> Array: return [s[0], s[1]]) == [["bob", OTHER_MISSION]], school_scores)
	account.sign_out()
	await _settled()
	await _school_in("ada")
	await _until(func() -> bool: return school_scores.size() >= 2, 1.0)
	check("it's sent when she signs in again", school_scores.size() == 2 and school_scores[1][0] == "ada" and school_scores[1][1] == MISSION, school_scores)
	account.sign_out()
	await _account()


## The server saved it but the answer was lost: sent again later, it's still
## one score, even when the mission's start never got through.
func _test_a_score_is_never_sent_twice() -> void:
	await _school()
	await _school_in("ada")
	manager.now_ms = func() -> int: return 0
	manager.begin(MISSION)
	await process_frame
	manager.note_grab()
	school_says = "lost reply"
	manager.complete()
	await _until(func() -> bool: return not reports.is_empty())
	school_says = ""
	await _play_and_wait(OTHER_MISSION)
	await _until(func() -> bool: return school_scores.size() >= 2, 1.0)
	check("a score whose answer was lost is one score", school_scores.filter(func(s) -> bool: return s[1] == MISSION).size() == 1, school_scores)
	school_scores.clear()
	school_says = "down"
	manager.begin(MISSION)
	await process_frame
	manager.note_grab()
	school_says = "lost reply"
	reports.clear()
	manager.complete()
	await _until(func() -> bool: return not reports.is_empty())
	school_says = ""
	await _play_and_wait(OTHER_MISSION)
	await _until(func() -> bool: return school_scores.size() >= 2, 1.0)
	check("so is one whose mission started offline", school_scores.filter(func(s) -> bool: return s[1] == MISSION).size() == 1, school_scores)
	await _account()


## Quitting before the server has answered: the score is already written down.
func _test_a_score_survives_quitting() -> void:
	await _school()
	await _school_in("ada")
	delay = 0.3
	manager.begin(MISSION)
	manager.note_grab()
	manager.complete()
	await process_frame
	var kept := FileAccess.get_file_as_string("user://test_ocsvr_scores_ada.json")
	check("a finished mission's score is on this device before the server answers", kept.contains(MISSION), kept.left(200))
	await _until(func() -> bool: return not reports.is_empty())
	check("and gone from there once it's saved", not FileAccess.get_file_as_string("user://test_ocsvr_scores_ada.json").contains(MISSION))
	delay = 0.0
	await _settled()
	await _account()


## The login ran out: scores wait for that learner. The account set up on this
## computer never gets them. The list has a limit, and one the server will
## never take is dropped.
func _test_scores_wait_for_the_learner() -> void:
	var account := await _school()
	await _school_in("ada")
	reporter.uid = "hop"
	reporter.password = "pw"
	school_says = "401"
	await root.get_node("SaveService").cloud.sync_now()
	await _settled()
	school_says = ""
	await _play_and_wait()
	check("with the login run out, the score waits and the panel says to sign in again", school_scores.is_empty() and reports.size() == 1
		and not reports[0][0] and reports[0][1].contains("sign in again"), [school_scores, reports])
	await _school_in("ada")
	await _until(func() -> bool: return not school_scores.is_empty(), 1.0)
	check("signing in again sends it to her", school_scores.size() == 1 and school_scores[0][0] == "ada", school_scores)
	school_says = "down"
	reporter.max_tries = 1
	reporter.set("queue_max", 5)
	for i in 7:
		await _play_and_wait()
	reporter.set("queue_max", 200)
	reporter.max_tries = 3
	check("the waiting scores have a limit, and the newest are kept", _read_json("user://test_ocsvr_scores_ada.json").get("results", []).size() == 5,
		_read_json("user://test_ocsvr_scores_ada.json").get("results", []).size())
	school_says = ""
	account.sign_out()
	await _account()


func _sent_results() -> Array:
	return requests.filter(func(r) -> bool: return r.path == "/api/sessions/complete").map(func(r) -> Dictionary: return r.body)


## played_at is taken once, when the mission ends, and outlives the game being
## closed. sent_at is the time of each try, and is never kept: the server works
## with the time between the two (the backend contract, decisions 17 and 18).
func _test_a_result_says_when_it_was_played() -> void:
	await _school()
	await _school_in("ada")
	school_says = "down"
	_clock_says(["2026-12-24T09:05:07", "2026-12-24T09:05:08", "2026-12-24T09:05:18", "2026-12-24T09:05:38"])
	await _play_and_wait()
	var sent := _sent_results()
	# The start didn't get through either, so nothing was sent to /complete yet.
	school_says = "lost reply"
	_clock_says(["2026-12-24T10:00:00"])
	await reporter.send_waiting()
	await _settled()
	school_says = ""
	var kept := FileAccess.get_file_as_string("user://test_ocsvr_scores_ada.json")
	var item: Dictionary = _read_json("user://test_ocsvr_scores_ada.json").get("results", [{}])[0].get("result", {})
	check("a waiting result keeps when it was played", item.get("played_at") == "2026-12-24T09:05:07Z", item)
	check("and never when it was sent", kept.contains(MISSION) and not kept.contains("sent_at"), kept)
	# The game is closed, and opened again two days later.
	_clock_says(["2026-12-26T08:00:00"])
	await reporter.send_waiting()
	await _until(func() -> bool: return not school_scores.is_empty(), 1.0)
	sent = _sent_results()
	check("sent later, it still says when it was played, and that it's sent now", not sent.is_empty()
		and sent[-1].get("played_at") == "2026-12-24T09:05:07Z" and sent[-1].get("sent_at") == "2026-12-26T08:00:00Z", sent)
	# The server is there but in trouble: every try has its own sent_at.
	requests.clear()
	reports.clear()
	school_says = ""
	manager.now_ms = func() -> int: return 0
	manager.begin(MISSION)
	await _until(func() -> bool: return reporter.session_id != "", 1.0)
	manager.note_grab()
	school_says = "lost reply"
	_clock_says(["2026-12-26T09:00:00", "2026-12-26T09:00:01", "2026-12-26T09:00:11", "2026-12-26T09:00:31"])
	manager.complete()
	await _until(func() -> bool: return not reports.is_empty())
	sent = _sent_results()
	check("each try says when it was made, and all say the same time played", sent.map(func(r) -> Array: return [r.get("played_at"), r.get("sent_at")]) ==
		["01", "11", "31"].map(func(at) -> Array: return ["2026-12-26T09:00:00Z", "2026-12-26T09:00:%sZ" % at]), sent)
	school_says = ""
	reporter.set("now", Time.get_unix_time_from_system)
	requests.clear()
	await _play_and_wait(OTHER_MISSION)
	var form := RegEx.create_from_string("^\\d{4}-\\d\\d-\\d\\dT\\d\\d:\\d\\d:\\d\\dZ$")
	sent = _sent_results().filter(func(r) -> bool: return r.module == OTHER_MISSION)
	var odd := []
	for r in sent:
		for at in [str(r.get("played_at")), str(r.get("sent_at"))]:
			if form.search(at) == null or absf(Time.get_unix_time_from_datetime_string(at.left(19)) - Time.get_unix_time_from_system()) > 60.0:
				odd.append(at)
	check("with the real clock both are written YYYY-MM-DDTHH:MM:SSZ, in UTC", not sent.is_empty() and odd.is_empty(), [sent, odd])
	await _account()


## A list left by a game from before played_at.
func _test_an_old_waiting_list_still_goes() -> void:
	await _school()
	LocalSaveBackend.new("user://test_ocsvr_scores_ada.json").save_data({"learner": "ada", "results": [{"key": "2026-12-20T10:00:00-1",
		"result": {"module": MISSION, "score": 80, "duration_s": 60, "attempts": 3, "device": "quest", "mode": "story"}}]})
	await _school_in("ada")
	await _until(func() -> bool: return not school_scores.is_empty(), 1.0)
	var sent := _sent_results()
	check("a result from an older game's list goes, without a time played", school_scores.size() == 1 and sent.size() == 1
		and not sent[0].has("played_at") and int(sent[0].score) == 80 and sent[0].mode == "story", sent)
	await _account()


# --- what the critic of the merged code found -----------------------------------

## Something else answers at the server's address: a web page (null, not JSON),
## as school Wi-Fi's sign-in page does. That's no answer about the score, the
## saved game or the login, so nothing is given up because of it.
var _web_page := ""
var _web_code := 200


func _web_page_server(method: int, url: String, headers: PackedStringArray, text: String) -> Dictionary:
	if _web_page != "" and url.contains(_web_page):
		return _answer(_web_code, null)
	return await _school_server(method, url, headers, text)


func _test_a_web_page_is_not_an_answer() -> void:
	var account: Node
	for path in ["/api/sessions/start", "/api/sessions/complete"]:
		for code in [200, 400, 403, 404]:
			account = await _school()
			account.api.transport = _web_page_server
			await _school_in()
			_web_page = path
			_web_code = code
			await _play_and_wait()
			_web_page = ""
			var said: Array = reports.duplicate()
			var kept: int = reporter._waiting("ada").size()
			await _play_and_wait(OTHER_MISSION)
			await _until(func() -> bool: return reporter._waiting("ada").is_empty(), 1.0)
			check("%s answers %d with a web page: the score is kept and sent later" % [path, code], kept == 1
				and school_scores.filter(func(s) -> bool: return s[1] == MISSION).size() == 1 and said[0][1].contains("kept on this device"),
				[kept, said, school_scores])
	account = await _school()
	account.api.transport = _web_page_server
	await _ada_with_progress()
	_web_page = "/api/"
	for code in [200, 401, 403, 404]:
		_web_code = code
		root.get_node("SaveService").record_task_result("setup_pc.power_on", 60, 5, 1)
		await _settled()
		check("a web page with code %d doesn't sign anybody out, and the save is tried again" % code, account.is_signed_in()
			and not root.get_node("SaveService").cloud._retry.is_stopped(), root.get_node("SaveService").cloud.status)
	account.sign_out()
	var why: String = await account.sign_in("ada", "pw")
	check("signing in through one says what's in the way", why.contains("Wi-Fi") and not account.is_signed_in(), why)
	_web_page = ""
	await _account()


## Headset A's clock was a year ahead for one save. What's changed after that,
## on any headset that has seen it, is still newer.
func _test_a_wrong_clock_does_not_win() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _school_in()
	saves.save_world_layout(_desk(1))
	saves.profile.open_world.saved_at = "2099-01-01T10:00:00.000Z"
	saves.profile.reset_at.free_play = "2099-01-01T10:00:00.000Z"
	saves.save_profile()
	await _settled()
	school_t += 5
	var there := await _second_headset()
	await _school_in("ada", there)
	school_t += 5
	there[0].save_world_layout(_desk(5))
	await _settled(there)
	school_t += 5
	saves.set_setting("comfort", "seated")
	saves.record_task_result(MISSION, 95, 50, 1)
	await _settled()
	check("a newer desk wins over one saved with the clock a year ahead", _on_server("ada").open_world.layout.size() == 5
		and saves.load_world_layout().size() == 5, _on_server("ada").open_world.layout.size())
	# The same for a reset: the second one, with the clock right again, counts.
	school_t += 5
	await there[0].cloud.sync_now()
	await _settled(there)
	school_t += 5
	there[0].reset_free_play()
	await _settled(there)
	school_t += 5
	saves.set_setting("comfort", "standing")
	await _settled()
	check("and so does a reset", _on_server("ada").free_play.is_empty() and saves.profile.free_play.is_empty(), saves.profile.free_play.keys())
	await _put_away(there)
	# The clock goes back (a flat battery) while offline.
	saves.profile.updated_at = "2099-01-02T00:00:00.000Z"
	saves.profile.open_world.saved_at = "2099-01-02T00:00:00.000Z"
	saves.write()
	school.ada = {"version": 2, "data": JSON.stringify(saves.profile), "t": school_t}
	saves.cloud._remember("ada", _school_time(school_t), saves.profile.updated_at)
	school_says = "down"
	saves.save_world_layout(_desk(7))
	await _settled()
	school_says = ""
	school_t += 5
	await _start_again()
	check("a desk built offline with the clock set back isn't replaced", saves.load_world_layout().size() == 7
		and _on_server("ada").open_world.layout.size() == 7, [saves.load_world_layout().size(), _on_server("ada").open_world.layout.size()])
	await _account()


## A newer game keeps more in a result or a chapter. An older one that only
## syncs must send it back whole.
func _test_an_older_game_keeps_new_fields() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	var newer := _on_server("ada")
	newer.updated_at = "2999-01-01T00:00:00.000Z"
	newer.free_play[MISSION].hints_used = 2
	newer.story.irl.finale = true
	newer.story.irl.results["setup_pc.unbox"].hints_used = 1
	school.ada = {"version": 3, "data": JSON.stringify(newer), "t": school_t}
	school_t += 5
	# Something here the account doesn't have, so the joined save goes up.
	saves.record_task_result("setup_pc.power_on", 60, 5, 1)
	await _settled()
	var now := _on_server("ada")
	check("the joined save goes up", now.free_play.has("setup_pc.power_on"), now.free_play.keys())
	check("a newer game's fields in a result, a chapter and a Story result are kept", now.free_play[MISSION].get("hints_used") == 2
		and now.story.irl.get("finale") == true and now.story.irl.results["setup_pc.unbox"].get("hints_used") == 1, [now.free_play[MISSION], now.story.irl])
	await _account()


## The device can't save, but the account can: a setting chosen meanwhile stays
## chosen.
func _test_a_full_device_keeps_your_settings() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _ada_with_progress()
	saves.backend.path = "user://no_such_folder/save.json"
	for choice in ["seated", "standing", "seated"]:
		school_t += 5
		saves.set_setting("comfort", choice)
		await _settled()
		check("with a full device, %s stays chosen" % choice, saves.setting("comfort") == choice and _on_server("ada").settings.comfort == choice,
			[saves.setting("comfort"), _on_server("ada").settings.comfort])
	await saves.cloud.sync_now()
	check("and the page still says this device couldn't keep it", saves.cloud.status.contains("this device couldn't"), saves.cloud.status)
	await _account()


## A desk that couldn't go up is said every time, not only on the day.
func _test_a_desk_left_behind_is_always_said() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	await _school_in()
	saves.save_world_layout(_desk(4000))
	await _settled()
	check("a desk too big to send is said", saves.cloud.status.contains("desk is too big") and _on_server("ada").open_world.layout.is_empty(), saves.cloud.status)
	school_t += 5
	await _start_again()
	check("and still is the next time the game starts", saves.cloud.status.contains("desk is too big"), saves.cloud.status)
	await _account()


## The same mission played again before the server has answered about the first
## time: that answer isn't about this run.
func _test_a_late_score_is_not_the_replays() -> void:
	await _school()
	await _school_in()
	manager.auto_advance = false
	var first: Node = IdentifyComponents.instantiate()
	root.add_child(first)
	await process_frame
	await process_frame
	manager.note_grab()
	delay = 0.4
	manager.complete()
	first.queue_free()
	await process_frame
	var again: Node = IdentifyComponents.instantiate()
	root.add_child(again)
	await _until(func() -> bool: return not school_scores.is_empty() and not reports.is_empty())
	await process_frame
	check("the first run's score doesn't show on the second's panel", school_scores.size() == 1 and again._save_message == "", again._save_message)
	school_says = "down"
	manager.note_grab()
	manager.complete()
	await _until(func() -> bool: return again._save_message != "")
	check("which says what happened to its own", again._save_message.contains("kept on this device"), again._save_message)
	school_says = ""
	delay = 0.0
	again.queue_free()
	await process_frame
	await _account()
