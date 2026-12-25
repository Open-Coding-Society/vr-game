extends Area3D
## A place a part goes: a RAM slot, a CPU socket, a switch port.
##
## Mr. Mortensen's plan: one reusable SnapZone handles drop detection, and
## "that's your whole task system". The zone tells a part when it is over it;
## when the part is dropped, the zone it picks judges it: right type and empty,
## it's installed (`snapped`); wrong type, it's turned away (`rejected`, a failed
## attempt); right type but too early, it's `blocked` (also a failed attempt).
## Missions only listen to the signals.
##
## These options come from the module registry:
## - `prerequisites`: zones that must be filled first ("plug in power last").
## - `pass_through`: the part only passes through. It's placed here and the zone
##   counts as done, but the part stays free to carry on to the next zone, like
##   data moving from storage to memory to the CPU.
## - `capacity`: how many parts it takes before it's full (a job queue takes
##   several, side by side, `stack_spacing` apart along the SnapPoint's x axis).
## - `working`: a part that isn't broken (Diagnose a failure). It never takes a
##   part; anything dropped on it is turned away with its hint.
## - `swappable`: a full zone still takes a part of its type. The part that was
##   in it goes back home, so the player can change their mind (`swapped`).
## - `compat`: the name of a rule in scripts/parts/compatibility.gd. A part of
##   the right type is also checked against the parts in this zone's
##   prerequisites; if the rule fails it's turned away (`rejected`) and
##   `last_problem` says why.
## - `host`: the part this zone is on, for a zone that moves with its part
##   (Open World's motherboard sockets). Its specs are checked by `compat`
##   as well, as if it were in a prerequisite zone. Null in the missions.
## - `removable`: an installed part can be grabbed and pulled out again (a
##   network cable). The zone is empty again and says so (`removed`); pulling a
##   part out is never a mistake.
##
## - `gate`: set by a mission's script, a Callable(part) that returns "" when
##   the zone may take the part now, or a sentence saying why not (a Mac mini
##   that isn't on the network takes no work). The part is turned away
##   (`refused`) and `last_problem` says why; that isn't counted as a mistake.
##
## - `required_tool`: a tool step (Phase 5). The zone takes only that tool
##   (scripts/tools/tool.gd), and only to use it: each drop of the tool is one
##   use (a screw undone), the tool goes back to its rack, and the step is done
##   after `capacity` uses. Anything else dropped here, bare hands included, is
##   turned away with the hint ("Use the screwdriver for that."). A child
##   named "Fasteners" shows what the tool works on: one of its children (a
##   screw) is hidden per use, the one the tool was on. Children of "Fastens"
##   do the opposite: one appears per use (a screw going in).
##
## - `probe`: what the multimeter reads here (Phase 5, Diagnose a failure).
##   Dropping the multimeter on the zone tests the part under it (`probed`):
##   nothing is installed and it isn't a mistake; the mission shows the
##   reading. Set by the mission from the registry's "probe".
##
## A child named "Replaced" (e.g. the old, faulty part's mesh) is hidden once
## the zone is full, so the new part doesn't sit on top of the old one.

const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const Compatibility := preload("res://scripts/parts/compatibility.gd")

## Every zone is in this group, for the mouse to find the one under the cursor.
const GROUP := &"snap_zones"
## A slot tilted less than this (the cosine of 53 degrees) lies on something that leans.
const LEANS := 0.6
## The look of a mark: a place drawn on the desk or in a case.
const MARK := "res://scenes/parts/pad.gdshader"
## A mark that stays under its parts (a queue of jobs) turns this color once full.
const DONE_COLOR := Color("#7EE2A8")
## A box this close to the slot (meters) belongs to it. A drive bay's second box
## is over the board's M.2 slot, across the case.
const SLOT_NEAR := 0.05
## This close to a box (meters) is in it.
const EDGE := 0.005

## A part of the right type was dropped here and is now installed.
signal snapped(zone, part)
## A part of the wrong type was dropped here; it went back home.
signal rejected(zone, part)
## A part of the right type came too early (a prerequisite isn't filled yet).
signal blocked(zone, part)
## A swappable zone gave up `old_part` for a new one. Emitted before `snapped`.
signal swapped(zone, old_part)
## A part was pulled out of a removable zone (or sent home by eject_all).
signal removed(zone, part)
## A part of the right type was turned away and it isn't a mistake: the `gate`
## said no (`last_problem` says why), or the zone is full (`last_problem` is "").
signal refused(zone, part)
## The multimeter was dropped here to test the part (see `probe`).
signal probed(zone, part)

## The part type this zone takes, e.g. &"ram". Matches GrabbablePart.part_type.
@export var accepts: StringName = &"ram"
## What the zone is called in hints, e.g. "RAM slot".
@export var display_name: String = "RAM slot"
## One sentence on what goes here and why, shown after a wrong drop,
## e.g. "Memory goes here: it holds what the CPU is working on right now."
@export_multiline var hint: String = ""
## What this part does in the computer, shown when it's installed.
@export_multiline var role: String = ""
## See above: the part is placed here and stays free to move on.
@export var pass_through := false

## How many parts fill this zone, and how far apart they sit (meters).
@export var capacity := 1
@export var stack_spacing := 0.05
## See above: a part that works; nothing is installed here.
@export var working := false
## See above: a full zone swaps its part for a new one of the same type.
@export var swappable := false
## See above: the compatibility rule a part must also pass, e.g. &"cpu_socket".
@export var compat: StringName = &""
## See above: an installed part can be pulled out again.
@export var removable := false
## See above: the tool this step needs (&"" for an ordinary slot).
@export var required_tool: StringName = &""
## See above: true when the multimeter can test the part here.
@export var probe := false
## The part goes out of sight here (a power supply behind its shroud): the slot's
## name stays when its mark goes, to say what's inside and where to take hold.
@export var hides_its_part := false

## See above: may the zone take this part now? "" for yes, else why not.
var gate: Callable
## See above: the part this zone is on (Open World), or null.
var host: GrabbablePart = null

## A part of that zone's type let go here is for that zone: a job block on the
## front of a server, among its ports, goes on the tray on top. Null for most.
var passes_on: Area3D = null

## Set by the mission once it is over: the zone takes, swaps and turns away
## nothing more, so what is in it stays as it was when the mission ended.
var locked := false
## Why the last part judged was turned away by the `compat` rule ("" if it
## wasn't): the sentence to show the student.
var last_problem := ""

## Zones that must be filled before this one takes its part.
var prerequisites: Array[Area3D] = []
## Parts installed here, oldest first; `installed_part` is the latest.
var installed_parts: Array[GrabbablePart] = []
var installed_part: GrabbablePart = null

@onready var _snap_point: Node3D = get_node_or_null("SnapPoint")


func _ready() -> void:
	add_to_group(GROUP)


func is_filled() -> bool:
	return installed_parts.size() >= capacity


## Where an installed part's origin goes. A child Marker3D named SnapPoint sets
## it; without one, the zone's own origin is used.
func snap_transform() -> Transform3D:
	return _snap_point.global_transform if _snap_point else global_transform


## The points of this zone a part can be brought to: the slot itself, and where
## the middle of a part of this type ends up (GrabbablePart.middle: a graphics
## card's is a hand's width from its slot), and the middle of a second box away
## from the slot. For a tool step, each thing left to work on (the screws still
## in).
func places_for(part: GrabbablePart) -> Array:
	var things := _to_work_on().map(func(f) -> Vector3: return f.global_position)
	if not things.is_empty():
		return things
	var out := [snap_transform().origin]
	if part.part_type == accepts and part.middle_offset() != Vector3.ZERO:
		out.append(snap_transform() * part.middle_offset())
	for box in _boxes():
		if not box[2]:
			var middle: Vector3 = box[1].get_center()
			if part.part_type != accepts:
				# For any other part it's where the slot is, not up in the air over it.
				middle.y = box[1].position.y
			out.append(box[0] * middle)
	return out


## How far a point is from the nearest of those (meters). A second box away
## from the slot is a place all over for the parts it's for: it has no slot of
## its own to be right on. Another part there is likely meant for the slot beside it.
func distance_for(part: GrabbablePart, point: Vector3) -> float:
	var best: float = places_for(part).map(func(at) -> float: return at.distance_to(point)).min()
	for box in _boxes():
		if not box[2] and part.part_type == accepts:
			best = minf(best, _gap(box, point))
	return best


## How far `part`, with its middle at `point`, is from being on this zone
## (meters): 0 when the point is in its box, or when the part's own way in is.
func gap_for(part: GrabbablePart, point: Vector3) -> float:
	var gap := gap_to(point)
	if part.part_type == accepts:
		var off := point - snap_transform() * part.middle_offset()
		gap = minf(gap, gap_to(snap_transform().origin + off))
	return gap


## Which way is up from what the slot is on: straight up on a desk, or square to
## a case that leans back. A port that faces sideways counts as on the desk.
func lean() -> Vector3:
	var up := global_basis.y.normalized()
	return up if up.y > LEANS else Vector3.UP


## True when the zone notices parts at all (Open World switches some off).
func is_listening() -> bool:
	return monitoring and collision_layer != 0 and is_inside_tree()


## False for a part this zone has nothing to say about: a zone that follows the
## player's own hand (the wrist) is always under whatever that hand carries.
func is_about(part: GrabbablePart) -> bool:
	var hands = get("hands")
	return hands == null or hands.is_empty() or part.part_type == accepts


## True once a tool step is done: there is nothing left here to work on, so it
## has no say in what's dropped on it.
func is_step_over() -> bool:
	return required_tool != &"" and is_filled()


## True when a ray crosses one of the zone's own words (its label or its port's
## tag). A label that turns to the player is crossed as the player sees it.
func is_named_at(origin: Vector3, direction: Vector3) -> bool:
	for word in get_children():
		if not (word is Label3D and word.is_visible_in_tree() and word.text != ""):
			continue
		var at: Transform3D = word.global_transform
		if word.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			at.basis = Basis.looking_at(direction) * Basis.from_scale(at.basis.get_scale())
		var hit = Plane(at.basis.z.normalized(), at.origin).intersects_ray(origin, direction)
		if hit == null:
			continue
		var on: Vector3 = at.affine_inverse() * hit
		var box: AABB = word.get_aabb()
		if on.x >= box.position.x and on.x <= box.end.x and on.y >= box.position.y and on.y <= box.end.y:
			return true
	return false


## How far a point is from the zone's box (meters): 0 inside it.
func gap_to(point: Vector3) -> float:
	var best := INF
	for box in _boxes():
		best = minf(best, _gap(box, point))
	return best


static func _gap(box: Array, point: Vector3) -> float:
	var at: Vector3 = box[0].affine_inverse() * point
	var gap: float = (box[0] * at.clamp(box[1].position, box[1].end)).distance_to(point)
	return gap if gap > EDGE else 0.0


## Where a ray goes into the zone's box and out again, as distances along it,
## or Vector2.ZERO when it misses.
func ray_span(origin: Vector3, direction: Vector3) -> Vector2:
	for box in _boxes():
		var to_box: Transform3D = box[0].affine_inverse()
		var edges: AABB = box[1].grow(EDGE)
		var from := to_box * origin
		var along := to_box.basis * direction
		var into := 0.0
		var out := INF
		for axis in 3:
			if absf(along[axis]) < 0.00001:
				if from[axis] < edges.position[axis] or from[axis] > edges.end[axis]:
					out = -1.0
				continue
			var a: float = (edges.position[axis] - from[axis]) / along[axis]
			var b: float = (edges.end[axis] - from[axis]) / along[axis]
			into = maxf(into, minf(a, b))
			out = minf(out, maxf(a, b))
		if out > into:
			return Vector2(into, out)
	return Vector2.ZERO


## The zone's boxes: [[where, AABB, at the slot], ...]. One that hangs just over its slot is
## stretched down to it: the slot is what the player points at.
func _boxes() -> Array:
	var out := []
	var slot := snap_transform().origin
	for child in get_children():
		if child is CollisionShape3D and child.shape and not child.disabled:
			var box: AABB = AABB(-child.shape.size * 0.5, child.shape.size) if child.shape is BoxShape3D else child.shape.get_debug_mesh().get_aabb()
			var at: Vector3 = child.global_transform.affine_inverse() * slot
			var near := at.distance_to(at.clamp(box.position, box.end)) < SLOT_NEAR
			out.append([child.global_transform, box.expand(at) if near else box, near])
	return out


## True when this zone would install the part right now.
func can_take(part: GrabbablePart) -> bool:
	return not locked and not working and (not is_filled() or swappable) and part.part_type == accepts and is_unlocked()


## True once every prerequisite zone is filled.
func is_unlocked() -> bool:
	return prerequisites.all(func(z) -> bool: return z.is_filled())


## The prerequisites still empty, for "not yet" messages.
func missing_prerequisites() -> Array[Area3D]:
	return prerequisites.filter(func(z) -> bool: return not z.is_filled())


## Decides about a part dropped on this zone: install it, or turn it away and
## say why. A part of the right type over a slot that's already full is refused:
## it goes home and isn't a mistake.
func judge(part: GrabbablePart) -> void:
	if part.is_installed or locked:
		return
	if passes_on and part.part_type != accepts and part.part_type == passes_on.accepts:
		passes_on.judge(part)
		return
	last_problem = ""
	if probe and part.get("tool_type") == "multimeter":
		probed.emit(self, part)
	elif working:
		rejected.emit(self, part)
	elif can_take(part) and gate.is_valid() and str(gate.call(part)) != "":
		last_problem = str(gate.call(part))
		refused.emit(self, part)
	elif can_take(part) and compat_problem(part) != "":
		last_problem = compat_problem(part)
		rejected.emit(self, part)
	elif can_take(part) and required_tool != &"":
		# A tool step: the tool is used here, not installed, so it's free to
		# go back to its rack (GrabbablePart.drop sends it home).
		_work_on_nearest(part.let_go_at)
		installed_parts.append(part)
		installed_part = part
		snapped.emit(self, part)
	elif can_take(part):
		if is_filled():
			# Swappable: the newest part makes room for this one.
			var old: GrabbablePart = installed_parts.pop_back()
			installed_part = installed_parts.back() if not installed_parts.is_empty() else null
			old.uninstall()
			swapped.emit(self, old)
		var at := _place_in_stack(installed_parts.size())
		installed_parts.append(part)
		installed_part = part
		if pass_through:
			part.move_home(at)
		else:
			part.install(self, at)
		if is_filled() and has_node("Replaced"):
			get_node("Replaced").visible = false
		show_mark()
		snapped.emit(self, part)
	elif part.part_type != accepts:
		rejected.emit(self, part)
	elif not is_filled():
		blocked.emit(self, part)
	elif not installed_parts.has(part):
		# Full: not a mistake, but say so (last_problem is ""), or the part just
		# jumps home and nobody knows why.
		refused.emit(self, part)


## False for a slot whose mark isn't used: the board model shows the real socket,
## or the slot is on the player's own wrist.
var uses_mark := true

## The slot's mark ("Mesh", with the pad's look) says a part is still to come, so
## it goes when the slot is full and comes back when it isn't. So does its name,
## unless the part is out of sight. Under a queue of several parts the mark
## stays, in green: it's what says which queue it is.
func show_mark() -> void:
	var mark := get_node_or_null("Mesh") as MeshInstance3D
	var paint := mark.get_active_material(0) as ShaderMaterial if mark and mark.mesh and mark.mesh.get_surface_count() > 0 else null
	if not uses_mark or paint == null or paint.shader.resource_path != MARK:
		return
	if capacity > 1:
		var done: ShaderMaterial = null
		if is_filled():
			mark.material_override = null
			done = mark.get_active_material(0).duplicate()
			done.set_shader_parameter("color", DONE_COLOR)
		mark.material_override = done
		return
	mark.visible = not is_filled()
	var label := get_node_or_null("Label") as Label3D
	if label:
		label.visible = hides_its_part or not is_filled()


## Turns away a part that's for this zone but was let go on something else (a
## board's other socket): the player hears where it does go.
func turn_away(part: GrabbablePart) -> void:
	if not locked:
		last_problem = ""
		rejected.emit(self, part)


## What the `compat` rule says about a part going in here, given the parts in
## the zones this one requires ("" when there's no rule or it passes).
func compat_problem(part: GrabbablePart) -> String:
	if compat == &"":
		return ""
	var others := []
	if host and not host.spec.is_empty():
		others.append(host.spec)
	for zone in prerequisites:
		for other in zone.installed_parts:
			if not other.spec.is_empty():
				others.append(other.spec)
	return Compatibility.check(compat, part.spec, others)


## True when the player may pull this installed part out right now.
func can_remove(part: GrabbablePart) -> bool:
	return removable and not locked and installed_parts.has(part)


## Takes a part out as the player pulls it: the zone gives it up and is
## empty again (or has room again, with capacity over 1).
func remove(part: GrabbablePart) -> void:
	if not installed_parts.has(part):
		return
	installed_parts.erase(part)
	installed_part = installed_parts.back() if not installed_parts.is_empty() else null
	part.pull_out()
	_close_up()
	if has_node("Replaced"):
		get_node("Replaced").visible = true
	show_mark()
	removed.emit(self, part)


## Puts a part that was only lifted (a click) back at its own place in the stack.
func put_back(part: GrabbablePart, place: int) -> void:
	judge(part)
	if installed_parts.has(part) and place >= 0 and place < installed_parts.size():
		installed_parts.erase(part)
		installed_parts.insert(place, part)
		installed_part = installed_parts.back()
		_close_up()


## Where part number `n` of a stack goes.
func _place_in_stack(n: int) -> Transform3D:
	return snap_transform() * Transform3D(Basis(), Vector3(stack_spacing * n, 0, 0))


## A stack stays a stack: with one taken out, the rest move up, so the next part
## doesn't land in the last one and a pile of blocks doesn't float.
func _close_up() -> void:
	if capacity > 1 and not pass_through and required_tool == &"":
		for n in installed_parts.size():
			installed_parts[n].global_transform = _place_in_stack(n)


## Sends every installed part back home and leaves the zone empty, e.g. when
## the part they were plugged into has been taken out.
func eject_all() -> void:
	var leaving := installed_parts.duplicate()
	installed_parts.clear()
	installed_part = null
	_undo_work()
	show_mark()
	for part in leaving:
		part.uninstall()
		removed.emit(self, part)
	if has_node("Replaced"):
		get_node("Replaced").visible = true


## A tool step's things still to work on: the "Fasteners" children still there
## (the screws come out one by one), and the "Fastens" ones not there yet (they
## go in).
func _to_work_on() -> Array:
	var out := []
	if required_tool == &"":
		return out
	for row in [["Fasteners", true], ["Fastens", false]]:
		var group := get_node_or_null(row[0])
		if group:
			out.append_array(group.get_children().filter(func(f) -> bool: return f is Node3D and f.visible == row[1]))
	return out


## One use of the tool at `point`: the nearest thing to work on is done.
func _work_on_nearest(point: Vector3) -> void:
	var nearest: Node3D = null
	for thing in _to_work_on():
		if nearest == null or thing.global_position.distance_to(point) < nearest.global_position.distance_to(point):
			nearest = thing
	if nearest:
		nearest.visible = not nearest.visible


## Undoing the step puts them all back as they were.
func _undo_work() -> void:
	for row in [["Fasteners", true], ["Fastens", false]]:
		var group := get_node_or_null(row[0])
		if group:
			for thing in group.get_children():
				thing.visible = row[1]
