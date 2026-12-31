extends SceneTree
## Step 5 checks against a fake server: no backend or network needed.
##
##   godot --headless --script res://tests/run_api_tests.gd
##
## The fake replaces TrainingApi.transport, records every request, and answers
## from a script of replies, so sign-in, sessions, retries and failures can
## each be checked exactly. tests/run_live_api_test.gd does one real round trip.
## It plays both servers, OCS and vr-backend, and tells them apart by the address.
## Whatever else a test is about, it fails when a password reaches anything but
## OCS's sign-in, or a login goes out the wrong way (_watch).
## Set `delay` and it answers that many seconds late, like the real server over
## Wi-Fi, so a save or sign-out can happen while a request is on its way.

const TrainingManagerScript := preload("res://scripts/training_manager.gd")
const ScoreReporterScript := preload("res://scripts/net/score_reporter.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")
const TrainingApi := preload("res://scripts/net/training_api.gd")
const MissionScene := preload("res://scenes/build_computer/add_capacity.tscn")

## Not a level of an OCS lesson (lesson_id): OCS never hears of its results. Those that
## are have their own tests in run_account_tests.gd.
const MISSION := "build_computer.add_capacity"
const OTHER_MISSION := "build_computer.execute_task"
const PRACTICE := "build_computer.install_ram"
## The two servers, as on a laptop: vr-backend and OCS.
const VR_BACKEND := "http://127.0.0.1:8587"
const OCS := "http://127.0.0.1:8597"
const PASSWORD := "secret-pass"
const HOP := {"code": 200, "headers": [], "body": {"uid": "hop", "name": "Grace Hopper", "role": "User"}}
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
## Logins from before OCS accounts: those still go to vr-backend as Bearer.
var old_logins: Array = []
## Requests that sent a password or a login where it doesn't belong.
var astray: Array = []
## True while a test is about scores: the saved game's own requests are then
## answered (nothing saved yet, then saved) and kept out of `requests`.
var saves_apart := false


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
	reporter.retry_wait_s = 0.0
	reporter.report_finished.connect(func(ok, message, _id): reports.append([ok, message]))
	for test in [_test_the_fake_servers_notice, _test_jwt_from_cookie, _test_full_round_trip, _test_retries_when_unreachable,
			_test_no_retry_on_client_error, _test_nobody_signed_in, _test_practice_is_sent_when_signed_in, _test_practice_panel_says_it_is_saving,
			_test_sign_in_refused, _test_refusals_in_plain_words, _test_the_account_has_one_name, _test_start_failed_still_completes, _test_panel_shows_save_status, _test_a_late_result_stays_off_the_next_panel,
			_test_story_result_says_its_mode, _test_hints_are_sent, _test_account_sign_in, _test_account_sign_in_refused, _test_account_kept_login_expired,
			_test_scores_go_to_the_signed_in_account, _test_merge_keeps_both_devices, _test_sync_first_time_sends_the_save,
			_test_sync_takes_the_accounts_save, _test_sync_merges_two_devices, _test_sync_after_a_save, _test_sync_offline,
			_test_sign_out_goes_back_to_playing_locally, _test_default_server_is_the_live_backend,
			_test_slow_save_made_while_one_goes_up, _test_slow_save_made_while_the_accounts_comes_down,
			_test_slow_sign_out_while_the_save_comes_down, _test_slow_sign_out_while_a_save_goes_up,
			_test_nothing_is_sent_after_sign_out,
			_test_a_slow_start_never_lands_on_the_next_mission, _test_a_result_is_read_when_the_mission_ends,
			_test_a_retry_never_goes_to_another_account, _test_desk_line_up_stays_on_its_headset,
			_test_sync_refused_says_why,
			_test_a_damaged_save_never_reaches_the_account, _test_a_reply_that_is_not_a_save, _test_a_full_device_still_saves_online,
			_test_first_sign_in_on_a_used_headset, _test_guest_progress_goes_to_one_account, _test_an_old_headset_has_given_its_guest_save,
			_test_the_newest_desk_wins, _test_a_reset_stays, _test_two_headsets_in_the_same_second,
			_test_a_very_big_desk,
			_test_merge_joins_the_activity, _test_worked_out_days_join_once, _test_old_saves_sync_their_days, _test_two_headsets_join_their_days_and_notes, _test_a_reset_forgets_the_endings_everywhere,
			_test_a_guests_activity_goes_along, _test_an_older_game_cannot_drop_the_activity,
			_test_a_big_desk_leaves_room_for_progress, _test_sound_and_vibration_stay_on_their_device,
			_test_odd_user_ids_save_on_this_device, _test_the_sync_tries_again_by_itself,
			_test_a_run_out_login_keeps_playing, _test_bob_signs_in_after_adas_login_ran_out, _test_sign_in_pressed_twice,
			_test_a_late_answer_about_the_old_login, _test_the_login_is_not_sent_on,
			_test_a_web_page_is_not_an_answer, _test_a_wrong_clock_does_not_win, _test_an_older_game_keeps_new_fields,
			_test_a_full_device_keeps_your_settings, _test_a_desk_left_behind_is_always_said, _test_a_late_score_is_not_the_replays,
			_test_unsent_scores_go_later, _test_a_score_is_never_sent_twice, _test_a_score_sent_while_an_older_one_goes, _test_a_mission_left_open_for_days,
			_test_a_score_survives_quitting,
			_test_scores_wait_for_the_learner, _test_a_result_says_when_it_was_played, _test_a_corrected_clock_is_no_lost_time, _test_an_offline_mission_counts_after_a_restart,
			_test_an_old_waiting_list_still_goes, _test_a_silent_server_is_said_soon,
			_test_the_list_comes_with_a_sign_in, _test_the_menu_asks_once_a_minute, _test_a_saved_result_asks_again,
			_test_no_answer_keeps_the_last_list, _test_results_on_their_way, _test_a_late_list_is_thrown_away, _test_a_damaged_list_never_stops_the_game,
			_test_due_dates_in_words, _test_the_panel_says_the_teacher_sees_it]:
		_reset()
		await test.call()
		if not astray.is_empty():
			check("%s: passwords go only to OCS's sign-in, and each login in its own way" % test.get_method(), false, astray)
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
	old_logins.clear()
	astray.clear()
	saves_apart = false
	reporter.session_id = ""
	reporter.set("queue_path_format", "user://test_ocsvr_scores_%s.json")
	reporter.set("now", Time.get_unix_time_from_system)
	reporter.set("ticks", Time.get_ticks_msec)
	_account()


## Every fake server looks at each request with this first. Returns which server
## it's for, the path there and the login it carries, and notes what's astray:
## a password anywhere but in OCS's sign-in, anything else sent to OCS, or a
## login that doesn't say whose it is (OCS, or Bearer for an old one).
func _watch(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	var server := ""
	for address in [OCS, VR_BACKEND, ScoreReporterScript.DEFAULT_URL]:
		if url.begins_with(address + "/"):
			server = address
	var out := {"ocs": server == OCS, "path": url.trim_prefix(server), "token": ""}
	var logins := Array(headers).filter(func(h) -> bool: return h.to_lower().begins_with("authorization:"))
	var wrong := ""
	if server == "":
		wrong = "neither server"
	elif out.ocs:
		if method != HTTPClient.METHOD_POST or out.path != "/api/authenticate" or not logins.is_empty():
			wrong = "OCS only signs in"
	elif (url + "\n".join(headers) + body).contains(PASSWORD) or body.contains("\"password\""):
		wrong = "a password"
	elif logins.size() != 1:
		wrong = "%d logins" % logins.size()
	else:
		out.token = logins[0].get_slice(" ", 2)
		if logins[0] != "Authorization: %s %s" % ["Bearer" if out.token in old_logins else "OCS", out.token] or out.token == "":
			wrong = "the wrong kind of login"
	if wrong != "":
		astray.append("%s: %s %s" % [wrong, url, logins])
	return out


## The fake transport: records the request, returns the next scripted reply.
func _fake_server(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	var to := _watch(method, url, headers, body)
	if to.path == "/api/vr/assignments":
		return await _assignments_server(to.token)
	if to.path == "/api/vr/profile" and saves_apart:
		return _answer(404, {"message": "No saved game"}) if method == HTTPClient.METHOD_GET else _answer(200, _profile_reply({}, "2026-12-10T10:00:00Z").body)
	requests.append({"method": method, "ocs": to.ocs, "path": to.path, "headers": headers, "body": JSON.parse_string(body) if body != "" else null, "raw": body})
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
## How many are waiting for an answer now, and the most there were at once.
var asking := 0
var asking_most := 0


func _assignments_server(token: String) -> Dictionary:
	asked.append(token)
	# What it answers is settled when it's asked, however late that comes.
	var reply: Dictionary = assigned.get(token.trim_prefix("T-"), assigned_else)
	asking += 1
	asking_most = maxi(asking_most, asking)
	if assigned_delay > 0.0:
		await create_timer(assigned_delay).timeout
	asking -= 1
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


## And the ticks of the run of the game, in seconds, the same way.
func _ticks_say(times: Array) -> void:
	var left := times.duplicate()
	reporter.set("ticks", func() -> int: return int(1000 * (left.pop_front() if left.size() > 1 else left[0])))


func _paths() -> Array:
	return requests.map(func(r): return r.path)


## Signs hop in for a test about scores: what's in `requests` after this is the test's own.
func _hop() -> void:
	var account := _account()
	saves_apart = true
	replies = [LOGIN_OK, HOP]
	await account.sign_in("hop", PASSWORD)
	await _settled()
	requests.clear()


## The watch on every request works: it lets through what's right, and nothing else.
func _test_the_fake_servers_notice() -> void:
	var login := JSON.stringify({"uid": "ada", "password": PASSWORD})
	old_logins = ["OLD"]
	for right in [[HTTPClient.METHOD_POST, OCS + "/api/authenticate", [], login], [HTTPClient.METHOD_GET, VR_BACKEND + "/api/id", ["Authorization: OCS NEW"], ""],
			[HTTPClient.METHOD_GET, VR_BACKEND + "/api/id", ["Authorization: Bearer OLD"], ""]]:
		_watch(right[0], right[1], PackedStringArray(right[2]), right[3])
	check("the fake servers let a password through to OCS, and logins to vr-backend", astray.is_empty(), astray)
	var missed := []
	for wrong in [[HTTPClient.METHOD_POST, VR_BACKEND + "/api/authenticate", ["Authorization: OCS NEW"], login],
			[HTTPClient.METHOD_POST, VR_BACKEND + "/api/sessions/start", ["Authorization: OCS NEW"], JSON.stringify({"note": PASSWORD})],
			[HTTPClient.METHOD_POST, OCS + "/api/id", [], login], [HTTPClient.METHOD_POST, "http://test.local:8587/api/authenticate", [], login],
			[HTTPClient.METHOD_POST, OCS + "/api/authenticate", ["Authorization: OCS NEW"], login], [HTTPClient.METHOD_GET, VR_BACKEND + "/api/id", [], ""],
			[HTTPClient.METHOD_GET, VR_BACKEND + "/api/id", ["Authorization: Bearer NEW"], ""], [HTTPClient.METHOD_GET, VR_BACKEND + "/api/id", ["Authorization: OCS OLD"], ""],
			[HTTPClient.METHOD_GET, VR_BACKEND + "/api/id", ["Authorization: OCS "], ""]]:
		astray.clear()
		_watch(wrong[0], wrong[1], PackedStringArray(wrong[2]), wrong[3])
		if astray.is_empty():
			missed.append(wrong)
	astray.clear()
	check("and notice a password or a login that goes astray", missed.is_empty(), missed)


func _test_jwt_from_cookie() -> void:
	check("the JWT is read from the login cookie",
		TrainingApi._jwt_from(PackedStringArray(LOGIN_OK.headers)) == "TOKEN123")
	check("no cookie means no token", TrainingApi._jwt_from(PackedStringArray(["Content-Type: text/html"])) == "")


func _test_full_round_trip() -> void:
	_clock_says(["2026-12-24T22:59:05"])
	saves_apart = true
	replies = [LOGIN_OK, HOP, _session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed", "score": 90}}]
	await root.get_node("OcsAccount").sign_in("hop", PASSWORD)
	await _play(MISSION, 1)
	check("it signs in at OCS, and the rest is vr-backend's: who that is, a session, and its result",
		_paths() == ["/api/authenticate", "/api/id", "/api/sessions/start", "/api/sessions/complete"]
		and requests.map(func(r) -> bool: return r.ocs) == [true, false, false, false], _paths())
	if requests.size() != 4:
		return
	check("sign-in sends what the player typed", requests[0].body == {"uid": "hop", "password": PASSWORD}, requests[0].body)
	check("later requests carry the JWT, and say it's an OCS one",
		requests.slice(1).all(func(r) -> bool: return "Authorization: OCS TOKEN123" in r.headers))
	check("start sends the mission and device", requests[2].body == {"module": MISSION, "device": "desktop"}, requests[2].body)
	var expected := {"session_id": "abc-123", "module": MISSION, "score": 90, "duration_s": 184, "attempts": 2, "device": "desktop",
		"mode": "free_play", "hints": 0, "played_at": "2026-12-24T22:59:05Z", "sent_at": "2026-12-24T22:59:05Z"}
	# Parsed JSON numbers come back as floats, so compare through JSON both ways.
	check("complete sends the API's fields with the session_id",
		requests[3].body == JSON.parse_string(JSON.stringify(expected)), requests[3].body)
	check("numbers go out as whole numbers (the API rejects 90.5)",
		'"score":90' in requests[3].raw and '"attempts":2' in requests[3].raw and '"duration_s":184' in requests[3].raw, requests[3].raw)
	check("and reports success", reports == [[true, "Score saved to hop's progress."]], reports)


func _test_retries_when_unreachable() -> void:
	await _hop()
	replies = [_session(), {"code": 0, "headers": [], "body": null}, {"code": 502, "headers": [], "body": null},
		{"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	await _play()
	check("an unreachable server and a 502 are retried, with the same session_id",
		_paths() == ["/api/sessions/start", "/api/sessions/complete", "/api/sessions/complete", "/api/sessions/complete"]
			and requests.slice(1).all(func(r): return r.body.session_id == "abc-123"), _paths())
	check("the third try succeeds", reports.size() == 1 and reports[0][0], reports)


func _test_no_retry_on_client_error() -> void:
	await _hop()
	replies = [_session(), {"code": 400, "headers": [], "body": {"message": "score is required and must be a whole number from 0 to 100"}}]
	await _play()
	check("a 400 isn't retried", _paths().count("/api/sessions/complete") == 1, _paths())
	check("and the server's reason is reported",
		reports.size() == 1 and not reports[0][0] and "score is required" in reports[0][1], reports)


func _test_nobody_signed_in() -> void:
	await _play()
	check("with nobody signed in, nothing is sent", requests.is_empty() and asked.is_empty(), _paths())
	# The score is in the save on this device, so the panel never says it's lost.
	check("and the panel says it's saved on this device, and that signing in keeps it in their OCS account", reports.size() == 1
		and reports[0][1].contains("saved on this device") and reports[0][1].contains("Sign in") and reports[0][1].contains("your OCS account")
		and not reports[0][1].contains("not saved"), reports)


## Install the RAM can be assigned like any other mission, and the game may not
## know yet that it is.
func _test_practice_is_sent_when_signed_in() -> void:
	await _hop()
	replies = [_session({"module": PRACTICE}), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	await _play(PRACTICE)
	check("signed in, the practice mission sends its score like the others",
		_paths() == ["/api/sessions/start", "/api/sessions/complete"] and requests[-1].body.get("module") == PRACTICE
		and reports == [[true, "Score saved to hop's progress."]], [_paths(), reports])
	_account()
	reports.clear()
	await _play(PRACTICE)
	check("signed out, it sends nothing and says nothing", requests.is_empty() and reports.is_empty(), [_paths(), reports])


## The panel of the practice mission says how the saving went when there is any.
func _test_practice_panel_says_it_is_saving() -> void:
	for signed_in in [true, false]:
		if signed_in:
			await _hop()
		else:
			_account()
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
	replies = [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	var why: String = await root.get_node("OcsAccount").sign_in("hop", "not-it")
	check("a refused sign-in says why", why == "Wrong user ID or password. Use the ones you use on the OCS website.", why)
	await _play()
	check("and sends no scores", _paths() == ["/api/authenticate"], _paths())
	check("which the panel says are saved on this device", reports.size() == 1 and not reports[0][0] and "saved on this device" in reports[0][1], reports)


## What a student reads when the server says no: what to do, never a code.
func _test_refusals_in_plain_words() -> void:
	await _hop()
	saves_apart = false
	var api: Node = root.get_node("OcsAccount").api
	var out := []
	for row in [[401, {"message": "Invalid user id or password"}, "Wrong user ID or password. Use the ones you use on the OCS website."],
			[403, {"message": "This account has expired"}, "This account has expired. Ask your teacher. You can still play locally."],
			[404, {"message": "Error fetching auth token!"}, "Error fetching auth token."],
			[400, {}, "OCS said no. Try again later."],
			[429, {}, "OCS is busy. Try again in a minute."],
			[500, {"message": "KeyError: 'uid'"}, "OCS had a problem. Try again in a few minutes."],
			[503, {}, "OCS had a problem. Try again in a few minutes."]]:
		replies = [{"code": row[0], "headers": ["Content-Type: application/json"], "body": row[1]}]
		var said: String = await api.sign_in("ada", PASSWORD)
		if said != row[2]:
			out.append([row[0], said])
	check("a refused sign-in is said in plain words", out.is_empty(), out)
	out.clear()
	for row in [[400, {}, "The OCS VR server said no. Try again later."], [429, {}, "The OCS VR server is busy. Try again in a minute."],
			[500, {"message": "KeyError: 'uid'"}, "The OCS VR server had a problem. Try again in a few minutes."],
			[503, {}, "The OCS VR server had a problem. Try again in a few minutes."]]:
		replies = [{"code": row[0], "headers": ["Content-Type: application/json"], "body": row[1]}]
		var reply: Dictionary = await api.get_profile()
		if reply != {"error": row[2], "code": row[0]}:
			out.append(reply)
	check("so is any other request, and its code is kept for the game", out.is_empty(), out)


func _test_start_failed_still_completes() -> void:
	await _hop()
	replies = [{"code": 0, "headers": [], "body": null}, _session({"session_id": "new-1"}),
		{"code": 200, "headers": [], "body": {"session_id": "new-1", "learner_id": "hop", "status": "completed"}}]
	await _play()
	# Without a session, a lost answer would make a second score when it's sent again.
	check("if starting failed, it starts one at the end, then completes it",
		_paths() == ["/api/sessions/start", "/api/sessions/start", "/api/sessions/complete"] and requests[2].body.get("session_id") == "new-1", requests.map(func(r): return r.body))
	check("and reports success", reports.size() == 1 and reports[0][0], reports)


func _test_panel_shows_save_status() -> void:
	await _hop()
	replies = [_session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	var mission := MissionScene.instantiate()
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
	await _hop()
	replies = [_session()]
	var mission := MissionScene.instantiate()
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
	await _hop()
	replies = [_session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	manager.play_mode = "story"
	manager.story_chapter = "irl"
	await _play(MISSION, 0)
	manager.play_mode = ""
	manager.story_chapter = ""
	check("a mission played in Story Mode is sent with mode \"story\"",
		requests.size() == 2 and requests[1].body.get("mode") == "story", requests.map(func(r): return r.body))


## "I'm stuck" presses go with the score, as an extra field.
func _test_hints_are_sent() -> void:
	await _hop()
	replies = [_session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "hop", "status": "completed"}}]
	manager.now_ms = func() -> int: return 0
	manager.begin(MISSION)
	await process_frame
	manager.note_hint()
	manager.note_grab()
	manager.note_hint()
	manager.complete()
	for i in 5:
		await process_frame
	check("the result is sent with how many hints were used",
		requests.size() == 2 and int(requests[1].body.get("hints", -1)) == 2 and '"hints":2' in requests[1].raw,
		requests.map(func(r): return r.raw))


# --- Phase 16: the player's own OCS account and the saved game ------------------

const CloudSync := preload("res://scripts/save/cloud_sync.gd")
const Progress := preload("res://scripts/progress/progress.gd")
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
	account.api.base_url = VR_BACKEND
	account.api.ocs_url = OCS
	var saves := root.get_node("SaveService")
	saves.cloud.guest_path = TEST_GUEST
	saves.cloud.save_path_format = TEST_LEARNER_SAVE
	saves.cloud.sync_path_format = TEST_SYNC
	account.sign_out()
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
	await account.sign_in("ada", PASSWORD)
	for i in 8:
		await process_frame


func _profile_reply(data: Dictionary, updated_at: String, code := 200) -> Dictionary:
	return {"code": code, "headers": [], "body": {"learner_id": "ada", "schema_version": 2, "data": data, "updated_at": updated_at}}


func _test_account_sign_in() -> void:
	var account := await _account()
	replies = [LOGIN_OK, ME, {"code": 404, "headers": [], "body": {"message": "none"}}, _profile_reply({}, "2026-12-10T10:00:00Z")]
	var why: String = await account.sign_in(" ada ", PASSWORD)
	check("signing in asks the server who you are, and keeps your uid and name", why == "" and account.is_signed_in()
		and account.uid == "ada" and account.display_name == "Ada Lovelace", [why, account.uid])
	check("it's /api/authenticate at OCS, then /api/id at vr-backend", _paths().slice(0, 2) == ["/api/authenticate", "/api/id"]
		and requests[0].ocs and not requests[1].ocs, _paths())
	check("the uid is sent trimmed", requests[0].body.uid == "ada")
	var kept := FileAccess.get_file_as_string(TEST_ACCOUNT)
	check("the login is kept on this device, but never the password", kept.contains("TOKEN123") and kept.contains("ada")
		and not kept.contains(PASSWORD), kept)
	for i in 8:
		await process_frame
	await _account()


func _test_account_sign_in_refused() -> void:
	var account := await _account()
	replies = [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	var why: String = await account.sign_in("ada", "wrong")
	check("a refused sign-in says why and isn't signed in", why.contains("Wrong user ID or password") and not account.is_signed_in(), why)
	why = await account.sign_in("", "")
	check("an empty form asks for both", why.contains("user ID and password") and requests.size() == 1, why)


func _test_account_kept_login_expired() -> void:
	var account := await _account()
	var file := ConfigFile.new()
	file.set_value("account", "uid", "ada")
	file.set_value("account", "name", "Ada")
	file.set_value("account", "token", "OLD")
	file.save(TEST_ACCOUNT)
	old_logins = ["OLD"]
	replies = [{"code": 401, "headers": [], "body": {"message": "Token expired"}}]
	await account.restore()
	check("a kept login the server no longer takes isn't used, but whose game it is stays", not account.is_signed_in() and account.uid == "ada"
		and account.api.token == "" and not FileAccess.get_file_as_string(TEST_ACCOUNT).contains("OLD"), [account.uid, account.api.token])
	await _account()


func _test_scores_go_to_the_signed_in_account() -> void:
	var account := await _account()
	await _sign_in(account, [{"code": 404, "headers": [], "body": {}}, _profile_reply({}, "2026-12-10T10:00:00Z")])
	requests.clear()
	replies = [_session(), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "ada", "status": "completed"}}]
	await _play(MISSION, 0)
	for i in 6:
		await process_frame
	var sessions := requests.filter(func(r) -> bool: return r.path.begins_with("/api/sessions"))
	check("a signed-in player's score is sent on their own login",
		sessions.size() == 2 and sessions.all(func(r) -> bool: return "Authorization: OCS TOKEN123" in r.headers)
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
	check("and players sign in at OCS's own, over HTTPS too", ScoreReporterScript.DEFAULT_OCS_URL == "https://flask.opencodingsociety.com")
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


## There's no account set up on the computer to fall back to: once somebody has
## signed out, what's played next is nobody's.
func _test_nothing_is_sent_after_sign_out() -> void:
	var account := await _account()
	await _signed_in_and_synced(account)
	saves_apart = true
	replies = [_session({"learner_id": "ada"}), {"code": 200, "headers": [], "body": {"session_id": "abc-123", "learner_id": "ada", "status": "completed"}}]
	await _play(MISSION, 0)
	account.sign_out()
	await process_frame
	check("signed in, the score was sent", _paths().has("/api/sessions/complete"), _paths())
	requests.clear()
	asked.clear()
	reports.clear()
	await _play(MISSION, 0)
	check("after signing out, nothing is sent for anybody", requests.is_empty() and asked.is_empty(), _paths())
	check("and the panel says the score is on this device, and names nobody", reports.size() == 1 and not reports[0][0]
		and reports[0][1].begins_with("Score saved on this device. Sign in"), reports)
	check("nor does it wait for the one who was there", reporter.waiting_missions("ada").is_empty(), reporter.waiting_missions("ada"))
	await _account()


## Leaving a mission while its "start" is still on its way, and playing another:
## the late answer is for the first one, so the second isn't saved into it.
func _test_a_slow_start_never_lands_on_the_next_mission() -> void:
	await _hop()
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
	await _hop()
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
	await _sign_in(account, [{"code": 403, "headers": [], "body": {"message": "This type of account is not allowed to do that."}}])
	check("an account the server won't keep a saved game for (403, a guest account) reads the server's own reason",
		saves.cloud.status == "Saved on this device, not online. This type of account is not allowed to do that." and account.is_signed_in(), saves.cloud.status)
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
	var to := _watch(method, url, headers, text)
	if to.path == "/api/vr/assignments":
		return await _assignments_server(to.token)
	var path: String = to.path
	var token: String = to.token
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
	var out := _ocs_answer(body) if to.ocs else _school_answer(method, path, token, body, says)
	return _answer(0, null) if says == "lost reply" and method != HTTPClient.METHOD_GET else out


## OCS's sign-in: everybody has the same password.
func _ocs_answer(body: Dictionary) -> Dictionary:
	if body.get("password") != PASSWORD:
		return _answer(401, {"message": "Invalid user id or password"})
	return {"code": 200, "headers": PackedStringArray(["Set-Cookie: jwt_python_flask=T-%s; Path=/" % body.uid]), "body": {"message": "ok"}}


func _school_answer(method: int, path: String, token: String, body, says: String) -> Dictionary:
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
	return account


## Signs `uid` in on this headset (or on `there`, a second one).
func _school_in(uid := "ada", there := []) -> void:
	var account: Node = there[1] if there else root.get_node("OcsAccount")
	await account.sign_in(uid, PASSWORD)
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
	account.api.base_url = VR_BACKEND
	account.api.ocs_url = OCS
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


## Two headsets with the same old save both work out its days. An evening is one day
## on a headset in California and the next on one whose clock is set to UTC, and
## that mustn't become two days played.
func _test_worked_out_days_join_once() -> void:
	var evening := "2026-12-07T04:30:00.000Z"
	var save := {"free_play": {"a": {"completed_at": evening}, "b": {"completed_at": "2026-12-10T20:00:00.000Z"}}}
	var at := func(minutes: int, more := {}) -> Dictionary:
		var side := save.duplicate(true)
		side.free_play.merge(more, true)
		side.activity = Progress.with_days({"days": [], "notes": [], "seen": []}, side, minutes)
		return side
	var home: Dictionary = at.call(-480)
	var utc: Dictionary = at.call(0)
	check("the same evening is another day on each", home.activity.days == ["2026-12-06", "2026-12-10"] and utc.activity.days == ["2026-12-07", "2026-12-10"], [home.activity, utc.activity])
	var joined: Dictionary = CloudSync.merge(utc, home)
	check("joined it's still one day, as the account has it", joined.activity.days == ["2026-12-06", "2026-12-10"], joined.activity)
	check("and that's settled for both", CloudSync.merge(home, joined).activity == joined.activity and CloudSync.merge(joined, joined).activity == joined.activity, joined.activity)
	var more: Dictionary = at.call(0, {"c": {"completed_at": "2026-12-12T20:00:00.000Z"}})
	more.activity.days = Progress.tidy("days", more.activity.days + ["2026-12-24"])
	check("a day only this headset knows of comes along, and so does today", CloudSync.merge(more, home).activity.days == ["2026-12-06", "2026-12-10", "2026-12-12", "2026-12-24"],
		CloudSync.merge(more, home).activity.days)
	var played := utc.duplicate(true)
	played.free_play.d = {"completed_at": Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_datetime_string("2026-12-07T12:00:00")) - Time.get_time_zone_from_system().bias * 60) + ".000Z"}
	check("a day something else was played on stays", CloudSync.merge(played, home).activity.days == ["2026-12-06", "2026-12-07", "2026-12-10"], CloudSync.merge(played, home).activity.days)


## Old saves on two headsets and in the account, brought together by a real sync.
func _test_old_saves_sync_their_days() -> void:
	await _school()
	var saves := root.get_node("SaveService")
	saves.today = func() -> String: return "2026-12-24"
	saves.profile = saves.read({"schema_version": 2, "updated_at": "2026-12-10T20:00:00.000Z", "free_play": {
		"setup_pc.unbox": {"best_score": 90, "completed_at": "2026-12-06T20:00:00.000Z"}, "setup_pc.power_on": {"best_score": 90, "completed_at": "2026-12-10T20:00:00.000Z"}}})
	await _school_in()
	saves.record_task_result(MISSION, 80, 5, 1)
	await _settled()
	var want := ["2026-12-06T20:00:00.000Z", "2026-12-10T20:00:00.000Z"].map(func(t) -> String: return Progress.local_date(t)) + ["2026-12-24"]
	check("an old save's days go to the account with today's", _on_server("ada").activity.days == want, _on_server("ada").activity)
	var there := await _second_headset()
	await _school_in("ada", there)
	await _settled(there)
	check("and to the other headset, each once", there[0].activity("days") == want, there[0].activity("days"))
	saves.today = func() -> String: return Time.get_date_string_from_system()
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
	check("a save from an older game doesn't lose the days and notes", saves.activity("notes") == ["two_ways"]
		and saves.activity("days").has(saves.today.call()) and saves.is_task_done("setup_pc.unbox"), saves.profile.activity)
	check("and the day something was finished on the older game counts too", saves.activity("days").size() == 2
		and saves.activity("days").has(Progress.local_date("2026-12-22T00:00:00.000Z")), saves.activity("days"))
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
	account.sign_in("bob", PASSWORD)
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
	account.sign_in("ada", PASSWORD)
	await create_timer(0.15).timeout
	account.sign_in("ada", PASSWORD)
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
	old_logins = ["T-old"]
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


## The server doesn't answer at all: the panel says the score is safe before
## the player leaves, not only once every try has run out.
func _test_a_silent_server_is_said_soon() -> void:
	await _school()
	await _school_in("ada")
	reporter.slow_after_s = 0.1
	delay = 0.6
	_play(MISSION)
	await create_timer(0.3).timeout
	check("no answer yet: the panel already says the score is kept on this device",
		reports.size() == 1 and not reports[0][0] and reports[0][1].begins_with("Score kept on this device"), reports)
	delay = 0.0
	await _until(func() -> bool: return reports.size() >= 2, 5.0)
	check("then the server answers, and it says it's saved", reports.size() == 2 and reports[1][0] and "Score saved" in reports[1][1], reports)
	reporter.slow_after_s = 3.0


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
	check("back online: both scores are in ada's progress, once each", modules == ["ada " + MISSION, "ada " + OTHER_MISSION], school_scores)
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


## An older score is going out when a mission that began offline ends. The
## mission sends its own score meanwhile, so the list mustn't send it again.
func _test_a_score_sent_while_an_older_one_goes() -> void:
	var account := await _school()
	await _school_in("ada")
	school_says = "down"
	await _play_and_wait()
	manager.begin(OTHER_MISSION)
	await process_frame
	manager.note_grab()
	school_says = ""
	# Every answer takes a moment, and the older one's comes after all the others.
	var usual: Callable = account.api.transport
	account.api.transport = func(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
		var is_older := url.ends_with("/api/sessions/start") and body.contains(MISSION)
		await create_timer(0.4 if is_older else 0.04).timeout
		return await usual.call(method, url, headers, body)
	manager.complete()
	reporter.send_waiting()
	await _until(func() -> bool: return school_scores.size() >= 2, 2.0)
	await create_timer(0.3).timeout
	var modules := school_scores.map(func(s) -> String: return s[1])
	modules.sort()
	check("a mission that ends while an older score goes out is saved once", modules == [MISSION, OTHER_MISSION], school_scores)
	account.api.transport = usual
	await _settled()
	await _account()


## The server takes a day at most, and would refuse the whole score.
func _test_a_mission_left_open_for_days() -> void:
	await _hop()
	replies = [_session(), _session({"status": "completed"})]
	manager.now_ms = func() -> int: return 0
	manager.begin(MISSION)
	await _until(func() -> bool: return requests.size() >= 1)
	manager.note_grab()
	manager.now_ms = func() -> int: return 90000 * 1000
	manager.complete()
	await _until(func() -> bool: return not reports.is_empty())
	check("a mission left open for over a day still sends its score, as a day", requests.size() == 2 and requests[1].body.duration_s == 86400 and reports[0][0],
		[requests.map(func(r) -> Variant: return r.body), reports])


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


## The login ran out: scores wait for that learner, and go to nobody else. The list has a limit, and one the server will
## never take is dropped.
func _test_scores_wait_for_the_learner() -> void:
	var account := await _school()
	await _school_in("ada")
	school_says = "401"
	await root.get_node("SaveService").cloud.sync_now()
	await _settled()
	school_says = ""
	requests.clear()
	await _play_and_wait()
	check("with the login run out, the score waits and the panel says to sign in again", school_scores.is_empty() and reports.size() == 1
		and not reports[0][0] and reports[0][1].contains("Sign in again"), [school_scores, reports])
	check("and nothing is sent without a login", requests.is_empty(), _paths())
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
	# The game is closed, and opened again two days later: a new ScoreReporter,
	# which knows only what's in the file.
	var again: Node = ScoreReporterScript.new()
	again.queue_path_format = reporter.queue_path_format
	root.add_child(again)
	again.now = func() -> float: return Time.get_unix_time_from_datetime_string("2026-12-26T08:00:00")
	await again.send_waiting()
	await _until(func() -> bool: return not school_scores.is_empty(), 1.0)
	again.queue_free()
	await process_frame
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
	_ticks_say([100, 101, 111, 131])
	manager.complete()
	await _until(func() -> bool: return not reports.is_empty())
	sent = _sent_results()
	check("each try says when it was made, and all say the same time played", sent.map(func(r) -> Array: return [r.get("played_at"), r.get("sent_at")]) ==
		["01", "11", "31"].map(func(at) -> Array: return ["2026-12-26T09:00:00Z", "2026-12-26T09:00:%sZ" % at]), sent)
	school_says = ""
	reporter.set("now", Time.get_unix_time_from_system)
	reporter.set("ticks", Time.get_ticks_msec)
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


## The headset's clock is put right between playing and sending. The same run of
## the game knows by its ticks how long ago it was; a new one has only the time
## it wrote down.
func _test_a_corrected_clock_is_no_lost_time() -> void:
	await _school()
	reporter._ended.clear()  # the other tests' files went without it
	await _school_in("ada")
	for corrected in ["2027-03-01T12:00:00", "2020-01-01T00:00:00"]:
		school_scores.clear()
		requests.clear()
		school_says = "down"
		reporter.max_tries = 1
		_clock_says(["2026-12-24T09:00:00"])
		_ticks_say([5000])
		await _play_and_wait()
		_clock_says([corrected])
		_ticks_say([5000 + 600])
		school_says = ""
		await reporter.send_waiting()
		await _until(func() -> bool: return not school_scores.is_empty(), 1.0)
		var sent := _sent_results()
		var gap := Time.get_unix_time_from_datetime_string(str(sent[-1].sent_at).left(19)) - Time.get_unix_time_from_datetime_string(str(sent[-1].played_at).left(19))
		check("the clock put to %s: still played ten minutes before it's sent" % corrected, gap == 600.0 and sent[-1].sent_at == corrected + "Z", sent)
	# It slept in between, with nothing to tell the game (a laptop's lid): its
	# ticks stood still, its clock didn't.
	school_scores.clear()
	school_says = "down"
	_clock_says(["2026-12-24T09:00:00"])
	_ticks_say([7000])
	await _play_and_wait()
	_ticks_say([7060])
	_clock_says(["2026-12-25T05:00:00"])
	school_says = ""
	await reporter.send_waiting()
	await _until(func() -> bool: return not school_scores.is_empty(), 1.0)
	check("time asleep counts", _sent_results()[-1].get("played_at") == "2026-12-24T09:00:00Z" and _sent_results()[-1].sent_at == "2026-12-25T05:00:00Z", _sent_results()[-1])
	# The last list said this clock was five hours slow, and then it's five hours
	# on: it was put right. (Set back for the next test.)
	var list: Node = root.get_node("OcsAccount").assignments
	list._ahead = 5 * 3600.0
	school_scores.clear()
	school_says = "down"
	_clock_says(["2026-12-24T09:00:00"])
	_ticks_say([8000])
	await _play_and_wait()
	list._ahead = 0.0
	_clock_says(["2026-12-24T14:10:00"])
	_ticks_say([8600])
	school_says = ""
	await reporter.send_waiting()
	await _until(func() -> bool: return not school_scores.is_empty(), 1.0)
	check("a slow clock put right is told from sleep", _sent_results()[-1].get("played_at") == "2026-12-24T14:00:00Z", _sent_results()[-1])
	var rule := []
	for want in [[600.0, 600.0, 0.0, 600.0], [600.0, 640.0, 0.0, 600.0], [600.0, -9000.0, 0.0, 600.0], [600.0, 20.0, 18000.0, 600.0],
			[600.0, 72600.0, 0.0, 72600.0], [600.0, 18600.0, 18000.0, 600.0], [600.0, 72600.0, 18000.0, 72600.0]]:
		if LocalTime.gone_by(want[0], want[1], want[2]) != want[3]:
			rule.append(want)
	check("which clock is right: the rule in local_time.gd", rule.is_empty(), rule)
	check("nothing is remembered once it has gone", reporter._ended.is_empty(), reporter._ended)
	reporter.max_tries = 3
	await _account()


## The whole of it: the server goes away in the middle of a mission, the game is
## closed, the due time passes, and the game is started again. The result goes out
## by itself, and by the server's own sum it was played on time.
func _test_an_offline_mission_counts_after_a_restart() -> void:
	var account := await _school()
	var due := "2026-12-24T22:00:00Z"
	assigned.ada = _list([_work(1, MISSION, {"due_at": due})])
	await _school_in("ada")
	_clock_says(["2026-12-24T21:50:00"])
	manager.now_ms = func() -> int: return 0
	manager.begin(MISSION)
	await _until(func() -> bool: return reporter.session_id != "", 1.0)
	manager.note_grab()
	school_says = "down"
	assigned.ada = {"code": 0, "body": null}
	reports.clear()
	manager.complete()
	await _until(func() -> bool: return not reports.is_empty())
	check("the server is gone: the score is kept", school_scores.is_empty() and reports[0][1].contains("kept on this device"), reports)
	manager.leave()
	# Closed. What's left is the files; the nodes the game starts with are new ones.
	account.name = "AccountBefore"
	reporter.name = "ReporterBefore"
	var file: String = account.account_path
	account.account_path = "user://test_ocsvr_nobody.cfg"
	school_says = ""
	requests.clear()
	assigned.ada = _list([_work(1, MISSION, {"due_at": due})], "2026-12-25T16:00:00Z")
	var reporter_now: Node = ScoreReporterScript.new()
	reporter_now.name = "ScoreReporter"
	reporter_now.queue_path_format = reporter.queue_path_format
	root.add_child(reporter_now)
	reporter_now.now = func() -> float: return LocalTime.from_utc("2026-12-25T16:00:00Z")
	var account_now: Node = Account.new()
	account_now.name = "OcsAccount"
	account_now.account_path = "user://test_ocsvr_nobody.cfg"
	root.add_child(account_now)
	await process_frame
	account_now.account_path = file
	account_now.assignments.list_path_format = account.assignments.list_path_format
	account_now.api.transport = _school_server
	account_now.api.base_url = VR_BACKEND
	account_now.api.ocs_url = OCS
	await account_now.restore()  # as its _ready does
	await _until(func() -> bool: return not school_scores.is_empty(), 2.0)
	var sent := _sent_results()
	check("started again the next day, it goes out by itself, once, to her", school_scores.size() == 1 and school_scores[0].slice(0, 2) == ["ada", MISSION]
		and sent.size() == 1 and reporter_now.waiting_missions("ada").is_empty(), [school_scores, sent])
	if not sent.is_empty():
		var played := LocalTime.from_utc("2026-12-25T16:00:00Z") - (LocalTime.from_utc(sent[0].sent_at) - LocalTime.from_utc(sent[0].played_at))
		check("and was played before it was due", sent[0].played_at == "2026-12-24T21:50:00Z" and played <= LocalTime.from_utc(due), sent[0])
	account_now.sign_out()
	for node in [account_now, reporter_now]:
		root.remove_child(node)
		node.free()
	account.name = "OcsAccount"
	reporter.name = "ScoreReporter"
	account.account_path = file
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
	# The older game kept a time of over a day as it was: the server would refuse it.
	await _school()
	LocalSaveBackend.new("user://test_ocsvr_scores_ada.json").save_data({"learner": "ada", "results": [{"key": "2026-12-20T10:00:00-2",
		"result": {"module": MISSION, "score": 80, "duration_s": 172800, "attempts": 3, "device": "quest", "mode": "story"}}]})
	await _school_in("ada")
	await _until(func() -> bool: return not school_scores.is_empty(), 1.0)
	sent = _sent_results()
	check("and one that took two days goes as one day", sent.size() == 1 and int(sent[0].duration_s) == 86400, sent)
	await _account()


# --- what a teacher assigned ------------------------------------------------------

const LocalTime := preload("res://scripts/net/local_time.gd")
const PACIFIC := {"bias": -480, "name": "Pacific Standard Time"}
## Thursday, Dec 24, 12:00 PM Pacific.
const NOON := "2026-12-24T20:00:00Z"


## One line of the server's answer.
func _work(id: int, mission := MISSION, more := {}) -> Dictionary:
	var line := {"id": id, "class_name": "Period 3", "mission_id": mission, "title": "From the server", "note": "", "min_score": 80,
		"due_at": "2026-12-25T23:00:00Z", "status": "todo", "overdue": false, "score": null, "best_score": null, "played_at": null}
	line.merge(more, true)
	return line


func _list(lines: Array, at := NOON) -> Dictionary:
	return {"code": 200, "body": {"server_time": at, "assignments": lines}}


func _ids(assignments: Node) -> Array:
	return assignments.items.map(func(item) -> int: return item.id)


## The list on the headset, with the clocks these tests want: the time is noon
## by the server, and the headset's own is hours off.
func _desk_clock(assignments: Node) -> void:
	assignments.now = func() -> float: return LocalTime.from_utc(NOON) - 5 * 3600.0
	assignments.zone = func() -> Dictionary: return PACIFIC


func _real_clock(assignments: Node) -> void:
	assignments.now = Time.get_unix_time_from_system
	assignments.zone = Time.get_time_zone_from_system


func _quiet(assignments: Node) -> void:
	await _until(func() -> bool: return not assignments._busy)
	for i in 3:
		await process_frame


func _test_the_list_comes_with_a_sign_in() -> void:
	var account := await _school()
	var list: Node = account.assignments
	var news := [0]
	var count := func() -> void: news[0] += 1
	list.changed.connect(count)
	list.menu_opened(root)
	await _quiet(list)
	check("signed out: nothing is asked and nothing is assigned", asked.is_empty() and list.items.is_empty() and not list.is_old(), asked)
	assigned.ada = _list([_work(4), _work(5, OTHER_MISSION, {"status": "done", "best_score": 100}), _work(6, "build_network.switch", {"due_at": null}),
		_work(7, "build_rockets.launch")])
	await _school_in("ada")
	await _quiet(list)
	check("signing in asks, on that learner's own login", not asked.is_empty() and asked.all(func(t) -> bool: return t == "T-ada"), asked)
	check("a mission this game doesn't have is skipped, and the finished ones come last", _ids(list) == [4, 6, 5], list.items)
	check("the names are the game's own", list.title_of(list.items[0]) == "Add processing capacity", list.title_of(list.items[0]))
	check("what changed is said", news[0] >= 1, news[0])
	news[0] = 0
	asked.clear()
	await list.ask()
	check("the same answer again is no news", asked.size() == 1 and news[0] == 0, [asked, news])
	assigned.ada = _list([_work(4, MISSION, {"status": "below", "best_score": 60})])
	await list.ask()
	check("a new status is", news[0] == 1 and list.items[0].status == "below" and list.items[0].best_score == 60, [news, list.items])
	# The saved game that syncs knows nothing of it.
	check("the list isn't in the saved game", not JSON.stringify(root.get_node("SaveService").profile).contains("Period 3")
		and FileAccess.get_file_as_string("user://test_ocsvr_assigned_ada.json").contains("Period 3"))
	news[0] = 0
	account.sign_out()
	check("signing out puts it away at once", list.items.is_empty() and news[0] == 1, [list.items, news])
	list.changed.disconnect(count)
	list.menu_closed(root)
	await _account()


func _test_the_menu_asks_once_a_minute() -> void:
	var account := await _school()
	var list: Node = account.assignments
	assigned.ada = _list([_work(1)])
	await _school_in("ada")
	await _quiet(list)
	asked.clear()
	asking_most = 0
	assigned_delay = 0.05
	list.menu_opened(root)
	await _quiet(list)
	check("opening the menu asks", asked.size() == 1, asked)
	check("and then once a minute", is_equal_approx(list._timer.wait_time, 60.0) and not list._timer.is_stopped() and not list._timer.one_shot)
	list._timer.timeout.emit()
	list._timer.timeout.emit()
	await _quiet(list)
	await _quiet(list)
	check("never two at once: one more when the first is in", asked.size() in [2, 3] and asking_most == 1, [asked, asking_most])
	assigned_delay = 0.0
	asked.clear()
	reporter.result_saved.emit("bob", MISSION, 100)
	await _quiet(list)
	check("somebody else's saved result asks nothing", asked.is_empty(), asked)
	list.menu_closed(root)
	check("a closed menu doesn't", list._timer.is_stopped())
	asked.clear()
	manager.begin(MISSION)
	await list.ask()
	check("nothing is asked while a mission is being played", asked.is_empty(), asked)
	manager.leave()
	await _account()


## Two results in a hurry, and ones that waited offline: each really saved one
## asks again, and one that wasn't saved doesn't.
func _test_a_saved_result_asks_again() -> void:
	var account := await _school()
	var list: Node = account.assignments
	assigned.ada = _list([_work(1), _work(2, OTHER_MISSION)])
	await _school_in("ada")
	await _quiet(list)
	asked.clear()
	school_says = "down"
	await _play_and_wait()
	await _quiet(list)
	check("a result that couldn't be sent asks nothing", asked.is_empty(), asked)
	list.menu_opened(root)
	await _quiet(list)
	check("it's on its way: Waiting to send", list.status_text(list.items[0]) == "Waiting to send" and list.status_text(list.items[1]) == "To do"
		and list.next_up().id == 2, [list.waiting, list.next_up()])
	list.items[0].due = 0.0
	check("and nobody is told they can still do it", list.due_text(list.items[0]).begins_with("Was due ") and not list.due_text(list.items[0]).contains("still"), list.due_text(list.items[0]))
	list.menu_closed(root)
	school_says = ""
	asked.clear()
	assigned.ada = _list([_work(1, MISSION, {"status": "done", "best_score": 100}), _work(2, OTHER_MISSION)])
	await root.get_node("SaveService").cloud.sync_now()
	await _until(func() -> bool: return not school_scores.is_empty() and not asked.is_empty(), 2.0)
	await _quiet(list)
	check("once it has gone, the list is asked for and says it's done", not asked.is_empty() and list.items[-1].status == "done"
		and list.waiting.is_empty(), [asked, list.items, list.waiting])
	asked.clear()
	assigned_delay = 0.2
	await _play_and_wait()
	# From here the server knows of both, but the first answer left before.
	assigned.ada = _list([_work(1, MISSION, {"status": "done"}), _work(2, OTHER_MISSION, {"status": "done"})])
	await _play_and_wait(OTHER_MISSION)
	await _until(func() -> bool: return list.next_up().is_empty(), 2.0)
	check("two results quickly: the list ends up right, one request at a time", list.next_up().is_empty() and asked.size() <= 3, [asked, list.items])
	assigned_delay = 0.0
	await _quiet(list)
	await _account()


func _test_no_answer_keeps_the_last_list() -> void:
	var account := await _school()
	var list: Node = account.assignments
	_desk_clock(list)
	assigned.ada = _list([_work(1, MISSION, {"due_at": "2026-12-24T23:00:00Z"})])
	await _school_in("ada")
	await _quiet(list)
	check("a fresh list doesn't say when it's from", not list.is_old())
	for answer in [{"code": 0, "body": null}, {"code": 500, "body": {"message": "x"}}, {"code": 503, "body": null}, {"code": 404, "body": null},
			{"code": 200, "body": null}, {"code": 200, "body": [_work(9)]}, {"code": 200, "body": {}}, {"code": 200, "body": {"assignments": "none"}}]:
		assigned.ada = answer
		await list.ask()
		check("%s with %s: the last list stays, and says when it's from" % [answer.code, str(answer.body).left(24)], _ids(list) == [1] and list.is_old()
			and list.checked_text().begins_with("Last checked 12:00 PM."), [_ids(list), list.checked_text()])
	# The game started again, still offline: a second node reads the same file.
	var there := await _second_headset()
	there[1].assignments.list_path_format = list.list_path_format
	_desk_clock(there[1].assignments)
	assigned.ada = {"code": 0, "body": null}
	assigned_delay = 0.3
	await _school_in("ada", there)
	check("started again, it says when it's from before the first answer is in", there[1].assignments._busy and _ids(there[1].assignments) == [1] and there[1].assignments.is_old())
	assigned_delay = 0.0
	await _quiet(there[1].assignments)
	check("started again offline, it's still there", _ids(there[1].assignments) == [1] and there[1].assignments.is_old()
		and there[1].assignments.due_text(there[1].assignments.items[0]) == "Due in 3 hours, at 3:00 PM", there[1].assignments.items)
	await _put_away(there)
	assigned.ada = _list([_work(1), _work(2)])
	await list.ask()
	check("back online it's fresh again", _ids(list) == [1, 2] and not list.is_old())
	for code in [404, 403]:
		assigned.ada = _list([_work(1)])
		await list.ask()
		assigned.ada = {"code": code, "body": {"message": "no"}}
		await list.ask()
		check("%d from the server itself: nothing is assigned, and nothing is wrong" % code, list.items.is_empty() and not list.is_old()
			and account.is_signed_in() and not FileAccess.file_exists("user://test_ocsvr_assigned_ada.json"), list.items)
	# A server without the route answers 404 with a web page. Over https that can
	# only be the server; over http it can be the school's Wi-Fi.
	for address in [[ScoreReporterScript.DEFAULT_URL, []], [VR_BACKEND, [1]]]:
		assigned.ada = _list([_work(1)])
		await list.ask()
		assigned.ada = {"code": 404, "body": null}
		account.api.base_url = address[0]
		await list.ask()
		check("a 404 page over %s: %s" % [address[0].get_slice(":", 0), "nothing is assigned" if address[1].is_empty() else "the last list stays"],
			_ids(list) == address[1] and list.is_old() != address[1].is_empty(), [_ids(list), list.is_old()])
	assigned.ada = _list([_work(3)])
	await list.ask()
	check("and it's asked again the next time", _ids(list) == [3])
	assigned.ada = {"code": 401, "body": {"message": "Token has expired!"}}
	await list.ask()
	check("a login that ran out is dropped as anywhere else, and the list stays, from then", account.ran_out() and _ids(list) == [3] and list.is_old())
	check("and says what to do about it", list.checked_text() == "Last checked 12:00 PM. Sign in again to update this page.", list.checked_text())
	asked.clear()
	await list.ask()
	check("nothing is asked without a login", asked.is_empty())
	_real_clock(list)
	account.play_locally()
	check("and playing without an account shows none of it", list.items.is_empty() and not list.is_old())
	await _account()


## A waiting result that isn't good enough doesn't take the mission off the menu.
## A saved one is never "To do" again while the list is on its way, and one the
## server turned down isn't waiting any more.
func _test_results_on_their_way() -> void:
	await _school()
	var list: Node = root.get_node("OcsAccount").assignments
	assigned.ada = _list([_work(1, MISSION, {"due_at": "2026-12-23T23:00:00Z"}), _work(2, OTHER_MISSION)])
	await _school_in("ada")
	await _quiet(list)
	_desk_clock(list)
	await list.ask()
	list.menu_opened(root)
	await _quiet(list)
	reporter._write_down("ada", "k1", {"module": MISSION, "score": 50, "duration_s": 5, "attempts": 6})
	list._on_queue_changed()
	check("a waiting 50 for one that needs 80: it's still the next one, and can still be done", list.next_up().get("id") == 1
		and list.status_text(list.items[0]) == "Waiting to send" and list.due_text(list.items[0]).contains("You can still do it"), [list.next_up(), list.waiting])
	reporter._write_down("ada", "k2", {"module": MISSION, "score": 90, "duration_s": 5, "attempts": 2})
	list._on_queue_changed()
	check("with a 90 waiting too, the other one is next", list.next_up().get("id") == 2 and not list.due_text(list.items[0]).contains("still"), [list.next_up(), list.waiting])
	_real_clock(list)
	assigned_delay = 0.4
	assigned.ada = _list([_work(1, MISSION, {"status": "done", "best_score": 90}), _work(2, OTHER_MISSION)])
	var said := []
	var hear := func() -> void: said.append(list.status_text(list.items.filter(func(i) -> bool: return i.id == 1)[0]))
	list.changed.connect(hear)
	await reporter.send_waiting()
	await create_timer(0.1).timeout
	var now_says: String = list.status_text(list.items[0])
	check("saved, and the new list on its way: not to do again", now_says == "Sent" and list.next_up().get("id") == 2, [now_says, said])
	await _until(func() -> bool: return list.items[-1].status == "done", 2.0)
	check("then done, and it never said To do in between", not said.has("To do") and said[-1] == "Done", said)
	list.changed.disconnect(hear)
	# The answer to that never comes: it was sent all the same.
	assigned_delay = 0.0
	assigned.ada = {"code": 0, "body": null}
	list._reporter.result_saved.emit("ada", OTHER_MISSION, 100)
	await _quiet(list)
	check("without an answer it still says sent", list.status_text(list.items[0]) == "Sent" and list.next_up().is_empty(), list.items)
	# Turned down for good.
	assigned.ada = _list([_work(1)])
	await list.ask()
	reporter._write_down("ada", "k3", {"module": MISSION, "score": 90, "duration_s": 5, "attempts": 2, "session_id": "s1-ada"})
	list._on_queue_changed()
	check("waiting", list.status_text(list.items[0]) == "Waiting to send")
	root.get_node("OcsAccount").api.transport = func(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
		var to := _watch(method, url, headers, body)
		return await _assignments_server(to.token) if to.path == "/api/vr/assignments" else _answer(400, {"message": "no"})
	await reporter.send_waiting()
	await _quiet(list)
	check("a result the server won't take isn't waiting any more", list.status_text(list.items[0]) == "To do" and list.waiting.is_empty(), list.waiting)
	list.menu_closed(root)
	await _account()


## Ada's answer comes when bob is signed in, or nobody: it's nobody's.
func _test_a_late_list_is_thrown_away() -> void:
	var account := await _school()
	var list: Node = account.assignments
	assigned.ada = _list([_work(1)])
	assigned.bob = _list([_work(2)])
	await _school_in("ada")
	await _quiet(list)
	assigned_delay = 0.4
	list.ask()
	account.sign_out()
	await _school_in("bob")
	check("ada's list is gone before bob's has come", not _ids(list).has(1), _ids(list))
	await _until(func() -> bool: return _ids(list) == [2], 3.0)
	check("then bob has his own, not her late one", _ids(list) == [2], _ids(list))
	check("nor is hers in his file", not FileAccess.get_file_as_string("user://test_ocsvr_assigned_bob.json").contains('"id": 1'))
	await _quiet(list)
	list.ask()
	account.sign_out()
	await _until(func() -> bool: return not list._busy, 2.0)
	check("an answer after signing out stays away", list.items.is_empty(), list.items)
	assigned_delay = 0.0
	# A kept file that says it's somebody else's isn't used.
	LocalSaveBackend.new("user://test_ocsvr_assigned_ada.json").save_data({"learner": "bob", "server_time": NOON, "assignments": [_work(2)]})
	assigned.ada = {"code": 0, "body": null}
	await _school_in("ada")
	await _quiet(list)
	check("nor a kept list with another learner's name on it", list.items.is_empty(), list.items)
	await _account()


func _is_sane(i: Dictionary) -> bool:
	return i.status == "todo" and i.min_score >= 0 and i.min_score <= 100 and i.best_score >= -1 and i.best_score <= 100 and i.due == -1.0 \
		and i.note.length() <= 280 and i["class_name"].length() <= 80


func _test_a_damaged_list_never_stops_the_game() -> void:
	var account := await _school()
	var list: Node = account.assignments
	assigned.ada = _list([])
	await _school_in("ada")
	await _quiet(list)
	var odd := [null, true, 7, "text", [], {}, {"mission_id": 5}, {"mission_id": null}, {"mission_id": MISSION},
		_work(1, MISSION, {"id": "x", "class_name": 5, "note": {"a": 1}, "min_score": "80", "due_at": 12, "status": "exploded", "best_score": []}),
		_work(2, MISSION, {"id": 1e300, "min_score": -4, "best_score": 1e300, "due_at": "2026-02-31T10:00:00Z", "status": null, "surprise": {"deep": [1]}}),
		_work(3, MISSION, {"due_at": "tomorrow", "note": "Read [b]this[/b]\n\n\tfirst.\u202e\u0007", "class_name": "C".repeat(5000), "status": ["done"]}),
		_work(4, MISSION, {"note": "word ".repeat(100000), "due_at": "9999-99-99T99:99:99Z", "min_score": 1000})]
	assigned.ada = _list(odd, "not a time")
	await list.ask()
	check("odd fields are left out one by one, and the rest is shown", list.items.size() == 5 and list.items.all(_is_sane), list.items)
	var joined: Array = list.read_list([_work(1, MISSION, {"note": "👩‍👩‍👧 co\u00adop می‌خواهم \u202eabc\u2069 a%s" % "\u0301".repeat(200)})], manager.registry).map(func(i) -> String: return i.note)
	check("joined emoji and words stay whole, and accents don't pile up", joined[0].begins_with("👩‍👩‍👧 coop می‌خواهم abc a") and joined[0].length() < 40, joined)
	check("a note is plain text on one line", list.items.any(func(i) -> bool: return i.note == "Read [b]this[/b] first."), list.items.map(func(i) -> String: return i.note.left(40)))
	check("without the server's time, the headset's own does", absf(list.server_now() - Time.get_unix_time_from_system()) < 5.0)
	for item in list.items:
		for words in [list.status_text(item), list.due_text(item), list.next_text(item), list.title_of(item)]:
			if words == "" or words.contains("{"):
				check("every item can be put into words", false, words)
	var many := range(1, 100001).map(func(i) -> Dictionary: return _work(i, MISSION, {"status": "done" if i <= 200 else "todo"}))
	assigned.ada = _list(many)
	var t := Time.get_ticks_msec()
	await list.ask()
	t = Time.get_ticks_msec() - t
	check("a huge list is cut to 100, with what's still to do first", list.items.size() == 100 and list.items[0].id == 201 and t < 1000, [list.items.size(), t])
	check("and it's known that there are more", list.get("more") == true)
	assigned.ada = _list(many.slice(0, 100))
	await list.ask()
	check("a hundred are all there are", list.items.size() == 100 and list.get("more") == false)
	# The file on this device, damaged.
	for bad in ["", "{", "[]", '{"learner": "ada", "assignments": {"a": 1}}', '{"learner": "ada", "ahead": "x", "server_time": 4, "assignments": [5, null]}']:
		account.sign_out()
		var file := FileAccess.open("user://test_ocsvr_assigned_ada.json", FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		assigned.ada = {"code": 0, "body": null}
		await _school_in("ada")
		await _quiet(list)
		check("a kept list that says %s is no list" % bad.left(30), list.items.is_empty(), list.items)
	await _account()


func _test_due_dates_in_words() -> void:
	var list: Node = root.get_node("OcsAccount").assignments
	_desk_clock(list)
	list._ahead = 5 * 3600.0
	check("the server's clock counts, not the headset's", LocalTime.to_utc(list.server_now()) == NOON, LocalTime.to_utc(list.server_now()))
	var wrong := []
	for want in [["2026-12-24T20:00:30Z", "Due in 1 minute, at 12:00 PM"], ["2026-12-24T20:25:00Z", "Due in 25 minutes, at 12:25 PM"],
			["2026-12-24T21:10:00Z", "Due in 1 hour, at 1:10 PM"], ["2026-12-24T22:59:00Z", "Due in 2 hours, at 2:59 PM"],
			["2026-12-25T08:30:00Z", "Due tomorrow 12:30 AM"], ["2026-12-25T23:00:00Z", "Due tomorrow 3:00 PM"],
			["2026-12-29T23:00:00Z", "Due Tuesday 3:00 PM"], ["2027-01-09T07:59:00Z", "Due Friday, Jan 8, 11:59 PM"],
			["2028-01-09T07:59:00Z", "Due Saturday, Jan 8, 2028, 11:59 PM"],
			["2026-12-24T19:59:00Z", "Was due today 11:59 AM. You can still do it."], ["2026-12-23T23:00:00Z", "Was due yesterday 3:00 PM. You can still do it."],
			["2026-12-21T23:00:00Z", "Was due Monday 3:00 PM. You can still do it."], ["2026-12-05T07:59:00Z", "Was due Friday, Dec 4, 11:59 PM. You can still do it."],
			["2027-03-13T23:00:00Z", "Due Saturday, Mar 13, 3:00 PM"], ["2027-03-15T22:00:00Z", "Due Monday, Mar 15, 3:00 PM"], [null, "No due date"]]:
		var item: Dictionary = list.read_list([_work(1, "build_network.switch", {"due_at": want[0]})], manager.registry)[0]
		if list.due_text(item) != want[1]:
			wrong.append([want, list.due_text(item)])
	check("due dates read as somebody would say them, in the player's own time", wrong.is_empty(), wrong)
	var still := []
	for status in list.STATUSES:
		if list.due_text(list.read_list([_work(1, MISSION, {"due_at": "2026-12-23T23:00:00Z", "status": status})], manager.registry)[0]).contains("You can still do it"):
			still.append(status)
	check("only what isn't done can still be done", still == ["todo", "started", "below"], still)
	# Offline after an answer: ten minutes go by, and what the headset's clock does
	# meanwhile is its own business.
	assigned.ada = _list([_work(1, MISSION, {"due_at": "2026-12-24T23:00:00Z"})])
	list._uid = "ada"
	list.set("ticks", func() -> int: return 1000000)
	list._take({"server_time": NOON, "assignments": [_work(1, MISSION, {"due_at": "2026-12-24T23:00:00Z"})]})
	list.set("ticks", func() -> int: return 1600000)
	for clock in [["was 5 hours slow and is put right", "2026-12-24T20:10:00Z", "Due in 2 hours, at 3:00 PM"], ["goes back a year", "2025-12-24T20:10:00Z", "Due in 2 hours, at 3:00 PM"],
			["just goes on", "2026-12-24T15:10:00Z", "Due in 2 hours, at 3:00 PM"], ["went on while it slept", "2026-12-24T17:30:00Z", "Due in 30 minutes, at 3:00 PM"]]:
		list.now = func() -> float: return LocalTime.from_utc(clock[1])
		check("the clock %s: %s" % [clock[0], clock[2]], list.due_text(list.items[0]) == clock[2], list.due_text(list.items[0]))
	list._forget()
	list.set("ticks", Time.get_ticks_msec)
	list._uid = ""
	list.items = []
	list.checked_at = 0.0
	list.set("_answered", {})
	_desk_clock(list)
	list._ahead = 5 * 3600.0
	var item: Dictionary = list.read_list([_work(1, "build_network.switch", {"due_at": "2026-12-29T23:00:00Z"})], manager.registry)[0]
	check("the menu's line", list.next_text(item) == "Assigned: Add a switch. Due Tuesday 3:00 PM.", list.next_text(item))
	var said := []
	for status in list.STATUSES:
		item.status = status
		said.append(list.status_text(item))
	check("the statuses in plain words", said == ["To do", "Started", "Below 80: try again", "Done", "Done late"], said)
	_real_clock(list)
	list._ahead = 0.0
	# Summer time starts Mar 14, 2027 at 10:00 UTC and ends Nov 7 at 9:00 UTC in California.
	var minutes := []
	var july := LocalTime.from_utc("2027-07-01T12:00:00Z")
	check("in July, a place without summer time says so by its clock", [{"bias": -420, "name": "MST"}, {"bias": -300, "name": "EST"}, {"bias": -360, "name": "CST"},
		{"bias": -360, "name": "MDT"}].map(func(zone) -> int: return LocalTime.minutes_from_utc(july, zone, july)) == [-420, -300, -360, -360])
	for at in ["2027-03-14T09:59:59Z", "2027-03-14T10:00:00Z", "2027-11-07T08:59:59Z", "2027-11-07T09:00:00Z"]:
		for zone in [PACIFIC, {"bias": -420, "name": "PDT"}, {"bias": -420, "name": "US Mountain Standard Time"}, {"bias": 330, "name": "IST"}, {"bias": 480, "name": "CST"}]:
			minutes.append(LocalTime.minutes_from_utc(LocalTime.from_utc(at), zone, LocalTime.from_utc("2027-07-01T00:00:00Z" if zone.name == "PDT" else "2026-12-24T00:00:00Z")))
	check("a date after the clocks change is right too, and zones that don't change stay", minutes ==
		[-480, -480, -420, 330, 480, -420, -420, -420, 330, 480, -420, -420, -420, 330, 480, -480, -480, -420, 330, 480], minutes)
	check("times with an offset are read, and what isn't a time is not", LocalTime.from_utc("2026-12-24T12:00:00-08:00") == LocalTime.from_utc(NOON)
		and ["", "2026-12-24", "2026-12-24T20:00:00", "2026-13-01T00:00:00Z", "2026-02-29T00:00:00Z", "2026-12-24T24:00:00Z", 5, null].all(
			func(t) -> bool: return LocalTime.from_utc(t) == -1.0))
	var texts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/assignments.json")).texts
	var source := FileAccess.get_file_as_string("res://scripts/net/assignments.gd") + FileAccess.get_file_as_string("res://scripts/menus/menu.gd")
	check("every text is used, and none has a long dash", texts.keys().all(func(k) -> bool: return source.contains('"%s"' % k) and not texts[k].contains("\u2014")),
		texts.keys().filter(func(k) -> bool: return not source.contains('"%s"' % k)))


## The success panel of an assigned mission, once the server has the result.
func _test_the_panel_says_the_teacher_sees_it() -> void:
	var account := await _school()
	var list: Node = account.assignments
	manager.auto_advance = false
	for want in [["todo", 80, 0, "", "Score saved to ada's progress.\nYour teacher can see this result."],
			["below", 80, 4, "", "Score saved to ada's progress.\nYour teacher asked for 80. You got 60."],
			["todo", 80, 2, "", "Score saved to ada's progress.\nYour teacher can see this result."],
			["done", 80, 4, "", "Score saved to ada's progress.\nYour teacher can see this result."],
			["todo", 0, 9, "", "Score saved to ada's progress.\nYour teacher can see this result."],
			["todo", 80, 4, "down", "Score kept on this device."], ["none", 80, 4, "", "Score saved to ada's progress."]]:
		school_says = ""
		assigned.ada = _list([_work(1, MISSION, {"status": want[0], "min_score": want[1]})] if want[0] != "none" else [_work(1, OTHER_MISSION)])
		await _school_in("ada")
		await _quiet(list)
		reports.clear()
		var mission := MissionScene.instantiate()
		root.add_child(mission)
		for i in 3:
			await physics_frame
		manager.note_grab()
		for i in want[2]:
			manager.note_mistake()
		school_says = want[3]
		delay = 0.1
		manager.complete()
		await process_frame
		delay = 0.0
		var early: String = mission.panel.text()
		await _until(func() -> bool: return not reports.is_empty())
		for i in 3:
			await process_frame
		var said: String = mission.panel.lines[-1]
		check("assigned (%s, needs %d), %d mistakes, server %s: %s" % [want[0], want[1], want[2], want[3] if want[3] != "" else "up", want[4]],
			(said == want[4] if want[3] == "" else said.begins_with(want[4]) and not said.contains("teacher")) and not early.contains("teacher") and not mission.panel.overflows(), [said, early])
		mission.queue_free()
		await process_frame
	school_says = ""
	await _settled()
	await _account()


# --- what the critic of the merged code found -----------------------------------

## Something else answers at the server's address: a web page (null, not JSON),
## as school Wi-Fi's sign-in page does. That's no answer about the score, the
## saved game or the login, so nothing is given up because of it.
var _web_page := ""
var _web_code := 200


func _web_page_server(method: int, url: String, headers: PackedStringArray, text: String) -> Dictionary:
	if _web_page != "" and url.contains(_web_page):
		_watch(method, url, headers, text)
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
	var why: String = await account.sign_in("ada", PASSWORD)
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
	var first: Node = MissionScene.instantiate()
	root.add_child(first)
	await process_frame
	await process_frame
	manager.note_grab()
	delay = 0.4
	manager.complete()
	first.queue_free()
	await process_frame
	var again: Node = MissionScene.instantiate()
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


## One name for the account everywhere: it's the student's normal OCS account.
func _test_the_account_has_one_name() -> void:
	var found := []
	var folders := ["res://scripts", "res://data", "res://scenes"]
	while not folders.is_empty():
		var at: String = folders.pop_back()
		for name in DirAccess.get_directories_at(at):
			folders.append(at + "/" + name)
		for name in DirAccess.get_files_at(at):
			if not name.get_extension() in ["gd", "json", "tscn"]:
				continue
			for line in FileAccess.get_file_as_string(at + "/" + name).split("\n"):
				if line.strip_edges().begins_with("#"):
					continue
				for words in ["OCS VR account", "OCS VR user ID", "OCS VR progress"]:
					# The two lines about an account from before are the only place for its name.
					if line.replace("An older OCS VR account already", "").replace("The game of the OCS VR account %s", "").contains(words):
						found.append("%s: %s" % [name, words])
	check("what a player reads always says OCS account, never OCS VR account", found.is_empty(), found)
