extends Node3D
## A cable: a plug at each end and a wire between them. Each plug is a
## GrabbablePart, so the grab layer and the SnapZones treat it like any other
## part: a mission's registry gives each end its type ("hdmi", "usb",
## "ethernet", or "power_plug" and "wall_plug" for the two ends of a power
## cable) and a port is a SnapZone that accepts that type.
##
## This script only looks after the wire, bending it between the two ends as
## they move, and puts the ends where the mission scene wants them.
##
## The wire hangs a little and bows to one side, each cable by its own amount,
## and a second cable between the same two devices bows further: two paths look
## like two. wire_point() is the curve, for whatever travels along it (packets).
##
## It also tells whoever listens (a network mission) when the cable joins two
## ports: `plugged` once both ends are in, `unplugged` when either comes out.
##
## Phase 12: each end looks like its real plug, the OCS cable model's end piece
## (put_plug). A mission calls dress_from_types() once its registry has given
## the ends their types (PLUG_LOOKS); Open World puts its catalog cables' plugs
## on the same way.

const MODEL_PATH := "res://models/ocs/%s/%s.glb"
## A mission cable end's type -> [the OCS cable model, its end ("a" or "b")].
## A power cable's tower end is the IEC connector (cable_power's end b) and
## its wall end the mains plug (end a); a keyboard's or mouse's plug is USB-A.
const PLUG_LOOKS := {
	"ethernet": ["cable_ethernet", "a"], "wan": ["cable_ethernet", "a"],
	"hdmi": ["cable_hdmi", "a"], "usb": ["cable_usb_device", "a"],
	"power_plug": ["cable_power", "b"], "wall_plug": ["cable_power", "a"],
}

## Both ends are in ports: the cable now joins port_a and port_b (SnapZones).
signal plugged(cable, port_a, port_b)
## One end came out of its port, so the cable no longer joins them.
signal unplugged(cable, port_a, port_b)

## Where each plug starts, relative to the cable (meters). Set these on the
## instance; the plugs are moved before they note where their home is.
@export var end_a_position := Vector3(-0.1, 0.0, 0.0)
@export var end_b_position := Vector3(0.1, 0.0, 0.0)
## For a cable that is part of a device, such as a keyboard's: the node the
## wire comes out of. When set, EndA is taken out and the cable has one plug.
@export var fixed_end: NodePath
## For a cable that is already plugged in: the node its far end stays at. When
## set, EndB is taken out too. With both fixed, the cable is only a wire
## between two nodes, e.g. last mission's HDMI cable still in place.
@export var fixed_end_b: NodePath
## For a cable that starts plugged in (a network that is already cabled):
## the ports, SnapZones, its EndA and EndB start in. The mission calls
## plug_in_start_ports() once it has given the ports their types.
@export var start_ports: Array[NodePath] = []
## Every cable is in this group.
const GROUP := &"cables"
## How much the wire's middle bows to the side: a little for every cable, and
## this much more for each one that joins the same two devices already (meters).
const BOW := 0.003
const BESIDE := 0.028
## How much of its length it hangs, at most: it never dips below its lower end.
const HANG := 0.1
## The wire's mesh: how many straight pieces, and how many sides.
const PIECES := 8
const SIDES := 6
## A plug let go over nothing lies at least this far from any port (meters), so
## it can't be taken for plugged in.
const CLEAR_OF_PORTS := 0.05

## How far behind a plug's origin the wire leaves it (meters): along the plug's
## own up, so a plug lying in its port has the wire at its back too.
@export var wire_lift := 0.012

var _from: Node3D
var _to: Node3D
## The plugs are put at their start positions the first time only, so a cable
## that leaves the scene tree and comes back keeps its plugs where they are.
var _placed := false
## The ports the two ends are in right now (null when an end is free).
var port_a: Area3D = null
var port_b: Area3D = null

## What every wire's mesh has in common: the corners round it, and which points
## make its triangles.
static var _corners := PackedVector2Array()
static var _triangles := PackedInt32Array()
## The wire as last drawn: its two ends and the bend between them.
var _drawn := PackedVector3Array()
## Half the wire's width and half its height (a Cloud link is a flat band).
var _radius := Vector2(0.004, 0.004)
var _number := 0
## How many cables between the same two devices this one goes around.
var _beside := 0

@onready var wire: MeshInstance3D = $Wire


func _enter_tree() -> void:
	if _placed:
		return
	_placed = true
	# This runs before the plugs' own _ready, which is when a part notes its home.
	var a := get_node_or_null("EndA") as Node3D
	var b := get_node_or_null("EndB") as Node3D
	if a and not fixed_end.is_empty():
		a.free()
	elif a:
		a.position = end_a_position
	if b and not fixed_end_b.is_empty():
		b.free()
	elif b:
		b.position = end_b_position


func _ready() -> void:
	_number = get_tree().get_nodes_in_group(GROUP).size()
	add_to_group(GROUP)
	_take_wire_look()
	_from = get_node_or_null(fixed_end if not fixed_end.is_empty() else NodePath("EndA")) as Node3D
	_to = get_node_or_null(fixed_end_b if not fixed_end_b.is_empty() else NodePath("EndB")) as Node3D
	for end in [get_node_or_null("EndA"), get_node_or_null("EndB")]:
		if end and end.has_signal("installed"):
			end.installed.connect(_on_end_installed)
			end.removed.connect(_on_end_removed)
	_stretch()


## Puts each end into its start port, as if the player had plugged it in
## (the port judges it, so a plug of the wrong type stays out). Any end with
## no start port is left where it is.
func plug_in_start_ports() -> void:
	var ends := [get_node_or_null("EndA"), get_node_or_null("EndB")]
	for i in mini(start_ports.size(), 2):
		var zone := get_node_or_null(start_ports[i]) as Area3D
		var end = ends[i]
		if zone == null or end == null or end.is_installed:
			continue
		end.global_transform = zone.snap_transform()
		zone.judge(end)
		if not end.is_installed:
			end.return_home()
			push_error("%s: %s can't start in %s" % [name, end.name, start_ports[i]])


## True when both ends are in ports.
func is_plugged() -> bool:
	return port_a != null and port_b != null


func _on_end_installed(end: Node, zone: Area3D) -> void:
	if end.name == "EndA":
		port_a = zone
	else:
		port_b = zone
	if is_plugged():
		_beside = _first_free_way()
		plugged.emit(self, port_a, port_b)


func _on_end_removed(end: Node, zone: Area3D) -> void:
	_find_a_place_to_lie(end, zone)
	var was := is_plugged()
	var a := port_a
	var b := port_b
	if end.name == "EndA":
		port_a = null
	else:
		port_b = null
	_beside = 0
	if was:
		unplugged.emit(self, a, b)


## The two devices a plugged cable joins.
func _joins() -> Array:
	return [port_a.get_parent(), port_b.get_parent()] if is_plugged() else []


## How many ways between its two devices are taken by other cables, up to the
## first free one.
func _first_free_way() -> int:
	var mine := _joins()
	var taken := []
	for other in get_tree().get_nodes_in_group(GROUP):
		if other != self and other.is_plugged() and other._joins().all(func(d) -> bool: return d in mine) and mine.all(func(d) -> bool: return d in other._joins()):
			taken.append(other._beside)
	var way := 0
	while way in taken:
		way += 1
	return way


## A plug that started in its port may have nowhere else to go home to, or a
## place behind a device where nobody finds it. So as it comes out it gets a
## place to lie, if it needs one: in the open in front of the port.
func _find_a_place_to_lie(end: Node3D, port: Area3D) -> void:
	if start_ports.is_empty() or end.get("free_placement") or not end.is_inside_tree():
		return
	var up := Vector3(0.0, 0.02, 0.0)
	if _is_open(end, end.home_transform.origin, up):
		return
	var shape := end.get_node("CollisionShape3D") as CollisionShape3D
	var rest := Vector3(0.0, maxf(0.0, shape.shape.size.y * 0.5 - shape.position.y), 0.0) if shape.shape is BoxShape3D else Vector3.ZERO
	var out: Vector3 = port.snap_transform().origin
	var camera := get_viewport().get_camera_3d()
	var towards: Vector3 = (camera.global_position - out) if camera else Vector3.BACK
	towards.y = 0.0
	towards = towards.normalized() if towards.length() > 0.01 else Vector3.BACK
	var side := towards.cross(Vector3.UP)
	for far in [0.08, 0.11, 0.14, 0.18, 0.22, 0.27]:
		for turn in [0.0, 0.04, -0.04, 0.08, -0.08, 0.13, -0.13]:
			var over: Vector3 = out + towards * far + side * turn
			var down := PhysicsRayQueryParameters3D.create(over + Vector3(0, 0.1, 0), over - Vector3(0, 0.6, 0))
			down.exclude = [end.get_rid()]
			var hit := get_world_3d().direct_space_state.intersect_ray(down)
			if hit and hit.position.y < out.y and not hit.collider is RigidBody3D and _is_open(end, hit.position + rest, up):
				end.home_transform = Transform3D(Basis(), hit.position + rest)
				return


## True when a plug lying at `at` is clear of every port and other part, and can
## be seen.
func _is_open(end: Node3D, at: Vector3, up: Vector3) -> bool:
	for zone in get_tree().get_nodes_in_group(&"snap_zones"):
		if zone.is_inside_tree() and zone.accepts == end.part_type and zone.snap_transform().origin.distance_to(at) < CLEAR_OF_PORTS:
			return false
	var space := get_world_3d().direct_space_state
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = BoxShape3D.new()
	room.shape.size = Vector3(0.03, 0.02, 0.03)
	room.transform = Transform3D(Basis(), at + up)
	room.exclude = [end.get_rid()]
	if not space.intersect_shape(room, 1).is_empty():
		return false
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	var aside := camera.global_basis.x * 0.02
	return [Vector3.ZERO, up, up + aside, up - aside].all(func(off: Vector3) -> bool:
		var look := PhysicsRayQueryParameters3D.create(camera.global_position, at + Vector3(0.0, 0.005, 0.0) + off)
		look.exclude = [end.get_rid()]
		return space.intersect_ray(look).is_empty())


func _process(_delta: float) -> void:
	_stretch()


## The two points the wire runs between, in world space.
func wire_ends() -> Array[Vector3]:
	if _from == null or _to == null:
		return []
	return [_wire_start(_from), _wire_start(_to)]


## Where the wire meets one end: at the plug's back.
func _wire_start(end: Node3D) -> Vector3:
	return end.global_position + end.global_basis.y.normalized() * wire_lift


## The wire ends at `at` instead of at this plug, for a plug on the far side of
## something the wire must go round (the sockets on a monitor's back).
func lead_out(plug: Node3D, at: Node3D) -> void:
	if plug == _from:
		_from = at
	elif plug == _to:
		_to = at


## The point at `t` along the wire, from EndA's side (0) to EndB's (1), in
## world space. Straight on from wire_ends() when the cable has no ends.
func wire_point(t: float) -> Vector3:
	var ends := wire_ends()
	return _bend(ends[0], ends[1], _hang(ends[0], ends[1]), t) if not ends.is_empty() else global_position


static func _bend(a: Vector3, b: Vector3, hang: Vector3, t: float) -> Vector3:
	return a.lerp(b, t) + hang * (4.0 * t * (1.0 - t))


## How far the middle of the wire is from the straight line between its ends.
func _hang(a: Vector3, b: Vector3) -> Vector3:
	var along := b - a
	var flat := Vector3(along.x, 0.0, along.z)
	var down := Vector3.DOWN * minf(along.length() * HANG, absf(along.y) * 0.25)
	if flat.length() < 0.001:
		return down
	# To the side, the same side whichever way round the cable is. Seen end on
	# there's no telling the sides apart, so there it goes over the top instead,
	# and nothing jumps as the player carries the end round.
	var heading := flat.normalized()
	var across := clampf(heading.x / 0.35, -1.0, 1.0) * PI / 2.0
	var bow := Vector3(-heading.z, 0.0, heading.x) * sin(across) + Vector3.UP * cos(across)
	return down + bow * (BOW * (_number % 3) + BESIDE * _beside) * minf(1.0, flat.length() / 0.15)


## The wire's thickness and colour come from the scene's (or Open World's)
## 1 m of straight wire, before the curve takes its place.
func _take_wire_look() -> void:
	var look := wire.mesh
	if look:
		_radius = Vector2(look.get_aabb().size.x, look.get_aabb().size.z) * 0.5
	if look and wire.material_override == null:
		wire.material_override = wire.get_active_material(0)
	wire.mesh = ArrayMesh.new()
	if _triangles.is_empty():
		for j in SIDES:
			_corners.append(Vector2.from_angle(TAU * j / SIDES))
		for i in PIECES:
			for j in SIDES:
				var a := i * SIDES + j
				var b := i * SIDES + (j + 1) % SIDES
				_triangles.append_array([a, b, a + SIDES, b, b + SIDES, a + SIDES])


## Draws the wire again if one of its ends has moved.
func _stretch() -> void:
	var ends := wire_ends()
	if ends.is_empty() or ends[0].distance_to(ends[1]) < 0.001:
		wire.visible = false
		return
	wire.visible = true
	var now := PackedVector3Array([ends[0], ends[1], _hang(ends[0], ends[1])])
	if _drawn.size() == 3 and now[0].is_equal_approx(_drawn[0]) and now[1].is_equal_approx(_drawn[1]) and now[2].is_equal_approx(_drawn[2]):
		return
	_drawn = now
	wire.global_transform = Transform3D(Basis(), (now[0] + now[1]) * 0.5)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	points.resize((PIECES + 1) * SIDES)
	normals.resize(points.size())
	var along := now[1] - now[0]
	var side := along.cross(Vector3.UP if absf(along.normalized().y) < 0.9 else Vector3.RIGHT)
	var n := 0
	for i in PIECES + 1:
		var t := float(i) / PIECES
		var at := along * (t - 0.5) + now[2] * (4.0 * t * (1.0 - t))
		var ahead := (along + now[2] * (4.0 - 8.0 * t)).normalized()
		side = (side - ahead * side.dot(ahead)).normalized()
		var top := side.cross(ahead)
		for corner in _corners:
			points[n] = at + side * (corner.x * _radius.x) + top * (corner.y * _radius.y)
			normals[n] = (side * (corner.x * _radius.y) + top * (corner.y * _radius.x)).normalized()
			n += 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = _triangles
	var mesh := wire.mesh as ArrayMesh
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


## Gives each end the plug its type calls for (PLUG_LOOKS). Ends with no
## look (a Cloud link) keep their box.
func dress_from_types() -> void:
	for end_name in ["EndA", "EndB"]:
		var end := get_node_or_null(end_name) as Node3D
		if end == null or not "part_type" in end:
			continue
		var look: Array = PLUG_LOOKS.get(String(end.part_type), [])
		if not look.is_empty():
			put_plug(end, look[0], look[1])


## Puts the OCS cable model's end piece (`<model>_end_<letter>`) on a cable
## end as its "Plug", with the plug's face on the end's origin and the plug
## rising along +Y, the way the wire leaves, as every port expects. The box
## look is hidden. Returns false (nothing changes) without that model or piece.
static func put_plug(end: Node3D, model: String, letter: String) -> bool:
	var path := MODEL_PATH % [model, model]
	if not ResourceLoader.exists(path):
		return false
	var look: Node3D = (load(path) as PackedScene).instantiate()
	var piece := look.find_child("%s_end_%s" % [model, letter], true, false) as Node3D
	var snap := look.find_child("snap_end_" + letter, true, false) as Node3D
	var done := piece != null and snap != null
	if done:
		var old := end.get_node_or_null("Plug")
		if old:
			end.remove_child(old)
			old.free()
		var mesh := end.get_node_or_null("Mesh") as Node3D
		if mesh:
			mesh.visible = false
		var copy := piece.duplicate() as Node3D
		for child in copy.get_children():
			copy.remove_child(child)
			child.free()
		copy.name = "Plug"
		copy.set_meta("model_piece", String(piece.name))
		copy.transform = _relative(snap, look).affine_inverse() * _relative(piece, look)
		end.add_child(copy)
	look.free()
	return done


static func _relative(node: Node, top: Node) -> Transform3D:
	var t := Transform3D()
	var at := node
	while at != null and at != top:
		if at is Node3D:
			t = (at as Node3D).transform * t
		at = at.get_parent()
	return t

