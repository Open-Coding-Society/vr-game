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
## "scale" sets the size by hand, for a model whose shape fits its old box badly
## (a router with its antennas up), and "sink" lets the model down into the desk
## by that much (a wall jack's back). A device with its ports on the back is
## turned round, so the player sees them. The ports then stand on the model's
## own snap_* nodes (tests/port_checks.gd): move them too if a size or a turn
## changes here.

## Ports are on a device's back: this turns it so they face the player.
const BACK_TO_PLAYER := Vector3(0, 180, 0)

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
	{"scene": "res://scenes/network/devices/mac_mini.tscn", "model": "mac_mini", "hide": ["Box"], "turn": BACK_TO_PLAYER},
	{"scene": "res://scenes/network/devices/pc.tscn", "model": "pc_tower", "hide": ["Tower"], "turn": BACK_TO_PLAYER},
	{"scene": "res://scenes/network/devices/raspberry_pi.tscn", "model": "raspberry_pi", "hide": ["Box"]},
	{"scene": "res://scenes/network/devices/router_glinet.tscn", "model": "net_router", "hide": ["Box"], "turn": BACK_TO_PLAYER, "scale": 0.75},
	{"scene": "res://scenes/network/devices/server.tscn", "model": "server", "hide": ["Box"], "turn": BACK_TO_PLAYER, "scale": 0.3846},
	{"scene": "res://scenes/network/devices/switch_gs108.tscn", "model": "net_switch", "hide": ["Box"]},
	{"scene": "res://scenes/network/devices/wall_jack.tscn", "model": "net_wall_jack", "hide": ["Plate"], "turn": Vector3(-90, 0, 0), "scale": 0.8, "sink": 0.0195},
	# Setting up a PC.
	{"scene": "res://scenes/setup_pc/props/mouse.tscn", "model": "mouse", "hide": ["Body", "Wheel"]},
	# The monitor and keyboard (Dec 11, #82 and #85): every mission and Open World
	# use these two props. The monitor faces +Z like the old one; its screen
	# lands where each scene's MonitorScreen already is.
	{"scene": "res://scenes/setup_pc/props/monitor.tscn", "model": "ocs_monitor",
		"hide": ["Base", "Neck", "Panel", "Screen", "PortStrip", "HdmiPort", "PowerPort"], "turn": Vector3.ZERO},
	{"scene": "res://scenes/setup_pc/props/keyboard.tscn", "model": "ocs_keyboard", "hide": ["Body", "Keys"], "turn": Vector3.ZERO},
	{"scene": "res://scenes/setup_pc/props/router.tscn", "model": "net_router", "hide": ["Body", "AntennaLeft", "AntennaRight"],
		"turn": BACK_TO_PLAYER, "scale": 0.75},
	{"scene": "res://scenes/setup_pc/props/tower.tscn", "model": "pc_tower", "hide": ["Body", "FrontPanel", "DriveBay", "IoPlate", "SlotPlate", "PsuPlate"]},
	# Tools.
	{"scene": "res://scenes/tools/cloth.tscn", "model": "tool_cloth", "hide": ["Mesh"]},
	{"scene": "res://scenes/tools/multimeter.tscn", "model": "tool_multimeter", "hide": ["Mesh"]},
	{"scene": "res://scenes/tools/screwdriver.tscn", "model": "tool_screwdriver", "hide": ["Mesh"]},
	{"scene": "res://scenes/tools/thermal_paste.tscn", "model": "tool_paste_syringe", "hide": ["Mesh"]},
	{"scene": "res://scenes/tools/wrist_strap.tscn", "model": "tool_wrist_strap", "hide": ["Mesh"]},
	# Props built into a mission ("node" is where the model goes; "hide" is
	# looked up under it).
	{"scene": "res://scenes/setup_pc/power_on.tscn", "node": "Wall", "model": "power_strip", "hide": ["Strip", "Socket1", "Socket2"], "scale": 0.7},
	{"scene": "res://scenes/setup_pc/go_online.tscn", "node": "Wall", "model": "power_strip", "hide": ["Strip", "Socket1", "Socket2"], "scale": 0.7},
	{"scene": "res://scenes/build_computer/cooler_paste.tscn", "node": "Cooler/Mesh", "model": "cooler_starter", "hide": ["Heatsink", "Fan", "Hub"], "turn": Vector3.ZERO},
	{"scene": "res://scenes/build_pc/build_your_own.tscn", "node": "Boards/Starter", "model": "board_starter", "hide": ["Mesh", "Detail"]},
	{"scene": "res://scenes/build_pc/build_your_own.tscn", "node": "Boards/Mid", "model": "board_mid", "hide": ["Mesh", "Detail"]},
	{"scene": "res://scenes/build_pc/build_your_own.tscn", "node": "Boards/High", "model": "board_high", "hide": ["Mesh", "Detail"]},
	# Phase 12: the mini server rack's units (their status lights stay).
	{"scene": "res://scenes/network/server_rack.tscn", "node": "Server1/Mesh", "model": "server", "hide": ["Body", "Front"]},
	{"scene": "res://scenes/network/server_rack.tscn", "node": "Server2/Mesh", "model": "server", "hide": ["Body", "Front"]},
	{"scene": "res://scenes/network/server_rack.tscn", "node": "Server3/Mesh", "model": "server", "hide": ["Body", "Front"]},
	{"scene": "res://scenes/network/server_rack.tscn", "node": "SwitchUnit/Mesh", "model": "net_switch", "hide": ["Body", "Front"]},
]

## The parts shelf in Build your own: the parts in each of its three tiers
## (each tier's "Board" is the shelf's plank, not a motherboard).
const SHELF_TIERS := {"Starter": "starter", "Mid": "mid", "High": "high"}
const SHELF_PARTS := {"Cpu": "cpu", "Ram": "ram", "Storage": "storage", "Gpu": "gpu", "Psu": "psu"}


static func _all_skins() -> Array:
	var skins := SKINS.duplicate()
	for tier in SHELF_TIERS:
		var level: String = SHELF_TIERS[tier]
		for part in SHELF_PARTS:
			skins.append({"scene": "res://scenes/build_pc/parts_shelf.tscn", "node": "%s/%s" % [tier, part],
				"model": "%s_%s" % [SHELF_PARTS[part], level], "hide": ["Mesh"]})
	return skins

## The turns tried when a skin doesn't give one: each axis of the model laid
## along each axis of the old space (yaw kept facing the player first).
const TURNS := [
	Vector3(0, 0, 0), Vector3(0, 90, 0), Vector3(90, 0, 0), Vector3(-90, 0, 0),
	Vector3(0, 0, 90), Vector3(90, 90, 0), Vector3(90, 0, 90), Vector3(0, 90, 90),
]


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	# Skins of one scene are applied together and the scene is saved once.
	var by_scene := {}
	for skin in _all_skins():
		if only.is_empty() or skin.model in only or str(skin.scene).get_file().get_basename() in only:
			if not by_scene.has(skin.scene):
				by_scene[skin.scene] = []
			by_scene[skin.scene].append(skin)
	for scene in by_scene:
		var root: Node3D = (load(scene) as PackedScene).instantiate()
		var placed := []
		for skin in by_scene[scene]:
			var done = _apply(skin, root)
			if done != null:
				placed.append(done)
		var err := OK
		if by_scene[scene][0].has("node"):
			# A mission scene: only the new lines are written into its file, so
			# nothing else in it (overrides of the room, cables...) changes.
			err = _patch(scene, placed)
		else:
			var out := PackedScene.new()
			err = out.pack(root)
			if err == OK:
				err = ResourceSaver.save(out, scene)
		print("%s  %s" % [scene.get_file(), "saved" if err == OK else "ERROR %d" % err])
		root.free()
	quit()


## Writes `placed` (from _apply) into the scene's text: the model as a new node
## under its holder, and "visible = false" on each old mesh.
func _patch(scene: String, placed: Array) -> int:
	var lines := FileAccess.get_file_as_string(scene).split("\n")
	var out: PackedStringArray = []
	# Drop OcsModel nodes and ocs ext_resources an earlier run added.
	var skipping := false
	for line in lines:
		if line.begins_with("["):
			skipping = line.begins_with("[node name=\"OcsModel\"")
			if line.begins_with("[ext_resource") and line.contains("id=\"ocs_"):
				continue
		if not skipping:
			out.append(line)
	while out.size() > 0 and out[out.size() - 1].strip_edges() == "":
		out.remove_at(out.size() - 1)
	# The model files, after the last ext_resource.
	var last_ext := 0
	for i in out.size():
		if out[i].begins_with("[ext_resource"):
			last_ext = i
	var models := {}
	for p in placed:
		models[p.model] = true
	var at := last_ext + 1
	for model in models:
		out.insert(at, "[ext_resource type=\"PackedScene\" path=\"res://models/ocs/%s/%s.glb\" id=\"ocs_%s\"]" % [model, model, model])
		at += 1
	# Hide the old meshes.
	for p in placed:
		for h in p.hidden:
			var head := "[node name=\"%s\" " % h.name
			var parent := "parent=\"%s\"" % h.parent
			var found := false
			for i in out.size():
				if out[i].begins_with(head) and out[i].contains(parent):
					found = true
					var j := i + 1
					while j < out.size() and not out[j].begins_with("[") and out[j].strip_edges() != "":
						if out[j].begins_with("visible = "):
							out.remove_at(j)
							continue
						j += 1
					out.insert(i + 1, "visible = false")
					break
			if not found:
				push_error("%s: no node %s under %s in the file" % [scene, h.name, h.parent])
				return ERR_DOES_NOT_EXIST
	# The models.
	for p in placed:
		out.append("")
		out.append("[node name=\"OcsModel\" parent=\"%s\" instance=ExtResource(\"ocs_%s\")]" % [p.holder, p.model])
		out.append("transform = " + var_to_str(p.transform))
	out.append("")
	var f := FileAccess.open(scene, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string("\n".join(out))
	return OK


## Puts the model in `root` and returns what was placed, or null.
func _apply(skin: Dictionary, root: Node3D):
	var holder: Node3D = root.get_node(skin.get("node", ".")) as Node3D
	var old := holder.get_node_or_null("OcsModel")
	if old:
		holder.remove_child(old)
		old.free()
	var hidden: Array[Node3D] = []
	for node_name in skin.hide:
		var node := holder.find_child(node_name, false, false) as Node3D
		if node == null:
			node = holder.find_child(node_name, true, false) as Node3D
		if node == null:
			push_error("%s: no node %s to hide" % [skin.scene, node_name])
			continue
		node.visible = true
		hidden.append(node)
	var space := AABB()
	var first := true
	for node in hidden:
		for box in _boxes(node, holder):
			space = box if first else space.merge(box)
			first = false
	if first:
		push_error("%s: nothing to measure" % skin.scene)
		return null
	var model: Node3D = load("res://models/ocs/%s/%s.glb" % [skin.model, skin.model]).instantiate()
	model.name = "OcsModel"
	var turn: Vector3 = skin.get("turn", _best_turn(model, space.size))
	var basis := Basis.from_euler(turn * PI / 180.0)
	var own := _bounds_turned(model, basis)
	var fit: float = skin.get("scale", _fit(own.size, space.size))
	basis = basis.scaled(Vector3.ONE * fit)
	var fitted := AABB(own.position * fit, own.size * fit)
	# Bottom on the old bottom, centred in x and z.
	var at := Vector3(space.get_center().x - fitted.get_center().x, space.position.y - fitted.position.y - float(skin.get("sink", 0.0)),
		space.get_center().z - fitted.get_center().z)
	model.transform = Transform3D(basis, at)
	holder.add_child(model)
	model.owner = root
	for node in hidden:
		node.visible = false
	print("%s %s <- %s  turn %s  scale %.3f  space %s" % [skin.scene.get_file(), skin.get("node", ""), skin.model, turn, fit, space.size])
	var gone := []
	for node in hidden:
		gone.append({"name": node.name, "parent": str(root.get_path_to(node.get_parent()))})
	return {"holder": str(root.get_path_to(holder)), "model": skin.model, "transform": model.transform, "hidden": gone}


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
