extends RefCounted
## Real desk mode (Phase 11): the game's desk lined up on the player's own desk.
##
## The player puts the dot at a controller's tip on the two front corners of
## their real desk (Settings > Line up my desk). The two points are in the
## headset's tracking space (the dot's position under the XROrigin3D), which
## the Quest keeps fixed to the room, recentred or not. They're saved through SaveService
## as the "desk_anchor" setting: {"left": [x, y, z], "right": [x, y, z]}.
##
## In Real desk mode the room (scripts/room.gd) then sets the XROrigin3D's
## transform to origin_for(): the turn and offset that put the real desk's
## front edge on the virtual desk's front edge, at its middle, and the real
## desktop at Room.TABLE_TOP. Nothing in a mission moves: the player is moved
## instead, so every mission and Open World play on the real desk.

## The virtual desk's front edge (models/ocs/desk, 1500 x 750 mm, centered on
## the room's origin) at the worktop: Room.TABLE_TOP.
const TABLE_TOP := 0.9
const FRONT_LEFT := Vector3(-0.75, TABLE_TOP, 0.375)
const FRONT_RIGHT := Vector3(0.75, TABLE_TOP, 0.375)
## A real desk this narrow or wider still works: corners closer than MIN_WIDTH
## or further apart than MAX_WIDTH are a mistake (a double press, the wrong
## corner), and so is a desk that isn't level.
const MIN_WIDTH := 0.5
const MAX_WIDTH := 3.0
const MAX_TILT := 0.06
## The work area is about this wide: a narrower desk works, but parts at the
## sides of a mission sit past its edges, so the player is told.
const WORK_WIDTH := 1.2
## Real desks are between these heights (meters above the floor).
const MIN_HEIGHT := 0.5
const MAX_HEIGHT := 1.3

## The setting's key in SaveService.
const SETTING := "desk_anchor"


## What's wrong with two touched corners, or "" when they make a desk.
static func problem(left: Vector3, right: Vector3) -> String:
	var flat := Vector2(right.x - left.x, right.z - left.z).length()
	if flat < MIN_WIDTH:
		return "The two corners are only %d cm apart. Touch the front left corner, then the front right one." % roundi(flat * 100)
	if flat > MAX_WIDTH:
		return "The two corners are %.1f m apart. Touch the two front corners of one desk." % flat
	if absf(left.y - right.y) > MAX_TILT:
		return "One corner is %d cm higher than the other. Touch the desktop itself at both corners." % roundi(absf(left.y - right.y) * 100)
	var height := (left.y + right.y) / 2.0
	if height < MIN_HEIGHT or height > MAX_HEIGHT:
		return "That's %d cm off the floor, not a desk's height. Touch the top of the desk." % roundi(height * 100)
	return ""


## The two corners as [left, right], whichever was touched first. `head` is
## the player's (tracking space), who is in front of the desk, facing it. Both
## count: someone reaching for a corner can lean out over the desk, or look
## along its edge, but not both and still have it behind them.
static func in_order(first: Vector3, second: Vector3, head: Transform3D) -> Array:
	# Towards the player, if `first` is the left corner.
	var out := (second - first).cross(Vector3.UP)
	out = Vector3(out.x, 0.0, out.z).normalized()
	var gaze := -head.basis.z
	gaze = Vector3(gaze.x, 0.0, gaze.z).normalized()
	var in_front := (head.origin - (first + second) / 2.0).dot(out)
	return [first, second] if in_front - 0.5 * gaze.dot(out) >= 0.0 else [second, first]


## A note for a desk that works but is narrower than the work area ("" if none).
static func note(left: Vector3, right: Vector3) -> String:
	var width := Vector2(right.x - left.x, right.z - left.z).length()
	if width < WORK_WIDTH:
		return "Your desk is %d cm wide: some parts will sit past its edges. Clear some room on the sides." % roundi(width * 100)
	return ""


## The setting's value for two corners.
static func to_setting(left: Vector3, right: Vector3) -> Dictionary:
	return {"left": [left.x, left.y, left.z], "right": [right.x, right.y, right.z]}


## The two corners from the setting, or [] when there's no (good) anchor.
static func corners(setting) -> Array:
	if typeof(setting) != TYPE_DICTIONARY:
		return []
	var out := []
	for key in ["left", "right"]:
		var p = setting.get(key)
		if typeof(p) != TYPE_ARRAY or p.size() != 3:
			return []
		out.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
	return out if problem(out[0], out[1]) == "" else []


## The XROrigin3D transform that puts the real desk (its corners in tracking
## space) on the virtual one: turned about the vertical so the real front edge
## runs along +X, and moved so its middle is the virtual front edge's middle.
static func origin_for(left: Vector3, right: Vector3) -> Transform3D:
	var along := right - left
	var turn := Basis(Vector3.UP, atan2(along.z, along.x))
	var real_middle := (left + right) / 2.0
	var virtual_middle := (FRONT_LEFT + FRONT_RIGHT) / 2.0
	return Transform3D(turn, virtual_middle - turn * real_middle)
