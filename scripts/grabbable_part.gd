extends RigidBody3D
## A part the player can pick up and drop: a RAM stick, a CPU, a network cable...
##
## VR rule 7: this node holds the logic and a simple collision shape, and the
## visual mesh is a child, so swapping in a real model only replaces that child.
## VR rule 8: the node's origin is the snap point (e.g. the bottom edge of a RAM
## stick), so a SnapZone can place it by matching transforms.
##
## The part never knows what is moving it. A grabber (mouse now, controllers or
## hands later) calls grab(), moves the part, then calls drop().
##
## On drop() the part looks which SnapZones it is over and asks one of them to
## judge it: the one whose place it is really at, even when a big part like a
## keyboard covers several slots at once. One drop is one decision. Let go where
## it was picked up, a part is just put back: that's never a mistake.

const PartsCatalog := preload("res://scripts/parts/parts_catalog.gd")

## Emitted by drop(), before a zone judges the part.
signal dropped(part)
## Emitted when a SnapZone accepts the part.
signal installed(part, zone)
## Emitted when the part leaves the zone it was installed in: pulled out of a
## removable slot, swapped for another part, or sent home.
signal removed(part, zone)

## What kind of part this is. A SnapZone accepts parts whose type matches its own.
@export var part_type: StringName = &"ram"
## The name shown to students in hints and on the success panel.
@export var display_name: String = "RAM stick"
## For a part that comes in several versions: its id in data/parts_catalog.json
## (e.g. "cpu_mid"). The catalog then gives the part its type, its name, the
## text of its Name label and its tier's colour, and `spec` holds its specs.
@export var variant: String = ""

## For a part whose name is what tells it from the others (a job's card): the
## name stays on when it's in its slot.
@export var keeps_its_name := false

## Open World: a dropped part stays where it was let go. No slot judges it
## and it doesn't go back home; the scene sets it down (open_world.gd).
@export var free_placement := false

## The part's catalog entry ({} for a part with no variant).
var spec: Dictionary = {}

var is_held := false:
	set(value):
		if value != is_held:
			is_held = value
			_light_name(value)
var is_installed := false
## The SnapZone the part is installed in (null when it isn't).
var installed_zone: Area3D = null
## Where the part goes back to when it's dropped somewhere that isn't its slot.
var home_transform: Transform3D
## SnapZones the part is over right now (they add and remove themselves, and
## drop() looks again: they hear of a move a moment late).
var zones_under: Array[Area3D] = []
## Where it was let go: its middle(), or the point the mouse was on.
var let_go_at := Vector3.ZERO
## Where it was when it was picked up, and the slot it was pulled out of.
var picked_from: Transform3D
var _pulled_from: Area3D = null
## Set for one grab() by a grabber that calls pull() itself: the mouse waits for a drag, so a
## click on a plug doesn't unplug it.
var waits_for_pull := false
var _pulled_place := -1
## The name's own colour and outline, while the part is held.
var _name_look := []
## Whether its name showed before it went into a slot.
var _name_shown := false

## Slots whose places are this close together (meters) are one spot: the steps
## at the CPU, or two ports side by side.
const SAME_SPOT := 0.008
## A slot only judges a part let go this close to it (meters): a hand's reach,
## or the little a pointer can be off. Further off, the part just touches it
## with an edge, and that's a drop on nothing, or on another part of the board.
const NEAR := 0.03
const NEAR_POINTER := 0.01
var _near := NEAR


func _ready() -> void:
	# Parts never fall or tumble. Dropping one outside a slot sends it home
	# instead, so nothing ends up on the floor out of reach (VR rule 2).
	# Static, not kinematic: the physics puts a kinematic body back where it last
	# saw it, so a part let go on the move ended up in the air beside its slot.
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	home_transform = global_transform
	if variant != "":
		apply_variant()


## Makes the part the catalog's `variant`: type, name, label and tier colour.
func apply_variant() -> void:
	spec = PartsCatalog.shared().spec(variant)
	if spec.is_empty():
		push_error('%s: "%s" isn\'t a part in data/parts_catalog.json' % [name, variant])
		return
	part_type = StringName(spec.type)
	display_name = spec.name
	var tag := get_node_or_null("Name") as Label3D
	if tag:
		tag.text = spec.name
	var tint := StandardMaterial3D.new()
	tint.albedo_color = PartsCatalog.TIER_COLORS[spec.tier]
	tint.roughness = 0.8
	var mesh := get_node_or_null("Mesh")
	if mesh:
		for piece in [mesh] + mesh.find_children("*", "MeshInstance3D", true, false):
			if piece is MeshInstance3D:
				piece.material_override = tint


func can_grab() -> bool:
	if is_held:
		return false
	# An installed part stays put, unless its slot lets it be pulled out again.
	return not is_installed or (installed_zone != null and installed_zone.can_remove(self))


## Where a hand reaches for the part: its origin, or a child Marker3D named
## GrabPoint, for a big part whose origin (its snap point) is at one edge.
func grab_position() -> Vector3:
	var point := get_node_or_null("GrabPoint") as Node3D
	return point.global_position if point else global_position


## Picks the part up. One that is in a removable slot comes out of it, at once
## or, with `waits_for_pull`, when pull() is called.
func grab() -> bool:
	if not can_grab():
		return false
	picked_from = global_transform
	_pulled_from = installed_zone if is_installed else null
	_pulled_place = installed_zone.installed_parts.find(self) if is_installed else -1
	is_held = true
	if not waits_for_pull:
		pull()
	waits_for_pull = false
	return true


## A name printed dark on something light (the shelf's boards) can't be read over
## a dark case, so in the hand it's white with a black outline. A card's name
## goes with its card and stays as it is.
func _light_name(held: bool) -> void:
	var tag := get_node_or_null("Name") as Label3D
	if tag == null or keeps_its_name:
		return
	if held and tag.modulate.get_luminance() < 0.3:
		_name_look = [tag.modulate, tag.outline_size]
		tag.modulate = Color.WHITE
		tag.outline_size = 10
	elif not held and not _name_look.is_empty():
		tag.modulate = _name_look[0]
		tag.outline_size = _name_look[1]
		_name_look = []


## Pulled out of a removable slot: the slot is empty again.
func pull() -> void:
	if is_held and is_installed:
		installed_zone.remove(self)


## The middle of the part on the table: what lines up with the middle of its
## slot. A model's origin can be at a corner, but it's held by its middle.
func middle() -> Vector3:
	return global_transform * middle_offset()


## middle() in the part's own space.
func middle_offset() -> Vector3:
	var shape := get_node_or_null("CollisionShape3D") as Node3D
	return Vector3(shape.position.x, 0.0, shape.position.z) if shape else Vector3.ZERO


## Moves the part so that its middle() is at `to`.
func move_middle(to: Vector3) -> void:
	global_position = to - global_basis * middle_offset()


## Lets go of the part. The SnapZone it was let go on gets the chance to take
## it; if none does, it goes back home. A pointer passes `at`, the point it is
## on, and `over`, the zones there; a hand passes nothing: the part is where
## it is.
func drop(at = null, over: Array = []) -> void:
	if not is_held:
		return
	_near = NEAR if at == null else NEAR_POINTER
	if at == null:
		_look_under()
	else:
		let_go_at = at
		zones_under.assign(over)
		if over.is_empty():
			_look_under(at)
	is_held = false
	dropped.emit(self)
	if free_placement:
		if at != null:
			move_middle(at)
		home_transform = global_transform
		return
	# A pointer that names slots has looked at those places already (aim_at).
	if over.is_empty() and is_on_other_place(let_go_at):
		var own := _own_slot()
		if own:
			own.turn_away(self)
		return_home()
		return
	var zone := zone_for_drop()
	if zone and _is_back_where_it_was(zone):
		zone = null
	if zone:
		zone.judge(self)
	if not is_installed:
		return_home()


## The grab is called off (a click, or the mission says the part can't be
## touched yet): the part goes back where it was, into its slot if it was
## pulled out of one, and no other zone judges it.
func cancel_grab() -> void:
	if not is_held:
		return
	is_held = false
	if is_installed:
		return  # It never came out.
	if free_placement:
		# Open World asks zone_for_drop() and sets the part down itself.
		global_transform = picked_from
		let_go_at = middle()
		zones_under.assign([_pulled_from] if _pulled_from else [])
		return
	if _pulled_from and _pulled_from.can_take(self):
		_pulled_from.put_back(self, _pulled_place)
	if not is_installed:
		return_home()


## True when `zone` won't take the part and the part was hardly moved: it's
## nearer to where it was picked up than to the zone's place, or it's still over
## the place it lay in (the side panel put back on its case).
func _is_back_where_it_was(zone: Area3D) -> bool:
	if zone.can_take(self):
		return false
	var was := picked_from * middle_offset()
	if let_go_at.distance_to(was) < _distance_to(zone):
		return true
	return _pulled_from == null and zones_under.any(func(z) -> bool:
		return (z == zone or z.accepts == part_type) and z.gap_for(self, was) == 0.0)


## The board model's sockets that are easily taken for another part's slot: the
## kind of part each is for, and half its size around the model's own marker.
const SOCKETS := {
	"snap_cpu": [&"cpu", Vector3(0.03, 0.012, 0.03)],
	"snap_pcie_x16_1": [&"gpu", Vector3(0.048, 0.012, 0.006)],
	"snap_pcie_x16_2": [&"gpu", Vector3(0.048, 0.012, 0.006)],
}
## What goes in a board's sockets.
const BOARD_PARTS: Array[StringName] = [&"cpu", &"gpu", &"ram", &"storage"]
## A plug that stays in its port (scripts/parts/fixed_plug.gd), +Y out of it.
const STUCK_PLUG := AABB(Vector3(-0.006, -0.004, -0.005), Vector3(0.012, 0.016, 0.01))
## Let go this near its own slot's place (meters), a part is for that slot, whatever
## is beside it. The sockets on a board are wide apart, and plugs are not.
const RIGHT_ON_BOARD := 0.01
const RIGHT_ON_PORT := 0.004
## A slot this near a socket (meters) is that socket's own.
const SAME_SOCKET := 0.01


## The places around that are plainly for something else and have no slot in
## this scene: [[where, box, RIGHT_ON_...], ...]. A drop on one isn't about the slot beside it.
func other_places() -> Array:
	var out := []
	if free_placement or not is_inside_tree():
		return out
	for cable in get_tree().get_nodes_in_group(&"cables"):
		for path: NodePath in [cable.fixed_end, cable.fixed_end_b]:
			var plug := (cable.get_node_or_null(path) if not path.is_empty() else null) as Node3D
			if plug and "part_type" in plug and not plug.has_method("grab") and plug.is_visible_in_tree():
				out.append([plug.global_transform, STUCK_PLUG, RIGHT_ON_PORT])
	if part_type in BOARD_PARTS:
		var scene: Node = owner if owner else get_parent()
		for socket_name in SOCKETS:
			var row: Array = SOCKETS[socket_name]
			if row[0] == part_type:
				continue
			for socket: Node3D in scene.find_children(socket_name, "Node3D", true, false):
				if socket.is_visible_in_tree() and not is_ancestor_of(socket) and not _has_slot(socket.global_position):
					out.append([socket.global_transform, AABB(-row[1], row[1] * 2.0), RIGHT_ON_BOARD])
	return out


func is_on_other_place(point: Vector3) -> bool:
	return other_places().any(func(p) -> bool: return p[1].grow(0.001).has_point(p[0].affine_inverse() * point))


func _has_slot(place: Vector3) -> bool:
	return get_tree().get_nodes_in_group(&"snap_zones").any(func(z) -> bool:
		return z.is_listening() and z.snap_transform().origin.distance_to(place) < SAME_SOCKET)


## The nearest slot still open for this kind of part, or null.
func _own_slot() -> Area3D:
	return _nearest(get_tree().get_nodes_in_group(&"snap_zones").filter(func(z) -> bool:
		return z.is_listening() and z.accepts == part_type and not z.working and not z.is_filled()))


## The one zone that decides about this drop, or null when over none: the one
## whose place the part is nearest to, among those it was let go right on (or,
## on none, those it touches). When several share a spot (Phase 5's steps at
## the CPU), the one that takes this part now; else the one that takes this
## kind of part but not yet (it says what comes first).
func zone_for_drop() -> Area3D:
	if is_held:
		_near = NEAR
		_look_under()
	var pool := zones_under.filter(func(z) -> bool: return not z.is_step_over())
	var on := pool.filter(func(z) -> bool: return z.gap_for(self, let_go_at) == 0.0)
	var open_steps := on.filter(func(z) -> bool: return z.is_unlocked() and (z.swappable or not z.is_filled()))
	if on.is_empty():
		pool = pool.filter(func(z) -> bool: return z.gap_for(self, let_go_at) <= _near)
	else:
		pool = on
		# A step that's done or isn't open yet has no say over one that is open
		# and takes this part: the screwdriver on the cooler is about its screws.
		if open_steps.any(func(z) -> bool: return z.can_take(self)):
			pool = open_steps
	var best := _nearest(pool)
	if best == null:
		return null
	# Right on one slot, only that one counts. Off to the side of two, it's the
	# one the part is for.
	var reach := maxf(_distance_to(best) + SAME_SPOT, _distance_to(best) * 1.5)
	var spot := pool.filter(func(z) -> bool: return _distance_to(z) <= reach)
	var taking := spot.filter(func(z) -> bool: return z.can_take(self))
	var its_kind := spot.filter(func(z) -> bool: return z.accepts == part_type and not z.working)
	if not taking.is_empty():
		return _nearest(taking)
	if not its_kind.is_empty():
		return _nearest(its_kind)
	return _nearest(open_steps) if not open_steps.is_empty() else best


func _nearest(pool: Array) -> Area3D:
	var best: Area3D = null
	for zone in pool:
		if best == null or _distance_to(zone) < _distance_to(best):
			best = zone
	return best


func _distance_to(zone: Area3D) -> float:
	return zone.distance_for(self, let_go_at)


## The slots the part is over right now, looked up afresh.
func slots_here() -> Array[Area3D]:
	_look_under()
	return zones_under


## Fills zones_under with the zones the part would touch with its middle at
## `at` (where it is, when that's left out).
func _look_under(at = null) -> void:
	let_go_at = middle() if at == null else at
	zones_under.clear()
	if not is_inside_tree():
		return
	var moved := Transform3D(Basis(), let_go_at - middle())
	var query := PhysicsShapeQueryParameters3D.new()
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for shape: CollisionShape3D in find_children("*", "CollisionShape3D", false, false):
		if shape.disabled or shape.shape == null:
			continue
		query.shape = shape.shape
		query.transform = moved * shape.global_transform
		for hit in get_world_3d().direct_space_state.intersect_shape(query, 64):
			var zone := hit.collider as Area3D
			if zone and zone.has_method("judge") and zone.is_listening() and zone.is_about(self) \
					and not zones_under.has(zone) and not is_ancestor_of(zone):
				zones_under.append(zone)


func return_home() -> void:
	global_transform = home_transform


## Puts the part somewhere new and makes that its home, still free to grab.
## Used by pass-through zones (data moving from one stage to the next).
func move_home(at: Transform3D) -> void:
	global_transform = at
	home_transform = at


## Called by the SnapZone that accepted the part.
func install(zone: Node3D, at: Transform3D) -> void:
	global_transform = at
	var tag := get_node_or_null("Name") as Label3D
	if tag and not keeps_its_name:
		# In its slot the part speaks for itself: its name would pile up on
		# the slot's and its neighbours'.
		_name_shown = tag.visible
		tag.visible = false
	is_installed = true
	installed_zone = zone
	installed.emit(self, zone)


## Called by a SnapZone that gives the part up (it was swapped for another):
## the part is free again and goes back where it came from.
func uninstall() -> void:
	_leave_zone()
	return_home()


## Called by a removable SnapZone as the player pulls the part out: free
## again, and still in the hand (it doesn't jump home).
func pull_out() -> void:
	_leave_zone()


func _leave_zone() -> void:
	var zone := installed_zone
	is_installed = false
	installed_zone = null
	var tag := get_node_or_null("Name") as Label3D
	if tag and _name_shown and not keeps_its_name:
		tag.visible = true
	if zone:
		removed.emit(self, zone)
