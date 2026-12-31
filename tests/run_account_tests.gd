extends SceneTree
## Signing in with an OCS account when things go wrong: a wrong password, a server
## that doesn't answer, a login that ends in a mission, somebody else on the same
## headset, accounts that staff joined. No backend or network needed.
##
##   godot --headless --script res://tests/run_account_tests.gd
##
## The fake (Servers, below) is OCS and vr-backend with the rules they really have,
## not a script of replies. Every result played here has its own time (a "mark"),
## so whose it is can be told wherever it turns up. After every test the log of all
## requests and every file on the device are looked through (_check_the_log).

const ModuleRegistry := preload("res://scripts/module_registry.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const CloudSync := preload("res://scripts/save/cloud_sync.gd")
const SaveServiceScript := preload("res://scripts/save/save_service.gd")
const ScriptErrors := preload("res://tests/script_errors.gd")

const ACCOUNT := "user://test_acct_account.cfg"
const GUEST := "user://test_acct_guest.json"
const SAVE := "user://test_acct_save_%s.json"
const SYNC := "user://test_acct_sync_%s.cfg"
const SCORES := "user://test_acct_scores_%s.json"

const NO_DEVICE := {"login": "", "scores": {}, "saves": {}}
const NOT_CHECKED := "OCS sign-in can't be checked right now. Try again in a minute."
const SWITCHED_OFF := "This account was switched off. Ask your teacher."
const EXPIRED := "This account has expired."
const SAVED := "Your game is saved to your OCS account."
const RAN_OUT := "Your OCS sign-in ran out. Your game is saved on this device; sign in again to save it online."
const NEEDS_OCS := "OCS VR now uses your normal OCS account. Your game is saved on this device; sign in with that account to save online."
const KEPT_RAN_OUT := "Score kept on this device. Your sign-in ran out. Sign in again to send it."

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node
var account: Node
var reporter: Node
var saves: Node
var server: Servers
## Each line the success panel got: [ok, message].
var reports: Array = []
var missions: Array = []
## Who is playing: one of server.people, or "" for nobody.
var playing := ""
## The last mark, and who earned each one ("" for nobody's account).
var mark := 0
var earned := {}
## The level each mark was earned in.
var level_of := {}
## How soon the cloud sync tries again in the next game that starts.
var retry_s := 30.0


# ---------------------------------------------------------------- the two servers

class Servers:
	const OCS := "http://127.0.0.1:8597"
	const VR := "http://127.0.0.1:8587"
	## Who has an OCS account: name -> {id, uid, password, refused}.
	var people := {
		"ana": {"id": 7, "uid": "ana", "password": "secret-pass-ana", "refused": ""},
		"bob": {"id": 8, "uid": "bob", "password": "secret-pass-bob", "refused": ""},
		# Registered ana's user ID again, after her OCS account was deleted.
		"other ana": {"id": 19, "uid": "ana", "password": "secret-pass-other", "refused": ""},
	}
	## vr-backend's accounts: uid -> {person, off, save (JSON text), version, saved_at}.
	var accounts := {}
	## Which of them an OCS person has: "id:uid" -> {uid, uid_taken}.
	var links := {}
	## Accounts that staff joined into another: old uid -> uid.
	var joined := {}
	## token -> {person, kind, uid (kind "vr"), ended}.
	var tokens := {}
	## session_id -> {uid, module, mark, score, done}.
	var sessions := {}
	## OCS's own, for the levels of a lesson: session_id -> {person, client_id, lesson_id, activity_id, result ({} until it's done)}.
	var tries := {}
	## What OCS answers to a start instead ({}: the truth).
	var odd_session := {}
	## False for an OCS from before it takes them: those addresses are a 404.
	var takes_activities := false
	## Every request: {method, server, path, url, headers, raw, body, token, person, code, answered}.
	var log: Array = []
	var log_is_checked := false
	## The passwords and logins found in files, each time the device was looked at.
	var leaks: Array = []
	## What's wrong with a server ("ocs", "vr") or one path: "offline", "down", "lost"
	## (it does it, but the answer is lost), "500", "502", "503" or "page".
	var trouble := {}
	## Answers that wait on the way: {path, person ("" for anybody's)}.
	var held: Array = []
	## False for a server from before joined_uids, and what /api/id says instead (null: the truth).
	var tells_joined := true
	var odd_id = null
	## Requests without an answer yet.
	var open := 0
	var _seconds := 0
	var _from := 0

	## TrainingApi's transport. The answer is settled when it's asked, however late it comes.
	func answer(method: int, url: String, headers: PackedStringArray, raw: String) -> Dictionary:
		var at := "ocs" if url.begins_with(OCS + "/") else "vr" if url.begins_with(VR + "/") else "nobody"
		var body = JSON.parse_string(raw) if raw != "" else {}
		var entry := {"method": method, "server": at, "path": url.trim_prefix(OCS).trim_prefix(VR), "url": url, "headers": headers,
			"raw": raw, "body": body, "token": "", "scheme": "", "person": "", "says": "", "code": 0, "answered": false}
		for h in headers:
			if h.begins_with("Authorization: "):
				entry.scheme = h.get_slice(" ", 1)
				entry.token = h.get_slice(" ", 2)
			if h.begins_with("X-VR-Person: "):
				entry.says = h.get_slice(" ", 1).uri_decode()
		entry.person = tokens.get(entry.token, {}).get("person", "")
		log.append(entry)
		open += 1
		var reply := _reply(entry)
		entry.code = reply.code
		var frame: Signal = Engine.get_main_loop().process_frame
		await frame
		while held.any(func(h) -> bool: return h.path == entry.path and h.person in ["", entry.person]):
			await frame
		open -= 1
		entry.answered = true
		return reply

	func _reply(entry: Dictionary) -> Dictionary:
		var wrong: String = trouble.get(entry.path, trouble.get(entry.server, ""))
		match wrong:
			"offline":
				return {"code": 0, "headers": PackedStringArray(), "body": null, "offline": true}
			"down":
				return _say(0, null)
			"500":
				return _say(500, {"message": "KeyError: 'uid'"})
			"502":
				return _say(502, null)
			"503":
				return _say(503, {"message": NOT_CHECKED})
			"page":
				return _say(200, null)
			"404 page":
				return _say(404, null)
			"400", "401", "403", "409":
				return _say(wrong.to_int(), {"message": "No."})
		var reply := _ocs(entry) if entry.server == "ocs" else _vr(entry) if entry.server == "vr" else _say(0, null)
		return _say(0, null) if wrong == "lost" else reply

	func _say(code: int, body, headers := []) -> Dictionary:
		return {"code": code, "headers": PackedStringArray(["Content-Type: application/json"] + headers), "body": body}

	## POST /api/activities/..., by the rules of CONTRACT.md (Systems lesson).
	func _activities(entry: Dictionary) -> Dictionary:
		if not takes_activities:
			return _say(404, {"message": "The requested URL was not found on the server."})
		var login: Dictionary = tokens.get(entry.token, {})
		if login.is_empty() or login.ended or login.kind != "ocs" or entry.scheme != "Bearer":
			return _say(401, {"message": "Token has expired!"})
		var body: Dictionary = entry.body
		var keys := body.keys()
		keys.sort()
		if entry.path == "/api/activities/sessions" and not odd_session.is_empty():
			return _say(200, odd_session)
		if entry.path == "/api/activities/sessions":
			if keys != ["activity_id", "client_id", "device", "lesson_id", "provider"] or body.provider != "vr":
				return _say(400, {"message": "Bad body"})
			for id in tries:
				if tries[id].client_id == body.client_id and tries[id].person == login.person:
					return _say(200, {"session_id": id, "client_id": body.client_id, "completed": not tries[id].result.is_empty()})
			tries[tries.size() + 1] = {"person": login.person, "client_id": body.client_id, "lesson_id": body.lesson_id, "activity_id": body.activity_id, "result": {}}
			return _say(201, {"session_id": tries.size(), "client_id": body.client_id, "completed": false})
		var id: int = entry.path.trim_prefix("/api/activities/sessions/").trim_suffix("/complete").to_int()
		if entry.path != "/api/activities/sessions/%d/complete" % id or not tries.has(id) or tries[id].person != login.person:
			return _say(404, {"message": "No such session"})
		if keys != ["duration_s", "hints", "mistakes", "played_at", "score"]:
			return _say(400, {"message": "Bad body"})
		if tries[id].result.is_empty():
			tries[id].result = body
		return _say(200, tries[id].result)

	## The marks of somebody's finished tries.
	func done_for_lessons(person: String) -> Array:
		var out: Array = tries.values().filter(func(t) -> bool: return t.person == person and not t.result.is_empty()).map(func(t) -> int: return int(t.result.duration_s))
		out.sort()
		return out

	func _ocs(entry: Dictionary) -> Dictionary:
		if entry.path.begins_with("/api/activities/") and entry.method == HTTPClient.METHOD_POST:
			return _activities(entry)
		if entry.path != "/api/authenticate" or entry.method != HTTPClient.METHOD_POST:
			return _say(404, {"message": "Not Found"})
		for person in people:
			var who: Dictionary = people[person]
			if who.uid == str(entry.body.get("uid", "")).to_lower() and who.password == entry.body.get("password"):
				entry.person = person
				if who.refused != "":
					return _say(403, {"message": who.refused})
				return _say(200, {"message": "Authentication for %s successful" % who.uid},
					["Set-Cookie: session=abc; Path=/", "Set-Cookie: jwt_python_flask=%s; HttpOnly; Path=/" % _token(person, "ocs")])
		return _say(401, {"message": "Invalid user id or password"})

	func _token(person: String, kind: String, uid := "") -> String:
		var token := "TOKEN123-%s-%d" % [person.replace(" ", "-"), tokens.size()]
		tokens[token] = {"person": person, "kind": kind, "uid": uid, "ended": false}
		return token

	func _vr(entry: Dictionary) -> Dictionary:
		var login: Dictionary = tokens.get(entry.token, {})
		if login.is_empty() or login.ended or entry.scheme != ("OCS" if login.kind == "ocs" else "Bearer"):
			return _say(401, {"message": "Token has expired!"})
		var link := {} if login.kind == "vr" else _link(login.person)
		var uid: String = login.uid if login.kind == "vr" else link.uid
		if accounts[uid].off:
			return _say(403, {"message": SWITCHED_OFF})
		if entry.says != "" and entry.says != uid:
			return _say(409, {"message": "Somebody else is signed in now.", "changed_person": true})
		match entry.path:
			"/api/id":
				if odd_id != null:
					return _say(200, odd_id)
				var me := {"uid": uid, "name": uid.capitalize(), "role": "Guest" if accounts[uid].get("guest", false) else "User", "uid_taken": link.get("uid_taken", false)}
				if tells_joined:
					me.joined_uids = joined.keys().filter(func(old) -> bool: return joined[old] == uid)
				return _say(200, me)
		if accounts[uid].get("guest", false):
			return _say(403, {"message": "This type of account is not allowed to do that."})
		match entry.path:
			"/api/vr/assignments":
				return _say(200, {"server_time": _time(_seconds), "assignments": []})
			"/api/vr/profile":
				return _profile(entry, uid)
			"/api/sessions/start":
				var id := "session-%d" % (sessions.size() + 1)
				sessions[id] = {"uid": uid, "module": entry.body.module, "mark": 0, "score": 0, "done": false}
				return _say(201, {"session_id": id, "learner_id": uid})
			"/api/sessions/complete":
				return _complete(entry.body, uid)
		return _say(404, {"message": "Not Found"})

	func _complete(body: Dictionary, uid: String) -> Dictionary:
		var id := str(body.get("session_id", "session-%d" % (sessions.size() + 1)))
		if not body.has("session_id"):
			sessions[id] = {"uid": uid, "module": body.module, "done": false}
		elif not sessions.has(id) or sessions[id].uid != uid:
			return _say(404, {"message": "No training session with that session_id for this account"})
		if not sessions[id].done:
			sessions[id].merge({"done": true, "mark": int(body.duration_s), "score": int(body.score)}, true)
		return _say(200, {"session_id": id, "learner_id": uid, "status": "completed"})

	func _profile(entry: Dictionary, uid: String) -> Dictionary:
		var kept: Dictionary = accounts[uid]
		if entry.method == HTTPClient.METHOD_GET:
			return _say(200, _read(uid)) if kept.save != "" else _say(404, {"message": "No saved game for this account yet"})
		if kept.save != "" and entry.body.has("updated_at") and _time(kept.saved_at) > str(entry.body.updated_at):
			return _say(409, _read(uid))
		_seconds += 1
		kept.merge({"save": JSON.stringify(entry.body.data), "version": int(entry.body.schema_version), "saved_at": _seconds}, true)
		return _say(200, _read(uid))

	func _read(uid: String) -> Dictionary:
		var kept: Dictionary = accounts[uid]
		return {"learner_id": uid, "schema_version": kept.version, "data": JSON.parse_string(kept.save), "updated_at": _time(kept.saved_at)}

	func _time(seconds: int) -> String:
		return Time.get_datetime_string_from_unix_time(1766500000 + seconds) + "Z"

	func _key(person: String) -> String:
		return "%d:%s" % [people[person].id, people[person].uid]

	## This person's account here, made on their first visit. One that has their user
	## ID already is never given to them.
	func _link(person: String) -> Dictionary:
		var key := _key(person)
		if not links.has(key):
			var wanted: String = people[person].uid
			var uid := wanted
			var n := 1
			while accounts.has(uid) or joined.has(uid):
				uid = "%s-ocs%s" % [wanted, "" if n == 1 else str(n)]
				n += 1
			add_account(uid, person)
			links[key] = {"uid": uid, "uid_taken": uid != wanted}
		return links[key]

	func add_account(uid: String, person: String) -> void:
		accounts[uid] = {"person": person, "off": false, "save": "", "version": 2, "saved_at": 0}

	## A login from before OCS accounts, for an account made for OCS VR alone.
	func old_login(uid: String) -> String:
		return _token(accounts[uid].person, "vr", uid)

	## Staff join an account into another one, or give an OCS person an account they
	## had before they ever came. The scores go along, and the saves are merged, with
	## a new time, as vr-backend does it: a reset on one takes nothing of the other.
	func join(person: String, into: String) -> void:
		var old: String = links.get(_key(person), {}).get("uid", "")
		links[_key(person)] = {"uid": into, "uid_taken": false}
		for token in tokens:
			if tokens[token].uid == into:
				tokens[token].ended = true
		if old == "":
			return
		if accounts[old].save != "" and accounts[into].save != "":
			var kept: Dictionary = SaveServiceScript.read(save_of(into))
			var other: Dictionary = SaveServiceScript.read(save_of(old))
			other.reset_at = kept.reset_at
			var merged: Dictionary = CloudSync.merge(kept, other, other.updated_at > kept.updated_at)
			merged.updated_at = SaveServiceScript.stamp(maxs(kept.updated_at, other.updated_at))
			_seconds += 1
			accounts[into].merge({"save": JSON.stringify(merged), "saved_at": _seconds}, true)
		elif accounts[old].save != "":
			for field in ["save", "version", "saved_at"]:
				accounts[into][field] = accounts[old][field]
		for id in sessions:
			if sessions[id].uid == old:
				sessions[id].uid = into
		for uid in joined:
			if joined[uid] == old:
				joined[uid] = into
		joined[old] = into
		accounts.erase(old)

	static func maxs(a: String, b: String) -> String:
		return a if a > b else b

	func end_logins(person: String) -> void:
		for token in tokens:
			if tokens[token].person == person:
				tokens[token].ended = true

	func hold(path: String, person := "") -> void:
		held.append({"path": path, "person": person})

	func asked(path: String) -> int:
		return log.filter(func(r) -> bool: return r.path == path).size()

	## The requests since from_here(). The whole log stays for the check after the test.
	func from_here() -> void:
		_from = log.size()

	func recent() -> Array:
		return log.slice(_from)

	func is_waiting(path: String) -> bool:
		return log.any(func(r) -> bool: return r.path == path and not r.answered)

	## The marks of an account's finished sessions, or of its save.
	func scores(uid: String) -> Array:
		var out := []
		for id in sessions:
			if sessions[id].uid == uid and sessions[id].done:
				out.append(sessions[id].mark)
		out.sort()
		return out

	func save_of(uid: String) -> Dictionary:
		return JSON.parse_string(accounts[uid].save) if accounts.has(uid) and accounts[uid].save != "" else {}


# ---------------------------------------------------------------- the suite

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	manager = root.get_node("TrainingManager")
	manager.use_registry(ModuleRegistry.load_from())
	manager.auto_advance = false
	manager.scene_opener = func(_path: String) -> void: pass
	for module in manager.registry.modules:
		missions += module.mission_ids.filter(func(id) -> bool: return not manager.registry.mission(id).get("practice", false))
	for test in _tests():
		print("\n%s" % test.get_method())
		await _reset()
		await test.call()
		await _check_the_log(test.get_method())
	await _reset()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func _tests() -> Array:
	return [_test_why_a_sign_in_fails, _test_no_two_reasons_read_the_same,
		_test_trouble_as_the_game_starts, _test_trouble_in_a_mission, _test_an_account_that_is_switched_off, _test_a_guest_account,
		_test_a_login_that_ends_in_a_mission, _test_a_login_that_ended_while_the_game_was_closed,
		_test_an_old_account_file, _test_an_old_account_that_staff_joined, _test_an_old_account_that_nobody_joined, _test_the_older_uid_is_remembered,
		_test_somebody_else_signs_in, _test_somebody_else_while_a_score_is_on_its_way,
		_test_joined_accounts_bring_only_their_own, _test_a_move_cut_short, _test_a_move_cut_short_and_no_answer_after,
		_test_a_moved_score_whose_answer_was_lost, _test_the_newer_saves_settings_win, _test_settings_not_sent_before_a_join, _test_a_reset_of_one_account_spares_the_other,
		_test_a_full_device_loses_nothing, _test_a_device_that_fills_up_in_the_move, _test_odd_joined_uids,
		_test_a_login_linked_to_another_account, _test_staff_join_them_in_a_mission, _test_two_names_that_differ_in_capitals, _test_a_login_file_that_is_open,
		_test_capitals_and_a_save_cut_short, _test_a_joined_list_that_is_open, _test_linked_in_a_mission,
		_test_the_servers_uid_is_used, _test_an_answer_without_a_uid, _test_a_uid_that_changed,
		_test_is_trusted, _test_nothing_goes_to_an_open_address,
		_test_sign_out_at_each_step, _test_two_presses, _test_a_slow_answer_for_somebody_before,
		_test_a_slow_no_about_the_old_login, _test_files_from_before_the_word_lesson,
		_test_the_levels_of_the_systems_lesson, _test_what_a_level_sends, _test_an_ocs_that_takes_no_results_yet, _test_a_level_and_no_internet,
		_test_a_level_sent_twice, _test_a_level_and_somebody_else, _test_a_level_left_early, _test_what_ocs_says_no_to, _test_a_level_on_an_older_login, _test_a_lesson_result_goes_again_by_itself, _test_answers_and_lists_that_make_no_sense,
		_test_one_server_down_does_not_stop_the_other, _test_a_full_list_costs_only_its_own]


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	# This run's own log is on the device too.
	for secret in server.tokens.keys() + server.people.values().map(func(p) -> String: return p.password):
		why = why.replace(secret, "(secret)")
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


func _same(label: String, got, want) -> void:
	check(label, got == want, "got %s, not %s" % [got, want])


## A core script. A copy that's broken on purpose can take its place.
func _core(path: String) -> GDScript:
	return load(path)


func _reset() -> void:
	server = Servers.new()
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("test_acct_"):
			DirAccess.remove_absolute("user://" + f)
	for d in DirAccess.get_directories_at("user://"):
		if d.begins_with("test_acct_"):
			DirAccess.remove_absolute("user://" + d)
	mark = 0
	earned.clear()
	level_of.clear()
	playing = ""
	retry_s = 30.0
	await _start_game()


## The game starts (again): new autoloads with nothing in memory, on the same files.
func _start_game() -> void:
	manager.leave()
	reports.clear()
	for name in ["OcsAccount", "SaveService", "ScoreReporter"]:
		var old := root.get_node_or_null(name)
		if old:
			root.remove_child(old)
			old.free()
	reporter = _core("res://scripts/net/score_reporter.gd").new()
	reporter.name = "ScoreReporter"
	reporter.queue_path_format = SCORES
	reporter.retry_wait_s = 0.0
	reporter.slow_after_s = 1000.0
	reporter.report_finished.connect(func(ok, message, _id) -> void: reports.append([ok, message]))
	root.add_child(reporter)
	saves = _core("res://scripts/save/save_service.gd").new()
	saves.name = "SaveService"
	saves.backend = LocalSaveBackend.new(GUEST)
	saves.load_profile()
	root.add_child(saves)
	saves.cloud.guest_path = GUEST
	saves.cloud.save_path_format = SAVE
	saves.cloud.sync_path_format = SYNC
	saves.cloud.retry_first_s = retry_s
	account = _core("res://scripts/net/ocs_account.gd").new()
	account.name = "OcsAccount"
	# Nobody's until it talks to the fake: then it looks at the kept login, as it would at once.
	account.account_path = "user://test_acct_nobody.cfg"
	root.add_child(account)
	account.assignments.list_path_format = "user://test_acct_assigned_%s.json"
	account.api.transport = server.answer
	account.api.base_url = Servers.VR
	account.api.ocs_url = Servers.OCS
	account.account_path = ACCOUNT
	account.restore()
	await _quiet()


func _until(done: Callable, seconds := 3.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call() and Time.get_ticks_msec() < end:
		await process_frame
	return done.call()


## Waits until nothing is on its way any more, but for `still` answers that are held.
func _quiet(still := 0) -> void:
	var calm := [0]
	var ok: bool = await _until(func() -> bool:
		calm[0] = calm[0] + 1 if server.open <= still else 0
		return calm[0] > 6)
	if not ok:
		check("the game stops asking", false, server.log.slice(-6).map(func(r) -> String: return r.path))


func _sign_in(person: String) -> String:
	var said: String = await account.sign_in(server.people[person].uid, server.people[person].password)
	if account.is_signed_in():
		playing = person
	await _quiet()
	return said


func _sign_out() -> void:
	account.sign_out()
	playing = ""


func _begin() -> void:
	mark += 1
	manager.now_ms = func() -> int: return 0
	manager.begin(missions[mark % missions.size()])
	manager.note_grab()


## The mission ends, for whoever is playing by now.
func _finish() -> int:
	var seconds := mark
	manager.now_ms = func() -> int: return seconds * 1000
	earned[mark] = playing
	level_of[mark] = manager.mission.full_id
	manager.complete()
	return mark


## A whole mission. Returns its mark.
func _play() -> int:
	reports.clear()
	_begin()
	await _quiet()
	_finish()
	await _quiet()
	return mark


## What the panel said last.
func _said() -> String:
	return reports[-1][1] if not reports.is_empty() else ""


func _json(path: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return data if data is Dictionary else {}


static func _marks_of(save: Dictionary) -> Array:
	var out := []
	for results in [save.get("free_play", {})] + save.get("story", {}).values().map(func(c) -> Dictionary: return c.results):
		for id in results:
			out.append(int(results[id].best_time_s))
	out.sort()
	return out


static func _marks_waiting(list: Dictionary) -> Array:
	return list.get("results", []).filter(func(i) -> bool: return i.result.has("module")).map(func(i) -> int: return int(i.result.duration_s))


## The marks of the results that wait for OCS, for the levels of a lesson, by uid.
func _waiting_for_lessons() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("test_acct_scores_") and f.ends_with(".json"):
			var list := _json("user://" + f)
			var marks: Array = list.get("results", []).filter(func(i) -> bool: return i.result.has("lesson_id")).map(func(i) -> int: return int(i.result.duration_s))
			if not marks.is_empty():
				out[list.learner] = marks
	return out


## What is on the device: who is signed in, and the marks of the scores still to send
## and of the saves, by uid.
func _device() -> Dictionary:
	for leak in _secrets_in("user://"):
		if leak not in server.leaks:
			server.leaks.append(leak)
	var out := {"login": "", "scores": {}, "saves": {}}
	var file := ConfigFile.new()
	if file.load(ACCOUNT) == OK:
		out.login = "%s %s%s" % [file.get_value("account", "uid"), file.get_value("account", "kind", "vr"), "" if file.get_value("account", "token") != "" else " ran out"]
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("test_acct_scores_") and f.ends_with(".json"):
			var list := _json("user://" + f)
			if list.is_empty():
				continue  # one that couldn't be taken away, emptied
			if not _marks_waiting(list).is_empty():
				out.scores[list.learner] = _marks_waiting(list)
		if f.begins_with("test_acct_save_") and f.ends_with(".json"):
			var save := _json("user://" + f)
			out.saves[save.learner_uid] = _marks_of(save)
	return out


## This file can't be written, as on a full device (a folder is in the way).
func _no_room_for(path: String, full := true) -> void:
	if full:
		DirAccess.make_dir_absolute(path + ".tmp")
	else:
		DirAccess.remove_absolute(path + ".tmp")


## Starts the game with a login kept from before OCS accounts: no kind, no OCS user ID.
func _start_with_old_account(uid: String) -> void:
	var file := ConfigFile.new()
	file.set_value("account", "uid", uid)
	file.set_value("account", "name", uid.capitalize())
	file.set_value("account", "token", server.old_login(uid))
	file.save(ACCOUNT)
	playing = server.accounts[uid].person
	await _start_game()


# ---------------------------------------------------------------- after every test

## A password goes only to OCS, a login only to vr-backend in its own way, nothing of
## a learner's goes on somebody else's login, no result counts twice or is gone, and
## no file has a secret in it but the account's own login.
func _check_the_log(test: String) -> void:
	if server.log_is_checked:
		return  # a test of many rounds has done its last one itself
	server.log_is_checked = true
	server.held.clear()
	await _quiet()
	var wrong := []
	var passwords: Array = server.people.values().map(func(p) -> String: return p.password)
	for r in server.log:
		var at := "%s%s" % [r.server, r.path]
		if at != "ocs/api/authenticate" and passwords.any(func(p) -> bool: return (r.url + "\n".join(r.headers) + r.raw).contains(p)):
			wrong.append("a password went to " + at)
		if server.tokens.keys().any(func(t) -> bool: return (r.url + r.raw).contains(t) or (r.server != "vr" and not at.begins_with("ocs/api/activities/") and "\n".join(r.headers).contains(t))):
			wrong.append("a login went to " + at)
		if r.server == "nobody":
			wrong.append("something went to " + r.url)
		if r.server == "ocs" and r.token != "" and server.tokens[r.token].kind != "ocs":
			wrong.append("a login of OCS VR's went to " + at)
		if r.server == "vr" and r.token != "" and r.scheme != ("OCS" if server.tokens[r.token].kind == "ocs" else "Bearer"):
			wrong.append("%s for an %s login" % [r.scheme, server.tokens[r.token].kind])
		if r.scheme == "OCS" and (r.says == "") != (r.path == "/api/id"):
			wrong.append("%s says it's %s's" % [r.path, r.says if r.says != "" else "nobody"])
		wrong += _not_theirs(r)
	var counted := []
	for id in server.sessions:
		if server.sessions[id].done:
			var m: int = server.sessions[id].mark
			if m in counted:
				wrong.append("result %d counted twice" % m)
			counted.append(m)
			if server.accounts[server.sessions[id].uid].person != earned.get(m):
				wrong.append("result %d of %s's is %s's" % [m, earned.get(m), server.sessions[id].uid])
	var waiting := []
	for marks in _device().scores.values():
		waiting += marks
	for m in earned:
		if earned[m] != "" and m not in counted and m not in waiting:
			wrong.append("result %d is gone" % m)
	# The same for the levels of a lesson, on OCS.
	var lessons := []
	for t in server.tries.values():
		if not t.result.is_empty():
			var m := int(t.result.duration_s)
			if m in lessons:
				wrong.append("result %d counted twice for its lesson" % m)
			lessons.append(m)
			if earned.get(m) != t.person:
				wrong.append("result %d of %s's is %s's on OCS" % [m, earned.get(m), t.person])
	for marks in _waiting_for_lessons().values():
		lessons += marks
	for m in level_of:
		if earned.get(m, "") != "" and manager.registry.mission(level_of[m]).has("lesson_id") and m not in lessons:
			wrong.append("result %d is gone for its lesson" % m)
	wrong += server.leaks
	check("%s: nothing went astray" % test, wrong.is_empty(), wrong)


## What a request says that isn't the business of whoever's login it's on.
func _not_theirs(r: Dictionary) -> Array:
	var out := []
	if r.person == "" or r.server != "vr" or not r.body is Dictionary:
		return out
	if r.body.has("duration_s") and earned.get(int(r.body.duration_s)) != r.person:
		out.append("result %d of %s's was sent as %s" % [int(r.body.duration_s), earned.get(int(r.body.duration_s)), r.person])
	if r.body.has("session_id") and r.code == 404:
		out.append("%s's login was used for a session that isn't theirs" % r.person)
	if r.body.get("data") is Dictionary:
		for m in _marks_of(r.body.data):
			if earned.get(m) not in ["", r.person]:
				out.append("a save with result %d of %s's was sent as %s" % [m, earned.get(m), r.person])
		var whose = r.body.data.learner_uid
		if not server.accounts.has(server.joined.get(whose, whose)) or server.accounts[server.joined.get(whose, whose)].person != r.person:
			out.append("the save of %s was sent as %s" % [whose, r.person])
	return out


func _secrets_in(folder: String) -> Array:
	var out := []
	for d in DirAccess.get_directories_at(folder):
		out += _secrets_in(folder.path_join(d))
	for f in DirAccess.get_files_at(folder):
		var path := folder.path_join(f)
		var text := FileAccess.get_file_as_bytes(path).get_string_from_ascii()
		for secret in server.people.values().map(func(p) -> String: return p.password) + (server.tokens.keys() if path != ACCOUNT else []):
			if text.contains(secret):
				out.append("a password or login is in " + path)
	return out


# ---------------------------------------------------------------- 1. a sign-in that fails

const WRONG_PASSWORD := "Wrong user ID or password. Use the ones you use on the OCS website."
## What goes wrong, what the player reads, and what they should do about it.
const REASONS := [
	["a wrong password", {}, WRONG_PASSWORD, "type it again"],
	["no internet", {"ocs": "offline", "vr": "offline"}, "There's no internet connection. Check the Wi-Fi.", "Wi-Fi"],
	["OCS doesn't answer", {"ocs": "down"}, "OCS isn't answering. Check the Wi-Fi, or try again in a few minutes.", "wait for OCS or Wi-Fi"],
	["OCS answers 502 with a web page", {"ocs": "502"}, "OCS had a problem. Try again in a few minutes.", "wait for OCS"],
	["OCS answers 500", {"ocs": "500"}, "OCS had a problem. Try again in a few minutes.", "wait for OCS"],
	["vr-backend doesn't answer", {"vr": "down"}, "Your password is right. The OCS VR server isn't answering. Check the Wi-Fi, or try again in a few minutes.", "wait for OCS VR or Wi-Fi"],
	["vr-backend answers 502", {"vr": "502"}, "Your password is right. The OCS VR server had a problem. Try again in a few minutes.", "wait for OCS VR"],
	["vr-backend can't ask OCS (503)", {"vr": "503"}, "Your password is right. " + NOT_CHECKED, "wait a minute"],
	["OCS says no (403)", {"refused": EXPIRED}, EXPIRED + " Ask your teacher. You can still play locally.", "ask about the OCS account"],
	["vr-backend says no (403)", {"off": true}, SWITCHED_OFF + " You can still play locally.", "ask a teacher"],
	["a web page answers, as school Wi-Fi does", {"ocs": "page", "vr": "page"}, "This Wi-Fi may need you to sign in to it first. A web page answered, not the server.", "sign in to the Wi-Fi"],
	["a web page answers only for vr-backend", {"vr": "page"}, "Your password is right. This Wi-Fi may need you to sign in to it first. A web page answered, not the server.", "sign in to the Wi-Fi, vr"],
]


func _test_why_a_sign_in_fails() -> void:
	var before := await _play()
	for reason in REASONS:
		var trouble: Dictionary = reason[1]
		server.from_here()
		server.people.ana.refused = trouble.get("refused", "")
		if trouble.has("off"):
			server.add_account("ana", "ana")
			server.links["7:ana"] = {"uid": "ana", "uid_taken": false}
			server.accounts.ana.off = true
		server.trouble = trouble.duplicate()
		var said: String = await account.sign_in("ana", "secret-pass-an" if reason[0] == "a wrong password" else "secret-pass-ana")
		await _quiet()
		_same("%s: %s" % [reason[0], reason[2]], said, reason[2])
		check("%s: nobody is signed in, and nothing is kept" % reason[0], not account.is_signed_in() and not account.signing_in and account.uid == "" and _device() == NO_DEVICE, _device())
		check("%s: what was played without an account is still there" % reason[0], _marks_of(saves.profile) == [before] and _marks_of(_json(GUEST)) == [before], _marks_of(saves.profile))
		if trouble.has("ocs") or trouble.has("refused") or reason[0] == "a wrong password":
			check("%s: vr-backend isn't asked" % reason[0], server.recent().all(func(r) -> bool: return r.server == "ocs"), server.recent().size())
	server.trouble = {}
	server.people.ana.refused = ""
	server.accounts.ana.off = false
	_same("once it's all right again, the same words sign her in", await _sign_in("ana"), "")
	_same("and what was played is hers", _device(), {"login": "ana ocs", "scores": {}, "saves": {"ana": [before]}})


func _test_no_two_reasons_read_the_same() -> void:
	var seen := {}
	for reason in REASONS:
		if seen.has(reason[2]):
			check("%s reads as %s does, and there's the same to do" % [reason[0], seen[reason[2]][0]], reason[3] == seen[reason[2]][1])
		seen[reason[2]] = [reason[0], reason[3]]
	_same("every other reason has words of its own", seen.size(), REASONS.size() - 1)
	var odd := seen.keys().filter(func(words) -> bool:
		return RegEx.create_from_string("\\b[1-5]\\d\\d\\b|HTTP|vr-backend|Flask|\u2014").search(words) != null)
	check("no number, no code and no long dash in them", odd.is_empty(), odd)
	for typed in [["", "secret-pass-ana"], ["  ", "secret-pass-ana"], ["ana", ""]]:
		_same("something left out: it says what to type", await account.sign_in(typed[0], typed[1]), "Type your OCS user ID and password.")
	check("and nobody is asked", server.log.is_empty())


## The server can't tell whose login it is, or doesn't answer. Nobody is signed out.
func _test_trouble_as_the_game_starts() -> void:
	for kind in ["503", "down", "offline", "502", "500", "page"]:
		await _reset()
		await _sign_in("ana")
		var first := await _play()
		retry_s = 0.05
		server.trouble.vr = kind
		await _start_game()
		check("%s as the game starts: ana is still signed in" % kind, account.is_signed_in() and account.uid == "ana" and account.ocs_uid == "ana" and account.display_name == "Ana")
		_same("%s: she reads that the game is saved here" % kind, saves.cloud.status, "Saved on this device; can't reach your OCS account right now.")
		_same("%s: nothing is erased" % kind, _device(), {"login": "ana ocs", "scores": {}, "saves": {"ana": [first]}})
		var second := await _play()
		_same("%s: the next score waits" % kind, _device(), {"login": "ana ocs", "scores": {"ana": [second]}, "saves": {"ana": [first, second]}})
		server.trouble = {}
		check("%s: once it's over, the score goes by itself" % kind, await _until(func() -> bool: return server.scores("ana") == [first, second]), server.scores("ana"))
		await _quiet()
		check("%s: and so does the save" % kind, _marks_of(server.save_of("ana")) == [first, second] and saves.cloud.status == SAVED, saves.cloud.status)
		_same("%s: nothing waits any more" % kind, _device(), {"login": "ana ocs", "scores": {}, "saves": {"ana": [first, second]}})
		await _check_the_log(kind)


func _test_trouble_in_a_mission() -> void:
	var words := {"503": NOT_CHECKED, "down": "The OCS VR server isn't answering. Check the Wi-Fi, or try again in a few minutes.",
		"offline": "There's no internet connection. Check the Wi-Fi.", "502": "The OCS VR server had a problem. Try again in a few minutes.",
		"500": "The OCS VR server had a problem. Try again in a few minutes.",
		"page": "This Wi-Fi may need you to sign in to it first. A web page answered, not the server."}
	for kind in words:
		await _reset()
		retry_s = 0.05
		await _start_game()
		await _sign_in("ana")
		_begin()
		await _quiet()
		server.trouble.vr = kind
		_finish()
		await _until(func() -> bool: return not reports.is_empty())
		_same("%s in a mission: the panel says the score is kept" % kind, reports, [[false, "Score kept on this device. It will be sent later. " + words[kind]]])
		check("%s: she is still signed in" % kind, account.is_signed_in() and not account.ran_out())
		_same("%s: the score and the save are on the device" % kind, _device(), {"login": "ana ocs", "scores": {"ana": [mark]}, "saves": {"ana": [mark]}})
		server.trouble = {}
		check("%s: the score goes later by itself" % kind, await _until(func() -> bool: return server.scores("ana") == [mark]), server.scores("ana"))
		await _quiet()
		_same("%s: and is off the list" % kind, _device().scores, {})
		await _check_the_log(kind)


## Staff switched the account off while she was signed in: the server's reason, and
## nothing is erased.
func _test_an_account_that_is_switched_off() -> void:
	await _sign_in("ana")
	server.accounts.ana.off = true
	var first := await _play()
	_same("switched off: the panel says why", _said(), "Score kept on this device. " + SWITCHED_OFF)
	_same("and the account's page too", saves.cloud.status, "Saved on this device, not online. " + SWITCHED_OFF)
	await _start_game()
	check("the next start doesn't sign her out", account.is_signed_in() and account.uid == "ana")
	_same("and still says why", saves.cloud.status, "Saved on this device, not online. " + SWITCHED_OFF)
	_same("nothing is erased", _device(), {"login": "ana ocs", "scores": {"ana": [first]}, "saves": {"ana": [first]}})
	server.accounts.ana.off = false
	await _start_game()
	_same("switched on again: the score goes", server.scores("ana"), [first])
	_same("and the save", _marks_of(server.save_of("ana")), [first])


## A guest signs in and plays, and reads what a guest account can't do.
func _test_a_guest_account() -> void:
	server.add_account("ana", "ana")
	server.accounts.ana.guest = true
	server.links["7:ana"] = {"uid": "ana", "uid_taken": false}
	_same("a guest signs in", await _sign_in("ana"), "")
	_same("the account's page says what isn't saved", saves.cloud.status, "Saved on this device, not online. Guest accounts can't save online.")
	var result := await _play()
	_same("so does the panel", _said(), "Score kept on this device. Guest accounts can't save online.")
	_same("and it's kept", _device(), {"login": "ana ocs", "scores": {"ana": [result]}, "saves": {"ana": [result]}})


# ---------------------------------------------------------------- 2. a login that ends

func _test_a_login_that_ends_in_a_mission() -> void:
	for when in ["before the start", "in the mission"]:
		await _reset()
		await _sign_in("ana")
		if when == "before the start":
			server.end_logins("ana")
		_begin()
		await _quiet()
		server.end_logins("ana")
		_same("%s: the mission goes on" % when, manager.state, manager.State.ACTIVE)
		_finish()
		await _quiet()
		_same("%s: the panel says to sign in again" % when, reports, [[false, KEPT_RAN_OUT]])
		_same("%s: so does the account's page" % when, saves.cloud.status, RAN_OUT)
		check("%s: the game knows who to ask" % when, account.ran_out() and account.can_sign_in_again() == "ana" and not account.needs_ocs_account())
		_same("%s: the score waits under her" % when, _device(), {"login": "ana ocs ran out", "scores": {"ana": [mark]}, "saves": {"ana": [mark]}})
		_same("%s: signing in again" % when, await _sign_in("ana"), "")
		_same("%s: it's sent once" % when, server.scores("ana"), [mark])
		check("%s: in one try" % when, server.log.filter(func(r) -> bool: return r.path == "/api/sessions/complete" and r.code == 200).size() == 1)
		await _start_game()
		_same("%s: and never again" % when, _device(), {"login": "ana ocs", "scores": {}, "saves": {"ana": [mark]}})
		await _check_the_log(when)


func _test_a_login_that_ended_while_the_game_was_closed() -> void:
	await _sign_in("ana")
	var first := await _play()
	server.end_logins("ana")
	await _start_game()
	check("the next start knows whose it was", account.ran_out() and account.can_sign_in_again() == "ana")
	_same("and says so", saves.cloud.status, RAN_OUT)
	var second := await _play()
	_same("what she plays waits under her", _device(), {"login": "ana ocs ran out", "scores": {"ana": [second]}, "saves": {"ana": [first, second]}})
	await _start_game()
	check("also after another start", account.ran_out() and _device().scores == {"ana": [second]}, _device())
	_same("signing in again", await _sign_in("ana"), "")
	_same("sends it", server.scores("ana"), [first, second])


# ---------------------------------------------------------------- 3. accounts from before

func _test_an_old_account_file() -> void:
	server.add_account("ana", "ana")
	server.trouble.ocs = "down"
	await _start_with_old_account("ana")
	check("a file with no kind stays signed in", account.is_signed_in() and account.uid == "ana" and account.ocs_uid == "")
	var first := await _play()
	_same("its score goes up", server.scores("ana"), [first])
	check("everything goes as Bearer, and OCS isn't asked", server.log.size() > 3 and server.log.all(func(r) -> bool: return r.scheme == "Bearer"), server.log.map(func(r) -> String: return r.scheme + r.path))
	await _start_game()
	_same("also after the next start", _device(), {"login": "ana vr", "scores": {}, "saves": {"ana": [first]}})
	check("and it's still an old one", account.is_signed_in() and server.log[-1].scheme == "Bearer")


## The old login is refused, with one score waiting. Returns [the mark on the server, the one waiting].
func _refused_old_account() -> Array:
	server.add_account("ana", "ana")
	await _start_with_old_account("ana")
	var first := await _play()
	server.end_logins("ana")
	var files := _files_of("ana")
	var second := await _play()
	_same("refused: the panel asks for the OCS account", _said(), "Score kept on this device. OCS VR now uses your normal OCS account. Sign in with that one.")
	_same("refused: so does the account's page", saves.cloud.status, NEEDS_OCS)
	check("refused: it's her OCS account that is asked for", account.ran_out() and account.needs_ocs_account() and account.can_sign_in_again() == "ana")
	_same("refused: the save and the score are still here", _device(), {"login": "ana vr ran out", "scores": {"ana": [second]}, "saves": {"ana": [first, second]}})
	check("refused: with every file of hers", files.size() >= 3 and files.all(func(f) -> bool: return f in _files_of("ana")), [files, _files_of("ana")])
	return [first, second]


func _files_of(uid: String) -> Array:
	return Array(DirAccess.get_files_at("user://")).filter(func(f) -> bool: return f.begins_with("test_acct_") and f.get_basename().ends_with("_" + uid))


func _test_an_old_account_that_staff_joined() -> void:
	var marks := await _refused_old_account()
	server.join("ana", "ana")
	_same("joined by staff: the OCS account signs in", await _sign_in("ana"), "")
	check("to the same account, that isn't taken", account.uid == "ana" and not account.uid_taken and not account.needs_ocs_account())
	_same("so no older game waits here", account.older_uid, "")
	_same("the old waiting score goes up", server.scores("ana"), marks)
	_same("and the old save", _marks_of(server.save_of("ana")), marks)
	_same("on the device it's an OCS login now", _device(), {"login": "ana ocs", "scores": {}, "saves": {"ana": marks}})


func _test_an_old_account_that_nobody_joined() -> void:
	var marks := await _refused_old_account()
	var old := {}
	for f in _files_of("ana"):
		old[f] = FileAccess.get_file_as_string("user://" + f)
	_same("not joined: the OCS account signs in", await _sign_in("ana"), "")
	check("to an account of its own, and says the name was taken", account.uid == "ana-ocs" and account.uid_taken and account.shown_uid() == "ana")
	_same("and knows whose older game is still here", account.older_uid, "ana")
	var third := await _play()
	_same("a new score is the new account's", server.scores("ana-ocs"), [third])
	_same("and the panel uses the name she knows", _said(), "Score saved to ana's progress.")
	_same("nothing of the old one is sent", [server.scores("ana"), _marks_of(server.save_of("ana-ocs"))], [[marks[0]], [third]])
	check("the old files are untouched", old.keys().all(func(f) -> bool: return FileAccess.get_file_as_string("user://" + f) == old[f]))
	server.join("ana", "ana")
	await _start_game()
	check("staff join the two: the next start is on the old account", account.is_signed_in() and account.uid == "ana" and not account.uid_taken and account.joined_uids == ["ana-ocs"], [account.uid, account.joined_uids])
	_same("which is no older one now", account.older_uid, "")
	_same("the old score goes, once", server.scores("ana"), marks + [third])
	_same("every result is in the account's save", _marks_of(server.save_of("ana")), marks + [third])
	_same("and there's one of everything here", _device(), {"login": "ana ocs", "scores": {}, "saves": {"ana": marks + [third]}})


## The page can say that the older game is still on this device, until it's hers.
func _test_the_older_uid_is_remembered() -> void:
	_same("nobody: none", account.older_uid, "")
	await _refused_old_account()
	_same("ran out: it's still her own, not an older one", account.older_uid, "")
	account.play_locally()
	playing = ""
	await _quiet()
	await _sign_in("ana")
	_same("signed in with OCS after playing locally: kept", [account.uid, account.older_uid], ["ana-ocs", "ana"])
	await _start_game()
	_same("after a restart too", [account.uid, account.older_uid], ["ana-ocs", "ana"])
	server.trouble.vr = "503"
	await _start_game()
	_same("and one with no server", account.older_uid, "ana")
	server.trouble = {}
	server.end_logins("ana")
	await _start_game()
	_same("and once the OCS login has run out", [account.ran_out(), account.older_uid], [true, "ana"])
	await _sign_in("ana")
	_same("signed in again on that same account: its older game is still here", [account.uid, account.older_uid, _device().scores.has("ana")], ["ana-ocs", "ana", true])
	_sign_out()
	_same("signed out: none", account.older_uid, "")
	await _sign_in("bob")
	_same("nor for bob after that", account.older_uid, "")


# ---------------------------------------------------------------- 4. somebody else

func _test_somebody_else_signs_in() -> void:
	for other in ["bob", "other ana"]:
		for way in ["after a sign-out", "after the login ran out", "in a mission"]:
			var name := "%s %s" % [other, way]
			await _reset()
			await _sign_in("ana")
			var sent := await _play()
			server.trouble.vr = "down"
			var kept := await _play()
			if way == "in a mission":
				server.trouble = {"/api/sessions/complete": "down", "/api/vr/profile": "down"}
				_begin()
				await _quiet()
				_same("%s: ana's session has started" % name, server.sessions.size(), 2)
			server.trouble = {}
			if way == "after the login ran out":
				server.end_logins("ana")
				await saves.cloud.sync_now()
				await _quiet()
				check("%s: ana's ran out" % name, account.ran_out())
			else:
				_sign_out()
				await _quiet()
			_same("%s: signs in" % name, await _sign_in(other), "")
			var uid: String = account.uid
			_same("%s: on another VR account" % name, uid, "bob" if other == "bob" else "ana-ocs")
			check("%s: with an empty save" % name, _marks_of(saves.profile).is_empty(), _marks_of(saves.profile))
			var theirs: int
			if way == "in a mission":
				theirs = _finish()
				await _quiet()
			else:
				theirs = await _play()
			_same("%s: gets only their own score" % name, [server.scores(uid), _marks_of(server.save_of(uid))], [[theirs], [theirs]])
			_same("%s: ana's things wait here" % name, _device(), {"login": uid + " ocs", "scores": {"ana": [kept]}, "saves": {"ana": [sent, kept], uid: [theirs]}})
			_same("%s: and none went up" % name, server.scores("ana"), [sent])
			_sign_out()
			await _quiet()
			await _sign_in("ana")
			_same("%s: ana is back, and so is her game" % name, [account.uid, _marks_of(saves.profile)], ["ana", [sent, kept]])
			_same("%s: her score goes now" % name, [server.scores("ana"), server.scores(uid)], [[sent, kept], [theirs]])
			await _check_the_log(name)


func _test_somebody_else_while_a_score_is_on_its_way() -> void:
	for other in ["bob", "other ana"]:
		for path in ["/api/sessions/start", "/api/sessions/complete"]:
			for lost in [false, true]:
				var name := "%s, %s on its way%s" % [other, path.get_file(), ", answer lost" if lost else ""]
				await _reset()
				await _sign_in("ana")
				if path.ends_with("start"):
					server.trouble[path] = "down"
				_begin()
				await _quiet()
				server.trouble = {path: "lost"} if lost else {}
				server.hold(path, "ana")
				_finish()
				await _until(func() -> bool: return server.is_waiting(path))
				_sign_out()
				await account.sign_in(server.people[other].uid, server.people[other].password)
				playing = other
				await _quiet(1)
				var uid: String = account.uid
				_same("%s: ana's score is written down here" % name, _device().scores, {"ana": [mark]})
				server.held.clear()
				await _quiet()
				server.trouble = {}
				var theirs := mark
				check("%s: %s has nothing of it" % [name, uid], server.scores(uid).is_empty() and _marks_of(server.save_of(uid)).is_empty())
				var arrived: bool = path.ends_with("complete")
				_same("%s: the panel says what happened to it" % name, reports, [[true, "Score saved to ana's progress."]] if arrived and not lost
					else [[false, "Score kept on this device. ana signed out, so it will be sent when they sign in again."]])
				_same("%s: here it's hers or gone" % name, _device().scores, {} if arrived and not lost else {"ana": [theirs]})
				var own := await _play()
				_same("%s: %s's own score is saved" % [name, uid], server.scores(uid), [own])
				_sign_out()
				await _sign_in("ana")
				_same("%s: ana's is there once when she's back" % name, [server.scores("ana"), _device().scores], [[theirs], {}])
				await _check_the_log(name)


# ---------------------------------------------------------------- 5. accounts that staff joined

## Ana has an account from before ("ana") that nobody joined, so with OCS she's
## "ana-ocs". Returns [a mark on the server, one that waits on the device].
func _ana_ocs() -> Array:
	server.add_account("ana", "ana")
	await _sign_in("ana")
	var first := await _play()
	server.trouble.vr = "down"
	var second := await _play()
	server.trouble = {}
	return [first, second]


func _test_joined_accounts_bring_only_their_own() -> void:
	var marks := await _ana_ocs()
	_sign_out()
	server.trouble = {"/api/sessions/start": "down", "/api/vr/profile": "down"}
	await _sign_in("bob")
	var bobs := await _play()
	_sign_out()
	await _sign_in("other ana")
	var others := await _play()
	_sign_out()
	server.trouble = {}
	server.join("ana", "ana")
	server.tells_joined = false
	var rest := {"bob": [bobs], "ana-ocs2": [others]}
	await _sign_in("ana")
	_same("without the field nothing moves", _device(), {"login": "ana ocs", "scores": {"ana-ocs": [marks[1]]}.merged(rest), "saves": {"ana": [marks[0]], "ana-ocs": marks}.merged(rest)})
	server.tells_joined = true
	await _start_game()
	_same("with it, the scores and the save of exactly that uid do", _device(), {"login": "ana ocs", "scores": rest, "saves": {"ana": marks}.merged(rest)})
	_same("and go up", [server.scores("ana"), _marks_of(server.save_of("ana"))], [marks, marks])
	check("a copy of the moved save stays", _marks_of(_json(SAVE % "ana-ocs" + ".moved")) == marks)
	await _start_game()
	_same("the next start changes nothing", [server.scores("ana"), _device().saves.ana], [marks, marks])


## The game was closed after the score was written down for the new uid and before it
## was off the old one's list: it's on both.
func _cut_the_move_short() -> Array:
	var marks := await _ana_ocs()
	var before := FileAccess.get_file_as_string(SCORES % "ana-ocs")
	server.join("ana", "ana")
	server.trouble = {"/api/sessions/start": "down"}
	await _start_game()
	_same("the score moved", _device().scores, {"ana": [marks[1]]})
	var file := FileAccess.open(SCORES % "ana-ocs", FileAccess.WRITE)
	file.store_string(before)
	file.close()
	server.trouble = {}
	return marks


func _test_a_move_cut_short() -> void:
	var marks := await _cut_the_move_short()
	await _start_game()
	_same("the rest of the move is done, and the score counts once", server.scores("ana"), marks)
	_same("nothing is left behind", _device(), {"login": "ana ocs", "scores": {}, "saves": {"ana": marks}})
	await _start_game()
	_same("nor sent again", server.scores("ana"), marks)


## The same, but the server can't say who she is as the game starts, and a moment
## later it can take the score (and that answer may be lost too).
func _test_a_move_cut_short_and_no_answer_after() -> void:
	for lost in [false, true]:
		await _reset()
		var name := "its answer lost" if lost else "its answer came"
		var marks := await _cut_the_move_short()
		server.trouble["/api/id"] = "503"
		if lost:
			server.trouble["/api/sessions/complete"] = "lost"
		await _start_game()
		_same("the score goes, %s" % name, server.scores("ana"), marks)
		server.trouble = {}
		await _start_game()
		_same("the next start knows of the join, and it still counts once, %s" % name, server.scores("ana"), marks)
		await _check_the_log(name)


func _test_a_moved_score_whose_answer_was_lost() -> void:
	server.add_account("ana", "ana")
	await _sign_in("ana")
	_begin()
	await _quiet()
	server.trouble = {"/api/sessions/complete": "lost", "/api/vr/profile": "down"}
	_finish()
	await _quiet()
	_same("the server has it, but the game doesn't know", [server.scores("ana-ocs"), _device().scores], [[mark], {"ana-ocs": [mark]}])
	server.join("ana", "ana")
	await _start_game()
	_same("moved, and its answer is lost again", [server.scores("ana"), _device().scores], [[mark], {"ana": [mark]}])
	server.trouble = {}
	await _start_game()
	_same("sent again under the new uid, it's one score", [server.scores("ana"), _device().scores], [[mark], {}])


## Both have a save on this device. The one saved last has the settings, whichever it
## is, and the results of both are kept.
func _test_the_newer_saves_settings_win() -> void:
	for newer in ["ana-ocs", "ana"]:
		await _reset()
		server.add_account("ana", "ana")
		var marks := []
		for uid in ["ana", "ana-ocs"] if newer == "ana-ocs" else ["ana-ocs", "ana"]:
			_sign_out()
			if uid == "ana":
				await _start_with_old_account("ana")
			else:
				await _sign_in("ana")
			_same("%s newer: playing as %s" % [newer, uid], account.uid, uid)
			marks.append(await _play())
			saves.set_setting("comfort", "seated" if uid == newer else "standing")
			saves.set_setting("pointer_hand", "left" if uid == newer else "right")
			await _quiet()
		_sign_out()
		server.join("ana", "ana")
		await _sign_in("ana")
		_same("%s newer: its settings win" % newer, [saves.setting("comfort"), saves.setting("pointer_hand")], ["seated", "left"])
		_same("%s newer: on the server too" % newer, server.save_of("ana").settings.comfort, "seated")
		_same("%s newer: and no result is lost" % newer, [_device(), _marks_of(server.save_of("ana")), server.scores("ana")],
			[{"login": "ana ocs", "scores": {}, "saves": {"ana": marks}}, marks, marks])
		await _check_the_log(newer + " newer")


## A reset of one of the two accounts, on this device or another, takes away nothing
## that was played on the other (vr-backend's verify_ocs_join.py has the same).
func _test_a_reset_of_one_account_spares_the_other() -> void:
	for which in ["the old account", "the new account", "both"]:
		for sent in [true, false]:
			await _reset()
			var name := "a reset of %s, %s" % [which, "all sent before the join" if sent else "with a save still to send"]
			server.add_account("ana", "ana")
			await _start_with_old_account("ana")
			var of_old := await _play()
			_sign_out()
			# This device forgets that account: it was played on another one.
			for f in [SAVE % "ana", SAVE % "ana" + ".bak", SYNC % "ana"]:
				DirAccess.remove_absolute(f)
			await _sign_in("ana")
			var gone := []
			if which != "the old account":
				gone.append(await _play())
				saves.reset_free_play()
				await _quiet()
			if not sent:
				server.trouble["/api/vr/profile"] = "down"
			var of_new := await _play()
			server.trouble = {}
			if which != "the new account":
				var there := server.save_of("ana")
				there.reset_at = {"free_play": SaveServiceScript.stamp(saves.profile.updated_at), "story": SaveServiceScript.stamp(saves.profile.updated_at)}
				server.accounts.ana.save = JSON.stringify(there)
			server.join("ana", "ana")
			await _start_game()
			_same("%s: she's the joined one" % name, account.uid, "ana")
			_same("%s: what was played on each is in the save" % name, [_marks_of(saves.profile), _marks_of(server.save_of("ana"))], [[of_old, of_new], [of_old, of_new]])
			await _start_game()
			_same("%s: also at the next start" % name, _device().saves, {"ana": [of_old, of_new]})
			await _check_the_log(name)


## She changed a setting with no internet, and staff joined her accounts before it
## could go up. The device's save is the newer one, as it is without a join.
func _test_settings_not_sent_before_a_join() -> void:
	for joins in [false, true]:
		await _reset()
		var name := "accounts joined meanwhile" if joins else "no join"
		server.add_account("ana", "ana")
		await _sign_in("ana")
		var first := await _play()
		server.trouble.vr = "down"
		saves.set_setting("comfort", "seated")
		var second := await _play()
		server.trouble = {}
		if joins:
			server.join("ana", "ana")
		await _start_game()
		var uid: String = account.uid
		_same("%s: no result is lost" % name, [server.scores(uid), _marks_of(server.save_of(uid))], [[first, second], [first, second]])
		_same("%s: the setting she chose last stays chosen" % name, [saves.setting("comfort"), server.save_of(uid).settings.comfort], ["seated", "seated"])
		await _check_the_log(name)


func _test_a_full_device_loses_nothing() -> void:
	for full in [[SCORES % "ana"], [SAVE % "ana"], [SAVE % "ana-ocs" + ".moved"], [SCORES % "ana", SAVE % "ana", SAVE % "ana-ocs" + ".moved"]]:
		var name := "no room for %s" % ", ".join(full.map(func(f) -> String: return f.trim_prefix("user://test_acct_")))
		await _reset()
		var marks := await _ana_ocs()
		server.join("ana", "ana")
		for f in full:
			_no_room_for(f)
		await _start_game()
		check("%s: she is signed in" % name, account.is_signed_in() and account.uid == "ana")
		var here := _device()
		check("%s: the score waits where it was, or is sent" % name, server.scores("ana") == marks or here.scores == {"ana-ocs": [marks[1]]}, [server.scores("ana"), here.scores])
		check("%s: the save is where it was, or moved" % name, marks in here.saves.values(), here.saves)
		for f in full:
			_no_room_for(f, false)
		await _start_game()
		_same("%s: with room again it's all moved and sent" % name, [_device(), server.scores("ana"), _marks_of(server.save_of("ana"))],
			[{"login": "ana ocs", "scores": {}, "saves": {"ana": marks}}, marks, marks])
		await _check_the_log(name)


## Room for the new list and none for what's left of the old one: a score that has
## moved is still on both.
func _test_a_device_that_fills_up_in_the_move() -> void:
	var marks := await _ana_ocs()
	server.trouble = {"/api/sessions/start": "down"}
	marks.append(await _play())
	server.trouble = {}
	server.join("ana", "ana")
	_no_room_for(SCORES % "ana-ocs")
	await _start_game()
	await _play()
	_same("each score counts once", server.scores("ana"), marks + [mark])
	_no_room_for(SCORES % "ana-ocs", false)
	await _start_game()
	_same("also with room again", server.scores("ana"), marks + [mark])


func _test_odd_joined_uids() -> void:
	var first: int
	for odd in ["ana-ocs", {"ana-ocs": true}, 5, true, null, [], [5, 1.5, null, true, [], {}], [""], ["ana"], ["ana", "ana"], ["../x", "..", "/", "a/b", "C:\\x", "x".repeat(5000)], ["bob\n"], ["%s", "*", "ANA"]]:
		var name := str(odd).left(40).c_escape()
		await _reset()
		await _sign_in("bob")
		server.trouble = {"/api/sessions/start": "down"}
		var bobs := await _play()
		_sign_out()
		await _sign_in("ana")
		first = await _play()
		server.trouble = {}
		var files := Array(DirAccess.get_files_at("user://")).filter(func(f) -> bool: return not f.contains(".bak") and not f.contains("scores_ana"))
		server.odd_id = {"uid": "ana", "name": "Ana", "joined_uids": odd}
		await _start_game()
		_same("joined_uids %s: nothing moves, and ana's own is sent" % name, [_device(), server.scores("ana")],
			[{"login": "ana ocs", "scores": {"bob": [bobs]}, "saves": {"ana": [first], "bob": [bobs]}}, [first]])
		var now := Array(DirAccess.get_files_at("user://")).filter(func(f) -> bool: return not f.contains(".bak"))
		check("joined_uids %s: no file comes or goes" % name, now == files, [files, now])
		await _check_the_log(name)


# ---------------------------------------------------------------- 6. the server's uid

## Staff can link her login to another account that isn't joined with the first. The
## first one's game never goes to it, also while /api/id can't say so yet.
func _test_a_login_linked_to_another_account() -> void:
	for trouble in ["none", "503", "slow"]:
		await _reset()
		await _sign_in("ana")
		server.trouble = {"/api/sessions/complete": "down", "/api/vr/profile": "down"}
		var kept := await _play()
		server.add_account("ana_two", "ana")
		server.links[server._key("ana")] = {"uid": "ana_two", "uid_taken": false}
		server.trouble = {"/api/id": "503"} if trouble == "503" else {}
		if trouble == "slow":
			server.hold("/api/id")
		await _quiet()
		if trouble == "slow":
			_start_game()
			await _quiet(2)
			server.held.clear()
		else:
			await _start_game()
		await _quiet()
		check("/api/id %s: the other account gets nothing of the first" % trouble, server.scores("ana_two").is_empty() and _marks_of(server.save_of("ana_two")).is_empty(), [server.scores("ana_two"), server.save_of("ana_two")])
		check("/api/id %s: it all waits here" % trouble, _device().scores.get("ana") == [kept] and _device().saves.get("ana") == [kept], _device())
		server.trouble = {}
		await saves.cloud.sync_now()
		await _quiet()
		_same("/api/id %s: then she's the other one" % trouble, [account.uid, account.is_signed_in(), _device().scores.get("ana")], ["ana_two", true, [kept]])
		if trouble != "slow":
			await _check_the_log("linked to another account, /api/id " + trouble)


## Staff join her two accounts while she plays: the result goes to the joined one, once.
func _test_staff_join_them_in_a_mission() -> void:
	server.add_account("ana", "ana")
	await _sign_in("ana")
	_same("she plays under the new name", account.uid, "ana-ocs")
	reports.clear()
	_begin()
	await _quiet()
	server.join("ana", "ana")
	var result := _finish()
	await _quiet()
	await _until(func() -> bool: return not server.scores("ana").is_empty())
	await saves.cloud.sync_now()
	await _quiet()
	_same("the game follows", account.uid, "ana")
	_same("the result counts once", server.scores("ana"), [result])
	_same("and nothing waits", _device().scores, {})
	_same("her save has it too", _marks_of(server.save_of("ana")), [result])
	check("the panel never says that she signed out", not reports.any(func(r) -> bool: return r[1].contains("signed out")), reports)


## Staff link her to an account that isn't joined while she plays: the panel doesn't
## say that she signed out, and her page says where the score is.
func _test_linked_in_a_mission() -> void:
	await _sign_in("ana")
	reports.clear()
	_begin()
	await _quiet()
	server.add_account("ana_two", "ana")
	server.links[server._key("ana")] = {"uid": "ana_two", "uid_taken": false}
	# The game hears of it as it sends the score.
	var result := _finish()
	await _quiet()
	_same("she's the other one now", [account.uid, account.older_uid], ["ana_two", "ana"])
	_same("the score waits under the first", _device().scores, {"ana": [result]})
	check("the panel never says that she signed out", not reports.any(func(q) -> bool: return q[1].contains("signed out")), reports)


## Two accounts from before OCS can be called Ana and ana, and Windows takes one
## file name for the other.
func _test_two_names_that_differ_in_capitals() -> void:
	server.add_account("Ana", "bob")
	server.add_account("ana", "ana")
	await _start_with_old_account("Ana")
	server.trouble = {"vr": "down"}
	var big := await _play()
	await _start_with_old_account("ana")
	check("ana doesn't get Ana's game", _marks_of(saves.profile).is_empty(), _marks_of(saves.profile))
	var small := await _play()
	_same("each has their own on the device", [_device().scores, _device().saves], [{"Ana": [big], "ana": [small]}, {"Ana": [big], "ana": [small]}])
	server.trouble = {}
	await _start_with_old_account("Ana")
	await _start_with_old_account("ana")
	_same("and online", [server.scores("Ana"), server.scores("ana"), _marks_of(server.save_of("Ana")), _marks_of(server.save_of("ana"))], [[big], [small], [big], [small]])


## The same two, when the game was closed as Ana's save was being written, and with
## the last match each has with the server.
func _test_capitals_and_a_save_cut_short() -> void:
	server.add_account("Ana", "bob")
	server.add_account("ana", "ana")
	await _start_with_old_account("Ana")
	var big := await _play()
	DirAccess.rename_absolute(SAVE % "Ana", (SAVE % "Ana") + ".tmp")
	DirAccess.remove_absolute((SAVE % "Ana") + ".bak")
	await _start_with_old_account("ana")
	check("ana doesn't get Ana's save from the file it was being written to", _marks_of(saves.profile).is_empty(), _marks_of(saves.profile))
	check("nor her last match", saves.cloud._sync_path("ana") != saves.cloud._sync_path("Ana") and saves.cloud._kept("ana") != saves.cloud._kept("Ana"), saves.cloud._kept("ana"))
	await _start_with_old_account("Ana")
	_same("Ana still has it", _marks_of(saves.profile), [big])


## The waiting list of a joined uid is open in another program, so it can't be taken
## away: its scores still go once.
func _test_a_joined_list_that_is_open() -> void:
	server.add_account("ana", "ana")
	await _sign_in("ana")
	server.trouble.vr = "down"
	var result := await _play()
	server.trouble = {}
	server.join("ana", "ana")
	var open := FileAccess.open(SCORES % "ana-ocs", FileAccess.READ)
	await _start_game()
	for i in 3:
		account.changed.emit()
		await saves.cloud.sync_now()
		await _quiet()
	open.close()
	_same("the score of a list that can't be deleted counts once", server.scores("ana"), [result])
	check("and is asked for once", server.log.filter(func(q) -> bool: return q.path == "/api/sessions/complete" and q.code == 200).size() == 1)
	_same("nothing waits", _device().scores.get("ana-ocs", []), [])


## Another program has the login's file open as she signs out: it's emptied then, or
## taken away a little later.
func _test_a_login_file_that_is_open() -> void:
	await _sign_in("ana")
	var token: String = account.api.token
	var open := FileAccess.open(ACCOUNT, FileAccess.READ)
	_sign_out()
	open.close()
	await _until(func() -> bool: return not FileAccess.get_file_as_string(ACCOUNT).contains(token) if FileAccess.file_exists(ACCOUNT) else true)
	check("her login is gone from the device", not FileAccess.file_exists(ACCOUNT) or not FileAccess.get_file_as_string(ACCOUNT).contains(token))
	await _start_game()
	check("and the next start signs nobody in", not account.is_signed_in() and account.uid == "", account.uid)


func _test_the_servers_uid_is_used() -> void:
	server.add_account("ana", "bob")  # somebody's from before, with her name
	_same("typed with spaces and capitals", await account.sign_in("  ANA ", "secret-pass-ana"), "")
	playing = "ana"
	await _quiet()
	server.trouble.vr = "down"
	var kept := await _play()
	_same("everything is under the server's uid", [account.uid, _device()], ["ana-ocs", {"login": "ana-ocs ocs", "scores": {"ana-ocs": [kept]}, "saves": {"ana-ocs": [kept]}}])
	server.trouble = {}
	var sent := await _play()
	_same("and goes to that account", [server.scores("ana-ocs"), server.scores("ana")], [[kept, sent], []])
	check("no file has the typed one", _files_of("ana").is_empty() and _files_of("ANA").is_empty(), _files_of("ana"))
	_same("the player reads the one they typed", [account.shown_uid(), _said()], ["ANA", "Score saved to ANA's progress."])


func _test_an_answer_without_a_uid() -> void:
	const UNREADABLE := "The OCS VR server sent something the game can't read. Try again in a few minutes."
	var odd_ones := [{}, {"name": "Ana"}, {"uid": null}, {"uid": ""}, {"uid": 7}, {"uid": ["ana"]}, {"uid": {"uid": "ana"}}, {"uid": true}]
	for odd in odd_ones:
		server.odd_id = odd
		_same("%s isn't a sign-in" % odd, await account.sign_in("ana", "secret-pass-ana"), UNREADABLE)
		await _quiet()
		check("%s: nobody is signed in and nothing is kept" % odd, not account.is_signed_in() and account.uid == "" and _device() == NO_DEVICE, _device())
	server.odd_id = null
	await _sign_in("ana")
	var first := await _play()
	for odd in odd_ones:
		server.odd_id = odd
		await _start_game()
		check("%s as the game starts: ana stays who she was" % odd, account.is_signed_in() and account.uid == "ana" and account.display_name == "Ana" and _marks_of(saves.profile) == [first], account.uid)
	server.odd_id = {"uid": "ana", "name": 5, "uid_taken": "yes"}
	await _start_game()
	_same("a name that isn't one is the uid, and only true is taken", [account.display_name, account.uid_taken], ["ana", false])


## The game starts with ana-ocs kept, and the server now knows her as ana.
func _test_a_uid_that_changed() -> void:
	server.add_account("ana", "ana")
	await _sign_in("ana")
	var first := await _play()
	server.join("ana", "ana")
	server.hold("/api/id")
	_start_game()
	await _until(func() -> bool: return server.is_waiting("/api/id"))
	await _quiet(1)
	_same("until the server answers she's who she was", [account.uid, _marks_of(saves.profile)], ["ana-ocs", [first]])
	# A mission that ends before the answer comes.
	var second := await _play_held()
	server.held.clear()
	await _quiet()
	_same("then the new uid is in use, and kept", [account.uid, account.uid_taken, _device()], ["ana", false, {"login": "ana ocs", "scores": {}, "saves": {"ana": [first, second]}}])
	_same("with every score, once", server.scores("ana"), [first, second])
	server.trouble.vr = "down"
	await _start_game()
	_same("a start with no server uses the new one", [account.uid, _marks_of(saves.profile)], ["ana", [first, second]])


func _play_held() -> int:
	_begin()
	await _quiet(1)
	_finish()
	await _quiet(1)
	return mark


# ---------------------------------------------------------------- 7. where things may go

## A password goes to OCS's own server and a login to vr-backend's, or to this computer.
func _test_is_trusted() -> void:
	var api := _core("res://scripts/net/training_api.gd")
	for home in [api.OCS_SERVER, api.VR_SERVER]:
		check("the live one is an https address: %s" % home, home.begins_with("https://") and home.ends_with(".opencodingsociety.com"))
		for good in [home, home + "/", "http://127.0.0.1:8587", "http://127.0.0.1", "http://localhost:8587/"]:
			check("may be used: %s" % good, api.is_trusted(good, home))
		for bad in ["", " ", "https://evil.example", api.VR_SERVER if home == api.OCS_SERVER else api.OCS_SERVER, home.replace("https", "http"), home + ".evil.com", home + ":8443", home + "/path",
				home + "@evil.com", home + "\n", " " + home, "http://evil.com\n" + home, "http://192.168.1.5:8587", "http://127.0.0.1.evil.com", "http://127.0.0.1.evil.com:80", "http://localhost.evil.com",
				"http://localhost@evil.com", "http://127.0.0.1:80@evil.com", "http://127.0.0.1:x@evil.com/", "http://evil.com/#127.0.0.1", "http://evil.com?@localhost", "http://evil.com\\@127.0.0.1",
				"http://127.0.0.1\\.evil.com", "http://127.0.0.1#.evil.com", "http://127.0.0.1?.evil.com", "http://xlocalhost", "http://localhostx", "http://127.0.0.2", "http://127.0.0.1%2eevil.com",
				"http:/127.0.0.1", "http:///127.0.0.1", "//127.0.0.1", "ftp://127.0.0.1", "http://evil.com\nhttp://127.0.0.1", "http://127.0.0.1 .evil.com", "http://127.0.0.1\n.evil.com",
				"http://127.0.0.1\n", "http://127.0.0.1:80.evil.com", "http://localhost:80:evil.com", "http://localhost:.evil.com"]:
			check("may not be used for %s: %s" % [home.get_slice("/", 2), bad.c_escape()], not api.is_trusted(bad, home))


func _test_nothing_goes_to_an_open_address() -> void:
	await _sign_in("ana")
	var first := await _play()
	for address in ["https://evil.example", "http://vr.test", "http://127.0.0.1.evil.com", "http://localhost@evil.com"]:
		server.from_here()
		account.api.base_url = address
		var kept := await _play()
		check("vr-backend at %s: nothing is sent there, and she stays signed in" % address, server.recent().all(func(r) -> bool: return r.server == "ocs") and account.is_signed_in(), server.recent().size())
		_same("vr-backend at %s: the score waits" % address, _device().scores, {"ana": [kept]})
		account.api.base_url = Servers.VR
		await saves.cloud.sync_now()
		await _quiet()
		_same("then it goes to the right one", server.scores("ana")[-1], kept)
	check("with the first", server.scores("ana")[0] == first)
	_sign_out()
	await _quiet()
	server.from_here()
	for address in ["http://ocs.test", "https://evil.example", "https://vr-backend.opencodingsociety.com"]:
		account.api.ocs_url = address
		_same("OCS at %s" % address, await account.sign_in("ana", "secret-pass-ana"), "OCS isn't answering. Check the Wi-Fi, or try again in a few minutes.")
	check("never gets the password", server.recent().is_empty())


# ---------------------------------------------------------------- 8. sign-out, twice, and too late

func _test_sign_out_at_each_step() -> void:
	for step in [["signing in", "/api/authenticate"], ["signing in", "/api/id"], ["signing in", "/api/vr/profile"], ["starting", "/api/id"], ["starting", "/api/vr/profile"],
			["playing", "/api/sessions/start"], ["playing", "/api/sessions/complete"], ["playing", "/api/vr/profile"]]:
		var name := "sign-out while %s, %s on its way" % step
		await _reset()
		var before := {}
		if step[0] != "signing in":
			await _sign_in("ana")
			await _play()
			before = _device()
		server.hold(step[1])
		match step[0]:
			"signing in":
				account.sign_in("ana", "secret-pass-ana")
			"starting":
				_start_game()
			"playing":
				_begin()
				await _quiet(1)
				_finish()
		await _until(func() -> bool: return server.is_waiting(step[1]))
		await _quiet(server.open)
		_sign_out()
		check("%s: signed out at once" % name, not account.is_signed_in() and account.uid == "" and not account.signing_in and _device().login == "")
		var guests := await _play_as_nobody()
		server.held.clear()
		await _quiet()
		check("%s: the late answer signs nobody in" % name, not account.is_signed_in() and account.uid == "" and _device().login == "" and account.can_sign_in_again() == "", _device())
		check("%s: and changes nothing of what is played without an account" % name, _marks_of(saves.profile) == [guests] and _marks_of(_json(GUEST)) == [guests], _marks_of(saves.profile))
		var here := _device()
		if step[0] != "signing in":
			check("%s: ana's save is still here" % name, before.saves.ana.all(func(m) -> bool: return m in here.saves.ana), here)
		await _start_game()
		check("%s: nor does the next start" % name, account.uid == "" and _marks_of(saves.profile) == [guests])
		playing = ""
		await _sign_in("ana")
		var hers := earned.keys().filter(func(m) -> bool: return earned[m] == "ana")
		_same("%s: ana's scores are all there when she's back" % name, [server.scores("ana"), _device().scores], [hers, {}])
		await _check_the_log(name)


func _play_as_nobody() -> int:
	var still: int = server.open
	_begin()
	_finish()
	await _quiet(still)
	return mark


func _test_two_presses() -> void:
	server.hold("/api/authenticate")
	var said := []
	var press := func(uid: String, password: String) -> void: said.append(await account.sign_in(uid, password))
	press.call("ana", "secret-pass-ana")
	press.call("ana", "secret-pass-ana")
	press.call("bob", "secret-pass-bob")
	await _quiet(1)
	_same("the second press says it's on its way", said, ["Still signing in. Give it a moment.", "Still signing in. Give it a moment."])
	_same("and asks nobody", server.asked("/api/authenticate"), 1)
	server.held.clear()
	await _until(func() -> bool: return said.size() == 3)
	await _quiet()
	_same("the first one signs in", [said[2], account.uid, _device()], ["", "ana", {"login": "ana ocs", "scores": {}, "saves": {"ana": []}}])


func _test_a_slow_answer_for_somebody_before() -> void:
	for path in ["/api/authenticate", "/api/id"]:
		for end in [EXPIRED, ""]:
			var name := "ana's %s is slow%s" % [path.get_file(), ", and a no" if end != "" else ""]
			await _reset()
			server.people.ana.refused = end if path == "/api/authenticate" else ""
			if end != "" and path == "/api/id":
				server.trouble[path] = "503"
			server.hold(path, "ana")
			var said := []
			var press := func() -> void: said.append(await account.sign_in("ana", "secret-pass-ana"))
			press.call()
			await _until(func() -> bool: return server.is_waiting(path))
			server.trouble = {}
			_sign_out()
			await account.sign_in("bob", "secret-pass-bob")
			playing = "bob"
			await _quiet(1)
			server.held.clear()
			await _quiet()
			_same("%s: it says nothing and bob stays" % name, [said, account.uid, account.shown_uid(), _device()], [[""], "bob", "bob", {"login": "bob ocs", "scores": {}, "saves": {"bob": []}}])
			var bobs := await _play()
			_same("%s: bob's score is bob's" % name, server.scores("bob"), [bobs])
			await _check_the_log(name)


## The answer about a login that has ended comes after she has signed in again.
func _test_a_slow_no_about_the_old_login() -> void:
	await _sign_in("ana")
	_begin()
	await _quiet()
	server.end_logins("ana")
	server.hold("/api/sessions/complete")
	_finish()
	await _until(func() -> bool: return account.ran_out() and server.is_waiting("/api/sessions/complete"))
	await account.sign_in("ana", "secret-pass-ana")
	await _quiet(1)
	server.held.clear()
	await _quiet()
	check("it doesn't end the new one", account.is_signed_in() and _device().login == "ana ocs", _device())
	_same("and the score goes by itself, once", [server.scores("ana"), _device().scores], [[mark], {}])


# ---------------------------------------------------------------- files of an older game

## Files the game itself wrote at 5321b94 (Dec 26), when it still said "mission": ana
## finished three Story steps and one in Free Play, the last with no internet, so
## its score waits. What players read has changed since; ids and files have not.
const OLD_FILES := "res://tests/old_files/%s_5321b94.json"

func _test_files_from_before_the_word_lesson() -> void:
	var old_save := _json(OLD_FILES % "save")
	var old_result: Dictionary = _json(OLD_FILES % "scores").results[0].result
	check("the old files are there", old_save.story.irl.completed.size() == 3 and old_result.module == "setup_pc.power_on")
	for file in [["save", SAVE], ["scores", SCORES]]:
		var copy := FileAccess.open(file[1] % "ana", FileAccess.WRITE)
		copy.store_string(FileAccess.get_file_as_string(OLD_FILES % file[0]))
		copy.close()
	for result in [old_save.free_play] + [old_save.story.irl.results]:
		for id in result:
			earned[int(result[id].best_time_s)] = "ana"
	# The other three were sent the day they were played.
	server.add_account("ana", "ana")
	server.links["7:ana"] = {"uid": "ana", "uid_taken": false}
	for m in [61, 142, 97]:
		server.sessions["before-%d" % m] = {"uid": "ana", "module": "", "mark": m, "score": 0, "done": true}
	await _start_game()
	await _sign_in("ana")
	_same("the old save: every result is there, with its score, time and day", [saves.profile.story, saves.profile.free_play],
		[old_save.story, old_save.free_play])
	var map = preload("res://scripts/menus/story_map.gd").load_from(manager.registry)
	var states: Dictionary = map.states("irl", func(id: String) -> bool: return saves.is_story_done("irl", id))
	_same("the old save: three steps are done and the fourth is next", ["setup_pc.unbox", "setup_pc.connect_peripherals", "setup_pc.power_on",
		"setup_pc.go_online"].map(func(id) -> String: return states[id]), [map.DONE, map.DONE, map.DONE, map.NEXT])
	_same("the old save: it goes to the account under the same names", [server.save_of("ana").story, server.save_of("ana").free_play],
		[old_save.story, old_save.free_play])
	var sent: Array = server.log.filter(func(r) -> bool: return r.path == "/api/sessions/complete")
	check("the waiting score is sent once", sent.size() == 1 and server.scores("ana") == [61, 97, 118, 142], server.scores("ana"))
	if sent.size() == 1:
		var body: Dictionary = sent[0].body.duplicate()
		body.erase("session_id")
		body.erase("sent_at")  # when it went, which the old list can't know
		_same("the waiting score is sent as the old game wrote it", body, old_result)
	_same("nothing waits any more", _device().scores, {})


# ------------------------------------------- the levels of a lesson on OCS (CONTRACT.md, Systems lesson)

const LESSON := "/csp/unit-4/build-a-pc"
const LEVELS := ["build_computer.identify_components", "build_computer.assemble_system", "build_computer.build_your_own"]
const SAVED_FOR_LESSON := "Result saved. Go back to your lesson on OCS."
const LESSON_WAITS := "Score saved. OCS isn't answering, so your lesson on OCS gets it later."
const START := "/api/activities/sessions"


## Starts a level, as somebody opens it.
func _open(level: String) -> void:
	mark += 1
	reports.clear()
	manager.now_ms = func() -> int: return 0
	manager.begin(level)
	manager.note_grab()


## A whole level. Returns its mark, which is also how many seconds it took.
func _play_level(level: String, mistakes := 0, hints := 0) -> int:
	_open(level)
	await _quiet()
	for i in mistakes:
		manager.note_mistake()
	for i in hints:
		manager.note_hint()
	_finish()
	await _quiet()
	return mark


## What OCS was asked about levels: [path, body].
func _to_ocs() -> Array:
	return server.log.filter(func(r) -> bool: return r.path.begins_with("/api/activities/")).map(func(r) -> Array: return [r.path, r.body])


## Somebody signed in, with an OCS that takes results.
func _with_lessons(person := "ana") -> void:
	server.takes_activities = true
	await _sign_in(person)


func _test_the_levels_of_the_systems_lesson() -> void:
	var registry = manager.registry
	_same("three levels are in the lesson, and no challenge that's like one", registry.missions.keys().filter(func(id) -> bool: return registry.mission(id).get("lesson_id") == LESSON), LEVELS)
	var file := "user://test_acct_modules.json"
	for bad in ["csp/unit-4", "/csp/unit-4/", "https://pages.opencodingsociety.com/csp", "/csp/unit 4", "", 4]:
		var data: Dictionary = _json("res://data/modules.json")
		data.modules[0].missions[1].lesson_id = bad
		var out := FileAccess.open(file, FileAccess.WRITE)
		out.store_string(JSON.stringify(data))
		out.close()
		check("a lesson_id of %s is said to be wrong" % JSON.stringify(bad), Array(ModuleRegistry.load_from(file).errors).any(func(e) -> bool: return e.contains("identify_components.lesson_id")))


func _test_what_a_level_sends() -> void:
	await _with_lessons()
	await _play_level(LEVELS[0], 1, 2)
	var sent: Array = server.log.filter(func(r) -> bool: return r.path.begins_with("/api/activities/"))
	check("a level sends two requests to OCS", sent.map(func(r) -> String: return r.path) == [START, START + "/1/complete"], sent.map(func(r) -> String: return r.path))
	if sent.size() != 2:
		return
	for r in sent:
		print("      POST %s\n        Authorization: Bearer <OCS token>\n        %s" % [r.path, r.raw])
	var id := str(sent[0].body.client_id)
	check("the client_id is a UUID", RegEx.create_from_string("^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$").search(id) != null, id)
	_same("it starts the try as the contract says", sent[0].body, {"provider": "vr", "lesson_id": LESSON, "activity_id": LEVELS[0], "client_id": id, "device": "desktop"})
	var when := str(sent[1].body.played_at)
	# The fake servers live in 2025: this device's clock is far ahead of theirs.
	check("played_at is now in UTC, by the server's clock when this device's is wrong", when.ends_with("Z")
		and absf(Time.get_unix_time_from_datetime_string(when.trim_suffix("Z")) - 1766500000) < 60.0, when)
	_same("and says how it went: one wrong try is one mistake", sent[1].body, {"score": 90.0, "duration_s": float(mark), "mistakes": 1.0, "hints": 2.0, "played_at": when})
	check("whole numbers are written as whole numbers", not RegEx.create_from_string(":-?[0-9]+\\.").search(sent[1].raw), sent[1].raw)
	check("on the normal OCS login", sent.all(func(r) -> bool: return r.scheme == "Bearer" and r.token != "" and r.says == ""))
	_same("the panel ends with one line about it", _said(), SAVED_FOR_LESSON)
	check("vr-backend still gets it as before", server.scores("ana") == [mark], server.scores("ana"))
	_same("nothing waits", [_device().scores, _waiting_for_lessons()], [{}, {}])
	server.from_here()
	await _play_level("build_computer.execute_task")
	check("a level that's in no lesson goes only to vr-backend", server.recent().all(func(r) -> bool: return r.server == "vr") and server.scores("ana").size() == 2)
	_same("and says what it always said", _said(), "Score saved to ana's progress.")
	for level in LEVELS.slice(1):
		await _play_level(level)
	_same("the other two levels go too", server.tries.values().map(func(t) -> Array: return [t.lesson_id, t.activity_id, t.result.is_empty()]), LEVELS.map(func(l) -> Array: return [LESSON, l, false]))


func _test_an_ocs_that_takes_no_results_yet() -> void:
	await _sign_in("ana")  # its addresses are a 404
	await _play_level(LEVELS[0])
	_same("the player reads what they always did", reports, [[true, "Score saved to ana's progress."]])
	_same("the result waits for OCS", _waiting_for_lessons(), {"ana": [mark]})
	server.from_here()
	await _play_level(LEVELS[1])
	await _start_game()
	check("each try to send asks once, about the oldest", server.recent().filter(func(r) -> bool: return r.path.begins_with("/api/activities/")).size() <= 6, _to_ocs().size())
	_same("quitting loses nothing", _waiting_for_lessons(), {"ana": [1, 2]})
	server.trouble[START] = "404 page"  # Flask's own
	await _play_level(LEVELS[2])
	_same("nor does an answer that's a web page, and still nobody is told", [_waiting_for_lessons(), _said()], [{"ana": [1, 2, 3]}, "Score saved to ana's progress."])
	server.trouble.clear()
	server.takes_activities = true
	await _play_level("build_computer.execute_task")
	_same("once OCS takes them, they all go", [server.done_for_lessons("ana"), _waiting_for_lessons()], [[1, 2, 3], {}])
	_same("under the names they were played as", server.tries.values().map(func(t) -> String: return t.activity_id), LEVELS)


func _test_a_level_and_no_internet() -> void:
	await _with_lessons()
	for from_the_start in [false, true]:
		var name := "no internet from the start" if from_the_start else "the internet goes halfway"
		var before: int = server.tries.size()
		if from_the_start:
			server.trouble = {"ocs": "offline", "vr": "offline"}
		_open(LEVELS[0])
		await _quiet()
		server.trouble = {"ocs": "offline", "vr": "offline"}
		_finish()
		await _quiet()
		check("%s: the panel says it's kept, once" % name, reports.size() == 1 and _said().begins_with("Score kept on this device. It will be sent later. There's no internet"), reports)
		_same("%s: both results wait" % name, [_device().scores, _waiting_for_lessons()], [{"ana": [mark]}, {"ana": [mark]}])
		await _start_game()
		server.trouble.clear()
		reporter.send_waiting()
		await _quiet()
		check("%s: after a restart it goes, as one try" % name, server.tries.size() == before + 1 and mark in server.done_for_lessons("ana") and mark in server.scores("ana"), server.tries)
		_same("%s: nothing waits any more" % name, [_device().scores, _waiting_for_lessons()], [{}, {}])


func _test_a_level_sent_twice() -> void:
	await _with_lessons()
	server.trouble[START] = "lost"  # OCS started it, and its answer never came
	await _play_level(LEVELS[0])
	server.trouble.clear()
	reporter.send_waiting()
	await _quiet()
	check("started twice, it's one try", server.tries.size() == 1 and server.done_for_lessons("ana") == [1], server.tries)
	server.trouble[START + "/2/complete"] = "lost"  # OCS saved it, and its answer never came
	await _play_level(LEVELS[0])
	check("a lost answer to the result is asked for again", server.asked(START + "/2/complete") > 1)
	server.trouble.clear()
	await _start_game()
	reporter.send_waiting()
	await _quiet()
	_same("sent again and again, it counts once", [server.tries.size(), server.done_for_lessons("ana"), _waiting_for_lessons()], [2, [1, 2], {}])
	await _play_level(LEVELS[0])
	check("the same level played again is a try of its own", server.tries.size() == 3 and server.tries[3].client_id != server.tries[2].client_id)


func _test_a_level_and_somebody_else() -> void:
	await _with_lessons()
	_open(LEVELS[0])
	await _quiet()
	server.trouble = {"ocs": "offline"}
	_finish()
	await _quiet()
	_same("ana's result waits", _waiting_for_lessons(), {"ana": [1]})
	server.trouble.clear()
	_sign_out()
	await _sign_in("bob")
	check("bob signs in: ana's result doesn't go on his login", server.done_for_lessons("bob") == [] and _waiting_for_lessons() == {"ana": [1]}, _to_ocs())
	await _play_level(LEVELS[0])
	_same("bob's own goes", server.done_for_lessons("bob"), [2])
	_sign_out()
	await _sign_in("ana")
	_same("ana is back: hers goes, to her", [server.done_for_lessons("ana"), server.done_for_lessons("bob"), _waiting_for_lessons()], [[1], [2], {}])
	# They change in the middle of a level.
	_open(LEVELS[1])
	await _quiet()
	var hers: String = server.tries.values()[-1].client_id
	_sign_out()
	await _sign_in("bob")
	_finish()
	await _quiet()
	_same("a level bob finished is a try of bob's", server.done_for_lessons("bob"), [2, 3])
	check("not the one ana started, which stays open", server.tries.values().any(func(t) -> bool: return t.client_id == hers and t.person == "ana" and t.result.is_empty()))
	_sign_out()
	await _play_level(LEVELS[0])
	_same("signed out, nothing goes and nothing waits", [server.done_for_lessons("bob"), _waiting_for_lessons()], [[2, 3], {}])


func _test_a_level_left_early() -> void:
	await _with_lessons()
	_open(LEVELS[0])
	await _quiet()
	manager.leave()
	await _start_game()
	check("a level left early has no result, here or there", server.tries.size() == 1 and server.tries[1].result.is_empty() and _waiting_for_lessons() == {}, server.tries)
	# Quit just as it ends, with the answer still on its way.
	_open(LEVELS[0])
	await _quiet()
	server.hold(START + "/2/complete")
	_finish()
	await process_frame
	await process_frame
	_same("the result is on the device before it's sent", _waiting_for_lessons(), {"ana": [mark]})
	server.held.clear()
	await _start_game()
	_same("quitting then costs nothing", [server.done_for_lessons("ana"), _waiting_for_lessons()], [[mark], {}])


func _test_what_ocs_says_no_to() -> void:
	await _with_lessons()
	# OCS's 401 alone: vr-backend knows if the login is really over, and says so itself.
	server.trouble[START] = "401"
	await _play_level(LEVELS[0])
	check("a 401 only from OCS signs nobody out", account.is_signed_in() and _said() == "Score saved to ana's progress.", _said())
	_same("and the result waits", _waiting_for_lessons(), {"ana": [1]})
	server.trouble[START] = "403"
	await _play_level(LEVELS[0])
	_same("so it does with a 403", [_waiting_for_lessons(), _said()], [{"ana": [1, 2]}, "Score saved to ana's progress."])
	server.trouble.clear()
	reporter.send_waiting()
	await _quiet()
	_same("later both go", [server.done_for_lessons("ana"), _waiting_for_lessons()], [[1, 2], {}])
	# OCS forgot the session (its database was made new).
	_open(LEVELS[1])
	await _quiet()
	server.tries.erase(server.tries.size())
	_finish()
	await _quiet()
	_same("a session OCS doesn't know is started again", [server.done_for_lessons("ana"), _waiting_for_lessons(), _said()], [[1, 2, 3], {}, SAVED_FOR_LESSON])
	server.trouble[START + "/4/complete"] = "400"
	await _play_level(LEVELS[1])
	_same("a 400 will never work, so it doesn't wait for ever", [_waiting_for_lessons(), _said()], [{}, "Score saved to ana's progress."])
	level_of.erase(mark)  # so its lesson isn't looked for it after this test
	server.trouble.clear()
	# The login really ran out, in the level.
	_open(LEVELS[2])
	await _quiet()
	server.end_logins("ana")
	_finish()
	await _quiet()
	check("a login that ran out: the panel says to sign in again", _said() == KEPT_RAN_OUT, _said())
	await _sign_in("ana")
	_same("and signing in again sends it", [server.done_for_lessons("ana"), _waiting_for_lessons()], [[1, 2, 3, 5], {}])


func _test_a_level_on_an_older_login() -> void:
	server.takes_activities = true
	server.add_account("old", "ana")
	await _start_with_old_account("old")
	await _play_level(LEVELS[0])
	check("an older OCS VR login never goes to OCS", _to_ocs().is_empty(), _to_ocs())
	_same("the result waits, and the score is saved as before", [_waiting_for_lessons(), _said()], [{"old": [1]}, "Score saved to old's progress."])
	server.links["7:ana"] = {"uid": "old", "uid_taken": false}  # staff gave her OCS account the old one
	_sign_out()
	await _sign_in("ana")
	_same("signed in with OCS, it goes", [server.done_for_lessons("ana"), _waiting_for_lessons()], [[1], {}])


func _test_a_lesson_result_goes_again_by_itself() -> void:
	await _with_lessons()
	reporter.lesson_retry_s = 0.3
	server.trouble = {"ocs": "500"}
	await _play_level(LEVELS[0])
	_same("OCS has a problem: the result waits", _waiting_for_lessons(), {"ana": [1]})
	await create_timer(0.5).timeout
	server.trouble.clear()
	await _until(func() -> bool: return _waiting_for_lessons().is_empty())
	await _quiet()
	_same("it goes by itself once OCS is back", server.done_for_lessons("ana"), [1])
	check("and then nothing more is tried", reporter._lesson_retry.is_stopped())


func _test_answers_and_lists_that_make_no_sense() -> void:
	await _with_lessons()
	for id in [null, "7", 0, -1, [], {}]:
		server.odd_session = {"session_id": id}
		await _play_level(LEVELS[0])
		check("OCS says its session is %s: the result waits, and isn't said to be saved" % JSON.stringify(id), mark in _waiting_for_lessons().get("ana", []) and _said() == LESSON_WAITS, _said())
	server.odd_session = {}
	server.trouble[START] = "409"
	await _play_level(LEVELS[0])
	check("so it does with an answer that isn't in the contract", mark in _waiting_for_lessons().ana)
	server.trouble.clear()
	# A list somebody edited: a number that isn't one, and a line without its client_id.
	var list := _json(SCORES % "ana")
	list.results[1].result.hints = null
	list.results[2].result.erase("client_id")
	list.results[2].result.module = "x"
	list.results[2].key = "edited"
	var file := FileAccess.open(SCORES % "ana", FileAccess.WRITE)
	file.store_string(JSON.stringify(list))
	file.close()
	reporter.send_waiting()
	await _quiet()
	_same("one bad line costs only itself", [server.done_for_lessons("ana"), _waiting_for_lessons()], [[1, 2, 4, 5, 6, 7], {}])
	level_of.erase(3)
	# A clock that's five years slow, and a game that starts offline.
	_sign_out()
	var slow := func() -> float: return Time.get_unix_time_from_system() - 5 * 365 * 86400.0
	server.trouble = {"ocs": "offline", "vr": "offline"}
	await _start_game()
	server.trouble.clear()
	await _sign_in("ana")
	server.trouble = {"ocs": "offline", "vr": "offline"}
	account.assignments._ahead = 0.0
	account.assignments._answered = {}
	account.assignments.now = slow
	reporter.now = slow
	await _play_level(LEVELS[0])
	server.trouble.clear()
	account.assignments.ask()
	await _quiet()
	reporter.send_waiting()
	await _quiet()
	var when: String = server.tries.values()[-1].result.get("played_at", "")
	check("played before the game knew its clock was wrong: sent with the right time", absf(Time.get_unix_time_from_datetime_string(when.trim_suffix("Z")) - 1766500000) < 120.0, when)


func _test_one_server_down_does_not_stop_the_other() -> void:
	await _with_lessons()
	server.trouble = {"ocs": "down"}
	await _play_level(LEVELS[0])
	_same("OCS down: the score is saved, and the panel says the lesson gets it later", [server.scores("ana"), _said()], [[1], LESSON_WAITS])
	server.trouble = {"vr": "down"}
	await _play_level(LEVELS[1])
	_same("vr-backend down: both results for the lesson go", server.done_for_lessons("ana"), [1, 2])
	check("the panel says what's kept, and to go back to the lesson", _said().begins_with("Score kept on this device. It will be sent later.") and _said().ends_with("\n" + SAVED_FOR_LESSON), _said())
	server.trouble.clear()
	reporter.send_waiting()
	await _quiet()
	_same("then the score goes too", [server.scores("ana"), _device().scores, _waiting_for_lessons()], [[1, 2], {}, {}])
	server.hold("/api/sessions/complete")
	_open(LEVELS[2])
	await _quiet()
	_finish()
	await _quiet(1)
	_same("OCS answers first: the line is there, and doesn't say the score is saved", reports, [[false, SAVED_FOR_LESSON]])
	server.held.clear()
	await _quiet()
	_same("then it does", reports[-1], [true, SAVED_FOR_LESSON])


func _test_a_full_list_costs_only_its_own() -> void:
	await _sign_in("ana")
	reporter.queue_max = 3
	for i in 5:
		await _play_level(LEVELS[0])
	server.trouble = {"vr": "down"}
	for i in 2:
		await _play_level("build_computer.execute_task")
	_same("results that OCS doesn't take never push a score out", [_device().scores, _waiting_for_lessons()], [{"ana": [6, 7]}, {"ana": [3, 4, 5]}])
	server.trouble.clear()
	server.takes_activities = true
	reporter.send_waiting()
	await _quiet()
	_same("all that's kept goes", [server.scores("ana"), server.done_for_lessons("ana")], [[1, 2, 3, 4, 5, 6, 7], [3, 4, 5]])
	for m in [1, 2]:
		level_of.erase(m)  # they were the oldest of a full list
