extends Node
## The OcsAccount autoload (Phase 16): the player's own OCS account, signed in
## from the menu's Log in page. It replaces the configured account the game
## used before: scores (ScoreReporter) and the saved game (SaveService's cloud
## sync) go to whoever is signed in here.
##
## Signing in is POST /api/authenticate, then GET /api/id for the uid and name.
## The login token (not the password) is kept on this device in ACCOUNT_PATH,
## so the next start is still signed in. The server's logins last a week. One it
## no longer takes is dropped, but not who it was (ran_out()): what they play
## stays in their own save, and goes up when they sign in again. On a shared
## headset the next player presses Play locally: play_locally() puts that save
## away, and last_uid remembers who can sign in again.
## Which server: the same settings as ScoreReporter (OCSVR_API_URL, or base_url
## in user://ocsvr_api.cfg, or the live backend).

const TrainingApi := preload("res://scripts/net/training_api.gd")
const ScoreReporterScript := preload("res://scripts/net/score_reporter.gd")
const Assignments := preload("res://scripts/net/assignments.gd")
const ACCOUNT_PATH := "user://ocsvr_account.cfg"

## Signed in or out, or the login ran out.
signal changed

var api: TrainingApi
## What teachers assigned to whoever is signed in, a child node.
var assignments: Assignments
## The signed-in account's uid and name ("" when signed out).
var uid := ""
var display_name := ""
## Whose login ran out here, while somebody else plays without an account ("" for
## nobody), and their name.
var last_uid := ""
var last_name := ""
## Where the kept login lives (tests use their own file).
var account_path := ACCOUNT_PATH
## True while a sign-in waits for the server.
var signing_in := false
## Counts sign-ins and sign-outs, so a sign-in answered after a sign-out is dropped.
var _turn := 0


func _ready() -> void:
	api = TrainingApi.new()
	api.name = "TrainingApi"
	add_child(api)
	api.base_url = ScoreReporterScript.server_url()
	api.refused.connect(_on_refused)
	assignments = Assignments.new()
	assignments.name = "Assignments"
	add_child(assignments)
	restore()


func is_signed_in() -> bool:
	return uid != "" and api.token != ""


## The login ran out: `uid` is still whose game this is, but nothing can be
## sent until they sign in again.
func ran_out() -> bool:
	return uid != "" and api.token == ""


## The learner to offer "Sign in again" to, or "".
func can_sign_in_again() -> String:
	return uid if ran_out() else last_uid


## Play without an account. A learner whose login ran out isn't playing any
## more: their save, and scores still to send, stay on this device for when they
## sign in again. A sign-in still waiting for the server is called off. Somebody
## who is signed in stays signed in.
func play_locally() -> void:
	if is_signed_in():
		return
	_turn += 1
	signing_in = false
	if not ran_out():
		return
	last_uid = uid
	last_name = display_name
	uid = ""
	display_name = ""
	changed.emit()


## Signs in. Returns "" when signed in, or why not (shown on the Log in page).
## One at a time: a second press while one waits changes nothing.
func sign_in(new_uid: String, password: String) -> String:
	if signing_in:
		return "Still signing in. Give it a moment."
	if new_uid.strip_edges() == "" or password == "":
		return "Type your OCS VR user ID and password."
	signing_in = true
	_turn += 1
	var turn := _turn
	# On an api of its own: the new login and the new uid come into use
	# together, so nothing of the last learner's ever goes out on this login.
	var login := TrainingApi.new()
	login.base_url = api.base_url
	login.transport = api.transport
	var why: String = await login.sign_in(new_uid.strip_edges(), password)
	var me := {}
	if why == "":
		me = await login.who_am_i()
		why = str(me.get("error", ""))
	var token := login.token
	login.free()
	if turn != _turn:
		return ""  # called off: signed out, or playing locally
	signing_in = false
	if why != "":
		return why
	uid = str(me.get("uid", new_uid.strip_edges()))
	display_name = str(me.get("name", uid))
	last_uid = ""
	last_name = ""
	api.token = token
	_keep()
	changed.emit()
	return ""


func sign_out() -> void:
	var was := uid != "" or last_uid != ""
	_turn += 1
	signing_in = false
	api.token = ""
	uid = ""
	display_name = ""
	last_uid = ""
	last_name = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(account_path))
	if was:
		changed.emit()


## Picks up a login kept from the last run and checks it with the server. Can't
## reach the server: stay signed in, and the cloud sync tries again later.
func restore() -> void:
	var file := ConfigFile.new()
	if file.load(account_path) != OK:
		return
	api.token = str(file.get_value("account", "token", ""))
	uid = str(file.get_value("account", "uid", ""))
	display_name = str(file.get_value("account", "name", uid))
	var token := api.token
	if token != "" and uid != "":
		await api.who_am_i()  # a login it no longer takes: _on_refused
		if api.token != token:
			return
	changed.emit()


## A login the server no longer takes, unless somebody has signed in or out
## since it was sent.
func _on_refused(token: String) -> void:
	if token != api.token or uid == "":
		return
	api.token = ""
	_keep()
	changed.emit()


func _keep() -> void:
	var file := ConfigFile.new()
	file.set_value("account", "uid", uid)
	file.set_value("account", "name", display_name)
	file.set_value("account", "token", api.token)
	file.save(account_path)
