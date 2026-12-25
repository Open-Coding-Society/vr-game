extends SceneTree
## Headless checks that the game stays light enough for the Quest (72 frames a
## second, 13.9 ms each). Run from the project folder:
##
##   godot --headless --script res://tests/run_perf_tests.gd
##
## A headless run draws nothing, so these count what makes the drawing heavy:
## textures that aren't compressed, lights, and separate things to draw.
## tools/measure_scenes.gd measures the real times, in a window.

const MODEL_IMPORT := "res://tools/model_import.gd"
const FanSpin := preload("res://scripts/parts/fan_spin.gd")
const OPEN_WORLD := "res://scenes/open_world/open_world.tscn"

## The most each scene may ask the Quest to draw: visible mesh surfaces, plus
## things that cast a shadow (drawn twice), plus 3D labels. It counts the
## whole scene, all the way round the player; what's in view at once is less.
## If a change goes over, merge meshes or switch shadows off before raising it.
const DRAWS_MOST := 170
const CASTERS_MOST := 30
## A busy Open World desk, counted the same way. In the headset's worst
## direction less than this is in view: it was 171, and is 80 (reports in
## tools/measure_scenes.gd's window). A desk of other things may cost a little
## more, but the same things again hardly do.
const DESK_DRAWS_MOST := 120
const DESK_CASTERS_MOST := 22

## A picture up to this many pixels across may stay uncompressed.
const SMALL := 256
## The folders' pictures that must stay sharp.
const UI := "res://ui"

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saves := root.get_node("SaveService")
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_perf_save.json"))
	saves.profile.open_world.layout = []
	manager = root.get_node("TrainingManager")
	manager.scene_opener = func(_path: String) -> void: pass
	for test in [
		_test_pieces_the_game_names_are_there, _test_model_textures_are_compressed,
		_test_big_dark_models_keep_their_color, _test_flat_normal_maps_are_gone, _test_ui_pictures_stay_sharp,
		_test_models_are_few_pieces, _test_joined_pieces_keep_their_shading, _test_every_scene_is_light, _test_a_busy_desk_is_light,
		_test_the_cloud_loads_no_workshop, _test_fans_turn_round_their_hubs,
		_test_shared_scenes_stay_loaded,
		_test_render_settings, _test_the_app_ships_only_what_it_uses,
	]:
		# `-- <words>` runs only the tests whose names have one of them.
		var only := Array(OS.get_cmdline_user_args())
		if not only.is_empty() and not only.any(func(w) -> bool: return w in test.get_method()):
			continue
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or str(detail) == "" else "   [%s]" % str(detail).left(600)))
	if not ok:
		_failures.append(label)


# --- What to look at ------------------------------------------------------------
func _files(folder: String, ending: String) -> Array:
	var out := []
	for d in DirAccess.get_directories_at(folder):
		out.append_array(_files(folder.path_join(d), ending))
	for f in DirAccess.get_files_at(folder):
		if f.ends_with(ending):
			out.append(folder.path_join(f))
	return out


## Every model's materials: {material: model file name}.
func _model_materials() -> Dictionary:
	var out := {}
	for path in _files("res://models", ".glb"):
		var model: Node = load(path).instantiate()
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				if mesh.get_active_material(i) is BaseMaterial3D:
					out[mesh.get_active_material(i)] = path.get_file()
		model.free()
	return out


func _textures(material: BaseMaterial3D) -> Array:
	var out := []
	for i in BaseMaterial3D.TEXTURE_MAX:
		var texture := material.get_texture(i)
		if texture and not texture is ViewportTexture and not out.has(texture):
			out.append(texture)
	return out


func _import_setting(path: String, key: String) -> Variant:
	var file := ConfigFile.new()
	return file.get_value("params", key, null) if file.load(path + ".import") == OK else null


# --- Textures -------------------------------------------------------------------
## An uncompressed 1024 texture takes 5.6 MB of the headset's memory and about
## 20 ms to load; compressed, about a quarter. With every model uncompressed,
## opening a mission froze the picture for 1 to 3 seconds.
func _test_model_textures_are_compressed() -> void:
	var big := []
	var one_kind := []
	var materials := _model_materials()
	for material in materials:
		for texture: Texture2D in _textures(material):
			if maxi(texture.get_width(), texture.get_height()) <= SMALL:
				continue
			if texture is CompressedTexture2D and texture.get_format() < Image.FORMAT_DXT1:
				big.append(texture.resource_path.get_file())
			var file := ConfigFile.new()
			file.load(texture.resource_path + ".import")
			var kinds := Array(file.get_section_keys("remap") if file.has_section("remap") else []).filter(
				func(key: String) -> bool: return key.begins_with("path."))
			if not (kinds.any(func(k) -> bool: return k in ["path.s3tc", "path.bptc"])
					and kinds.any(func(k) -> bool: return k in ["path.etc2", "path.astc"])):
				one_kind.append(texture.resource_path.get_file())
	check("every model's textures are compressed (if this fails, see \"Models look wrong or load slowly\" in SETUP.md)",
		big.is_empty() and materials.size() > 90, "%d: %s" % [big.size(), big])
	check("for the laptop and for the Quest", one_kind.is_empty(), "%d: %s" % [one_kind.size(), one_kind])


## The small texture format takes more red and blue out of a dark picture than
## green: the black case and tower looked green.
func _test_big_dark_models_keep_their_color() -> void:
	for model in ["case", "pc_tower", "ocs_monitor", "server_rack"]:
		var path := "res://models/ocs/%s/%s_%s_basecolor.png" % [model, model, model]
		var made: Image = load(path).get_image()
		var source := Image.load_from_file(ProjectSettings.globalize_path(path))
		if made.is_compressed():
			made.decompress()
		var off := Vector3.ZERO
		for y in 64:
			for x in 64:
				var a := made.get_pixel(x * made.get_width() / 64, y * made.get_height() / 64)
				var b := source.get_pixel(x * source.get_width() / 64, y * source.get_height() / 64)
				off += Vector3(a.r - b.r, a.g - b.g, a.b - b.b) * 255.0 / 4096.0
		check("%s: its color is as painted, within 2 levels of 255" % model, off.abs()[off.abs().max_axis_index()] < 2.0, "%.1f, %.1f, %.1f" % [off.x, off.y, off.z])


func _test_flat_normal_maps_are_gone() -> void:
	var flat := []
	var materials := _model_materials()
	for material: BaseMaterial3D in materials:
		if material.normal_texture == null:
			continue
		var image := Image.load_from_file(ProjectSettings.globalize_path(material.normal_texture.resource_path))
		image.convert(Image.FORMAT_RGB8)
		image.resize(256, 256, Image.INTERPOLATE_NEAREST)
		var data := image.get_data()
		var low := [255, 255, 255]
		var high := [0, 0, 0]
		for i in data.size():
			low[i % 3] = mini(low[i % 3], data[i])
			high[i % 3] = maxi(high[i % 3], data[i])
		if [0, 1, 2].all(func(c) -> bool: return high[c] - low[c] <= 3):
			flat.append(materials[material])
	check("no model carries a normal map that is one flat colour", flat.is_empty(), "%d: %s" % [flat.size(), flat])


## Compression smears small text and thin lines, so the menus don't use it.
func _test_ui_pictures_stay_sharp() -> void:
	var soft := _files(UI, ".png").filter(func(path: String) -> bool: return _import_setting(path, "compress/mode") != 0)
	soft.append_array(_files(UI, ".svg").filter(func(path: String) -> bool: return _import_setting(path, "compress/mode") != 0))
	check("the menus' pictures and icons are lossless", soft.is_empty() and _files(UI, ".png").size() > 50, soft)


# --- Draw calls -----------------------------------------------------------------
## Each mesh is one draw call, two with its shadow. The models come as up to 18
## pieces that share one material; the import joins them (tools/model_import.gd).
func _test_models_are_few_pieces() -> void:
	var many := []
	for path in _files("res://models/ocs", ".glb") + _files("res://models/cloud", ".glb"):
		var model: Node = load(path).instantiate()
		var loose := {}
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh.get_surface_count() == 1 and mesh.get_child_count() == 0 and not _is_kept(mesh.name):
				var key := [mesh.get_parent(), mesh.get_active_material(0)]
				loose[key] = loose.get(key, 0) + 1
		if loose.values().any(func(n: int) -> bool: return n > 1):
			many.append("%s: %d" % [path.get_file(), loose.values().max()])
		model.free()
	check("a model's pieces that share a material and never move are one mesh", many.is_empty(), "%d: %s" % [many.size(), many])


## A piece that's hidden, moved or looked up by name must not be joined into
## another: hiding it would do nothing. Its name goes in the import script's KEEP.
func _test_pieces_the_game_names_are_there() -> void:
	var gone := []
	for path in _files("res://scenes", ".tscn") + _files("res://models", ".tscn"):
		if not 'hide_nodes = PackedStringArray("' in FileAccess.get_file_as_string(path):
			continue
		var scene: Node = load(path).instantiate()
		for node in scene.find_children("*", "Node3D", true, false) + [scene]:
			if not "hide_nodes" in node or node.hide_nodes.is_empty():
				continue
			# Only what's left to see matters: a hidden name that isn't there is
			# fine when the mesh it was joined into is hidden too.
			var names := Array(node.hide_nodes)
			if not names.any(func(n: String) -> bool: return node.find_child(n, true, false) != null):
				gone.append("%s: %s" % [path.get_file(), names])
		scene.free()
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/parts_catalog.json"))
	var items: Dictionary = catalog.parts.merged(catalog.world_items)
	for id in items:
		var item: Dictionary = items[id]
		var model := "res://models/ocs/%s/%s.glb" % [item.get("model", id), item.get("model", id)]
		var named: Array = item.get("see_through", {}).get("nodes", []) + item.get("radiator", {}).get("pieces", []) + item.get("radiator", {}).get("hoses", [])
		if named.is_empty() or not ResourceLoader.exists(model):
			continue
		var look: Node = load(model).instantiate()
		for piece in named:
			if look.find_child(piece, true, false) == null:
				gone.append("%s: %s" % [id, piece])
		look.free()
	check("every piece the game hides or moves by name is its own mesh", gone.is_empty(), gone)
	for row in [["case", ["case_chassis", "case_panel_left", "case_panel_right", "case_panel_screws", "case_fan_rear"]],
			["pc_tower", ["pc_tower_fan_rear"]], ["ocs_monitor", ["ocs_monitor_led"]], ["ocs_keyboard", ["ocs_keyboard_leds"]],
			["ram_high", ["ram_high_lightbar"]],
			["cooler_starter", ["cooler_starter_fan_plug", "cooler_starter_fan"]], ["cooler_high", ["cooler_high_radiator"]],
			["tool_multimeter", ["tool_multimeter_lcd"]]]:
		var model: Node = load("res://models/ocs/%s/%s.glb" % [row[0], row[0]]).instantiate()
		check("%s: the pieces the game uses on their own are separate" % row[0],
			row[1].all(func(n: String) -> bool: return model.find_child(n, true, false) is MeshInstance3D))
		model.free()


## A fan turns round its own hub (scripts/parts/fan_spin.gd), and only what
## turns is in its mesh: a turn of one blade puts a blade where the next one was.
func _test_fans_turn_round_their_hubs() -> void:
	var bad := []
	var found := 0
	for path in _files("res://models/ocs", ".glb"):
		var model: Node3D = load(path).instantiate()
		root.add_child(model)
		for fan: MeshInstance3D in FanSpin.fans_in(model):
			found += 1
			if not fan.has_meta("hub"):
				bad.append("%s: %s has no hub written down" % [path.get_file(), fan.name])
				continue
			var points: PackedVector3Array = fan.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var size := fan.get_aabb().size
			var axis := size.min_axis_index()
			var hub: Vector3 = fan.get_meta("hub")
			# Off its middle, or with its square frame in the mesh, a fan sweeps a
			# circle much wider than it is.
			var reach := 0.0
			for point in points:
				var out := point - hub
				out[axis] = 0.0
				reach = maxf(reach, out.length())
			var wide := maxf(size[(axis + 1) % 3], size[(axis + 2) % 3])
			if reach * 2.0 > wide * 1.06:
				bad.append("%s: %s sweeps %.1f mm, but is %.1f mm wide" % [path.get_file(), fan.name, reach * 2000.0, wide * 1000.0])
		model.queue_free()
	check("every fan that turns is one rotor, turning round its own middle (if this fails, see \"Models look wrong or load slowly\" in SETUP.md)",
		bad.is_empty() and found >= 12, "%d: %s" % [found, bad])


## Joining turned a few corners' normals round (the multimeter's holster had
## black corners). The artist's own file has a few corners that face inward;
## the joined model may not have more.
func _test_joined_pieces_keep_their_shading() -> void:
	var wrong := []
	for path in _files("res://models/ocs", ".glb"):
		var model: Node = load(path).instantiate()
		var inward := _inward_corners(model)
		model.free()
		if inward == 0:
			continue
		var state := GLTFState.new()
		state.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_DISCARD_TEXTURES
		var file := GLTFDocument.new()
		file.append_from_file(path, state)
		var original := file.generate_scene(state)
		if inward > _inward_corners(original):
			wrong.append("%s: %d" % [path.get_file(), inward])
		original.free()
	check("joined pieces keep the shading the artist gave them", wrong.is_empty(), wrong)


## How many triangles have a corner whose normal faces into the model.
func _inward_corners(model: Node) -> int:
	var count := 0
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var arrays := mesh.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, corners.size(), 3):
			var a := points[corners[i]]
			var faces := (points[corners[i + 2]] - a).cross(points[corners[i + 1]] - a)
			if faces.length() > 1e-7 and [0, 1, 2].any(func(k) -> bool: return normals[corners[i + k]].dot(faces.normalized()) < -0.1):
				count += 1
	return count


## The import script can only be loaded where the editor's classes are.
func _is_kept(piece: String) -> bool:
	return ClassDB.class_exists("EditorScenePostImport") and load(MODEL_IMPORT).is_kept(piece)


func _missions() -> Array:
	var out := []
	for module in manager.registry.modules:
		out.append_array(module.mission_ids)
	return out


func _open(path: String) -> Node3D:
	var scene: Node3D = load(path).instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame
	return scene


func _weigh(scene: Node3D) -> Dictionary:
	var out := {"surfaces": 0, "casters": 0, "labels": 0, "lights": 0, "shadow_lights": 0}
	for node: VisualInstance3D in scene.find_children("*", "VisualInstance3D", true, false):
		if not node.is_visible_in_tree() or node.layers == 0:
			continue  # with no layers, something else draws it
		if node is Light3D:
			out.lights += 1
			out.shadow_lights += int(node.shadow_enabled)
		elif node is Label3D:
			out.labels += 1
		elif node is MeshInstance3D and node.mesh:
			out.surfaces += node.mesh.get_surface_count()
			out.casters += node.mesh.get_surface_count() if node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0
		elif node is MultiMeshInstance3D:
			out.surfaces += 1
			out.casters += int(node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	if out.shadow_lights == 0:
		out.casters = 0
	out.draws = out.surfaces + out.casters + out.labels
	return out


func _test_every_scene_is_light() -> void:
	var rows := {"open world": OPEN_WORLD}
	for id in _missions():
		rows[id] = manager.registry.mission(id).scene
	for id in rows:
		var scene := await _open(rows[id])
		var w := _weigh(scene)
		check("%s: at most %d things to draw (%d), %d with a shadow (%d), 1 light (%d)" % [id, DRAWS_MOST, w.draws, CASTERS_MOST, w.casters, w.lights],
			w.draws <= DRAWS_MOST and w.casters <= CASTERS_MOST and w.lights <= 1 and w.shadow_lights <= 1, w)
		scene.queue_free()
		await process_frame


# --- A busy Open World desk -----------------------------------------------------
## Things put on the desk are a lot of small pieces: a running PC in its case,
## two more PCs on a switch, a router, a server, spare parts and two tools once
## made 547 draw calls. scripts/open_world/desk_drawing.gd draws them together.
func _test_a_busy_desk_is_light() -> void:
	var world := await _open(OPEN_WORLD)
	await _put_pc(world, "high", 0.12, world.place("power_strip", _on_desk(0.3, 0.28)), 2)
	var spare := ["net_pc", "net_pc", "net_switch", "net_router", "net_server", "net_pi", "net_mac_mini", "board_mid", "gpu_mid", "psu_mid",
		"ram_mid", "cooler_mid", "tool_multimeter"]
	for i in spare.size():
		world.place(spare[i], _on_desk(-0.5 + 0.16 * (i % 7), 0.05 + 0.14 * (i / 7)))
	var devices: Array = world.devices()
	for i in 2:
		_join(world, "cable_ethernet", world.device_of(devices[i]).ports()[0], world.device_of(devices[2]).ports()[i])
	for i in 3:
		await process_frame
	check("the busy desk is all there, plugged in and running", world.items().size() == 29 and world.powered.values() == [true]
		and world.graph.links.size() == 2, [world.items().size(), world.powered, world.graph.links.size()])
	await _check_desk("a busy desk", world)
	# Three PCs, each of other parts: as much as differs on one desk.
	world.clear_desk()
	await process_frame
	var strip = world.place("power_strip", _on_desk(0.3, 0.28))
	var tiers := ["high", "mid", "starter"]
	for i in 3:
		await _put_pc(world, tiers[i], -0.42 + 0.42 * i, strip, i + 1)
	for row in [["net_switch", -0.35], ["net_router", -0.05], ["net_server", 0.75]]:
		world.place(row[0], _on_desk(row[1], 0.24))
	devices = world.devices()
	_join(world, "cable_ethernet", world.device_of(devices[1]).ports()[1], world.device_of(devices[0]).ports()[0])
	_join(world, "cable_ethernet", world.device_of(devices[2]).ports()[0], world.device_of(devices[0]).ports()[1])
	await _check_desk("three PCs in cases and a network", world)
	world.queue_free()
	await process_frame


func _check_desk(label: String, world: Node3D) -> void:
	for i in 400:
		await process_frame
		if i > 3 and not ("drawing" in world and world.drawing.is_joining()):
			break
	var w := _weigh(world)
	check("%s, %d things: at most %d things to draw (%d), %d with a shadow (%d)" % [label, world.items().size(), DESK_DRAWS_MOST, w.draws, DESK_CASTERS_MOST, w.casters],
		w.draws <= DESK_DRAWS_MOST and w.casters <= DESK_CASTERS_MOST, w)


## A PC in a case at `x`, with every part it has a slot for and its cables in.
func _put_pc(world: Node3D, tier: String, x: float, strip: Node3D, outlet: int) -> void:
	var case = world.place("case", _on_desk(x, -0.08))
	var board = world.place("board_" + tier, _on_desk(-0.25, 0.1))
	var psu = world.place("psu_" + tier, _on_desk(0.4, 0.2))
	var gpu
	for row in [["cpu", "cpu_1"], ["cooler", "cooler_1"], ["ram", "ram_1"], ["ram", "ram_2"], ["gpu", "gpu_1"], ["storage", "m2_1"]]:
		if tier == "starter" and row[0] == "storage":
			continue  # a SATA drive, which this slot doesn't take
		var part = world.place("%s_%s" % [row[0], tier], _on_desk(0.0, 0.25))
		await process_frame
		world.try_install(part, _port(board, row[1]))
		gpu = part if row[0] == "gpu" else gpu
	world.try_install(board, _port(case, "board_1"))
	world.try_install(psu, _port(case, "psu_1"))
	_join(world, "cable_24pin", _port(psu, "atx24_1"), _port(board, "atx24_1"))
	_join(world, "cable_cpu_8pin", _port(psu, "eps8_1"), _port(board, "eps8_1"))
	var plug: String = gpu.spec.get("plug", "")
	_join(world, "cable_12v2x6" if plug == "12v2x6" else "cable_pcie", _port(psu, "%s_1" % ("12v2x6" if plug == "12v2x6" else "pcie8")), _port(gpu, "power_1"))
	_join(world, "cable_power", _port(strip, "outlet_%d" % outlet), _port(psu, "ac_1"))
	await process_frame


func _join(world: Node3D, cable_id: String, a: Area3D, b: Area3D) -> void:
	var ends: Array = world.place(cable_id, _on_desk(0.0, 0.25)).get_meta("ends")
	world.try_install(ends[0], a)
	world.try_install(ends[1], b)


func _port(item: Node, port_name: String) -> Area3D:
	return item.find_child(port_name, true, false) as Area3D


func _on_desk(x: float, z: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, 0.9, z))


## The Cloud hid the workshop but still loaded all its textures.
func _test_the_cloud_loads_no_workshop() -> void:
	for id in _missions().filter(func(m: String) -> bool: return m.begins_with("cloud_")):
		var scene := await _open(manager.registry.mission(id).scene)
		var room := scene.get_node("Room")
		var there := ["Floor", "Ceiling", "BackWall", "RackCorner", "PartsShelf", "ToolBoard", "Desk"].filter(
			func(n: String) -> bool: return room.has_node(n))
		check("%s: the Cloud doesn't load the workshop" % id, there.is_empty(), there)
		scene.queue_free()
		await process_frame


## Every mission uses the room, and every Cloud task the towers and links:
## loading them again each time made each opening slower.
func _test_shared_scenes_stay_loaded() -> void:
	for id in ["build_computer.install_ram", "cloud_internet.follow_a_packet"]:
		(await _open(manager.registry.mission(id).scene)).queue_free()
		await process_frame
		await process_frame
	for path in ["res://scenes/room.tscn", "res://scenes/cloud/tower.tscn", "res://scenes/cloud/link.tscn"]:
		check("%s stays loaded for the next mission" % path.get_file(), ResourceLoader.has_cached(path))


# --- Settings and the app -------------------------------------------------------
func _test_render_settings() -> void:
	check("edges are smoothed (MSAA)", int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0)) > 0)
	check("new models go through the import script",
		ProjectSettings.get_setting("importer_defaults/scene", {}).get("import_script/path", "") == MODEL_IMPORT)


## Everything left out of the app: the filter's folders and files must cover
## what only we use, and nothing the game names.
func _test_the_app_ships_only_what_it_uses() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var left_out := []
	for part: String in String(presets.get_value("preset.0", "exclude_filter", "")).split(","):
		left_out.append(part.strip_edges())
	for part in ["build/*", "tests/*", "tools/*", "*_thumbnail.png"]:
		check("the app leaves out %s" % part, left_out.has(part), left_out)
	var text := ""
	for folder in ["res://scenes", "res://scripts", "res://data"]:
		for ending in [".tscn", ".gd", ".json"]:
			for path in _files(folder, ending):
				text += FileAccess.get_file_as_string(path)
	text = RegEx.create_from_string("(?m)#.*$").sub(text, "", true)  # a comment doesn't use a model
	for path in _files("res://models", ".tscn"):
		text += FileAccess.get_file_as_string(path)
	var missing := []
	var unused := []
	for path in _files("res://models/ocs", ".glb") + _files("res://models/cloud", ".glb"):
		var id: String = path.get_file().get_basename()
		var used := RegEx.create_from_string("\\b%s\\b" % id).search(text) != null
		var skipped: bool = left_out.any(func(pattern: String) -> bool: return path.trim_prefix("res://").match(pattern))
		if used and skipped:
			missing.append(id)
		elif not used and not skipped:
			unused.append(id)
	check("no model the game names is left out of the app", missing.is_empty(), missing)
	check("and no model it doesn't name is packed into it (add it to exclude_filter in export_presets.cfg)", unused.is_empty(), unused)
