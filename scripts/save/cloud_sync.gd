extends Node
## Keeps the game's save in step with the signed-in OCS account (Phase 16), on
## vr-backend's GET and PUT /api/vr/profile. A child of SaveService.
##
## The save on this device stays the one the game reads and writes, so the game
## never waits on the network and plays the same offline. This only copies it:
## - Signing in switches to that learner's own save on this device
##   (user://ocsvr_save_<uid>.json). The first time, it starts from the save of
##   whoever played without signing in, so progress made before signing in
##   comes along. Then it syncs.
## - Every save is sent up after it's written (one at a time; a save made while
##   one is on its way goes up next).
## - Signing out goes back to the save of playing without an account.
##
## Syncing compares both sides with the last time they matched (kept in the
## learner's sync file): only the server changed, take its save; only this
## device changed, send ours; both changed (two devices), merge(), keep and
## send the merged save. A 409 from the server (a newer save came in meanwhile)
## merges that one and sends again. Can't reach the server: keep playing on the
## local save, and sync on the next save or sign-in.
##
## The game keeps playing while a request is on its way, so: this device's save
## is looked at once the server's reply is in; what's remembered as sent is the
## save as it was when it went; and a reply that comes after signing out (or
## into another account) is dropped. Taking or merging the account's save never
## changes this device's own settings (DEVICE_SETTINGS), like the desk line-up.

const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const DeskAnchor := preload("res://scripts/desk_anchor.gd")
## Settings about this device, not the player, so they never come from another
## device's save: the desk line-up is two points in this headset's own tracking
## space (desk_anchor.gd), which mean nothing on another headset.
const DEVICE_SETTINGS := [DeskAnchor.SETTING]

## A sync finished: ok, and a line for the player ("Saved to your OCS account").
signal synced(ok: bool, message: String)

## Where each learner's save and sync file go on this device.
var save_path_format := "user://ocsvr_save_%s.json"
var sync_path_format := "user://ocsvr_sync_%s.cfg"
## The save of playing without an account.
var guest_path := LocalSaveBackend.DEFAULT_PATH
## The last line for the player, for the Log in page.
var status := ""

var _account: Node
var _busy := false
var _again := false


func _ready() -> void:
	# SaveService loads before the OcsAccount autoload, so look for it a frame later.
	_connect.call_deferred()


func _connect() -> void:
	_account = get_node_or_null("/root/OcsAccount")
	if _account and not _account.changed.is_connected(_on_account_changed):
		_account.changed.connect(_on_account_changed)
		if _account.is_signed_in():
			_on_account_changed()


func saves() -> Node:
	return get_parent()


## Signed in: that learner's save on this device, then sync. Signed out: back
## to playing without an account.
func _on_account_changed() -> void:
	if _account and _account.is_signed_in():
		var path: String = save_path_format % _account.uid
		if not FileAccess.file_exists(path) and FileAccess.file_exists(guest_path):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(guest_path), ProjectSettings.globalize_path(path))
		saves().use_backend(LocalSaveBackend.new(path))
		saves().profile.learner_uid = _account.uid
		await sync_now()
	else:
		saves().use_backend(LocalSaveBackend.new(guest_path))
		status = ""


## Called after every save: send it up (or queue it behind one on its way).
func pushed_save() -> void:
	if _account and _account.is_signed_in():
		await sync_now()


## Brings this device and the account into step (see the top of this file).
func sync_now() -> void:
	if _busy:
		_again = true
		return
	_busy = true
	await _sync()
	_busy = false
	if _again:
		_again = false
		await sync_now()


func _sync() -> void:
	if _account == null or not _account.is_signed_in():
		return
	# The player can save, sign out or switch accounts while a request is on its
	# way: whose sync this is, so it stops if that changes, and this device's
	# save is read after the reply, so a save made meanwhile counts.
	var uid: String = _account.uid
	var kept := _kept(uid)
	var remote: Dictionary = await _account.api.get_profile()
	if not _still(uid):
		return
	if remote.has("error") and remote.get("code") != 404:
		_say(false, _refused(remote, "Saved on this device; can't reach your OCS account right now."))
		return
	var local: Dictionary = saves().profile
	if remote.has("error"):
		await _send(uid, local, "")
		return
	var local_changed: bool = str(local.get("updated_at", "")) != str(kept.local)
	var remote_changed: bool = str(remote.get("updated_at", "")) != str(kept.remote)
	if remote_changed and not local_changed:
		_take(uid, remote)
		_say(true, "Your saved game came from your OCS account.")
	elif local_changed and not remote_changed:
		await _send(uid, local, str(remote.updated_at))
	elif remote_changed and local_changed:
		await _send(uid, _merged(uid, remote), str(remote.updated_at))
	else:
		_say(true, "Your game is saved to your OCS account.")


## Sends `data` with the server copy it was based on; a 409 merges the newer
## save the server sends back and tries once more. What's remembered as sent
## is `data` as it was when it went (the game can save again before the reply),
## and a save made meanwhile goes up next.
func _send(uid: String, data: Dictionary, seen: String, retry := true) -> void:
	var service = saves()
	var sent: String = str(data.get("updated_at", ""))
	var reply: Dictionary = await _account.api.put_profile(int(data.get("schema_version", service.SCHEMA_VERSION)), data, seen)
	if not _still(uid):
		return
	if reply.has("newer") and retry:
		await _send(uid, _merged(uid, reply.newer), str(reply.newer.get("updated_at", "")), false)
		return
	if reply.has("error"):
		_say(false, _refused(reply, "Saved on this device; your OCS account didn't take it: %s" % reply.error))
		return
	_remember(uid, str(reply.get("updated_at", "")), sent)
	if str(service.profile.get("updated_at", "")) != sent:
		_again = true
	_say(true, "Your game is saved to your OCS account.")


## The server's save becomes this device's, except the settings that are about
## this device (DEVICE_SETTINGS): those stay as they were here, or unset.
func _take(uid: String, remote: Dictionary) -> void:
	var service = saves()
	var here: Dictionary = service.profile.get("settings", {})
	service.profile = service.upgrade(remote.get("data", {}))
	for key in DEVICE_SETTINGS:
		if here.has(key):
			service.profile.settings[key] = here[key]
		else:
			service.profile.settings.erase(key)
	service.profile.learner_uid = uid
	service.backend.save_data(service.profile)
	service.profile_changed.emit()
	_remember(uid, str(remote.updated_at), str(service.profile.get("updated_at", "")))


## Both changed: the merged save is kept here and returned to send.
func _merged(uid: String, remote: Dictionary) -> Dictionary:
	var service = saves()
	service.profile = merge(service.profile, service.upgrade(remote.get("data", {})))
	service.profile.learner_uid = uid
	service.save_profile(false)
	return service.profile


## Two saves of the same learner made apart (two devices), joined so nothing
## is lost: every task done on either side is done, with the best score, the
## fastest time and the newest last score; a Story chapter has every step done
## on either side, in order, and this device's place on the roadmap. Settings
## and the Open World desk are this device's (they're about this device).
static func merge(local: Dictionary, remote: Dictionary) -> Dictionary:
	var out: Dictionary = local.duplicate(true)
	out.free_play = _merge_results(local.get("free_play", {}), remote.get("free_play", {}))
	var story: Dictionary = out.get("story", {})
	var theirs: Dictionary = remote.get("story", {})
	for chapter in theirs:
		var mine: Dictionary = story.get(chapter, {"current": "", "completed": [], "results": {}})
		var other: Dictionary = theirs[chapter]
		var done: Array = Array(other.get("completed", [])).duplicate()
		for id in mine.get("completed", []):
			if not done.has(id):
				done.append(id)
		story[chapter] = {
			"current": mine.get("current", "") if str(mine.get("current", "")) != "" else other.get("current", ""),
			"completed": done,
			"results": _merge_results(mine.get("results", {}), other.get("results", {})),
		}
	out.story = story
	return out


static func _merge_results(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	for id in b:
		if not out.has(id):
			out[id] = b[id].duplicate(true)
			continue
		var x: Dictionary = out[id]
		var y: Dictionary = b[id]
		var newer: Dictionary = y if str(y.get("completed_at", "")) > str(x.get("completed_at", "")) else x
		var times := [int(x.get("best_time_s", 0)), int(y.get("best_time_s", 0))].filter(func(t) -> bool: return t > 0)
		out[id] = {
			"best_score": maxi(int(x.get("best_score", 0)), int(y.get("best_score", 0))),
			"last_score": int(newer.get("last_score", 0)),
			"attempts": maxi(int(x.get("attempts", 0)), int(y.get("attempts", 0))),
			"completions": maxi(int(x.get("completions", 0)), int(y.get("completions", 0))),
			"best_time_s": times.min() if not times.is_empty() else 0,
			"completed_at": str(newer.get("completed_at", "")),
		}
	return out


## The last time both sides matched: the server's updated_at, and this
## device's updated_at, for the learner `uid`.
func _kept(uid: String) -> Dictionary:
	var file := ConfigFile.new()
	file.load(sync_path_format % uid)
	return {"remote": str(file.get_value("sync", "remote", "")), "local": str(file.get_value("sync", "local", ""))}


func _remember(uid: String, remote: String, local: String) -> void:
	var file := ConfigFile.new()
	file.set_value("sync", "remote", remote)
	file.set_value("sync", "local", local)
	file.save(sync_path_format % uid)


## Still signed in as `uid`. A reply that comes after signing out or switching
## accounts is dropped: by then the save in use is someone else's (or the one
## of playing without an account), and nothing of `uid`'s may be written there.
func _still(uid: String) -> bool:
	return _account != null and _account.is_signed_in() and _account.uid == uid


## The line for a request the server turned down. 401 and 403 are the server
## saying no, not a network problem: a sign-in it no longer takes, or an account
## it won't keep a saved game for (vr-backend answers guest accounts with 403).
func _refused(reply: Dictionary, otherwise: String) -> String:
	match int(reply.get("code", 0)):
		401:
			return "Saved on this device; your OCS sign-in has run out. Sign out and sign in again to save online."
		403:
			return "Saved on this device; this OCS account can't save progress online."
	return otherwise


func _say(ok: bool, message: String) -> void:
	status = message
	synced.emit(ok, message)
