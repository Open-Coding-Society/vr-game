extends RefCounted
## One check for every scene with ports (run_mode_tests, run_network_tests and
## run_cloud_tests share it): is what the player aims at where they see it?
## Each function returns a list of what's wrong, empty when all is well.
##
## The models' own snap_* nodes say where the real ports are: the node stands
## in the port's mouth and its +Y points out of it, the way a plug's body goes.

const SnapZone := preload("res://scripts/snap_zone.gd")
const LinkLight := preload("res://scripts/parts/link_light.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")

## How far a port, a light or a plug may be from the model's own (meters).
const NEAR := 0.01
## And how far its plug may lean from the way the port faces (degrees).
const LEAN := 5.0

## What a port takes -> the names of the model's nodes it can stand on.
const PORT_NODES := {
	"ethernet": ["snap_port_*", "snap_lan*"], "wan": ["snap_port_*"],
	"hdmi": ["snap_hdmi*", "snap_gpu_hdmi*"], "usb": ["snap_usb_*"],
	"power": ["snap_power", "snap_power_in*"], "power_plug": ["snap_power", "snap_power_in*"],
	"wall_plug": ["snap_outlet_*"], "link": ["snap_link_*"],
}


## Every port's snap point against the model of the thing it's on. `skip`
## holds the paths of zones with no model under them (the Cloud's laptop).
static func ports_off_their_models(scene: Node, skip: Array = []) -> PackedStringArray:
	var wrong := PackedStringArray()
	for zone in _zones(scene):
		if skip.has(str(scene.get_path_to(zone))):
			continue
		if PORT_NODES.has(String(zone.accepts)):
			var off := _off_port(zone, zone.snap_transform(), String(zone.accepts))
			if off != "":
				wrong.append("%s: %s" % [scene.get_path_to(zone), off])
	return wrong


## Plugs that are part of the scene (the cables an earlier mission put in),
## against the port each is in. A cable names them as its fixed ends.
static func fixed_plugs_off_their_models(scene: Node) -> PackedStringArray:
	var wrong := PackedStringArray()
	for cable in scene.find_children("*", "Node3D", true, false):
		if not "fixed_end_b" in cable:
			continue
		for path in [cable.fixed_end, cable.fixed_end_b]:
			var plug := cable.get_node_or_null(path) as Node3D if not path.is_empty() else null
			if plug == null or not "Plug" in String(plug.name):
				continue
			var kind := "wall_plug" if String(plug.get_parent().name) == "Wall" else \
				"hdmi" if "Hdmi" in String(plug.name) else "usb" if "Usb" in String(plug.name) else "power_plug"
			var off := _off_port(plug, plug.global_transform, kind)
			if off != "":
				wrong.append("%s: %s" % [scene.get_path_to(plug), off])
			if plug.get_node_or_null("Plug") == null:
				wrong.append("%s: a plain box, not the cable's real plug" % scene.get_path_to(plug))
	return wrong


## Link lights that float off the thing they're on, or are buried in it.
static func lights_off_their_models(scene: Node) -> PackedStringArray:
	var wrong := PackedStringArray()
	for light in scene.find_children("*", "MeshInstance3D", true, false):
		if light.get_script() != LinkLight:
			continue
		var look := _look_of(light)
		if look == null:
			continue
		var gap := _gap_to(look, light.global_position)
		if gap > NEAR:
			wrong.append("%s: %s from the model" % [scene.get_path_to(light), "%.0f mm" % (gap * 1000.0) if gap < INF else "far"])
	return wrong


## Labels a mesh covers for someone looking from `eye` (seven points across
## the words), and labels that print over a panel's text.
static func labels_out_of_sight(scene: Node, eye: Vector3) -> PackedStringArray:
	var wrong := PackedStringArray()
	var solid := _solids(scene)
	var panels := scene.find_children("*", "Node3D", true, false).filter(func(n) -> bool:
		return n.is_visible_in_tree() and n.has_method("show_steps") and "size" in n)
	for label in scene.find_children("*", "Label3D", true, false):
		if not label.is_visible_in_tree() or label.text == "" or _is_room(scene, label) or label.no_depth_test:
			continue
		var side: Vector3 = label.global_basis.x.normalized()
		if label.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			side = (label.global_position - eye).cross(Vector3.UP).normalized()
		var half: float = label.get_aabb().size.x * 0.47
		var hidden := 0
		var by := ""
		var over := ""
		for i in 7:
			var point: Vector3 = label.global_position + side * half * (i / 3.0 - 1.0)
			var hit := _first_hit(solid, eye, point.move_toward(eye, 0.001))
			if hit != "":
				hidden += 1
				by = hit
			for panel in panels:
				if not panel.is_ancestor_of(label) and _behind_is_panel(panel, eye, point):
					over = str(scene.get_path_to(panel))
		if hidden > 0:
			wrong.append("%s \"%s\": %d of 7 hidden by %s" % [scene.get_path_to(label), label.text, hidden, by])
		elif over != "":
			wrong.append("%s \"%s\": prints over %s" % [scene.get_path_to(label), label.text, over])
	return wrong


## Ports the player at `eye` can't see: something stands between.
static func ports_out_of_sight(scene: Node, eye: Vector3, skip: Array = []) -> PackedStringArray:
	var wrong := PackedStringArray()
	# Plugs that are in already don't count: they show where the port is.
	var solid := _solids(scene).filter(func(row) -> bool: return not _on_part(scene, row[0]))
	for zone in _zones(scene):
		if skip.has(str(scene.get_path_to(zone))) or not PORT_NODES.has(String(zone.accepts)):
			continue
		# The middle of a plug standing in the port.
		var at: Transform3D = zone.snap_transform()
		var hit := _first_hit(solid, eye, at.origin + at.basis.y.normalized() * 0.012)
		if hit != "":
			wrong.append("%s: behind %s" % [scene.get_path_to(zone), hit])
	return wrong


## Pairs of drop areas that overlap although they take different things, so
## a drop on one port could be judged by its neighbour.
static func drop_areas_overlap(scene: Node) -> PackedStringArray:
	var wrong := PackedStringArray()
	var zones := _zones(scene).filter(func(z) -> bool: return PORT_NODES.has(String(z.accepts)) or z.working)
	for i in zones.size():
		for j in range(i + 1, zones.size()):
			var a: SnapZone = zones[i]
			var b: SnapZone = zones[j]
			if a.get_parent() == b.get_parent() and (a.accepts != b.accepts or a.working != b.working) \
					and _area(a).grow(-0.0005).intersects(_area(b)):
				wrong.append("%s and %s" % [scene.get_path_to(a), b.name])
	return wrong


# ---- how it's worked out ----

static func _zones(scene: Node) -> Array:
	return scene.find_children("*", "Area3D", true, false).filter(func(z) -> bool: return z.get_script() == SnapZone)


## A zone's drop area in the space of the thing it's on.
static func _area(zone: SnapZone) -> AABB:
	var shape: CollisionShape3D = zone.get_node("CollisionShape3D")
	var box := (shape.shape as BoxShape3D).size
	return zone.transform * shape.transform * AABB(-box / 2.0, box)


## The model of the thing `node` is on: the nearest one up the tree.
static func _look_of(node: Node) -> Node3D:
	var at := node.get_parent()
	while at != null and not at is Window:
		for child_path in ["OcsModel", "Shape/OcsModel", "Mesh/OcsModel", "Mesh/Model"]:
			var look := at.get_node_or_null(child_path) as Node3D
			if look:
				return look
		# A unit's Device node has its model beside it.
		var beside := at.get_parent().get_node_or_null("Mesh/OcsModel") as Node3D if at.get_parent() else null
		if beside:
			return beside
		at = at.get_parent()
	return null


## "" when `at` stands in one of the model's ports of this kind, else how far
## it is from the nearest one.
static func _off_port(node: Node, at: Transform3D, kind: String) -> String:
	var look := _look_of(node)
	if look == null:
		return "no model"
	var best: Node3D = null
	for pattern in PORT_NODES[kind]:
		for snap in look.find_children(pattern, "Node3D", true, false):
			if best == null or snap.global_position.distance_to(at.origin) < best.global_position.distance_to(at.origin):
				best = snap
	if best == null:
		return "the model has no %s port" % kind
	var gap := best.global_position.distance_to(at.origin)
	if gap > NEAR:
		return "%.0f mm from the model's %s" % [gap * 1000.0, best.name]
	var lean := rad_to_deg(best.global_basis.y.angle_to(at.basis.y))
	# A Cloud link's end is a round collar: it has no way up.
	if lean > LEAN and kind != "link":
		return "leans %.0f degrees from the model's %s" % [lean, best.name]
	return ""


## True for the room's own things and the back button.
static func _is_room(scene: Node, node: Node) -> bool:
	var room := scene.get_node_or_null("Room")
	return room != null and room.is_ancestor_of(node)


## Every visible mesh of the mission that can cover something, ready for rays.
## Panels, screens and wires (thin, and they move) are left out.
static func _solids(scene: Node) -> Array:
	var out := []
	for mesh in scene.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree() or mesh.name == &"Wire" or _in_panel(scene, mesh) \
				or (_is_room(scene, mesh) and not scene.get_node("Room/BackButton").is_ancestor_of(mesh)):
			continue
		if scene.has_node("CloudSpace") and scene.get_node("CloudSpace").is_ancestor_of(mesh):
			continue
		var faces: TriangleMesh = mesh.mesh.generate_triangle_mesh()
		if faces:
			out.append([mesh, faces, mesh.global_transform.affine_inverse(), str(scene.get_path_to(mesh))])
	return out


static func _on_part(scene: Node, node: Node) -> bool:
	var at := node.get_parent()
	while at != null and at != scene:
		if at is GrabbablePart:
			return true
		at = at.get_parent()
	return false


static func _in_panel(scene: Node, node: Node) -> bool:
	var at := node.get_parent()
	while at != null and at != scene:
		if at.has_method("show_steps") or at.has_method("show_desktop"):
			return true
		at = at.get_parent()
	return false


## The first mesh between two points ("" for none).
static func _first_hit(solids: Array, from: Vector3, to: Vector3) -> String:
	for row in solids:
		var hit: Dictionary = row[1].intersect_segment(row[2] * from, row[2] * to)
		if not hit.is_empty():
			return row[3]
	return ""


## The nearest a model's surface comes to a point (meters; INF for far away).
static func _gap_to(look: Node3D, point: Vector3) -> float:
	var best := INF
	for mesh in look.find_children("*", "MeshInstance3D", true, false):
		var to_mesh: Transform3D = mesh.global_transform.affine_inverse()
		var at: Vector3 = to_mesh * point
		if (mesh.global_transform * mesh.get_aabb()).grow(NEAR * 2.0).has_point(point):
			var faces: PackedVector3Array = mesh.mesh.get_faces()
			for i in range(0, faces.size(), 3):
				var near := _nearest_on(at, faces[i], faces[i + 1], faces[i + 2])
				best = minf(best, (mesh.global_transform * near).distance_to(point))
	return best


## The point of a triangle nearest to `p`.
static func _nearest_on(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 0.0:
		var flat := p - n * ((p - a).dot(n) / n.length_squared())
		if (b - a).cross(flat - a).dot(n) >= 0.0 and (c - b).cross(flat - b).dot(n) >= 0.0 and (a - c).cross(flat - c).dot(n) >= 0.0:
			return flat
	var best := a
	for edge in [[a, b], [b, c], [c, a]]:
		var near := Geometry3D.get_closest_point_to_segment(p, edge[0], edge[1])
		if near.distance_squared_to(p) < best.distance_squared_to(p):
			best = near
	return best


## True when the line from the eye through `point` goes on to meet a panel.
static func _behind_is_panel(panel: Node3D, eye: Vector3, point: Vector3) -> bool:
	var face := Plane(panel.global_basis.z.normalized(), panel.global_position)
	var hit = face.intersects_ray(eye, point - eye)
	if hit == null or eye.distance_to(hit) < eye.distance_to(point):
		return false
	var on: Vector3 = panel.global_transform.affine_inverse() * hit
	return absf(on.x) < panel.size.x / 2.0 and absf(on.y) < panel.size.y / 2.0


## Which rows of the instruction panel things on the desk hide from `eye`, as
## the share of the panel's height from its bottom edge up to the highest point
## that's covered (0 = all of it can be read).
static func panel_hidden(scene: Node, panel: Node3D, eye: Vector3) -> Array:
	var solid := _solids(scene)
	var top := 0.0
	var by := ""
	for row in 20:
		for column in 21:
			var share := (row + 0.5) / 20.0
			var point := panel.global_transform * Vector3((column / 20.0 - 0.5) * panel.size.x * 0.94, (share - 0.5) * panel.size.y, 0.002)
			var hit := _first_hit(solid, eye, point.move_toward(eye, 0.002))
			if hit != "" and share > top:
				top = share
				by = hit
	return [top, by]


## Pairs of words that print over each other from the player's camera: more
## than a quarter of the smaller one is covered.
static func labels_on_each_other(scene: Node, camera: Camera3D) -> PackedStringArray:
	var wrong := PackedStringArray()
	var shown := []
	for tag: Label3D in scene.find_children("*", "Label3D", true, false):
		if tag.text.strip_edges() == "" or not tag.is_visible_in_tree() or not camera.is_position_in_frustum(tag.global_position):
			continue
		var at := tag.global_transform
		if tag.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			at.basis = camera.global_basis.orthonormalized()
		# The words themselves: a label's own box is a cube when it turns to
		# the camera. A line counts room above and below its letters.
		var font: Font = tag.font if tag.font else ThemeDB.fallback_font
		var text := font.get_multiline_string_size(tag.text, tag.horizontal_alignment, tag.width if tag.autowrap_mode else -1, tag.font_size) * tag.pixel_size
		text.y -= 0.3 * tag.font_size * tag.pixel_size
		var on_screen := Rect2(camera.unproject_position(at.origin), Vector2.ZERO)
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			on_screen = on_screen.expand(camera.unproject_position(at * Vector3(corner.x * text.x / 2.0, corner.y * text.y / 2.0, 0)))
		shown.append([tag, on_screen])
	for i in shown.size():
		for j in range(i + 1, shown.size()):
			var both: float = shown[i][1].intersection(shown[j][1]).get_area()
			if both > 0.25 * minf(shown[i][1].get_area(), shown[j][1].get_area()):
				wrong.append("%s \"%s\" on %s \"%s\"" % [scene.get_path_to(shown[i][0]), shown[i][0].text.replace("\n", " "), scene.get_path_to(shown[j][0]), shown[j][0].text.replace("\n", " ")])
	return wrong


## Words too small to read from the player's camera: their capitals are under
## `least` pixels high on a 1280 x 720 laptop screen.
static func labels_too_small(scene: Node, camera: Camera3D, least: float) -> PackedStringArray:
	var wrong := PackedStringArray()
	for tag: Label3D in scene.find_children("*", "Label3D", true, false):
		if tag.text.strip_edges() == "" or not tag.is_visible_in_tree() or not camera.is_position_in_frustum(tag.global_position):
			continue
		var up := tag.global_basis.y
		if tag.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			up = camera.global_basis.y
		var capital := up * tag.font_size * tag.pixel_size * 0.72
		var pixels := camera.unproject_position(tag.global_position + capital).distance_to(camera.unproject_position(tag.global_position))
		pixels *= 720.0 / camera.get_viewport().get_visible_rect().size.y
		if pixels < least:
			wrong.append("%s \"%s\": %.1f px" % [scene.get_path_to(tag), tag.text.replace("\n", " "), pixels])
	return wrong


## Where a cable's wire goes through something you can see: every wire in the
## scene against the triangles of every mesh, but for the first and last
## 1.5 cm, which are in the plugs and their ports. Also a wire under the desk.
static func wires_through_things(scene: Node3D, desk := 0.9) -> Array:
	var wrong := []
	var cables := scene.find_children("*", "Node3D", true, false).filter(func(n) -> bool: return n.has_method("wire_point") and n.get_node("Wire").is_visible_in_tree())
	var things := []
	# Packets ride the wires, so they don't count.
	var flow := scene.get_node_or_null("PacketFlow")
	for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree() or scene.get_node("Room").is_ancestor_of(mesh) or (flow and flow.is_ancestor_of(mesh)) \
				or cables.any(func(c) -> bool: return c.is_ancestor_of(mesh)) or mesh.get_parent().has_method("show_desktop"):
			continue
		things.append([mesh, (mesh.global_transform * mesh.get_aabb()).grow(0.002), null])
	for cable in cables:
		var points: Array[Vector3] = []
		for i in 101:
			points.append(cable.wire_point(i / 100.0))
		var hit := {}
		for i in 100:
			if points[i].distance_to(points[0]) < 0.015 or points[i + 1].distance_to(points[100]) < 0.015:
				continue
			if points[i].y < desk - 0.001:
				hit["the desk"] = true
			for thing in things:
				if thing[1].intersects_segment(points[i], points[i + 1]) == null:
					continue
				if thing[2] == null:
					thing[2] = thing[0].mesh.generate_triangle_mesh()
				var into: Transform3D = thing[0].global_transform.affine_inverse()
				if thing[2] and thing[2].intersect_segment(into * points[i], into * points[i + 1]):
					hit[str(scene.get_path_to(thing[0]))] = true
		for what in hit:
			wrong.append("%s through %s" % [scene.get_path_to(cable), what])
	return wrong
