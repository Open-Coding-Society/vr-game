extends Node
## The headset's grab/drop layer: hold the grip (or trigger) with a controller
## on or near a part to pick it up, move your hand to carry it, let go to drop
## it. Squeeze with the other hand on the part and it changes hands.
##
## VR rule 5: this is the VR twin of mouse_grabber.gd. It has the same signals
## and the same `held` field, and only calls grab() and drop() on parts, so
## missions and SnapZones work the same with either grabber (room.gd picks one).
##
## Which part a hand gets: the one whose surface is nearest, as real hands
## work, so a big part can be taken by any edge. Nothing is taken through
## something else: a drive under a closed side panel waits for the panel.

const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const Vibration := preload("res://scripts/input/vibration.gd")
const Sfx := preload("res://scripts/audio/sfx.gd")

## Emitted when a part is picked up or let go, for hints and sounds. Passing a
## part from hand to hand is neither.
signal part_grabbed(part)
signal part_dropped(part)

## The menu pointer and the Back to menu button find the grabber by this, to
## leave a trigger pull alone when it's for a part (see takes()).
const GROUP := &"vr_grabber"

## The two controllers (set by room.gd).
@export var left_hand: XRController3D
@export var right_hand: XRController3D
## How close (meters) a controller must be to a part's grab point to grab it:
## its origin, or its GrabPoint if it has one (GrabbablePart.grab_position).
## Small parts like a CPU are a few centimeters, so this is generous on purpose.
@export var grab_radius: float = 0.12
## Or how close to any point of its surface: enough for a hand that touches
## the edge of a big part, not enough to pull in its neighbours.
@export var touch_radius: float = 0.07
## Controller actions that count as "grab", from openxr_action_map.tres.
@export var grab_actions: PackedStringArray = ["grip_click", "trigger_click"]

## The part being carried, and the hand carrying it (one part at a time, like
## the mouse grabber).
var held: GrabbablePart = null
var _holding_hand: XRController3D = null
## The button that picked it up: only letting go of that one drops it, so a
## finger resting on the other doesn't. "" for a grab made by code.
var _holding_action := ""
## The part's offset from the hand when it was picked up, so it doesn't jump.
var _offset := Vector3.ZERO


func _ready() -> void:
	add_to_group(GROUP)
	for hand in [left_hand, right_hand]:
		if hand:
			hand.button_pressed.connect(_on_pressed.bind(hand))
			hand.button_released.connect(_on_released.bind(hand))


func _physics_process(_delta: float) -> void:
	if held and _holding_hand:
		held.global_position = _holding_hand.global_position + _offset
		_feel_for_slots()


func _on_pressed(action: String, hand: XRController3D) -> void:
	if not action in grab_actions:
		return
	if held == null:
		try_grab_with(hand, action)
	elif hand != _holding_hand and _in_reach(held, hand.global_position):
		_carry_with(hand, action)
		Vibration.feel(hand, Vibration.GRAB)


func _on_released(action: String, hand: XRController3D) -> void:
	if hand == _holding_hand and (action == _holding_action or (_holding_action == "" and action in grab_actions)):
		release()


## The hand carrying `held` (null when nothing is held).
func hand_holding() -> XRController3D:
	return _holding_hand


## True when this button on this hand is for a part: it has just picked one up
## (or passed it over), or is about to. One trigger pull does one thing, so
## whatever else the trigger works (a panel, Back to menu) ignores it then.
## The answer is the same whichever of them hears about the press first.
func takes(hand: XRController3D, action: String) -> bool:
	if not action in grab_actions:
		return false
	if held and hand == _holding_hand:
		return action == _holding_action
	return wants(hand)


## True when a squeeze of this hand would pick something up right now.
func wants(hand: XRController3D) -> bool:
	if held:
		return hand != _holding_hand and _in_reach(held, hand.global_position)
	return part_near(hand.global_position) != null


## Picks up the part the hand is on, if there is one in reach. Returns it, or null.
func try_grab_with(hand: XRController3D, action := "") -> GrabbablePart:
	if held or hand == null:
		return null
	var part := part_near(hand.global_position)
	if part and part.grab():
		held = part
		_carry_with(hand, action)
		part_grabbed.emit(part)
		# A mission can call the grab off as it hears of it (no wrist strap yet).
		Vibration.feel(hand, Vibration.GRAB if held else Vibration.MISTAKE, held == null)
		return part
	return null


func _carry_with(hand: XRController3D, action: String) -> void:
	_holding_hand = hand
	_holding_action = action
	_offset = held.global_position - hand.global_position
	# The slot it was lying in or on isn't news.
	_feel_for_slots(true)


## Lets go of the held part without dropping it anywhere: it goes straight
## back home. Missions use it for a part that can't be touched yet.
func cancel() -> void:
	if held == null:
		return
	var part := _let_go()
	part.cancel_grab()


func release() -> void:
	if held == null:
		return
	var hand := _holding_hand
	var part := _let_go()
	# What the slot it's over says about it, to feel it in the hand.
	var said := [""]
	var right := func(_zone, _part) -> void: said[0] = "right" if said[0] != "mistake" else said[0]
	var wrong := func(_zone, _part) -> void: said[0] = "wrong"
	var not_yet := func(_zone, _part) -> void: said[0] = "not yet"
	var zone := part.zone_for_drop()
	if zone:
		zone.snapped.connect(right)
		for turned_away in [zone.rejected, zone.blocked]:
			turned_away.connect(wrong)
		zone.refused.connect(not_yet)
	# A mission can count a mistake after the slot took the part: the power
	# button of a build that misses its challenge.
	var manager := get_node_or_null("/root/TrainingManager")
	var mistake := func(_count: int) -> void: said[0] = "mistake"
	if manager:
		manager.mistake_noted.connect(mistake)
	part.drop()
	part_dropped.emit(part)
	if manager:
		manager.mistake_noted.disconnect(mistake)
	if zone and is_instance_valid(zone):
		zone.snapped.disconnect(right)
		for turned_away in [zone.rejected, zone.blocked]:
			turned_away.disconnect(wrong)
		zone.refused.disconnect(not_yet)
	if said[0] == "right":
		Vibration.feel(hand, Vibration.SEATED_HEAVY if Sfx.sound_of(part) == &"snap_heavy" else Vibration.SEATED)
	elif said[0] in ["wrong", "mistake"]:
		Vibration.feel(hand, Vibration.MISTAKE, true)
	elif said[0] == "not yet":
		Vibration.feel(hand, Vibration.MISTAKE)


## The hand is empty again. Returns what it held.
func _let_go() -> GrabbablePart:
	var part := held
	held = null
	_holding_hand = null
	_holding_action = ""
	return part


## The slot the held part came over last, and how many it's over.
var _over: Area3D = null
var _slots := 0


## A tick as the part comes over a slot, whether it takes the part or not. Not
## as it leaves one, which uncovers another it was over already.
## Looks every other step: the hand can't tell, and it's a physics question.
func _feel_for_slots(quietly := false) -> void:
	if not quietly and Engine.get_physics_frames() % 2 == 1:
		return
	var newest: Area3D = null
	var count := 0
	for zone in held.slots_here():
		if is_instance_valid(zone) and zone.is_listening() and zone.is_about(held):
			newest = zone
			count += 1
	if not quietly and newest and newest != _over and count >= _slots:
		Vibration.feel(_holding_hand, Vibration.OVER_A_SLOT)
	_over = newest
	_slots = count


# ---------------------------------------------------------------- reach

## The part a hand at `point` would pick up, or null: the nearest surface that
## is in reach, can be grabbed and isn't behind something. Between two it's
## touching at once (stacked boards), the one whose middle is nearer.
func part_near(point: Vector3) -> GrabbablePart:
	var best: GrabbablePart = null
	var best_gap := INF
	var best_middle := INF
	var around := _parts_around(point)
	for part: GrabbablePart in around:
		if not part.can_grab() or not _in_reach(part, point):
			continue
		var gap := _nearest(part, point).distance_to(point)
		var middle := _middle(part).distance_to(point)
		if gap > best_gap + 0.001 or (gap > best_gap - 0.001 and middle >= best_middle):
			continue
		if _is_covered(part, point, around):
			continue
		best = part
		best_gap = gap
		best_middle = middle
	return best


func _in_reach(part: GrabbablePart, point: Vector3) -> bool:
	return part.grab_position().distance_to(point) <= grab_radius or _nearest(part, point).distance_to(point) <= touch_radius


## The parts with a collision shape close to a point. It asks the physics
## space, not the whole scene: the menu pointer asks every tick.
func _parts_around(point: Vector3) -> Array:
	var ball := SphereShape3D.new()
	ball.radius = maxf(grab_radius, touch_radius)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis(), point)
	var out := []
	for hit in get_viewport().find_world_3d().direct_space_state.intersect_shape(query, 64):
		if hit.collider is GrabbablePart and not hit.collider in out:
			out.append(hit.collider)
	return out


## The point of a part's collision shapes nearest to `point` (`point` itself
## when it's inside one), or the part's grab point if it has no shape.
static func _nearest(part: GrabbablePart, point: Vector3) -> Vector3:
	var best := part.grab_position()
	var best_distance := INF
	for shape in part.find_children("*", "CollisionShape3D", false, false):
		if shape.disabled or shape.shape == null:
			continue
		var box := _box(shape.shape)
		var on_it: Vector3 = shape.global_transform * (shape.global_transform.affine_inverse() * point).clamp(box.position, box.end)
		if on_it.distance_to(point) < best_distance:
			best = on_it
			best_distance = on_it.distance_to(point)
	return best


static func _box(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		return AABB(-shape.size * 0.5, shape.size)
	return shape.get_debug_mesh().get_aabb()


## The middle of a part's first collision shape.
static func _middle(part: GrabbablePart) -> Vector3:
	var shape := part.get_node_or_null("CollisionShape3D") as Node3D
	return shape.global_position if shape else part.grab_position()


## True when something is between the hand and the part: neither its nearest
## point nor its middle can be reached in a straight line.
func _is_covered(part: GrabbablePart, point: Vector3, around: Array) -> bool:
	# A hand resting in a thin panel that can't be taken off yet is on the
	# panel, not on what's under it (the line below starts inside the panel,
	# and wouldn't see it).
	for other: GrabbablePart in around:
		if other != part and not other.can_grab() and not _together(part, other) and _nearest(other, point).is_equal_approx(point) \
				and not _nearest(part, point).is_equal_approx(point):
			return true
	return not _is_clear(point, _nearest(part, point), part) and not _is_clear(point, _middle(part), part)


func _is_clear(from: Vector3, to: Vector3, part: GrabbablePart) -> bool:
	if from.is_equal_approx(to):
		return true
	var skip: Array[RID] = [part.get_rid()]
	var query := PhysicsRayQueryParameters3D.create(from, to)
	# Past anything that's one piece with the part: the CPU in its board.
	for i in 8:
		query.exclude = skip
		var hit := get_viewport().find_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return true
		if not (hit.collider is GrabbablePart and _together(part, hit.collider)):
			return false
		skip.append(hit.rid)
	return false


## True when one of the two parts is installed in the other (or in something
## that is): a hand on the CPU is a hand on the board it's in.
static func _together(a: GrabbablePart, b: GrabbablePart) -> bool:
	return _is_in(a, b) or _is_in(b, a)


static func _is_in(part: GrabbablePart, host: GrabbablePart) -> bool:
	var at: Node = part
	for i in 8:
		at = at.installed_zone if at is GrabbablePart and at.is_installed else at.get_parent()
		while at and not at is GrabbablePart:
			at = at.get_parent()
		if at == null:
			return false
		if at == host:
			return true
	return false
