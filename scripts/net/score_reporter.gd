extends Node
## The ScoreReporter autoload (build-plan step 5): sends each finished mission
## to the Flask training API, so it shows up in GET /api/learners/<uid>/progress.
##
## When the TrainingManager starts a mission, this starts a session on the
## server; when the mission is completed, it completes that session with the
## score, time and attempts. Completing with a session_id is safe to retry (the
## server returns the saved result), so a dropped Wi-Fi request is retried.
## The practice mission too (it can be assigned), but only for somebody signed in:
## without an account its panel doesn't ask for one.
##
## A result is written down before it's sent (user://ocsvr_scores_<uid>.json,
## one file per learner) and crossed off once the server has it. So one that
## couldn't be sent, or whose player quit first, goes later: after the next
## score that gets through, after a sign-in, or when the saved game next syncs.
## It only ever goes to the learner who earned it, or to the account staff joined
## theirs into (OcsAccount.joined_uids). It's always sent with a
## session_id, so sending it again never makes a second score.
##
## A result says when it was played (played_at, once, when the mission ended) and
## each try says when it's made (sent_at). The server uses only the time between
## the two, so a result sent days later isn't late, and a headset whose clock is
## wrong is still right. A clock can also be put right in between, so the run of
## the game that played it counts by its own ticks too: LocalTime.gone_by has the
## rule. After a restart the time on the list is all there is.
##
## The scores are the signed-in player's (the OcsAccount autoload), on their login.
##
## Which servers: environment variables first, then a config file that stays on
## this computer. No password goes in either: players sign in from the menu.
##
##   OCSVR_API_URL, OCSVR_OCS_URL
##   user://ocsvr_api.cfg   [api] base_url=..., ocs_url=...
##
## Only a server on this computer can take the live ones' place (TrainingApi.is_trusted).

const TrainingApi := preload("res://scripts/net/training_api.gd")
const LocalTime := preload("res://scripts/net/local_time.gd")
const CONFIG_PATH := "user://ocsvr_api.cfg"
## The team's live backend (vr-backend, deployed Dec 10), so a headset reaches
## it with no cable or setup. To test against a laptop's backend instead, set
## OCSVR_API_URL or base_url to LOCAL_URL (with adb reverse on the Quest).
const DEFAULT_URL := TrainingApi.VR_SERVER
## Where OCS accounts sign in: OCS's own Flask server.
const DEFAULT_OCS_URL := TrainingApi.OCS_SERVER
## A laptop's own backend. 127.0.0.1, not "localhost": on Windows Godot tries
## localhost over IPv6 first, and a backend running in WSL only answers on IPv4.
const LOCAL_URL := "http://127.0.0.1:8587"
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const CloudSync := preload("res://scripts/save/cloud_sync.gd")

## Emitted after each report: ok, plus a line for the student. `module_id` is ""
## when that mission is being played again, so the line isn't about this run.
signal report_finished(ok: bool, message: String, module_id: String)
## The server has a result: one just played, or one that waited on this device.
signal result_saved(learner: String, module_id: String, score: int)
## A result left the waiting list: the server has it, or will never take it.
signal queue_changed(learner: String)

## Retry settings for completing a session.
var max_tries := 3
var retry_wait_s := 1.0
## How long the panel may say it's still saving (see _say_if_slow).
var slow_after_s := 3.0
## Where the scores still to send wait, per learner, and how many at most (the
## oldest go first; the save on this device has every result anyway).
var queue_path_format := "user://ocsvr_scores_%s.json"
var queue_max := 200
## The time now (unix seconds). Tests set their own.
var now: Callable = Time.get_unix_time_from_system
## Milliseconds since the game started, whatever the clock is set to. Tests too.
var ticks: Callable = Time.get_ticks_msec
## The server session for the mission being played ("" if none).
var session_id := ""

var _manager: Node
## The mission being played: who its session was started for, the session, and
## whether the server has still to answer. Each mission has its own, so a slow
## answer for the last mission never lands on this one.
var _run := {}
var _run_module := ""
signal _start_done
## The results being sent as their mission ends, by key: the waiting list
## leaves those alone.
var _sending := {}
var _emptying := false
## When each result still to send was played in this run of the game, by key:
## {ticks, clock, behind} (behind: how slow the clock was, by the server's).
var _ended := {}
## The server doesn't use a time played longer ago than this.
const LONGEST_AGO_S := 30 * 86400.0
## The longest time a mission can take, for the server (DURATION_MAX_S there):
## it refuses the whole score over that, e.g. for one left open for two days.
const LONGEST_RUN_S := 86400


func _ready() -> void:
	_manager = get_node_or_null("/root/TrainingManager")
	if _manager:
		_manager.mission_started.connect(_on_mission_started)
		_manager.module_completed.connect(_on_module_completed)
	_connect.call_deferred()


## Signed in, or the saved game got through: the server can be reached, so the
## scores that are waiting can go. (Both autoloads load after this one.)
func _connect() -> void:
	var account := get_node_or_null("/root/OcsAccount")
	if account:
		account.changed.connect(func() -> void: send_waiting())
	var saves := get_node_or_null("/root/SaveService")
	if saves and saves.cloud:
		saves.cloud.synced.connect(func(ok: bool, _message: String) -> void:
			if ok:
				send_waiting())


## The server's address: OCSVR_API_URL, else base_url in CONFIG_PATH, else DEFAULT_URL.
static func server_url() -> String:
	var file := ConfigFile.new()
	file.load(CONFIG_PATH)
	return _setting("OCSVR_API_URL", file, "base_url", DEFAULT_URL)


## OCS's address, the same way: OCSVR_OCS_URL, else ocs_url, else DEFAULT_OCS_URL.
static func ocs_url() -> String:
	var file := ConfigFile.new()
	file.load(CONFIG_PATH)
	return _setting("OCSVR_OCS_URL", file, "ocs_url", DEFAULT_OCS_URL)


## The player's own account (OcsAccount), signed in or with a login that ran
## out, or null when nobody's.
func _account() -> Node:
	var account := get_node_or_null("/root/OcsAccount")
	return account if account and account.uid != "" else null


## Whose scores they are now: the player's, or "" for nobody's.
func learner() -> String:
	var account := _account()
	return account.uid if account else ""


## "quest" on the headset, "desktop" on a laptop.
static func device_name() -> String:
	return "quest" if OS.has_feature("android") else "desktop"


func _on_mission_started(module_id: String) -> void:
	session_id = ""
	var run := {"learner": "", "session_id": "", "starting": false}
	_run = run
	_run_module = module_id
	if learner() == "":
		return
	run.starting = true
	var who := _signed_in()
	if who.problem == "":
		var session: Dictionary = await who.api.start_session(module_id, device_name())
		run.session_id = str(session.get("session_id", ""))
		run.learner = who.learner
		if is_same(run, _run):
			session_id = run.session_id
	run.starting = false
	_start_done.emit()


func _on_module_completed(module_id: String, score: int, duration_s: int) -> void:
	if learner() == "":
		if _is_practice():
			return
		# SaveService has the score, so this never reads as lost progress.
		report_finished.emit(false, "Score saved on this device. Sign in before you play to save scores to your OCS account.", module_id)
		return
	# Everything about this mission is read now: by the time the server has
	# answered, the player can be in the next one.
	var run := _run
	var whose := learner()
	var ended: float = now.call()
	var result := {
		"module": module_id, "score": score, "duration_s": mini(duration_s, LONGEST_RUN_S),
		"attempts": _manager.attempts, "device": device_name(),
		# Phase 9: which mode it was played in.
		"mode": _manager.play_mode if _manager.play_mode != "" else "free_play",
		"played_at": LocalTime.to_utc(ended),
		# "I'm stuck" presses: another extra field the training API ignores.
		"hints": _manager.hints,
	}
	var key := "%s-%d" % [Time.get_datetime_string_from_system(true), Time.get_ticks_usec()]
	var account := _account()
	var name_shown: String = account.shown_uid()
	_ended[key] = {"ticks": ticks.call(), "clock": ended, "behind": account.assignments.clock_behind()}
	_sending[key] = true
	_write_down(whose, key, result)
	_say_if_slow(key, module_id, run)
	while run.get("starting", false):
		await _start_done
	if run.get("session_id", "") != "" and run.learner == whose:
		result.session_id = run.session_id
		_write_down(whose, key, result)
	var out := {}
	var joined := false  # staff joined them into another account during the mission
	for attempt in max_tries:
		var who := _signed_in()
		if who.learner != whose:
			out = {"later": true, "why": "%s signed out, so it will be sent when they sign in again." % name_shown}
			joined = _account() != null and whose in _account().joined_uids
			if joined:
				out.why = "It will be sent in a moment."
			elif _account() != null and _account().older_uid == whose:
				out.why = "Your account changed while you played. Ask your teacher about this score."
			break
		out = await _send(who, key, result)
		if not out.get("again", false):
			break
		if attempt < max_tries - 1 and retry_wait_s > 0:
			await get_tree().create_timer(retry_wait_s * (attempt + 1)).timeout
	_sending.erase(key)
	if joined:
		send_waiting()
	if not is_same(run, _run) and _run_module == module_id:
		module_id = ""  # they're playing it again: this isn't that run's score
	if out.get("later", false):
		report_finished.emit(false, "Score kept on this device. " + out.why, module_id)
	elif out.get("why", "") != "":
		report_finished.emit(false, "Score not saved. " + out.why, module_id)
	else:
		report_finished.emit(true, "Score saved to %s's progress." % name_shown, module_id)
		send_waiting()


## No answer yet after slow_after_s: the panel says the score is safe here,
## instead of "Saving your score..." until the player has left. When the server
## does answer, that takes its place.
func _say_if_slow(key: String, module_id: String, run: Dictionary) -> void:
	await get_tree().create_timer(slow_after_s).timeout
	if _sending.has(key) and is_same(run, _run):
		report_finished.emit(false, "Score kept on this device. It's sent as soon as the server answers.", module_id)


## Sends one result once, starting a session first if it has none. Crossed off
## the list when the server has it, or will never take it. Returns {} when
## saved, or {why} with later: it stays on the list, and again: the same
## request may work in a moment.
func _send(who: Dictionary, key: String, result: Dictionary) -> Dictionary:
	if who.problem != "":
		return {"later": true, "why": who.problem}
	if not result.has("session_id"):
		var session: Dictionary = await who.api.start_session(result.module, str(result.get("device", "")))
		if session.has("error") or str(session.get("session_id", "")) == "":
			return _not_sent(who, key, session)
		result.session_id = str(session.session_id)
		_write_down(who.learner, key, result)
		if not _still(who):
			return {"later": true, "why": "%s signed out, so it will be sent when they sign in again." % who.shown}
	var reply: Dictionary = await who.api.complete_session(_as_sent(key, result))
	if int(reply.get("code", 200)) == 404:
		# The server doesn't have that session (any more): the next try starts one.
		result.erase("session_id")
		_write_down(who.learner, key, result)
		return {"later": true, "again": true, "why": str(reply.error)}
	if reply.has("error"):
		return _not_sent(who, key, reply)
	# Said before it leaves the list, so there's no moment in which it's neither
	# waiting nor saved.
	result_saved.emit(who.learner, str(result.module), int(result.score))
	_cross_off(who.learner, key)
	return {}


## A result as it goes out now, with when this try is made. That's never on the
## list: the next try has its own.
func _as_sent(key: String, result: Dictionary) -> Dictionary:
	var sent := int(now.call())
	var out := result.duplicate()
	out.sent_at = LocalTime.to_utc(sent)
	if _ended.has(key):
		var then: Dictionary = _ended[key]
		var by_ticks: float = (ticks.call() - then.ticks) / 1000.0
		var ago := LocalTime.gone_by(by_ticks, sent - then.clock, then.behind)
		out.played_at = LocalTime.to_utc(sent - roundi(ago if ago <= LONGEST_AGO_S else by_ticks))
	return out


func _not_sent(who: Dictionary, key: String, reply: Dictionary) -> Dictionary:
	var why := str(reply.get("error", "The server sent something the game can't read."))
	var code := int(reply.get("code", 0))
	if code == 401:
		# Again when it was about their last login, and they've signed in since.
		return {"later": true, "again": _still(who), "why": who.account.why_ran_out()}
	if code == 0 or code >= 500 or code in [408, 429]:
		return {"later": true, "again": true, "why": "It will be sent later. " + why}
	if code == 403:
		return {"later": true, "why": who.account.why_not_allowed(why)}  # an account that isn't activated yet
	_cross_off(who.learner, key)
	return {"why": why}


## Sends the scores that are waiting for whoever is signed in, oldest first,
## until one doesn't get through. Says nothing: the panel is the last mission's.
func send_waiting() -> void:
	var whose := learner()
	_take_over(whose)
	if _emptying or whose == "" or _waiting(whose).is_empty():
		return
	_emptying = true
	for key in _waiting(whose).map(func(i) -> String: return i.key):
		var who := _signed_in()
		if who.learner != whose:
			break
		# As it's on the list now: while an older one went out, the mission that
		# has just ended can have sent this one itself, or given it its session.
		var waiting := _waiting(whose)
		var at := waiting.find_custom(func(i) -> bool: return i.key == key)
		if at < 0 or _sending.has(key):
			continue
		if (await _send(who, key, waiting[at].result)).get("later", false):
			break
	_emptying = false
	# Somebody else signed in meanwhile: theirs next.
	if learner() != whose:
		send_waiting()


# ---------------------------------------------------------------- the waiting list

func _list(whose: String) -> LocalSaveBackend:
	return LocalSaveBackend.new(CloudSync.file_for(queue_path_format, whose))


## The learner's scores still to send: [{key, result}], oldest first.
func _waiting(whose: String) -> Array:
	var data := _list(whose).load_data()
	var items = data.get("results")
	if str(data.get("learner", "")) != whose or typeof(items) != TYPE_ARRAY:
		return []
	items = items.filter(func(i) -> bool:
		return typeof(i) == TYPE_DICTIONARY and typeof(i.get("key")) == TYPE_STRING and typeof(i.get("result")) == TYPE_DICTIONARY and i.result.has("module"))
	for item in items:
		for field in ["score", "duration_s", "attempts"]:
			item.result[field] = int(item.result.get(field, 0))  # JSON reads them as floats
		item.result.duration_s = mini(item.result.duration_s, LONGEST_RUN_S)  # an older game kept it as it was
	return items


## The missions a learner has results waiting for, each with its best score there.
func waiting_missions(whose: String) -> Dictionary:
	var out := {}
	for item in _waiting(whose):
		var id := str(item.result.module)
		out[id] = maxi(out.get(id, 0), item.result.score)
	return out


## Puts a result on the list, or updates it there (its session).
func _write_down(whose: String, key: String, result: Dictionary) -> void:
	var items := _waiting(whose)
	var at := items.find_custom(func(i) -> bool: return i.key == key)
	if at >= 0:
		items[at].result = result
	else:
		items.append({"key": key, "result": result})
	_keep_list(whose, items.slice(-queue_max))


func _cross_off(whose: String, key: String) -> void:
	_ended.erase(key)
	_keep_list(whose, _waiting(whose).filter(func(i) -> bool: return i.key != key))
	queue_changed.emit(whose)


func _keep_list(whose: String, items: Array) -> void:
	var list := _list(whose)
	if items.is_empty():
		list.clear()
		return
	list.save_data({"learner": whose, "results": items})
	# An older list would bring back what's been crossed off.
	list.drop_backup()


## What waits for the uids staff joined into this account is this account's now.
## Each keeps its key and its session, so one that did get through isn't counted
## again, and a move cut short is only done again.
func _take_over(whose: String) -> void:
	var account := _account()
	if account == null or not account.is_signed_in():
		return
	for old in account.joined_uids:
		var moved := []
		for item in _waiting(old):
			if _sending.has(item.key):
				continue
			_write_down(whose, item.key, item.result)
			# Not when the device is full: then it stays where it was.
			if _waiting(whose).any(func(i) -> bool: return i.key == item.key):
				moved.append(item.key)
		# Once, with nothing left as a rule: a nearly full device can still delete a
		# list it couldn't write again, and one that stays would be moved again.
		if not moved.is_empty():
			_keep_list(old, _waiting(old).filter(func(i) -> bool: return i.key not in moved))


## Who the scores go to: {account, api, learner, shown, problem}, with the problem
## "" when signed in, or why not. The learner is "" for nobody.
func _signed_in() -> Dictionary:
	var account := _account()
	if account == null:
		return {"learner": ""}
	return {"account": account, "api": account.api, "learner": account.uid, "shown": account.shown_uid(),
		"problem": "" if account.is_signed_in() else account.why_ran_out()}


## Still the same learner. OcsAccount has one TrainingApi whose login changes
## with the player, so a retry after signing out would go to the wrong one.
func _still(who: Dictionary) -> bool:
	var account := _account()
	return account != null and account.uid == who.learner and account.is_signed_in()


func _is_practice() -> bool:
	return _manager == null or bool(_manager.mission.get("practice", false))


static func _setting(env: String, file: ConfigFile, key: String, fallback: String) -> String:
	var value := OS.get_environment(env)
	if value != "":
		return value
	return str(file.get_value("api", key, fallback))
