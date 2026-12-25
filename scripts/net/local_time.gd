extends RefCounted
## Times the game and the server give each other, and what the player's own clock
## says then. Everything is counted in unix seconds (UTC).
##
## Written the way the backend reads and writes them: 2026-12-24T23:59:00Z.

const DAY_S := 86400
## Two clocks this close (seconds) say the same (gone_by).
const CLOCKS_AGREE_S := 60.0
## The US time zones that change their clocks, by the first word of their name on
## Windows and by their letters on the Quest, with their winter minutes from UTC.
## Godot only says how far the player's zone is from UTC today, and work set in
## February can be due in summer time.
const US_ZONES := {"Eastern": -300, "Central": -360, "Mountain": -420, "Pacific": -480, "Alaskan": -540,
	"E": -300, "C": -360, "M": -420, "P": -480, "AK": -540}


## A unix time as the server reads it. (Godot's own UTC text has no Z, and
## without it the server can't tell which zone it's in.)
static func to_utc(unix: float) -> String:
	return Time.get_datetime_string_from_unix_time(int(unix)) + "Z"


## The unix time of a text such as 2026-12-24T23:59:00Z (or with an offset such
## as -08:00), or -1.0 when it isn't one.
static func from_utc(value) -> float:
	if typeof(value) != TYPE_STRING or value.length() > 40:
		return -1.0
	var found := RegEx.create_from_string("^(\\d{4})-(\\d\\d)-(\\d\\d)T(\\d\\d):(\\d\\d):(\\d\\d)(?:\\.\\d+)?(?:Z|([+-])(\\d\\d):(\\d\\d))$").search(value)
	if found == null:
		return -1.0
	var n := range(1, 7).map(func(i) -> int: return found.get_string(i).to_int())
	# Godot writes an error for a day that doesn't exist, so it's never asked.
	if n[0] < 1970 or n[1] < 1 or n[1] > 12 or n[2] < 1 or n[2] > _days_in(n[0], n[1]) or n[3] > 23 or n[4] > 59 or n[5] > 59:
		return -1.0
	var offset := (found.get_string(8).to_int() * 60 + found.get_string(9).to_int()) * 60
	return Time.get_unix_time_from_datetime_string(value.left(19)) - (-offset if found.get_string(7) == "-" else offset)


static func _days_in(year: int, month: int) -> int:
	if month == 2:
		return 29 if year % 4 == 0 and (year % 100 != 0 or year % 400 == 0) else 28
	return 30 if month in [4, 6, 9, 11] else 31


## The player's own date and time then, as Time's dictionaries have it (year,
## month, day, weekday, hour, minute), plus "days", a number that goes up by one
## each midnight. `zone` is Time.get_time_zone_from_system(), as it is at `now`.
static func local(unix: float, zone: Dictionary, now: float) -> Dictionary:
	var there := int(unix) + minutes_from_utc(unix, zone, now) * 60
	var out := Time.get_datetime_dict_from_unix_time(there)
	out.days = floori(there / float(DAY_S))
	return out


## How far `zone` is from UTC at that moment (minutes). Arizona is "MST" as Denver
## is: when the US rule doesn't give what the zone says `now`, it isn't used. In
## winter there's no telling them apart.
static func minutes_from_utc(unix: float, zone: Dictionary, now: float) -> int:
	var today := int(zone.get("bias", 0))
	var name := RegEx.create_from_string("^(\\w+) (?:Standard|Daylight) Time$|^(\\w+)[SD]T$").search(str(zone.get("name", "")))
	var winter = US_ZONES.get(name.get_string(1) + name.get_string(2)) if name else null
	if winter == null or today != _us_minutes(now, winter):
		return today
	return _us_minutes(unix, winter)


## Summer time runs from 2:00 on March's second Sunday to 2:00, which is 1:00
## winter time, on November's first.
static func _us_minutes(unix: float, winter: int) -> int:
	var there := int(unix) + winter * 60
	var year: int = Time.get_datetime_dict_from_unix_time(there).year
	return winter + 60 if there >= _sunday(year, 3, 2) + 2 * 3600 and there < _sunday(year, 11, 1) + 3600 else winter


## Midnight of a month's first or second Sunday.
static func _sunday(year: int, month: int, which: int) -> int:
	var first := int(Time.get_unix_time_from_datetime_string("%04d-%02d-01T00:00:00" % [year, month]))
	var weekday: int = Time.get_datetime_dict_from_unix_time(first).weekday  # 0 is Sunday
	return first + ((7 - weekday) % 7 + 7 * (which - 1)) * DAY_S


## How long ago something was (seconds), from two clocks that are each wrong in
## their own way. The game's ticks can't be set, but they stand still while a
## headset or a laptop sleeps: they're never too long. The device's clock goes on
## in its sleep, but it can be put right in between, by any amount either way.
## - They agree, or the clock says less: the ticks. (Less means it was set back.)
## - The clock says more, by what it was `behind` the server's when it was last
##   compared (0 when it was right, or never compared): it was put right. The ticks.
## - The clock says more for any other reason: the device slept, or there's no
##   telling. The clock: that's the earlier time, which is never the one that
##   makes a student's work late.
static func gone_by(by_ticks: float, by_clock: float, behind := 0.0) -> float:
	var more := by_clock - by_ticks
	if more <= CLOCKS_AGREE_S or absf(more - behind) <= CLOCKS_AGREE_S:
		return by_ticks
	return by_clock
