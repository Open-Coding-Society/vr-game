extends Node
## Keeps the game's save in step with the signed-in OCS account (Phase 16), on
## vr-backend's GET and PUT /api/vr/profile. A child of SaveService.
##
## The save on this device stays the one the game reads and writes, so the game
## never waits on the network and plays the same offline. This only copies it:
## - Signing in switches to that learner's own save on this device
##   (user://ocsvr_save_<uid>.json), then syncs. A sign-in that has run out
##   (OcsAccount.ran_out) stays on that save, without the sync.
## - What was played without an account goes into the first account that signs
##   in on this device, once (_bring_guest). Then that save starts fresh, so
##   nobody gets somebody else's progress.
## - Every save is sent up after it's written (one at a time; a save made while
##   one is on its way goes up next). One that couldn't go up is tried again
##   after a while.
## - What this device has under a uid that staff joined into the account
##   (OcsAccount.joined_uids) goes into its save, once (_bring_joined).
## - Signing out goes back to the save of playing without an account.
##
## Syncing compares both sides with the last time they matched (kept in the
## learner's sync file). Only this device changed: send ours. The server
## changed: merge() the two, and send that when this device had something the
## account doesn't, so a result is only ever lost to a reset. A 409 from the
## server (a newer save came in meanwhile) merges that one and sends again.
## A save on this device that's missing, damaged or older than the last match
## is never "newer": then the two are merged as on a first sign-in, where the
## account keeps its own settings, desk and place in the Story.
##
## The game keeps playing while a request is on its way, so: this device's save
## is looked at once the server's reply is in; what's remembered as sent is the
## save as it was when it went; and a reply that comes after signing out (or
## into another account) is dropped. Taking or merging the account's save never
## changes this device's own settings (DEVICE_SETTINGS), like the desk line-up.

const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const DeskAnchor := preload("res://scripts/desk_anchor.gd")
const Progress := preload("res://scripts/progress/progress.gd")
## Settings about this device, not the player, so they never come from another
## device's save: the desk line-up is two points in this headset's own tracking
## space (desk_anchor.gd), which mean nothing on another headset, and a loud
## laptop shouldn't make a headset loud.
const DEVICE_SETTINGS := [DeskAnchor.SETTING, "sound", "volume", "vibration"]
## The most to send: a little under what the server keeps (vr-backend
## model/vr_profile.py, DATA_MAX_BYTES, 256 KB).
const MAX_BYTES := 255 * 1024
## The biggest Open World desk to send. The room left is for everything else,
## which keeps growing: every task played in both modes, 400 days and the lab
## notes come to under 25 KB.
const MAX_DESK_BYTES := MAX_BYTES - 28 * 1024
const RAN_OUT := "Your OCS sign-in ran out. Your game is saved on this device; sign in again to save it online."
const NEEDS_OCS := "OCS VR now uses your normal OCS account. Your game is saved on this device; sign in with that account to save online."
const SAVED := "Your game is saved to your OCS account."

## A sync finished: ok, and a line for the player ("Saved to your OCS account").
signal synced(ok: bool, message: String)

## Where each learner's save and sync file go on this device.
var save_path_format := "user://ocsvr_save_%s.json"
var sync_path_format := "user://ocsvr_sync_%s.cfg"
## The save of playing without an account.
var guest_path := LocalSaveBackend.DEFAULT_PATH
## The last line for the player, for the Log in page ("" before the first sync ends).
var status := ""
## How long until a save that couldn't go up is tried again; twice as long each
## time, up to RETRY_MAX_S.
var retry_first_s := 30.0
const RETRY_MAX_S := 300.0

var _account: Node
var _busy := false
var _again := false
## The last sync got through: this device's save and the account's are the same.
var _in_step := false
var _retry: Timer
var _retry_s := 0.0
## The last match with the account ({uid, remote, local}) while this device
## can't save, so there's no file to keep it in (_remember).
var _match := {}


func _ready() -> void:
	_retry = Timer.new()
	_retry.one_shot = true
	_retry.timeout.connect(func() -> void: sync_now())
	add_child(_retry)
	# SaveService loads before the OcsAccount autoload, so look for it a frame later.
	_connect.call_deferred()


func _connect() -> void:
	_account = get_node_or_null("/root/OcsAccount")
	if _account and not _account.changed.is_connected(_on_account_changed):
		_account.changed.connect(_on_account_changed)
		if _account.uid != "":
			_on_account_changed()


func saves() -> Node:
	return get_parent()


## Signed in: that learner's save on this device, then sync. A sign-in that has
## run out: the same save, without the sync. Signed out: back to playing
## without an account.
func _on_account_changed() -> void:
	_retry.stop()
	_retry_s = 0.0
	status = ""
	var uid: String = _account.uid if _account else ""
	if uid == "":
		saves().use_backend(LocalSaveBackend.new(guest_path))
		return
	var path := learner_path(uid)
	# Already on this learner's save (they signed in again): keep it as it is.
	if saves().backend.path != path:
		_match = {}
		_bring_guest(uid, path)
		saves().use_backend(LocalSaveBackend.new(path))
		saves().profile.learner_uid = uid
		# Missing, damaged, or an older copy: it isn't what last matched the
		# account, so it must not go up over it.
		if str(saves().profile.updated_at) < str(_kept(uid).local):
			_forget(uid)
		if not FileAccess.file_exists(path):
			# New here: the desk line-up is about the headset, so it's already known.
			_keep_device_settings(saves().profile, LocalSaveBackend.new(guest_path).load_data().get("settings", {}))
			saves().write()
	if _account.is_signed_in():
		await sync_now()
	else:
		_say(false, _ran_out())


func _ran_out() -> String:
	return NEEDS_OCS if _account.needs_ocs_account() else RAN_OUT


## The learner's save on this device.
func learner_path(uid: String) -> String:
	return file_for(save_path_format, uid)


## Where one learner's file of a kind is. Windows takes Ana's file for ana's, so
## the second of them gets one with a fingerprint in its name.
static func file_for(format: String, uid: String) -> String:
	var own := format % _marked(uid)
	if FileAccess.file_exists(own):
		return own
	var path := format % file_id(uid)
	var there := LocalSaveBackend.new(path).peek()
	var whose = there.get("learner_uid", there.get("learner"))
	return own if whose is String and whose != uid and whose.to_lower() == uid.to_lower() else path


## Beside the learner's save, by the same name.
func _sync_path(uid: String) -> String:
	return sync_path_format % (_marked(uid) if learner_path(uid) == save_path_format % _marked(uid) else file_id(uid))


## A user ID as part of a file name: itself, or for one that can't be (a slash,
## a colon, very long) what's left of it and a fingerprint, so no two share one.
static func file_id(uid: String) -> String:
	if uid.is_valid_filename() and uid.to_utf8_buffer().size() <= 100:
		return uid
	return _marked(uid)


static func _marked(uid: String) -> String:
	return uid.left(24).validate_filename().strip_edges() + "_" + uid.sha256_text().left(16)


## The first sign-in on this device: what was played without an account goes
## into this learner's save, and the guest save starts fresh. The copy kept
## beside it (.moved) says it has happened, and still has everything. Marked as
## from nobody's account: no desk or reset stamps, so the account's own desk
## stays, and a guest's reset never clears the account's results.
func _bring_guest(uid: String, path: String) -> void:
	if _guest_is_settled():
		return
	var guest: Dictionary = saves().profile if saves().backend.path == guest_path \
		else saves().read(LocalSaveBackend.new(guest_path).load_data())
	if str(guest.updated_at) != "":
		var theirs := guest.duplicate(true)
		theirs.learner_uid = uid
		theirs.reset_at = {}
		theirs.open_world.saved_at = ""
		if not LocalSaveBackend.new(path).save_data(theirs):
			return  # the device is full: it stays the guest's, and nothing is lost
	if not LocalSaveBackend.new(guest_path + ".moved").save_data({"moved_to": uid, "save": guest}):
		return
	var fresh: Dictionary = saves().new_profile()
	_keep_device_settings(fresh, guest.settings)
	var file := LocalSaveBackend.new(guest_path)
	if file.save_data(fresh):
		file.drop_backup()


## The saves this device has for the uids staff joined into `uid`'s account: the
## same learner's, played under another name. Merged like another device's, where
## the newer save's settings and place in the Story win, but a reset of one account
## says nothing about the other, so it takes nothing away here (as in vr-backend's
## scripts/ocs_accounts.py). Only once this device has the account's own save: it can
## have been reset since. A copy stays (.moved). True when something came along.
func _bring_joined(uid: String) -> bool:
	var service = saves()
	var brought := false
	for old in _account.joined_uids:
		var file := LocalSaveBackend.new(learner_path(old))
		var data := file.load_data()
		if data.is_empty() or str(data.get("learner_uid")) != old:
			continue
		var theirs: Dictionary = service.read(data)
		if not LocalSaveBackend.new(file.path + ".moved").save_data(theirs):
			continue
		# Something changed here since that save last matched its account is newer than
		# what the server has, whenever staff joined them.
		var was := _kept(old)
		var newer: bool = str(theirs.updated_at) > str(service.profile.updated_at) or (was.remote != "" and str(theirs.updated_at) > was.local)
		theirs.reset_at = service.profile.reset_at.duplicate()
		service.profile = merge(service.profile, theirs, newer)
		service.profile.learner_uid = uid
		if service.save_profile(false):
			file.clear()
			_forget(old)
			brought = true
		service.profile_changed.emit()
		service.profile_loaded.emit()
	return brought


## The guest save has gone into an account already, or may have: before this
## rule, every account that signed in here started from it.
func _guest_is_settled() -> bool:
	if FileAccess.file_exists(guest_path + ".moved"):
		return true
	for format in [save_path_format, sync_path_format]:
		var around: PackedStringArray = format.get_file().split("%s")
		for f in DirAccess.get_files_at(format.get_base_dir()):
			if f.begins_with(around[0]) and f.ends_with(around[1]):
				return true
	return false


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
	_in_step = false
	await _sync()
	if _in_step and _bring_joined(_account.uid):
		_again = true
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
		_say(false, _refused(remote, "Saved on this device; can't reach your OCS account right now."), _worth_retrying(remote))
		return
	var local: Dictionary = saves().profile
	if remote.has("error"):
		await _send(uid, local, {"updated_at": kept.remote})
		return
	if not _is_save(remote):
		_say(false, "Saved on this device; your OCS account sent something the game can't read.", true)
		return
	var here := str(local.updated_at)
	var there := str(remote.data.get("updated_at", ""))
	# The server's stamp is in whole seconds, so two devices can share one. The
	# save's own stamp tells their saves apart.
	var remote_changed: bool = str(remote.updated_at) != kept.remote or (there != "" and kept.local != "" and there != kept.local)
	if here != kept.local and not remote_changed:
		await _send(uid, local, remote)
	elif remote_changed:
		# On a first match, or with nothing changed here, the account's side wins.
		var account_first: bool = kept.remote == "" or here == kept.local
		if here == "" or not _adds_to(merge(local, saves().read(remote.data), account_first), saves().read(remote.data)):
			_take(uid, remote)
			_say(true, "Your saved game came from your OCS account.")
		else:
			await _send(uid, _merged(uid, remote, account_first), remote, account_first)
	else:
		_say_saved(_fits(local))


## Sends `data` on top of `seen`, the server's copy it was based on; a 409
## merges the newer save the server sends back and tries once more. What's
## remembered as sent is `data` as it was when it went (the game can save again
## before the reply), and a save made meanwhile goes up next.
func _send(uid: String, data: Dictionary, seen: Dictionary, account_first := false, retry := true) -> void:
	var service = saves()
	var sent := str(data.updated_at)
	var body := data
	var whole := _fits(data)
	if not whole:
		# Too big for the server, or so big that later progress wouldn't fit.
		# Only a desk gets that big: the account keeps the desk it has, and
		# everything else still goes up.
		body = data.duplicate()
		body.open_world = service.read(seen.get("data", {})).open_world
	var reply: Dictionary = await _account.api.put_profile(int(data.schema_version), body, str(seen.get("updated_at", "")))
	if not _still(uid):
		return
	if reply.has("newer") and retry and _is_save(reply.newer):
		await _send(uid, _merged(uid, reply.newer, account_first), reply.newer, account_first, false)
		return
	if reply.has("error") or typeof(reply.get("updated_at")) != TYPE_STRING:
		_say(false, _refused(reply, "Saved on this device; your OCS account didn't take it: %s" % reply.get("error", "it sent something the game can't read")), _worth_retrying(reply))
		return
	_remember(uid, reply.updated_at, sent)
	if str(service.profile.updated_at) != sent:
		_again = true
	_say_saved(whole)


## The save is in the account, and what isn't, if anything: the desk (`whole`
## is false), or this device's own copy.
func _say_saved(whole: bool) -> void:
	if saves().problem != "":
		_say(true, "Your game is saved to your OCS account, but this device couldn't keep a copy.")
	elif not whole:
		_say(true, "Your game is saved to your OCS account. Your Open World desk is too big to go with it, so it's only on this device.")
	else:
		_say(true, SAVED)


## False when the save is too big for the account: then its desk stays here.
static func _fits(save: Dictionary) -> bool:
	return _bytes(save) <= MAX_BYTES and _bytes(save.open_world) <= MAX_DESK_BYTES


static func _bytes(value: Dictionary) -> int:
	return JSON.stringify(value).to_utf8_buffer().size()


## A saved game as the server sends it, not some other JSON (a school Wi-Fi's
## sign-in page, say).
static func _is_save(reply: Dictionary) -> bool:
	return typeof(reply.get("data")) == TYPE_DICTIONARY and typeof(reply.get("updated_at")) == TYPE_STRING and reply.updated_at != ""


## The server's save becomes this device's, except the settings that are about
## this device (DEVICE_SETTINGS): those stay as they were here, or unset.
func _take(uid: String, remote: Dictionary) -> void:
	var service = saves()
	var here: Dictionary = service.profile.settings
	service.profile = service.read(remote.data)
	_keep_device_settings(service.profile, here)
	service.profile.learner_uid = uid
	service.write()
	_remember(uid, str(remote.updated_at), str(service.profile.updated_at))
	service.profile_changed.emit()
	service.profile_loaded.emit()


## The merged save is kept here and returned to send.
func _merged(uid: String, remote: Dictionary, account_first: bool) -> Dictionary:
	var service = saves()
	service.profile = merge(service.profile, service.read(remote.data), account_first)
	service.profile.learner_uid = uid
	service.save_profile(false)
	service.profile_changed.emit()
	service.profile_loaded.emit()
	return service.profile


static func _keep_device_settings(save: Dictionary, here: Dictionary) -> void:
	for key in DEVICE_SETTINGS:
		if here.has(key):
			save.settings[key] = here[key]
		else:
			save.settings.erase(key)


## True when `merged` has something the account's save `theirs` doesn't.
static func _adds_to(merged: Dictionary, theirs: Dictionary) -> bool:
	var sides := [merged, theirs].map(func(save: Dictionary) -> String:
		var s := save.duplicate(true)
		for key in ["updated_at", "learner_uid"]:
			s.erase(key)
		for key in DEVICE_SETTINGS:
			s.settings.erase(key)
		# Through JSON once, so 5 and 5.0 are the same.
		return JSON.stringify(JSON.parse_string(JSON.stringify(s))))
	return sides[0] != sides[1]


## Two saves of the same learner made apart (two devices), joined so nothing
## is lost: every task done on either side is done, with the best score, the
## fastest time and the newest last score, and a Story chapter has every step
## done on either side, in order. Only a reset takes results away: those from
## before it, on the side that hadn't heard of it. The Open World desk is the
## one changed last. The days played, the lab notes and the endings watched are
## everything on either side. Settings and the place on the roadmap are this
## device's, or with `account_first` the account's (`remote`).
static func merge(local: Dictionary, remote: Dictionary, account_first := false) -> Dictionary:
	var out: Dictionary = local.duplicate(true)
	for key in remote:
		if not out.has(key) or (account_first and key == "settings"):
			out[key] = remote[key].duplicate(true) if typeof(remote[key]) == TYPE_DICTIONARY else remote[key]
	if account_first and remote.has("settings"):
		_keep_device_settings(out, local.get("settings", {}))
	if out.has("schema_version"):
		out.schema_version = maxi(int(local.get("schema_version", 0)), int(remote.get("schema_version", 0)))
	out.reset_at = {}
	for mode in ["story", "free_play"]:
		var last := _later(_reset(local, mode), _reset(remote, mode))
		if last != "":
			out.reset_at[mode] = last
	out.free_play = _merge_results(_since(local, local.get("free_play", {}), "free_play", out), _since(remote, remote.get("free_play", {}), "free_play", out), account_first)
	out.activity = _merge_activity(Progress.joined_days(_activity_since(local, out), local, remote.get("activity", {})), _activity_since(remote, out))
	out.open_world = _newest_desk(local.get("open_world", {}), remote.get("open_world", {}), account_first).duplicate(true)
	var mine: Dictionary = local.get("story", {})
	var theirs: Dictionary = remote.get("story", {})
	out.story = {}
	for chapter in mine.keys() + theirs.keys():
		if out.story.has(chapter):
			continue
		var a := _chapter_since(local, mine.get(chapter, {}), out)
		var b := _chapter_since(remote, theirs.get(chapter, {}), out)
		var done: Array = b.completed.duplicate()
		for id in a.completed:
			if not done.has(id):
				done.append(id)
		var first: Dictionary = b if account_first else a
		var other: Dictionary = a if account_first else b
		out.story[chapter] = _joined(other, first, {
			"current": first.current if first.current != "" else other.current,
			"completed": done,
			"results": _merge_results(a.results, b.results, account_first),
		})
	return out


## Two copies of one thing as the fields worked out from both. A newer game may
## keep more in it: those are the ones on `second`, else on `first`.
static func _joined(first: Dictionary, second: Dictionary, fields: Dictionary) -> Dictionary:
	var out := first.duplicate(true)
	out.merge(second.duplicate(true), true)
	out.merge(fields, true)
	return out


static func _later(a: String, b: String) -> String:
	return a if a > b else b


## When this side was last reset ("story" or "free_play"), or "".
static func _reset(save: Dictionary, mode: String) -> String:
	return str(save.get("reset_at", {}).get(mode, ""))


## This side's results, without those from before a reset it hadn't heard of.
static func _since(side: Dictionary, results: Dictionary, mode: String, merged: Dictionary) -> Dictionary:
	var reset := _reset(merged, mode)
	if _reset(side, mode) == reset:
		return results
	var out := {}
	for id in results:
		if str(results[id].get("completed_at", "")) > reset:
			out[id] = results[id]
	return out


## This side's chapter, the same way: steps and their results from before a
## reset go, and with none left, so does its place on the roadmap.
static func _chapter_since(side: Dictionary, chapter: Dictionary, merged: Dictionary) -> Dictionary:
	var out := chapter.duplicate()
	out.merge({"current": str(chapter.get("current", "")), "completed": chapter.get("completed", []), "results": chapter.get("results", {})}, true)
	if _reset(side, "story") == _reset(merged, "story"):
		return out
	out.results = _since(side, out.results, "story", merged)
	out.completed = out.completed.filter(func(id) -> bool: return out.results.has(id))
	if out.completed.is_empty():
		out.current = ""
	return out


## This side's activity lists. The endings watched belong to a Story, so a reset
## it hadn't heard of takes them too, unless every step it has is newer than the
## reset: then they were watched after it.
static func _activity_since(side: Dictionary, merged: Dictionary) -> Dictionary:
	var out: Dictionary = side.get("activity", {}).duplicate()
	if _reset(side, "story") == _reset(merged, "story") or not out.has("seen"):
		return out
	var story: Dictionary = side.get("story", {})
	if story.values().any(func(c: Dictionary) -> bool: return _chapter_since(side, c, merged).completed.size() < c.get("completed", []).size()):
		out.seen = out.seen.filter(func(id) -> bool: return not str(id).begins_with(Progress.FINALE))
	return out


## Every list has what's on either side, a newer game's lists too.
static func _merge_activity(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for list in a.keys() + b.keys():
		var x = a.get(list, [])
		var y = b.get(list, [])
		out[list] = Progress.tidy(list, x + y) if typeof(x) == TYPE_ARRAY and typeof(y) == TYPE_ARRAY else x if a.has(list) else y
	return out


## The desk changed last. One without a stamp (from before desks had them, or
## a guest's) loses to one with; of two without, the account's on a first
## sign-in, else this device's, but never an empty one over a real one.
static func _newest_desk(mine: Dictionary, theirs: Dictionary, account_first: bool) -> Dictionary:
	var a := str(mine.get("saved_at", ""))
	var b := str(theirs.get("saved_at", ""))
	if a != b:
		return mine if a > b else theirs
	var first := theirs if account_first else mine
	var other := mine if account_first else theirs
	return other if a == "" and first.get("layout", []).is_empty() else first


static func _merge_results(a: Dictionary, b: Dictionary, account_first := false) -> Dictionary:
	var out := a.duplicate(true)
	for id in b:
		if not out.has(id):
			out[id] = b[id].duplicate(true)
			continue
		var x: Dictionary = out[id]
		var y: Dictionary = b[id]
		var when := [str(x.get("completed_at", "")), str(y.get("completed_at", ""))]
		var newer: Dictionary = y if when[1] > when[0] or (account_first and when[1] == when[0]) else x
		var times := [int(x.get("best_time_s", 0)), int(y.get("best_time_s", 0))].filter(func(t) -> bool: return t > 0)
		out[id] = _joined(x if is_same(newer, y) else y, newer, {
			"best_score": maxi(int(x.get("best_score", 0)), int(y.get("best_score", 0))),
			"last_score": int(newer.get("last_score", 0)),
			"attempts": maxi(int(x.get("attempts", 0)), int(y.get("attempts", 0))),
			"hints": maxi(int(x.get("hints", 0)), int(y.get("hints", 0))),
			"completions": maxi(int(x.get("completions", 0)), int(y.get("completions", 0))),
			"best_time_s": times.min() if not times.is_empty() else 0,
			"completed_at": str(newer.get("completed_at", "")),
		})
	return out


## The last time both sides matched: the server's updated_at, and this
## device's updated_at, for the learner `uid`.
func _kept(uid: String) -> Dictionary:
	if _match.get("uid", "") == uid:
		return _match
	var file := ConfigFile.new()
	file.load(_sync_path(uid))
	return {"remote": str(file.get_value("sync", "remote", "")), "local": str(file.get_value("sync", "local", ""))}


## With the device not taking saves, the match is only remembered until the game
## closes: the file here is older than what the account has.
func _remember(uid: String, remote: String, local: String) -> void:
	_match = {}
	if saves().problem != "":
		_forget(uid)
		_match = {"uid": uid, "remote": remote, "local": local}
		return
	var file := ConfigFile.new()
	file.set_value("sync", "remote", remote)
	file.set_value("sync", "local", local)
	file.save(_sync_path(uid))


## The two sides are matched from scratch next time, as on a first sign-in.
func _forget(uid: String) -> void:
	DirAccess.remove_absolute(_sync_path(uid))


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
			return _ran_out()
		403:
			return "Saved on this device, not online. " + _account.why_not_allowed(str(reply.error))
	return otherwise


## The server or the way to it failed, so the same request may work later.
static func _worth_retrying(reply: Dictionary) -> bool:
	var code := int(reply.get("code", 0))
	return code == 0 or code >= 500


func _say(ok: bool, message: String, try_later := false) -> void:
	status = message
	_in_step = ok
	if try_later:
		_retry_s = minf(_retry_s * 2.0, RETRY_MAX_S) if _retry_s > 0.0 else retry_first_s
		_retry.start(_retry_s)
	elif ok:
		_retry_s = 0.0
		_retry.stop()
	synced.emit(ok, message)
