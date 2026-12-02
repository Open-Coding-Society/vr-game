extends SceneTree
## Puts the OCS VR team's models (models/ocs, 82 of them) on the game's parts,
## props and tools, and saves each scene:
##
##   godot --headless --script res://tools/apply_ocs_models.gd
##
## For each scene below it hides the old look (the nodes in "hide"), and adds
## the OCS model as a child named "OcsModel", turned to match and scaled to fit
## the space the old look took up, standing on its bottom. Only the space's
## main directions limit the size (a part's thin side, like a RAM stick's 3 mm,
## doesn't shrink it), so collisions, ports, labels and snap points don't move
## and missions work as before. Running it again replaces the OcsModel it added.
## (tools/check_overlaps.gd then checks no model pokes into another.)
##
## "turn" is the model's rotation in degrees (x, y, z) before fitting; leave
## it out to have the tool pick the turn whose shape fits the old space best.

const SKINS := [
	# Parts with an imported model (models/<part>/<part>_visual.tscn).
	{"scene": "res://models/board/board_visual.tscn", "model": "board_mid", "hide": ["Sketchfab_Scene"]},
	{"scene": "res://models/cpu/cpu_visual.tscn", "model": "cpu_mid", "hide": ["Sketchfab_Scene"]},
	{"scene": "res://models/gpu/gpu_visual.tscn", "model": "gpu_mid", "hide": ["Sketchfab_Scene"]},
	{"scene": "res://models/ram/ram_visual.tscn", "model": "ram_mid", "hide": ["Sketchfab_Scene"]},
	{"scene": "res://models/psu/psu_visual.tscn", "model": "psu_mid", "hide": ["Sketchfab_Scene"]},
	{"scene": "res://models/ssd_m2/ssd_m2_visual.tscn", "model": "storage_mid", "hide": ["Sketchfab_Scene"]},
	{"scene": "res://models/ssd_sata/ssd_sata_visual.tscn", "model": "storage_starter", "hide": ["Sketchfab_Scene"]},
	{"scene": "res://models/power_cable/power_cable_visual.tscn", "model": "cable_power", "hide": ["Sketchfab_Scene"]},
	# Network devices.
	{"scene": "res://scenes/network/devices/mac_mini.tscn", "model": "mac_mini", "hide": ["Box"]},
	{"scene": "res://scenes/network/devices/pc.tscn", "model": "pc_tower", "hide": ["Tower"]},
	{"scene": "res://scenes/network/devices/raspberry_pi.tscn", "model": "raspberry_pi", "hide": ["Box"]},
	{"scene": "res://scenes/network/devices/router_glinet.tscn", "model": "net_router", "hide": ["Box"], "turn": Vector3.ZERO},
	{"scene": "res://scenes/network/devices/server.tscn", "model": "server", "hide": ["Box"]},
	{"scene": "res://scenes/network/devices/switch_gs108.tscn", "model": "net_switch", "hide": ["Box"]},
	{"scene": "res://scenes/network/devices/wall_jack.tscn", "model": "net_wall_jack", "hide": ["Plate"]},
	# Setting up a PC.
	{"scene": "res://scenes/setup_pc/props/mouse.tscn", "model": "mouse", "hide": ["Body", "Wheel"]},
	{"scene": "res://scenes/setup_pc/props/router.tscn", "model": "net_router", "hide": ["Body", "AntennaLeft", "AntennaRight"]},
	{"scene": "res://scenes/setup_pc/props/tower.tscn", "model": "pc_tower", "hide": ["Body", "FrontPanel", "DriveBay", "IoPlate", "SlotPlate", "PsuPlate"]},
	# Tools.
	{"scene": "res://scenes/tools/cloth.tscn", "model": "tool_cloth", "hide": ["Mesh"]},
	{"scene": "res://scenes/tools/multimeter.tscn", "model": "tool_multimeter", "hide": ["Mesh"]},
	{"scene": "res://scenes/tools/screwdriver.tscn", "model": "tool_screwdriver", "hide": ["Mesh"]},
	{"scene": "res://scenes/tools/thermal_paste.tscn", "model": "tool_paste_syringe", "hide": ["Mesh"]},
	{"scene": "res://scenes/tools/wrist_strap.tscn", "model": "tool_wrist_strap", "hide": ["Mesh"]},
]

## The turns tried when a skin doesn't give one: each axis of the model laid
## along each axis of the old space (yaw kept facing the player first).
const TURNS := [
	Vector3(0, 0, 0), Vector3(0, 90, 0), Vector3(90, 0, 0), Vector3(-90, 0, 0),
	Vector3(0, 0, 90), Vector3(90, 90, 0), Vector3(90, 0, 90), Vector3(0, 90, 90),
]


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for skin in SKINS:
		if only.is_empty() or skin.model in only or str(skin.scene).get_file().get_basename() in only:
			_apply(skin)
	quit()


func _apply(skin: Dictionary) -> void:
	var packed: PackedScene = load(skin.scene)
	var root: Node3D = packed.instantiate()
	var old := root.get_node_or_null("OcsModel")
	if old:
		root.remove_child(old)
		old.free()
	var hidden: Array[Node3D] = []
	for node_name in skin.hide:
		var node := root.find_child(node_name, false, false) as Node3D
		if node == null:
			node = root.find_child(node_name, true, false) as Node3D
		if node == null:
			push_error("%s: no node %s to hide" % [skin.scene, node_name])
			continue
		node.visible = true
		hidden.append(node)
	var space := AABB()
	var first := true
	for node in hidden:
		for box in _boxes(node, root):
			space = box if first else space.merge(box)
			first = false
	if first:
		push_error("%s: nothing to measure" % skin.scene)
		root.free()
		return
	var model: Node3D = load("res://models/ocs/%s/%s.glb" % [skin.model, skin.model]).instantiate()
	model.name = "OcsModel"
	var turn: Vector3 = skin.get("turn", _best_turn(model, space.size))
	var basis := Basis.from_euler(turn * PI / 180.0)
	var own := _bounds_turned(model, basis)
	var fit := _fit(own.size, space.size)
	basis = basis.scaled(Vector3.ONE * fit)
	var fitted := AABB(own.position * fit, own.size * fit)
	# Bottom on the old bottom, centred in x and z.
	var at := Vector3(space.get_center().x - fitted.get_center().x, space.position.y - fitted.position.y,
		space.get_center().z - fitted.get_center().z)
	model.transform = Transform3D(basis, at)
	root.add_child(model)
	model.owner = root
	for node in hidden:
		node.visible = false
	var out := PackedScene.new()
	var err := out.pack(root)
	if err == OK:
		err = ResourceSaver.save(out, skin.scene)
	print("%s <- %s  turn %s  scale %.3f  space %s  %s" % [skin.scene.get_file(), skin.model, turn, fit, space.size, "saved" if err == OK else "ERROR %d" % err])
	root.free()


## The turn of `model` whose bounding box is the most like `size` in shape
## (the biggest fit inside it).
func _best_turn(model: Node3D, size: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_volume := -1.0
	for turn in TURNS:
		var box := _bounds_turned(model, Basis.from_euler(turn * PI / 180.0))
		# The turn is picked with every side counted, so a long thin part
		# (a screwdriver) isn't laid across the old space.
		var fit := INF
		for axis in 3:
			if box.size[axis] > 0.0001:
				fit = minf(fit, size[axis] / box.size[axis])
		var volume := box.size.x * box.size.y * box.size.z * fit * fit * fit
		if volume > best_volume * 1.15:
			best_volume = volume
			best = turn
	return best


## The scale that fits `own` into `space`, limited only by the space's main
## directions (at least a quarter of its biggest side).
static func _fit(own: Vector3, space: Vector3) -> float:
	var biggest := maxf(space.x, maxf(space.y, space.z))
	var fit := INF
	for axis in 3:
		if own[axis] > 0.0001 and space[axis] >= biggest * 0.25:
			fit = minf(fit, space[axis] / own[axis])
	return fit


## The model's bounds after turning it by `basis` (in its parent's space).
func _bounds_turned(model: Node3D, basis: Basis) -> AABB:
	var holder := Node3D.new()
	holder.add_child(model)
	model.transform = Transform3D(basis, Vector3.ZERO)
	var box := AABB()
	var first := true
	for b in _boxes(model, holder):
		box = b if first else box.merge(b)
		first = false
	holder.remove_child(model)
	holder.free()
	return box


## Bounding boxes of every mesh under `node`, in `space`'s coordinates
## (computed from the transforms, so it works outside the scene tree).
func _boxes(node: Node, space: Node) -> Array[AABB]:
	var out: Array[AABB] = []
	var meshes: Array = [node] if node is MeshInstance3D else []
	meshes.append_array(node.find_children("*", "MeshInstance3D", true, false))
	for m in meshes:
		var mesh := m as MeshInstance3D
		if mesh.mesh == null:
			continue
		out.append(_to_space(mesh, space) * mesh.mesh.get_aabb())
	return out


func _to_space(node: Node3D, space: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != space:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t
