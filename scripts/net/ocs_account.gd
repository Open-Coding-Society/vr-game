extends Node
## The OcsAccount autoload (Phase 16): the player's own OCS account, signed in
## from the menu's Log in page. It replaces the configured account the game
## used before: scores (ScoreReporter) and the saved game (SaveService's cloud
## sync) go to whoever is signed in here.
##
## Signing in is POST /api/authenticate, then GET /api/id for the uid and name.
## The login token (not the password) is kept on this device in ACCOUNT_PATH,
## so the next start is still signed in; a token the server no longer takes
## signs the player out. Which server: the same settings as ScoreReporter
## (OCSVR_API_URL, or base_url in user://ocsvr_api.cfg, or the local default).

const TrainingApi := preload("res://scripts/net/training_api.gd")
const ScoreReporterScript := preload("res://scripts/net/score_reporter.gd")
const ACCOUNT_PATH := "user://ocsvr_account.cfg"

## Signed in or out (also when a kept login is found to be expired).
signal changed

var api: TrainingApi
## The signed-in account's uid and name ("" when signed out).
var uid := ""
var display_name := ""
## Where the kept login lives (tests use their own file).
var account_path := ACCOUNT_PATH


func _ready() -> void:
	api = TrainingApi.new()
	api.name = "TrainingApi"
	add_child(api)
	api.base_url = ScoreReporterScript.server_url()
	restore()


func is_signed_in() -> bool:
	return uid != "" and api.token != ""


## Signs in. Returns "" when signed in, or why not (shown on the Log in page).
func sign_in(new_uid: String, password: String) -> String:
	if new_uid.strip_edges() == "" or password == "":
		return "Type your OCS user ID and password."
	var why: String = await api.sign_in(new_uid.strip_edges(), password)
	if why != "":
		api.token = ""
		return why
	var me: Dictionary = await api.who_am_i()
	if me.has("error"):
		api.token = ""
		return str(me.error)
	uid = str(me.get("uid", new_uid))
	display_name = str(me.get("name", uid))
	_keep()
	changed.emit()
	return ""


func sign_out() -> void:
	var was := is_signed_in()
	api.token = ""
	uid = ""
	display_name = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(account_path))
	if was:
		changed.emit()


## Picks up a login kept from the last run and checks it with the server: a
## token it no longer takes (401) signs out. Can't reach the server: stay
## signed in, and the cloud sync tries again on the next save.
func restore() -> void:
	var file := ConfigFile.new()
	if file.load(account_path) != OK:
		return
	api.token = str(file.get_value("account", "token", ""))
	uid = str(file.get_value("account", "uid", ""))
	display_name = str(file.get_value("account", "name", uid))
	if not is_signed_in():
		return
	var me: Dictionary = await api.who_am_i()
	if me.get("code", 200) == 401:
		sign_out()
		return
	changed.emit()


func _keep() -> void:
	var file := ConfigFile.new()
	file.set_value("account", "uid", uid)
	file.set_value("account", "name", display_name)
	file.set_value("account", "token", api.token)
	file.save(account_path)
