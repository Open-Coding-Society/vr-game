extends RefCounted
## Makes Open World's items from data/parts_catalog.json (Phase 8).
##
## An item is a GrabbablePart. Its look is the OCS model at real scale
## (models/ocs/<model>/<model>.glb), or a Phase 3 device scene for a network
## device. Its ports are SnapZones made at the model's own snap_* empties, as
## the item's port set says: a motherboard's CPU socket at snap_cpu, its
## memory slots at snap_ram_1..4, a power supply's 24-pin socket at
## snap_24pin. So a part that snaps in lands exactly where the model's slot is.
##
## The zones are the missions' SnapZone, with the missions' compatibility
## rules (`compat`): a zone on a board has the board as its `host`, so a CPU
## dropped in its socket is checked against that board, and a wrong one is
## turned away with the same sentence as in Build your own PC.
##
## A cable is the missions' cable.gd (scenes/parts/cable.tscn): two plugs,
## each a GrabbablePart of its plug type ("atx24", "ethernet"...), with the
## OCS cable model's end pieces as their look.

const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const SnapZone := preload("res://scripts/snap_zone.gd")
const NetworkDevice := preload("res://scripts/network/network_device.gd")
const CableScene := preload("res://scenes/parts/cable.tscn")
const CableScript := preload("res://scripts/parts/cable.gd")

const MODEL_PATH := "res://models/ocs/%s/%s.glb"
## A port's catch box when its data gives no size (meters).
const PORT_SIZE := Vector3(0.04, 0.04, 0.04)
## A device's port also catches a plug this far around it.
const DEVICE_PORT_SIZE := Vector3(0.03, 0.03, 0.03)
## How far a port's link light sits from the middle of its jack (meters).
const LIGHT_ABOVE := 0.011
## A port this near a jack of the model (meters) is on it.
const ON_JACK := 0.004
## Where a new cable's two plugs start, either side of where it's spawned.
const CABLE_SPREAD := 0.07


## Makes the item `id` (named `uid` in the layout). Returns a GrabbablePart,
## a cable (Node3D with cable.gd) for a cable item, or null for an unknown id.
static func make(catalog, id: String, uid: String) -> Node3D:
	var entry: Dictionary = catalog.item(id)
	if entry.is_empty():
		return null
	var node: Node3D = _cable(catalog, entry) if entry.get("type") == "cable" else _part(catalog, entry)
	if node:
		node.name = uid
		node.set_meta("item", id)
		node.set_meta("uid", uid)
	return node


## The file an item's look comes from: its model, or a device's scene.
static func look_path(entry: Dictionary) -> String:
	if entry.get("type") == "device":
		return entry.scene
	var model: String = entry.get("model", entry.id)
	return MODEL_PATH % [model, model]


static func _part(catalog, entry: Dictionary) -> GrabbablePart:
	var look: Node3D
	if entry.get("type") == "device":
		look = _device(entry)
	else:
		var path := look_path(entry)
		if not ResourceLoader.exists(path):
			push_error("Open World: %s has no model at %s" % [entry.id, path])
			return null
		look = load(path).instantiate()
	var part := RigidBody3D.new()
	part.set_script(GrabbablePart)
	part.part_type = StringName("device" if entry.get("type") == "device" else str(entry.get("type")))
	part.display_name = entry.name
	part.free_placement = true
	part.spec = catalog.spec(entry.id)
	var mesh := Node3D.new()
	mesh.name = "Mesh"
	if entry.has("turn"):
		mesh.rotation_degrees = Vector3(0, float(entry.turn), 0)
	mesh.add_child(look)
	part.add_child(mesh)
	if entry.has("see_through"):
		_see_through(look, entry.see_through)
	if entry.has("ports"):
		_add_ports(part, look, catalog.port_sets[entry.ports])
	if look is NetworkDevice:
		_live_ports(part, look, entry.get("port_snaps", {}))
	_list_ports(part)
	return part


## Lists the part's ports on the part (all of them, and by port_id), so
## WorldPower.ports needn't look through the whole model each time.
static func _list_ports(part: GrabbablePart) -> void:
	var by_id := {}
	var all := part.find_children("*", "Area3D", true, false).filter(func(z) -> bool: return z.has_meta("port_id"))
	for zone in all:
		var id: String = zone.get_meta("port_id")
		if not by_id.has(id):
			by_id[id] = []
		by_id[id].append(zone)
	part.set_meta("ports", all)
	part.set_meta("ports_by_id", by_id)


## Glass pieces (the case's side panel) drawn see-through: their own
## material, with alpha. The model's atlas is opaque (the case notes).
static func _see_through(look: Node, glass: Dictionary) -> void:
	for piece_name in glass.get("nodes", []):
		var piece := look.find_child(piece_name, true, false) as MeshInstance3D
		if piece == null or piece.mesh == null:
			continue
		for i in piece.mesh.get_surface_count():
			var m := piece.get_active_material(i)
			if m is BaseMaterial3D:
				var clear := m.duplicate() as BaseMaterial3D
				clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				clear.albedo_color.a = float(glass.get("alpha", 0.3))
				piece.set_surface_override_material(i, clear)


## A network device's scene, quiet but for its network ports.
static func _device(entry: Dictionary) -> Node3D:
	var device: Node3D = load(entry.scene).instantiate()
	device.display_name = entry.name
	return device


## The ports of a port set, one SnapZone per snap_* empty that matches.
## Each is named after its port id and number ("ram_1", "ram_2"...).
static func _add_ports(part: GrabbablePart, look: Node3D, ports: Array) -> void:
	var made := {}
	for port in ports:
		var n := 0
		for pattern in port.snaps:
			for snap in _snaps(look, pattern):
				n += 1
				var zone := _zone(port, "%s_%d" % [port.id, n])
				zone.host = part
				zone.transform = _pose(relative(snap, part), port)
				# snap_for: another empty for some items (the starter board
				# stands on its own posts in the case).
				var others := {}
				for item_id in port.get("snap_for", {}):
					var other := look.find_child(port.snap_for[item_id], true, false) as Node3D
					if other:
						others[item_id] = zone.transform.affine_inverse() * _pose(relative(other, part), port)
				zone.set_meta("snap_for", others)
				part.add_child(zone)
				made[port.id] = made.get(port.id, []) + [zone]
	for port in ports:
		if port.has("requires"):
			for zone in made.get(port.id, []):
				for needed in made.get(port.requires, []):
					zone.prerequisites.append(needed)
	_lift_covers(look, made.get("m2", []))


## A board's M.2 heatsinks sit on top of its drives. Each comes off while a
## drive is under it, so the player can see the drive and take it out: the
## first covers M.2 slot 1, the second every other slot.
static func _lift_covers(look: Node3D, zones: Array) -> void:
	for n in [1, 2]:
		var cover := look.find_child("*_m2_heatsink_%d" % n, true, false) as Node3D
		var under := zones.slice(0, 1) if n == 1 else zones.slice(1)
		if cover == null:
			continue
		var show_cover := func(_zone, _part) -> void:
			cover.visible = not under.any(func(zone) -> bool: return zone.is_filled())
		for zone in under:
			zone.snapped.connect(show_cover)
			zone.removed.connect(show_cover)


## A network device's ports: live SnapZones for Ethernet plugs, its other
## zones and bodies off. A port its scene doesn't have on one of the OCS
## model's jacks yet is moved onto one (port_snaps).
static func _live_ports(part: GrabbablePart, device: Node3D, port_snaps: Dictionary) -> void:
	_quiet(device)
	var model := device.get_node_or_null("OcsModel") as Node3D
	# The wall jack lies on the desk: face up, or its port is under it.
	if model and port_snaps.values().any(func(n) -> bool:
			var jack := model.find_child(n, true, false)
			return jack != null and relative(jack, part).basis.y.normalized().y < -0.7):
		model.transform = Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO) * model.transform
	for zone in device.ports():
		zone.monitoring = true
		zone.monitorable = true
		zone.collision_layer = 1
		zone.collision_mask = 1
		zone.accepts = &"ethernet"
		zone.removable = true
		zone.hint = "Network ports take an Ethernet cable."
		zone.set_meta("port_id", "eth")
		var snap := model.find_child(port_snaps.get(String(zone.name), "-"), true, false) as Node3D if model else null
		if snap and not _is_on_a_jack(zone, model, device):
			var at := relative(device, part).affine_inverse() * relative(snap, part)
			zone.transform = Transform3D(at.basis.orthonormalized(), at.origin)
			zone.set_meta("moved", true)
			for child in zone.get_children():
				if child is CollisionShape3D:
					var box := BoxShape3D.new()
					box.size = DEVICE_PORT_SIZE
					child.shape = box
					child.position = Vector3.ZERO
				elif child.name in ["Socket", "SnapPoint"]:
					if child is Node3D:
						child.transform = Transform3D()
					if child.name == "Socket":
						child.visible = false
				elif child.name == "Light":
					# On the jack's upper edge, where a plug doesn't cover it.
					var up: Vector3 = zone.transform.basis.inverse() * Vector3.UP
					child.transform = Transform3D(Basis(), (up if absf(up.y) < 0.7 else Vector3.BACK) * LIGHT_ABOVE + Vector3(0, 0.002, 0))
	# The device's other sockets (a PC's power) do nothing here, and its names
	# are on the label that comes up when it's pointed at.
	for child in device.get_children():
		if child is SnapZone and not child in device.ports():
			child.visible = false
	# Only a router keeps its WAN and LAN tags, when they're by its jacks: which
	# port is which matters there.
	for label in device.find_children("*", "Label3D", true, false):
		var zone := label.get_parent()
		label.visible = device.kind == "router" and zone is Area3D and zone in device.ports() and _is_on_a_jack(zone, model, device) \
			and not zone.has_meta("moved")


## True when a device's port is where its scene's model has a jack.
static func _is_on_a_jack(zone: Node, model: Node, device: Node) -> bool:
	if model == null:
		return false
	var point := zone.get_node_or_null("SnapPoint")
	var at := relative(point if point else zone, device).origin
	return _snaps(model, "snap_*").any(func(jack) -> bool: return relative(jack, device).origin.distance_to(at) < ON_JACK)


## Bodies and areas off: the part around the device is what the hand grabs.
## Network ports are switched back on after (_live_ports).
static func _quiet(node: Node) -> void:
	if node is CollisionObject3D:
		node.collision_layer = 0
		node.collision_mask = 0
	if node is Area3D:
		node.monitoring = false
		node.monitorable = false
	for child in node.get_children():
		_quiet(child)


static func _zone(port: Dictionary, zone_name: String) -> SnapZone:
	var zone := Area3D.new()
	zone.set_script(SnapZone)
	zone.name = zone_name
	zone.accepts = StringName(port.accepts)
	zone.display_name = port.name
	zone.hint = port.get("hint", "")
	zone.compat = StringName(port.get("compat", ""))
	zone.removable = true
	zone.set_meta("port_id", port.id)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	var size = port.get("size", [])
	box.size = Vector3(size[0], size[1], size[2]) if typeof(size) == TYPE_ARRAY and size.size() == 3 else PORT_SIZE
	shape.shape = box
	zone.add_child(shape)
	var point := Marker3D.new()
	point.name = "SnapPoint"
	zone.add_child(point)
	return zone


## A port's pose: the empty's, unscaled, then its offset (along the empty's
## own axes) and turn.
static func _pose(at: Transform3D, port: Dictionary) -> Transform3D:
	var t := Transform3D(at.basis.orthonormalized(), at.origin)
	var offset = port.get("offset", [])
	if typeof(offset) == TYPE_ARRAY and offset.size() == 3:
		t = t * Transform3D(Basis(), Vector3(offset[0], offset[1], offset[2]))
	var turn = port.get("turn", [])
	if typeof(turn) == TYPE_ARRAY and turn.size() == 3:
		t = t * Transform3D(Basis.from_euler(Vector3(deg_to_rad(turn[0]), deg_to_rad(turn[1]), deg_to_rad(turn[2]))), Vector3.ZERO)
	return t


## The model's snap_* empties matching a pattern ("snap_ram_?"), by name.
static func _snaps(look: Node, pattern: String) -> Array:
	var found := look.find_children(pattern, "Node3D", true, false)
	found.sort_custom(func(a, b) -> bool: return String(a.name).naturalnocasecmp_to(String(b.name)) < 0)
	return found


## `node`'s transform relative to its ancestor `top`, worked out from the
## local transforms, so it works before the item is in the scene.
static func relative(node: Node, top: Node) -> Transform3D:
	var t := Transform3D()
	var at := node
	while at != null and at != top:
		if at is Node3D:
			t = (at as Node3D).transform * t
		at = at.get_parent()
	return t


## A cable: cable.gd's two plugs, each with its plug type and the OCS end
## piece as its look, and a wire in the cable's colour.
static func _cable(catalog, entry: Dictionary) -> Node3D:
	var cable: Node3D = CableScene.instantiate()
	cable.end_a_position = Vector3(-CABLE_SPREAD, 0, 0)
	cable.end_b_position = Vector3(CABLE_SPREAD, 0, 0)
	var spec: Dictionary = entry.cable
	cable.set_meta("ends", [cable.get_node("EndA"), cable.get_node("EndB")])
	var model: String = entry.get("model", entry.id)
	for i in 2:
		var end_name: String = ["EndA", "EndB"][i]
		var letter: String = ["a", "b"][i]
		var end: GrabbablePart = cable.get_node(end_name)
		end.part_type = StringName(spec.ends[i])
		end.display_name = spec.get("plug", entry.name)
		end.free_placement = true
		end.set_meta("end", i)
		end.set_meta("cable", cable)
		end.get_node("Name").visible = false
		CableScript.put_plug(end, model, letter)
	var wire: MeshInstance3D = cable.get_node("Wire")
	var tube := (wire.mesh as CylinderMesh).duplicate() as CylinderMesh
	tube.top_radius = float(spec.get("radius", 0.004))
	tube.bottom_radius = tube.top_radius
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color.html(str(spec.get("color", "#1C1E22")))
	paint.roughness = 0.8
	tube.material = paint
	wire.mesh = tube
	return cable
