extends SceneTree
## Finds models that run into each other in every mission, as the player first
## sees it, and anything sunk into the desk:
##
##   godot --headless --script res://tools/check_overlaps.gd [-- <mission ids>]
##
## Each thing on the desk (a top-level node of the mission, or of its "Parts",
## "Devices" or similar group) is boxed by its visible meshes. Two boxes that
## overlap by more than TOLERANCE in every direction are reported, as is a box
## whose bottom is more than TOLERANCE below the desk top while standing on it.
## Things meant to be inside another (a part already installed in a slot) show
## up too; read the list, don't just trust it.

const TOLERANCE := 0.004
const TABLE_TOP := 0.9
## Parts of the room that aren't on the desk.
const SKIP := ["Room", "InfoPanel", "Panel", "Monitor3D", "WorldEnvironment", "Sun", "CeilingLights"]
## The room's furniture in reach of the desk (Phase 10), checked against every
## mission's things too.
const ROOM_FURNITURE := ["PartsShelf", "PowerStrip"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var manager := root.get_node("TrainingManager")
	manager.scene_opener = func(_p: String) -> void: pass
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		for module in manager.registry.modules:
			ids.append_array(module.mission_ids)
	var found := 0
	for id in ids:
		var mission: Dictionary = manager.begin(id)
		var scene: Node3D = load(mission.scene).instantiate()
		root.add_child(scene)
		await process_frame
		await physics_frame
		var things := _things(scene)
		var room := scene.get_node_or_null("Room")
		for n in ROOM_FURNITURE:
			if room and room.has_node(n) and room.get_node(n).is_visible_in_tree():
				things.append(room.get_node(n))
		var boxes := {}
		for t in things:
			var box = _box(t)
			if box != null:
				boxes[t] = box
		var keys := boxes.keys()
		for i in keys.size():
			var a: Node3D = keys[i]
			var ba: AABB = boxes[a]
			if ba.position.y < TABLE_TOP - TOLERANCE and ba.end.y > TABLE_TOP + TOLERANCE and _on_desk(ba):
				print("%s: %s sinks %.0f mm into the desk" % [id, _name(a, scene), (TABLE_TOP - ba.position.y) * 1000])
				found += 1
			for j in range(i + 1, keys.size()):
				var b: Node3D = keys[j]
				if a.is_ancestor_of(b) or b.is_ancestor_of(a):
					continue
				var depth := _overlap(ba, boxes[b])
				if depth > TOLERANCE:
					print("%s: %s and %s overlap by %.0f mm" % [id, _name(a, scene), _name(b, scene), depth * 1000])
					found += 1
		scene.queue_free()
		await process_frame
	print("%d overlaps found" % found)
	quit(0)


## The things on the desk: the scene's children, opening up plain groups.
func _things(scene: Node) -> Array:
	var out := []
	for child in scene.get_children():
		if not child is Node3D or child.name in SKIP:
			continue
		if child.get_class() == "Node3D" and child.get_script() == null and child.scene_file_path == "":
			out.append_array(_things(child))
		else:
			out.append(child)
	return out


func _box(node: Node3D):
	var box = null
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := m as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var b: AABB = mesh.global_transform * mesh.mesh.get_aabb()
		box = b if box == null else box.merge(b)
	return box


## How deep two boxes overlap: the smallest overlap of the three directions.
func _overlap(a: AABB, b: AABB) -> float:
	var depth := INF
	for axis in 3:
		depth = minf(depth, minf(a.end[axis], b.end[axis]) - maxf(a.position[axis], b.position[axis]))
	return depth


func _on_desk(box: AABB) -> bool:
	var c := box.get_center()
	return absf(c.x) < 0.7 and absf(c.z) < 0.35


func _name(node: Node, scene: Node) -> String:
	return str(scene.get_path_to(node))
