extends RefCounted
## What a player has to show for their play, worked out from the save: the stars
## on a mission, how far an act is, days in a row. Only static functions that
## read a profile (scripts/save/save_service.gd), so nothing here is saved twice
## and an old save has its stars at once.
##
## The three lists the save keeps for this ("activity") are tidied here too, so
## the save and the cloud sync put them in the same order:
##   days    dates played, on the player's own calendar ("2026-12-23")
##   notes   ids of the lab notes they have found
##   seen    ids of what they have watched to the end ("finale_irl")

const ModuleRegistry := preload("res://scripts/module_registry.gd")
const StoryMapScript := preload("res://scripts/menus/story_map.gd")

const MAX_STARS := 3
## The scores for two and three stars. Finishing is the first.
const TWO_STARS := 80
const THREE_STARS := 100
## The lists in the save's "activity".
const LISTS := ["days", "notes", "seen"]
## The most days kept, the newest ones: about two school years, 5 KB.
const MAX_DAYS := 400
## What the ids of the chapter endings in "seen" start with.
const FINALE := "finale_"

const _MONTH_DAYS := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
const _DAY_MIN := 24 * 60

## The game's own roadmap, read once (data/story.json).
static var _map = null


# ---------------------------------------------------------------- stars

## The stars for a task's result: none without one, one for finishing, two from
## 80 points, three for 100. Works for a saved result and for one run:
## stars({"best_score": score}).
static func stars(result: Dictionary) -> int:
	if result.is_empty():
		return 0
	var best := int(result.get("best_score", 0))
	return 3 if best >= THREE_STARS else 2 if best >= TWO_STARS else 1


## A chapter's Story stars: [have, out of]. Only tasks that can be played count.
## `story_map` is the game's own roadmap unless another is given.
static func star_total(profile: Dictionary, chapter: String, story_map = null) -> Array:
	var map = story_map if story_map else _story_map()
	return _stars_of(map.tasks_of(chapter), _results(profile, chapter))


## Every act with something to play, in roadmap order:
## [{chapter, number, title, done, date, stars, out_of}]. `number` is the act's
## place in its chapter (1 for Act 1), `done` is every playable task finished in
## Story Mode, and `date` ("2026-12-23") is the day the newest of them was
## finished, or "".
static func acts(story_map, profile: Dictionary) -> Array:
	var out := []
	for chapter in story_map.chapters:
		var results := _results(profile, chapter.id)
		var finished: Array = profile.get("story", {}).get(chapter.id, {}).get("completed", [])
		for i in chapter.acts.size():
			var tasks: Array = chapter.acts[i].tasks.filter(_playable)
			if tasks.is_empty():
				continue
			var newest := ""
			for task in tasks:
				var at := str(results.get(task.id, {}).get("completed_at", ""))
				newest = at if at > newest else newest
			var total := _stars_of(tasks, results)
			out.append({
				"chapter": chapter.id,
				"number": i + 1,
				"title": chapter.acts[i].title,
				"done": tasks.all(func(t) -> bool: return finished.has(t.id)),
				"date": local_date(newest),
				"stars": total[0],
				"out_of": total[1],
			})
	return out


## The chapter with the newest finished Story task, or "" before the first.
static func last_chapter(profile: Dictionary) -> String:
	var last := ""
	var newest := ""
	for chapter in profile.get("story", {}):
		for result in _results(profile, chapter).values():
			var at := str(result.get("completed_at", ""))
			if at > newest:
				newest = at
				last = chapter
	return last


static func _story_map():
	if _map == null:
		_map = StoryMapScript.load_from(ModuleRegistry.load_from())
	return _map


static func _playable(task: Dictionary) -> bool:
	return task.mission != ""


static func _results(profile: Dictionary, chapter: String) -> Dictionary:
	return profile.get("story", {}).get(chapter, {}).get("results", {})


static func _stars_of(tasks: Array, results: Dictionary) -> Array:
	var playable := tasks.filter(_playable)
	var have := 0
	for task in playable:
		have += stars(results.get(task.id, {}))
	return [have, playable.size() * MAX_STARS]


# ---------------------------------------------------------------- days

## Days played in a row, ending today or on the last school day (today may still
## come). A Saturday or Sunday without play is skipped, not a break. Counted in
## whole calendar days, so a new year or a clock change is nothing special. Days
## after `today` (a headset with a wrong clock) don't count.
static func streak(days: Array, today: String) -> int:
	var played := {}
	for day in days:
		played[day_number(day)] = true
	var day := day_number(today)
	if day == 0:
		return 0
	if not played.has(day):
		day -= 1
	var count := 0
	while day > 0 and (played.has(day) or _is_weekend(day)):
		if played.has(day):
			count += 1
		day -= 1
	return count


## A date ("2026-12-23") as a number, one more for each day, or 0 when it isn't
## a real date. Day 1 is January 2, 1970: the first of January is what a headset
## whose clock was never set says, so that isn't a day anybody played.
static func day_number(date) -> int:
	if typeof(date) != TYPE_STRING or date.length() != 10:
		return 0
	var parts: PackedStringArray = date.split("-")
	if parts.size() != 3 or parts[0].length() != 4 or parts[1].length() != 2 \
			or not Array(parts).all(func(p: String) -> bool: return p.is_valid_int() and not p.begins_with("+")):
		return 0
	var year := int(parts[0])
	var month := int(parts[1])
	var day := int(parts[2])
	if year < 1970 or month < 1 or month > 12:
		return 0
	var leap := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	if day < 1 or day > _MONTH_DAYS[month - 1] + (1 if leap and month == 2 else 0):
		return 0
	return int(Time.get_unix_time_from_datetime_dict({"year": year, "month": month, "day": day, "hour": 0, "minute": 0, "second": 0}) / 86400)


## The player's own calendar day for one of the save's times, which are UTC: an
## evening in California is already tomorrow there. "" when it isn't a time.
static func local_date(stamp: String, minutes_from_utc := int(Time.get_time_zone_from_system().bias)) -> String:
	var day := day_number(stamp.left(10))
	if day == 0:
		return ""
	var minutes := day * _DAY_MIN + int(stamp.substr(11, 2)) * 60 + int(stamp.substr(14, 2)) + minutes_from_utc
	return Time.get_date_string_from_unix_time(floori(float(minutes) / _DAY_MIN) * 86400)


static func _is_weekend(day: int) -> bool:
	# January 1, 1970 (day 0) was a Thursday.
	return (day + 4) % 7 in [0, 6]


# ---------------------------------------------------------------- the lists

## A list as the save keeps it: each entry once, in order, nothing that doesn't
## belong there, and only the newest MAX_DAYS days. A list from a newer game
## (not in LISTS) keeps whatever is in it.
static func tidy(list: String, entries: Array) -> Array:
	var once := {}
	for entry in entries:
		if list not in LISTS:
			once[JSON.stringify(entry)] = entry
		elif typeof(entry) == TYPE_STRING and entry != "" and (list != "days" or day_number(entry) > 0):
			once[entry] = entry
	var order := once.keys()
	order.sort()
	if list == "days" and order.size() > MAX_DAYS:
		order = order.slice(-MAX_DAYS)
	return order.map(func(key): return once[key])



# ---------------------------------------------------------------- an old save's days

## The list in "activity" that says which days were worked out (with_days), and
## from which time: "2026-12-07T04:30:00.000Z 2026-12-06". Two devices can put one
## evening on different days, and this tells them it's the same one (joined_days).
const WORKED_OUT := "worked_out"


## `activity`, with its days worked out when it has none: the day each mission was
## last finished, all that a save from before days were kept still knows. One that
## has days is left as it is, and so is one with nothing finished.
static func with_days(activity: Dictionary, profile: Dictionary, minutes_from_utc := int(Time.get_time_zone_from_system().bias)) -> Dictionary:
	if not activity.days.is_empty():
		return activity
	var out := activity.duplicate()
	var from := []
	for at in _finished(profile):
		var day := local_date(at, minutes_from_utc)
		if day_number(day) > 0:
			from.append("%s %s" % [at, day])
			out.days = tidy("days", out.days + [day])
	if not from.is_empty():
		out[WORKED_OUT] = tidy(WORKED_OUT, from)
	return out


## This side's activity, to be joined with another device's: a day both worked out
## from the same time is the other's then, unless something else was done here on
## that day too.
static func joined_days(activity: Dictionary, profile: Dictionary, theirs: Dictionary) -> Dictionary:
	var other := _worked_out(theirs)
	var mine := _worked_out(activity)
	var drop := {}
	var keep := {}
	for at in mine:
		(drop if other.get(at, mine[at]) != mine[at] else keep)[mine[at]] = at
	if drop.is_empty():
		return activity
	for at in _finished(profile):
		if not mine.has(at):
			keep[local_date(at)] = at
	var out := activity.duplicate()
	out.days = activity.days.filter(func(day) -> bool: return keep.has(day) or not drop.has(day))
	out[WORKED_OUT] = activity[WORKED_OUT].filter(func(entry) -> bool: return not drop.has(str(entry).get_slice(" ", 1)) or not other.has(str(entry).get_slice(" ", 0)))
	return out


## When a day was worked out from -> that day.
static func _worked_out(activity: Dictionary) -> Dictionary:
	var out := {}
	var list = activity.get(WORKED_OUT)
	for entry in list if typeof(list) == TYPE_ARRAY else []:
		if typeof(entry) == TYPE_STRING and entry.count(" ") == 1:
			out[entry.get_slice(" ", 0)] = entry.get_slice(" ", 1)
	return out


## When each mission was last finished, in both modes.
static func _finished(profile: Dictionary) -> Array:
	var all: Array = profile.get("free_play", {}).values()
	for chapter in profile.get("story", {}):
		all += _results(profile, chapter).values()
	return all.map(func(result) -> String: return str(result.get("completed_at", ""))).filter(func(at) -> bool: return at != "")
