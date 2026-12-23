extends Node
## The ScoreReporter autoload (build-plan step 5): sends each finished mission
## to the Flask training API, so it shows up in GET /api/learners/<uid>/progress.
##
## When the TrainingManager starts a mission, this starts a session on the
## server; when the mission is completed, it completes that session with the
## score, time and attempts. Completing with a session_id is safe to retry (the
## server returns the saved result), so a dropped Wi-Fi request is retried.
## Practice missions aren't sent.
##
## Which server and account: environment variables first, then a config file
## that stays on this computer (never commit a password):
##
##   OCSVR_API_URL, OCSVR_UID, OCSVR_PASSWORD
##   user://ocsvr_api.cfg   [api] base_url=..., uid=..., password=...
##
## Use an activated account; the backend refuses inactive and guest accounts.
##
## Phase 16: when the player has signed in from the menu (the OcsAccount
## autoload), that account is used instead, so each player's scores go to their
## own progress. The settings above remain for testing. The signed-in login is
## used through OcsAccount's own TrainingApi and never copied into this one, so
## once the player signs out the account set up here is used again.

const TrainingApi := preload("res://scripts/net/training_api.gd")
const CONFIG_PATH := "user://ocsvr_api.cfg"
## The team's live backend (vr-backend, deployed Dec 10), so a headset reaches
## it with no cable or setup. To test against a laptop's backend instead, set
## OCSVR_API_URL or base_url to LOCAL_URL (with adb reverse on the Quest).
const DEFAULT_URL := "https://vr-backend.opencodingsociety.com"
## A laptop's own backend. 127.0.0.1, not "localhost": on Windows Godot tries
## localhost over IPv6 first, and a backend running in WSL only answers on IPv4.
const LOCAL_URL := "http://127.0.0.1:8587"

## Emitted after each report: ok, plus a line for the student.
signal report_finished(ok: bool, message: String, module_id: String)

var api: TrainingApi
var uid := ""
var password := ""
## Retry settings for completing a session.
var max_tries := 3
var retry_wait_s := 1.0
## The server session for the mission being played ("" if none).
var session_id := ""

var _manager: Node
## The mission being played: who its session was started for, the session, and
## whether the server has still to answer. Each mission has its own, so a slow
## answer for the last mission never lands on this one.
var _run := {}
signal _start_done


func _ready() -> void:
	api = TrainingApi.new()
	api.name = "TrainingApi"
	add_child(api)
	load_settings()
	_manager = get_node_or_null("/root/TrainingManager")
	if _manager:
		_manager.mission_started.connect(_on_mission_started)
		_manager.module_completed.connect(_on_module_completed)


func load_settings() -> void:
	var file := ConfigFile.new()
	file.load(CONFIG_PATH)  # missing is fine: then only the environment counts
	api.base_url = server_url()
	uid = _setting("OCSVR_UID", file, "uid", "")
	password = _setting("OCSVR_PASSWORD", file, "password", "")


## The server's address: OCSVR_API_URL, else base_url in CONFIG_PATH, else DEFAULT_URL.
static func server_url() -> String:
	var file := ConfigFile.new()
	file.load(CONFIG_PATH)
	return _setting("OCSVR_API_URL", file, "base_url", DEFAULT_URL)


## The signed-in player's account (OcsAccount), or null when nobody is.
func _account() -> Node:
	var account := get_node_or_null("/root/OcsAccount")
	return account if account and account.is_signed_in() else null


func is_configured() -> bool:
	if _account():
		return true
	return uid != "" and password != ""


## "quest" on the headset, "desktop" on a laptop.
static func device_name() -> String:
	return "quest" if OS.has_feature("android") else "desktop"


func _on_mission_started(module_id: String) -> void:
	session_id = ""
	var run := {"learner": "", "session_id": "", "starting": false}
	_run = run
	if _is_practice() or not is_configured():
		return
	run.starting = true
	var who := await _signed_in()
	if who.problem == "":
		var session: Dictionary = await who.api.start_session(module_id, device_name())
		run.session_id = str(session.get("session_id", ""))
		run.learner = who.learner
		if is_same(run, _run):
			session_id = run.session_id
	run.starting = false
	_start_done.emit()


func _on_module_completed(module_id: String, score: int, duration_s: int) -> void:
	if _is_practice():
		return
	if not is_configured():
		# SaveService has the score, so this never reads as lost progress.
		report_finished.emit(false, "Score saved on this device. Sign in to keep it in your OCS account too.", module_id)
		return
	# Everything about this mission is read now: by the time the server has
	# answered, the player can be in the next one.
	var run := _run
	var result := {
		"module": module_id, "score": score, "duration_s": duration_s,
		"attempts": _manager.attempts, "device": device_name(),
		# Phase 9: which mode it was played in, an extra field the training
		# API ignores today, so Phase 16's backend can tell them apart.
		"mode": _manager.play_mode if _manager.play_mode != "" else "free_play",
	}
	while run.get("starting", false):
		await _start_done
	var who := await _signed_in()
	if who.problem != "":
		report_finished.emit(false, "Score not saved. " + who.problem, module_id)
		return
	if run.get("session_id", "") != "" and run.learner == who.learner:
		result.session_id = run.session_id
	var reply := {}
	for attempt in max_tries:
		if not _still(who):
			report_finished.emit(false, "Score not saved: %s signed out before it was sent." % who.learner, module_id)
			return
		reply = await who.api.complete_session(result)
		var code: int = reply.get("code", 200)
		# Retry only when the server couldn't be reached or failed; a 4xx won't change.
		if not reply.has("error") or (code != 0 and code < 500):
			break
		if attempt < max_tries - 1 and retry_wait_s > 0:
			await get_tree().create_timer(retry_wait_s * (attempt + 1)).timeout
	if reply.has("error"):
		report_finished.emit(false, "Score not saved. " + reply.error, module_id)
	else:
		report_finished.emit(true, "Score saved to %s's progress." % reply.get("learner_id", who.learner), module_id)


## Who the scores go to, signing in if needed: {api, learner, problem}, with
## the problem "" when signed in, or why not.
func _signed_in() -> Dictionary:
	var account := _account()
	if account:
		return {"api": account.api, "learner": account.uid, "problem": ""}
	var problem := "" if api.token != "" else await api.sign_in(uid, password)
	return {"api": api, "learner": uid, "problem": problem}


## Still the same learner. OcsAccount has one TrainingApi whose login changes
## with the player, so a retry after signing out would go to the wrong one.
func _still(who: Dictionary) -> bool:
	var account := _account()
	return account.uid == who.learner if account else who.api == api


func _is_practice() -> bool:
	return _manager == null or bool(_manager.mission.get("practice", false))


static func _setting(env: String, file: ConfigFile, key: String, fallback: String) -> String:
	var value := OS.get_environment(env)
	if value != "":
		return value
	return str(file.get_value("api", key, fallback))
