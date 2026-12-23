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
const LOGIN_OK := {"code": 200, "headers": ["Content-Type: application/json", "Set-Cookie: jwt_python_flask=TOKEN123; Expires=Thu, 26 Nov 2026 00:00:00 GMT; HttpOnly; Path=/"], "body": {"message": "ok"}}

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
			_test_no_retry_on_client_error, _test_not_configured, _test_practice_not_sent,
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
			_test_sync_refused_says_why]:
		_reset()
		await test.call()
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
	reporter.api.token = ""
	reporter.api.base_url = "http://test.local:8587"
	reporter.uid = "hop"
	reporter.password = "test-password"
	reporter.session_id = ""


## The fake transport: records the request, returns the next scripted reply.
func _fake_server(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	requests.append({"method": method, "path": url.replace("http://test.local:8587", ""), "headers": headers, "body": JSON.parse_string(body), "raw": body})
	if delay > 0.0:
		await create_timer(delay).timeout
	var reply: Dictionary = replies.pop_front() if not replies.is_empty() else {"code": 500, "headers": [], "body": null}
	return {"code": reply.code, "headers": PackedStringArray(reply.headers), "body": reply.body}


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


func _paths() -> Array:
	return requests.map(func(r): return r.path)


func _test_jwt_from_cookie() -> void:
	check("the JWT is read from the login cookie",
		TrainingApi._jwt_from(PackedStringArray(LOGIN_OK.headers)) == "TOKEN123")
	check("no cookie means no token", TrainingApi._jwt_from(PackedStringArray(["Content-Type: text/html"])) == "")


func _test_full_round_trip() -> void:
	replies = [LOGIN_OK, _session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed", "score": 90}}]
	await _play(MISSION, 1)
	check("it signs in, starts a session, then completes it",
		_paths() == ["/api/authenticate", "/api/sessions/start", "/api/sessions/complete"], _paths())
	check("sign-in sends the configured account", requests[0].body == {"uid": "hop", "password": "test-password"}, requests[0].body)
	check("later requests carry the JWT as a Bearer token",
		"Authorization: Bearer TOKEN123" in requests[1].headers and "Authorization: Bearer TOKEN123" in requests[2].headers)
	check("start sends the mission and device", requests[1].body == {"module": MISSION, "device": "desktop"}, requests[1].body)
	var expected := {"session_id": "abc-123", "module": MISSION, "score": 90, "duration_s": 184, "attempts": 2, "device": "desktop",
		"mode": "free_play"}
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


func _test_practice_not_sent() -> void:
	await _play("build_computer.install_ram")
	check("a practice mission sends nothing and reports nothing", requests.is_empty() and reports.is_empty(), [_paths(), reports])


func _test_sign_in_refused() -> void:
	replies = [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}},
		{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	await _play()
	check("a refused sign-in sends no scores", not _paths().has("/api/sessions/complete"), _paths())
	check("and says sign-in failed", reports.size() == 1 and not reports[0][0] and "Sign-in failed (HTTP 401)" in reports[0][1], reports)


func _test_start_failed_still_completes() -> void:
	reporter.api.token = "TOKEN123"
	replies = [{"code": 0, "headers": [], "body": null},
		{"code": 201, "headers": [], "body": {"session_id": "new-1", "learner_id": "hop", "status": "completed"}}]
	await _play()
	check("if starting failed, complete still saves the result (without a session_id)",
		_paths() == ["/api/sessions/start", "/api/sessions/complete"] and not requests[1].body.has("session_id"), requests.map(func(r): return r.body))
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
	for f in [TEST_ACCOUNT, TEST_GUEST, TEST_LEARNER_SAVE % "ada", TEST_SYNC % "ada", TEST_SYNC % ""]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	saves.use_backend(LocalSaveBackend.new(TEST_GUEST))
	requests.clear()
	return account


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
	check("a kept login the server no longer takes signs out", not account.is_signed_in() and not FileAccess.file_exists(TEST_ACCOUNT))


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
	check("and the panel says so", reports == [[false, "Score not saved: ada signed out before it was sent."]], reports)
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
