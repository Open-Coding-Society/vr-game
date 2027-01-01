extends Node
## The OcsAccount autoload (Phase 16): the player's own OCS account, signed in
## from the menu's Log in page. It replaces the configured account the game
## used before: scores (ScoreReporter) and the saved game (SaveService's cloud
## sync) go to whoever is signed in here.
##
## It is the student's normal OCS account: the password goes to OCS, and OCS's
## login token then says who they are to vr-backend (GET /api/id). Its uid there is
## the one everything here is kept under. It can differ from the OCS one, when an
## older OCS VR account already has that name (uid_taken).
## The login token (not the password) is kept on this device in ACCOUNT_PATH,
## so the next start is still signed in. The server's logins last a week. One it
## no longer takes is dropped, but not who it was (ran_out()): what they play
## stays in their own save, and goes up when they sign in again. On a shared
## headset the next player presses Play locally: play_locally() puts that save
## away, and last_uid remembers who can sign in again.
## An account made for OCS VR alone, from before that, stays signed in until the
## server no longer takes it. Then the game asks for the OCS account.
## Which servers: the settings in ScoreReporter (server_url and ocs_url).

const TrainingApi := preload("res://scripts/net/training_api.gd")
const ScoreReporterScript := preload("res://scripts/net/score_reporter.gd")
const Assignments := preload("res://scripts/net/assignments.gd")
const ACCOUNT_PATH := "user://ocsvr_account.cfg"
const TEST_ACCOUNT_PATH := "user://test_ocsvr_account.cfg"

## Signed in or out, or the login ran out.
signal changed

var api: TrainingApi
## What teachers assigned to whoever is signed in, a child node.
var assignments: Assignments
## The signed-in account's uid and name ("" when signed out).
var uid := "":
	set(value):
		uid = value
		api.person = value
var display_name := ""
## The OCS user ID they typed, or "" for an account made for OCS VR alone.
var ocs_uid := ""
## Somebody's older OCS VR account has their OCS user ID as its name.
var uid_taken := false
## An account that may not save online, whatever they play.
var is_guest := false
## The names staff joined into this account: what waits here under them is theirs.
var joined_uids: Array = []
## The account made for OCS VR alone that ran out here before they signed in, when
## it isn't the one they have now: its game waits on this device for staff to join.
var older_uid := ""
## Whose login ran out here, while somebody else plays without an account ("" for
## nobody), their OCS user ID and their name.
var last_uid := ""
var last_ocs_uid := ""
var last_name := ""
## Where the kept login lives (tests use their own file).
var account_path := ACCOUNT_PATH
## True while a sign-in waits for the server.
var signing_in := false
## Counts sign-ins and sign-outs, so a sign-in answered after a sign-out is dropped.
var _turn := 0
## True while /api/id is asked who a kept login is.
var _looking_up := false


func _ready() -> void:
	api = TrainingApi.new()
	api.name = "TrainingApi"
	add_child(api)
	api.base_url = ScoreReporterScript.server_url()
	api.ocs_url = ScoreReporterScript.ocs_url()
	api.refused.connect(_on_refused)
	api.changed_person.connect(_on_changed_person)
	assignments = Assignments.new()
	assignments.name = "Assignments"
	add_child(assignments)
	# A test or a tool (godot --script) is never the player: it gets a file of its
	# own, or its scores would go to whoever is signed in on this computer.
	if get_tree().get_script():
		account_path = TEST_ACCOUNT_PATH
	else:
		restore()


func is_signed_in() -> bool:
	return uid != "" and api.token != ""


## The login ran out: `uid` is still whose game this is, but nothing can be
## sent until they sign in again.
func ran_out() -> bool:
	return uid != "" and api.token == ""


## The learner to offer "Sign in again" to, by the user ID they know, or "".
func can_sign_in_again() -> String:
	return shown_uid() if ran_out() else (last_ocs_uid if last_ocs_uid != "" else last_uid)


## The user ID they know: their OCS one.
func shown_uid() -> String:
	return ocs_uid if ocs_uid != "" else uid


## The login that ran out was for an account made for OCS VR alone: only an OCS
## account can sign in now.
func needs_ocs_account() -> bool:
	return ocs_uid == "" if ran_out() else last_uid != "" and last_ocs_uid == ""


## A 403 for the player: the server's reason, or what it means for a guest.
func why_not_allowed(why: String) -> String:
	return "Guest accounts can't save online." if is_guest else why


## Why nothing can be sent now that the login ran out, for the player.
func why_ran_out() -> String:
	return "OCS VR now uses your normal OCS account. Sign in with that one." if needs_ocs_account() \
		else "Your sign-in ran out. Sign in again to send it."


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
	last_ocs_uid = ocs_uid
	last_name = display_name
	_is_now({})
	changed.emit()


## Signs in. Returns "" when signed in, or why not (shown on the Log in page).
## One at a time: a second press while one waits changes nothing.
func sign_in(new_uid: String, password: String) -> String:
	if signing_in:
		return "Still signing in. Give it a moment."
	if new_uid.strip_edges() == "" or password == "":
		return "Type your OCS user ID and password."
	signing_in = true
	_turn += 1
	var turn := _turn
	# On an api of its own: the new login and the new uid come into use
	# together, so nothing of the last learner's ever goes out on this login.
	var login := TrainingApi.new()
	login.base_url = api.base_url
	login.ocs_url = api.ocs_url
	login.transport = api.transport
	var why: String = await login.sign_in(new_uid.strip_edges(), password)
	var me := {}
	if why == "":
		me = await login.who_am_i()
		why = _why_not(me)
	var token := login.token
	login.free()
	if turn != _turn:
		return ""  # called off: signed out, or playing locally
	signing_in = false
	if why != "":
		return why
	var before := older_uid if ran_out() and uid == me.uid else ""
	if needs_ocs_account():
		before = uid if ran_out() else last_uid
	_is_now(me)
	ocs_uid = new_uid.strip_edges()
	older_uid = before if before != uid else ""
	last_uid = ""
	last_ocs_uid = ""
	last_name = ""
	api.token = token
	api.kind = TrainingApi.OCS
	_keep()
	changed.emit()
	return ""


## Why somebody OCS has just signed in still isn't signed in here, or "".
func _why_not(me: Dictionary) -> String:
	if not me.has("error"):
		return "" if _has_uid(me) else "The OCS VR server sent something the game can't read. Try again in a few minutes."
	match int(me.get("code", 0)):
		401:
			return "Your password is right, but the OCS VR server didn't take the sign-in. Try again in a few minutes."
		403:
			return TrainingApi.not_allowed(str(me.error))
	return "Your password is right. " + str(me.error)


static func _has_uid(me: Dictionary) -> bool:
	return typeof(me.get("uid")) == TYPE_STRING and me.uid != ""


## Who is signed in, as vr-backend's /api/id says it ({} for nobody).
func _is_now(me: Dictionary) -> void:
	uid = str(me.get("uid", ""))
	display_name = me.name if me.get("name") is String and me.name != "" else uid
	uid_taken = me.get("uid_taken") is bool and me.uid_taken
	is_guest = me.get("role") is String and me.role == "Guest"
	_joined_now(me.get("joined_uids"))
	if me.is_empty():
		ocs_uid = ""
	if me.is_empty() or older_uid == uid:
		older_uid = ""


func sign_out() -> void:
	var was := uid != "" or last_uid != ""
	_turn += 1
	signing_in = false
	api.token = ""
	_is_now({})
	last_uid = ""
	last_ocs_uid = ""
	last_name = ""
	_drop_file()
	if was:
		changed.emit()


## The login opens their whole OCS account, so its file must be gone. Another
## program can have it open (a virus scan): then it's emptied, or tried again.
func _drop_file() -> void:
	while api.token == "" and uid == "" and FileAccess.file_exists(account_path):
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(account_path)) == OK:
			return
		if ConfigFile.new().save(account_path) == OK:
			return
		await get_tree().create_timer(1.0).timeout


func _joined_now(uids) -> void:
	joined_uids = uids.filter(func(old) -> bool: return typeof(old) == TYPE_STRING and old not in ["", uid]) if uids is Array else []


## Picks up a login kept from the last run and checks it with the server, which
## may know them by another uid by now (staff joined two accounts). Can't reach
## the server: stay signed in, and the cloud sync tries again later.
func restore() -> void:
	var file := ConfigFile.new()
	if file.load(account_path) != OK:
		return
	api.token = str(file.get_value("account", "token", ""))
	# A file from before OCS accounts doesn't say which kind it is.
	api.kind = TrainingApi.OCS if str(file.get_value("account", "kind", "")) == TrainingApi.OCS else TrainingApi.VR
	uid = str(file.get_value("account", "uid", ""))
	display_name = str(file.get_value("account", "name", uid))
	ocs_uid = str(file.get_value("account", "ocs_uid", ""))
	uid_taken = str(file.get_value("account", "uid_taken", false)) == "true"
	older_uid = str(file.get_value("account", "older_uid", ""))
	# Kept too: a move the game was closed in the middle of goes on without the server.
	_joined_now(file.get_value("account", "joined_uids", []))
	var token := api.token
	if token != "" and uid != "":
		_looking_up = true
		var me: Dictionary = await api.who_am_i()  # a login it no longer takes: _on_refused
		_looking_up = false
		if api.token != token:
			return
		if _has_uid(me):
			_now_known_as(me)
	changed.emit()


## The server knows the login by another uid by now: ask who that is.
func _on_changed_person(token: String) -> void:
	if token != api.token or _looking_up:
		return
	_looking_up = true
	var me: Dictionary = await api.who_am_i()
	_looking_up = false
	if api.token == token and _has_uid(me) and me.uid != uid:
		_now_known_as(me)
		changed.emit()


## The server's word on a login that was already in use here. Under another uid that
## staff didn't join, what's kept under the last one waits for them to.
func _now_known_as(me: Dictionary) -> void:
	var before := uid
	_is_now(me)
	if before != uid and before not in joined_uids:
		older_uid = before
	_keep()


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
	file.set_value("account", "ocs_uid", ocs_uid)
	file.set_value("account", "uid_taken", uid_taken)
	file.set_value("account", "older_uid", older_uid)
	file.set_value("account", "joined_uids", joined_uids)
	file.set_value("account", "kind", api.kind)
	file.set_value("account", "token", api.token)
	# Not again at every start: a full disk then would cost them the login.
	if FileAccess.get_file_as_string(account_path) != file.encode_to_text():
		file.save(account_path)
