extends Node
## The missions a teacher assigned to the signed-in learner, from GET
## /api/vr/assignments (vr-backend), for the menus and the success panel.
##
## A child of OcsAccount, as the cloud sync is one of SaveService, and not an
## autoload: the list is one account's, goes out on its login, and must be gone
## the moment that account is. Two headsets in a test then have a list each.
##
## It asks after a sign-in, when the menu opens, once a minute while the menu is
## open, and each time a result has really been saved (also one that waited
## offline). One request at a time, and none while a mission is being played.
##
## The last good answer is kept on this device, one file per learner (like the
## scores still to send), so it's there offline. It never goes in the saved game.
## An older server without this (404) or an account that can't have any (403)
## means there are none. Anything else that isn't an answer leaves the last list,
## which then says when it's from (is_old).
##
## Whatever the server sends is checked field by field: what can't be read is
## left out, and a mission this game doesn't have is skipped. The words are in
## data/assignments.json.

const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const CloudSync := preload("res://scripts/save/cloud_sync.gd")
const LocalTime := preload("res://scripts/net/local_time.gd")
const WORDS := "res://data/assignments.json"
## How often to ask while the menu is open (seconds).
const EVERY_S := 60.0
## The most to show, and how many of the server's to look through for them.
const MOST := 100
const MOST_READ := 1000
## The longest a teacher's words get (the website's own limits).
const CLASS_MAX := 80
const NOTE_MAX := 280
const STATUSES := ["todo", "started", "below", "done", "late"]
const FINISHED := ["done", "late"]
## Closer than this, the due date is said as the time left.
const SOON_S := 12 * 3600

## What there is to show changed.
signal changed
## A minute went by with the menu open: "Due in 2 hours" may read differently.
signal minute

## What's assigned: [{id, mission_id, class_name, note, min_score, due_at, status,
## best_score (-1 for none), due (unix, -1 for none)}], as the server orders them
## (soonest due first), with the finished ones at the end.
var items: Array = []
## There are more than the MOST in `items`.
var more := false
## The missions with a result still to send, with the best score waiting.
var waiting := {}
## When the server last answered, by its own clock (unix), or 0.
var checked_at := 0.0
## Where each learner's last answer is kept.
var list_path_format := "user://ocsvr_assigned_%s.json"
## The device's clock, its ticks and its time zone. Tests set their own.
var now: Callable = Time.get_unix_time_from_system
var ticks: Callable = Time.get_ticks_msec
var zone: Callable = Time.get_time_zone_from_system

var _account: Node
var _reporter: Node
var _timer: Timer
## Whose list this is.
var _uid := ""
## How far the server's clock was ahead of this device's at the last answer
## (seconds), and this device's {ticks, clock} then. {} for an earlier run's.
var _ahead := 0.0
var _answered := {}
## The missions whose results were saved since the list was last asked for, with
## their best score, and the ones saved before that, until the answer is in. The
## list doesn't know of them yet.
var _saved := {}
var _saved_before := {}
## The list is from before: kept on this device, or the last try got no answer.
var _failed := false
var _busy := false
var _again := false
var _menu: Node
var _showed = null
static var _words := {}


func _ready() -> void:
	_account = get_parent()
	_timer = Timer.new()
	_timer.wait_time = EVERY_S
	_timer.timeout.connect(_on_minute)
	add_child(_timer)
	_account.changed.connect(_on_account_changed)
	_reporter = get_node_or_null("/root/ScoreReporter")
	if _reporter:
		_reporter.result_saved.connect(_on_result_saved)
		_reporter.queue_changed.connect(_on_queue_changed)


## The menu is open: ask now, and once a minute until it's closed.
func menu_opened(menu: Node) -> void:
	_menu = menu
	_timer.start()
	_follow_account()
	_look_at_the_queue()
	_say_if_changed()
	ask()


func menu_closed(menu: Node) -> void:
	if _menu == menu:
		_menu = null
		_timer.stop()


## Asks the server. Asked again meanwhile (another result was saved, somebody
## else signed in), it asks once more when this answer is in.
func ask() -> void:
	if not _account.is_signed_in() or _is_playing():
		return
	if _busy:
		_again = true
		return
	_busy = true
	_saved_before = _best_of(_saved_before, _saved)
	_saved = {}
	var whose: String = _account.uid
	var reply: Dictionary = await _account.api.get_assignments()
	_busy = false
	# An answer for somebody who has gone is nobody's.
	if whose == _account.uid and whose == _uid:
		_take(reply)
	if _again:
		_again = false
		ask()


## True when the list is from an earlier time: the server can't be reached, or
## the login ran out.
func is_old() -> bool:
	return checked_at > 0.0 and (_failed or not _account.is_signed_in())


# ---------------------------------------------------------------- what to say

## The one to offer first: the soonest due that isn't finished, and has no result
## on its way to finish it. {} for none.
func next_up() -> Dictionary:
	for item in items:
		if not is_finished(item) and not is_as_good_as_done(item):
			return item
	return {}


static func is_finished(item: Dictionary) -> bool:
	return item.status in FINISHED


func is_waiting(item: Dictionary) -> bool:
	return waiting.has(item.mission_id)


## A result good enough for it is on its way, or saved and not on the list yet.
func is_as_good_as_done(item: Dictionary) -> bool:
	return _best_of(waiting, _best_of(_saved_before, _saved)).get(item.mission_id, -1) >= item.min_score


func title_of(item: Dictionary) -> String:
	return str(_registry().mission(item.mission_id).title)


## "Assigned: Add a switch. Due Friday 3:00 PM."
func next_text(item: Dictionary) -> String:
	return say("next_due" if item.due >= 0.0 else "next", {"title": title_of(item), "due": due_text(item, false)})


func status_text(item: Dictionary) -> String:
	if not is_finished(item):
		if is_waiting(item):
			return say("waiting")
		if _saved.has(item.mission_id) or _saved_before.has(item.mission_id):
			return say("sent")
	return say(item.status, {"needed": item.min_score})


## What pressing it does: "Start", "Try again" or "Play again".
func action_text(item: Dictionary) -> String:
	if is_finished(item) or is_as_good_as_done(item):
		return say("play_again")
	return say("try_again" if item.status == "below" or status_text(item) in [say("waiting"), say("sent")] else "start")


## When it's due, on the player's own clock and by the server's idea of now.
## `kindly` adds that work past its date can still be done, while it isn't done and
## no result is on its way to finish it.
func due_text(item: Dictionary, kindly := true) -> String:
	if item.due < 0.0:
		return say("no_due")
	var left: float = item.due - server_now()
	var words := {"day": _day(item.due), "clock": _clock(item.due)}
	if left < 0.0:
		return say("still_open" if kindly and not is_finished(item) and not is_as_good_as_done(item) else "was_due", words)
	if left < SOON_S and not is_finished(item):
		words.left = _count(int(left / 3600.0), "hour") if left >= 3600.0 else _count(maxi(1, int(left / 60.0)), "minute")
		return say("due_soon", words)
	return say("due", words)


## "Last checked 3:12 PM. ...", and what will bring the page up to date.
func checked_text() -> String:
	var day := _day(checked_at)
	return say("checked_ran_out" if _account.ran_out() else "checked", {"when": _clock(checked_at) if day == say("today") else "%s %s" % [day, _clock(checked_at)]})


## For the success panel, once the server has the result: that the teacher sees
## it, or the score they asked for when this one is under it. "" when the mission
## isn't assigned.
func result_text(mission_id: String, score: int) -> String:
	var here := items.filter(func(item) -> bool: return item.mission_id == mission_id)
	if here.is_empty():
		return ""
	var asked := 0
	for item in here:
		if not is_finished(item):
			asked = maxi(asked, item.min_score)
	return say("teacher_sees") if score >= asked else say("teacher_asked", {"needed": asked, "score": score})


## How slow this device's clock was when the server last answered (seconds; under
## 0 is fast).
func clock_behind() -> float:
	return _ahead


## The server's time now: its last answer's, and the time since then. In a run of
## the game that has had no answer, by the device's clock.
func server_now() -> float:
	if _answered.is_empty():
		return now.call() + _ahead
	return _answered.clock + _ahead + LocalTime.gone_by((ticks.call() - _answered.ticks) / 1000.0, now.call() - _answered.clock, _ahead)


static func say(key: String, values := {}) -> String:
	if _words.is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(WORDS))
		_words = data.texts if data is Dictionary and data.get("texts") is Dictionary else {"": ""}
	return str(_words.get(key, key)).format(values)


## "3:12 PM"
func _clock(unix: float) -> String:
	var t := LocalTime.local(unix, zone.call(), server_now())
	return "%d:%02d %s" % [(t.hour + 11) % 12 + 1, t.minute, "AM" if t.hour < 12 else "PM"]


## The day as somebody would say it: today, Friday, or Friday, Jan 8.
func _day(unix: float) -> String:
	var then := LocalTime.local(unix, zone.call(), server_now())
	var today := LocalTime.local(server_now(), zone.call(), server_now())
	var away: int = then.days - today.days
	if away in [-1, 0, 1]:
		return say(["yesterday", "today", "tomorrow"][away + 1])
	var day: String = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][then.weekday]
	if absi(away) < 7:
		return day
	var date := "%s, %s %d," % [day, ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][then.month - 1], then.day]
	return date if absi(away) < 300 else "%s %d," % [date, then.year]


static func _count(n: int, what: String) -> String:
	return "%d %s%s" % [n, what, "" if n == 1 else "s"]


# ---------------------------------------------------------------- keeping up

func _on_account_changed() -> void:
	_follow_account()
	_say_if_changed()
	ask()


## The list belongs to one learner: with another one (or nobody) it's put away at
## once, and theirs comes from this device until the server answers.
func _follow_account() -> void:
	if _account.uid == _uid:
		return
	_uid = _account.uid
	items = []
	more = false
	waiting = {}
	checked_at = 0.0
	_ahead = 0.0
	_answered = {}
	_saved = {}
	_saved_before = {}
	_failed = false
	if _uid != "":
		_load()
		_look_at_the_queue()


func _on_result_saved(learner: String, module_id: String, score: int) -> void:
	if learner != _uid or _uid == "":
		return
	_saved = _best_of(_saved, {module_id: score})
	_look_at_the_queue()
	_say_if_changed()
	ask()


func _on_queue_changed(learner := _uid) -> void:
	if learner == _uid:
		_look_at_the_queue()
		_say_if_changed()


## Missions with their best score, from two lists of them.
static func _best_of(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for id in b:
		out[id] = maxi(b[id], a.get(id, 0))
	return out


func _on_minute() -> void:
	ask()
	minute.emit()


func _is_playing() -> bool:
	var manager := get_node_or_null("/root/TrainingManager")
	return _menu == null and manager != null and manager.state in [manager.State.INTRO, manager.State.ACTIVE]


func _look_at_the_queue() -> void:
	waiting = _reporter.waiting_missions(_uid) if _reporter and _uid != "" else {}


func _say_if_changed() -> void:
	var shows := [_uid, items, more, waiting, _best_of(_saved_before, _saved), is_old(), checked_at if is_old() else 0.0]
	if shows != _showed:
		_showed = shows
		changed.emit()


func _take(reply: Dictionary) -> void:
	var list = reply.get("assignments")
	if not reply.has("error") and typeof(list) == TYPE_ARRAY:
		_failed = false
		_show(read_list(list, _registry()))
		var there := LocalTime.from_utc(reply.get("server_time"))
		_answered = {"ticks": ticks.call(), "clock": now.call()}
		_ahead = there - _answered.clock if there >= 0.0 else 0.0
		_saved_before = {}
		checked_at = server_now()
		_keep()
	elif int(reply.get("code", 0)) in [403, 404]:
		_failed = false
		_show([])
		checked_at = 0.0
		_saved_before = {}
		_forget()
	else:
		_failed = true
	_look_at_the_queue()
	_say_if_changed()


func _registry() -> RefCounted:
	return get_node("/root/TrainingManager").registry


func _show(list: Array) -> void:
	more = list.size() > MOST
	items = list.slice(0, MOST)


## The server's (or the kept file's) lines as `items`, however many.
static func read_list(list: Array, registry: RefCounted) -> Array:
	var open := []
	var finished := []
	for line in list.slice(0, MOST_READ):
		if typeof(line) != TYPE_DICTIONARY or typeof(line.get("mission_id")) != TYPE_STRING or registry.mission(line.mission_id).is_empty():
			continue
		var item := {
			"id": _number(line.get("id"), 0, 0x7fffffff, 0),
			"mission_id": line.mission_id,
			"class_name": _plain(line.get("class_name"), CLASS_MAX),
			"note": _plain(line.get("note"), NOTE_MAX),
			"min_score": _number(line.get("min_score"), 0, 100, 0),
			"due_at": line.due_at if typeof(line.get("due_at")) == TYPE_STRING else "",
			"status": line.status if line.get("status") in STATUSES else "todo",
			"best_score": _number(line.get("best_score"), -1, 100, -1),
			"due": LocalTime.from_utc(line.get("due_at")),
		}
		if item.due < 0.0:
			item.due_at = ""
		(finished if is_finished(item) else open).append(item)
	return open + finished


static func _number(value, low: int, high: int, otherwise: int) -> int:
	return int(clampf(value, low, high)) if typeof(value) in [TYPE_INT, TYPE_FLOAT] and not is_nan(value) else otherwise


## Text on one line, cut to `longest`. Characters that don't show, or that turn the
## words after them around, are taken out; the two that join emoji and letters
## stay. A letter keeps three accents: a pile of them is as tall as the page.
static func _plain(value, longest: int) -> String:
	if typeof(value) != TYPE_STRING:
		return ""
	var text: String = value.left(longest * 4)
	for change in [["(?![\\x{200C}\\x{200D}])\\p{Cf}+", ""], ["[\\s\\p{Cc}]+", " "], ["(\\p{M}{3})\\p{M}+", "$1"]]:
		text = RegEx.create_from_string(change[0]).sub(text, change[1], true)
	text = text.strip_edges()
	return text if text.length() <= longest else text.left(longest - 3).strip_edges() + "..."


# ---------------------------------------------------------------- on this device

func _file() -> LocalSaveBackend:
	return LocalSaveBackend.new(list_path_format % CloudSync.file_id(_uid))


func _keep() -> void:
	var file := _file()
	file.save_data({"learner": _uid, "server_time": LocalTime.to_utc(checked_at), "ahead": _ahead, "more": more, "assignments": items})
	file.drop_backup()


func _forget() -> void:
	var file := _file()
	DirAccess.remove_absolute(file.path)
	file.drop_backup()


func _load() -> void:
	var kept := _file().load_data()
	if str(kept.get("learner", "")) != _uid or typeof(kept.get("assignments")) != TYPE_ARRAY:
		return
	_show(read_list(kept.assignments, _registry()))
	more = more or (kept.get("more") is bool and kept.more)
	_failed = true
	checked_at = maxf(0.0, LocalTime.from_utc(kept.get("server_time")))
	_ahead = float(kept.ahead) if typeof(kept.get("ahead")) in [TYPE_INT, TYPE_FLOAT] else 0.0
