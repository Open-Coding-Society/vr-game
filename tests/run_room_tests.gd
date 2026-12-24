extends SceneTree
## Checks for what makes the lab look used: the shelf, tool board and rack that
## fill up, the wall clock, the posters. Run from the project folder:
##
##   godot --headless --script res://tests/run_room_tests.gd
##
## Exit code 0 means every check passed. The Cloud's skyline is in
## run_cloud_tests.gd.

const LabExtras := preload("res://scripts/room/lab_extras.gd")
const WallClock := preload("res://scripts/room/wall_clock.gd")
const Prints := preload("res://tools/lab_prints.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const SnapZone := preload("res://scripts/snap_zone.gd")
const Passthrough := preload("res://scripts/passthrough.gd")
const ROOM := "res://scenes/room.tscn"
const OPEN_WORLD := "res://scenes/open_world/open_world.tscn"
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService", &"PlayerSession", &"Sfx"]

## Where the player's hands, the parts and the panels are: from the back of the
## desk to behind the player. None of the extras may reach into it, so none can
## stand between the eyes and a part.
const PLAY_SPACE := AABB(Vector3(-0.8, 0.0, -0.5), Vector3(1.6, 2.4, 2.2))
## The most the extras may add to a view (the plan's budget is 25).
const DRAWS_MOST := 13
const TRIANGLES_MOST := 70000

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node
var saves: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	saves = root.get_node("SaveService")
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_room_save.json"))
	manager = root.get_node("TrainingManager")
	manager.scene_opener = func(_path: String) -> void: pass
	manager.auto_advance = false
	for test in [
		_test_the_shelf_follows_the_acts, _test_tools_and_rack_follow_the_tasks, _test_the_listed_tools_are_the_ones_used,
		_test_things_are_on_their_spots, _test_room_extras_hide, _test_a_real_desk_hides_them, _test_desk_height_moves_them,
		_test_nothing_can_be_grabbed, _test_nothing_covers_the_work, _test_they_are_cheap, _test_the_board_hangs_without_clamps,
		_test_clock_digits, _test_clock_shows_binary, _test_clock_keeps_time, _test_clock_makes_way,
		_test_the_words_match_the_game, _test_the_pictures_are_up_to_date, _test_the_wall_facts,
	]:
		saves.reset_story()
		saves.reset_free_play()
		saves.set_setting(LabExtras.SETTING, "show")
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or str(detail) == "" else "   [%s]" % str(detail).left(500)))
	if not ok:
		_failures.append(label)


func _open(path := ROOM) -> Node3D:
	for child in root.get_children():
		if not child.name in AUTOLOADS:
			child.queue_free()
	await process_frame
	var scene: Node3D = load(path).instantiate()
	root.add_child(scene)
	for i in 3:
		await process_frame
	return scene


func _extras(scene: Node) -> Node3D:
	return scene.find_child(LabExtras.NODE_NAME, true, false)


func _finish(chapter: String, act: int) -> void:
	for task in LabExtras.Progress._story_map().chapter(chapter).acts[act - 1].tasks:
		if task.mission != "":
			saves.record_task_result(task.id, 90, 60, 1, saves.MODE_STORY, chapter)


func _on_shelf(extras: Node) -> Array:
	return extras.shown.filter(func(id: String) -> bool: return id.begins_with("act_"))


## Every corner of every extra, in the room: {mesh node: [points]}.
func _corners(extras: Node3D) -> Dictionary:
	var out := {}
	for mesh: MeshInstance3D in extras.find_children("*", "MeshInstance3D", true, false):
		var points: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		out[mesh] = Array(points).map(func(p: Vector3) -> Vector3: return mesh.global_transform * p)
	return out


# --- What fills up --------------------------------------------------------------
func _test_the_shelf_follows_the_acts() -> void:
	var extras := _extras(await _open())
	check("a new player's shelf has no act on it", _on_shelf(extras).is_empty(), extras.shown)
	for task in LabExtras.Progress._story_map().chapter("irl").acts[0].tasks:
		saves.record_task_result(task.id, 100, 60, 1)
	check("Free Play alone doesn't finish an act", _on_shelf(_extras(await _open())).is_empty())
	_finish("irl", 1)
	check("finishing Act 1 puts its thing there", _on_shelf(_extras(await _open())) == ["act_irl_1"], _extras(root).shown)
	_finish("irl", 3)
	_finish("cloud", 2)
	extras = _extras(await _open())
	check("each finished act has its own", _on_shelf(extras) == ["act_irl_1", "act_irl_3", "act_cloud_2"], extras.shown)
	var mask: int = LabExtras._material("Pieces").get_shader_parameter("shown")
	var things := LabExtras.things()
	check("and only what's earned is drawn", range(things.size()).all(func(i: int) -> bool:
		return bool(mask & (1 << (i + 1))) == extras.shown.has(things[i])) and mask & 1 == 1
		and LabExtras._material("Prints").get_shader_parameter("shown") == mask, String.num_int64(mask, 2))
	check("every thing has a bit of its own", things.size() < 31 and things.size() == Array(things).reduce(
		func(all: Dictionary, id: String) -> Dictionary: all[id] = true; return all, {}).size())


func _test_tools_and_rack_follow_the_tasks() -> void:
	var own: Array = LabExtras.data().tools.filter(func(t) -> bool: return not t.has("tasks")).map(func(t) -> String: return t.id)
	var extras := _extras(await _open())
	check("the lab's own tools hang there from the start, and no others", extras.shown == own and own.size() == 6, extras.shown)
	saves.record_task_result("build_computer.swap_ssd", 80, 60, 1)
	extras = _extras(await _open())
	check("after Swap in an SSD the screwdriver and strap hang there too",
		extras.shown.has("screwdriver") and extras.shown.has("wrist_strap") and not extras.shown.has("multimeter") and not extras.shown.has("rack"), extras.shown)
	saves.record_task_result("build_network.server_rack", 80, 60, 1, saves.MODE_STORY, "irl")
	check("the rack holds its servers after Build a mini server rack", _extras(await _open()).shown.has("rack"))


## A tool may only wait for tasks that use it.
func _test_the_listed_tools_are_the_ones_used() -> void:
	for tool in LabExtras.data().tools:
		for id in tool.get("tasks", []):
			var mission: Dictionary = manager.registry.mission(id)
			var uses := JSON.stringify(mission.get("slots", {}))
			var word: String = {"paste_syringe": "thermal_paste"}.get(tool.id, tool.id)
			check("%s is used in %s" % [tool.name, id],
				('"%s"' % word) in uses or (word == "multimeter" and '"probe"' in uses), uses.left(200))
	for id in LabExtras.data().rack.tasks:
		check("the rack's task exists", not manager.registry.mission(id).is_empty(), id)


func _test_things_are_on_their_spots() -> void:
	var scene := await _open()
	var boxes := {}
	for mesh in _extras(scene).find_children("*", "MeshInstance3D", true, false):
		for thing in mesh.get_meta("boxes", {}):
			if mesh.name.ends_with("Pieces"):
				boxes[thing] = mesh.get_meta("boxes")[thing]
	for tool in LabExtras.data().tools:
		var snap := scene.find_child("snap_tool_" + tool.id, true, false) as Node3D
		check("%s hangs on its own pegs" % tool.name, boxes[tool.id].grow(0.01).has_point(snap.global_position), [boxes[tool.id], snap.global_position])
	var heights := {"act_irl_1": "snap_mid_psu", "act_irl_2": "snap_mid_psu", "act_irl_3": "snap_starter_psu", "act_irl_4": "snap_starter_psu"}
	for thing in LabExtras.data().shelf:
		var board: float = (scene.find_child(heights[thing.id], true, false) as Node3D).global_position.y if heights.has(thing.id) else 0.15
		check("%s's thing stands on its board" % thing.plate, absf(boxes[thing.id].position.y - board) < 0.004, [boxes[thing.id].position.y, board])
	var rack: AABB = boxes.rack
	var frame := scene.get_node("RackCorner/ServerRack") as Node3D
	check("the servers are inside the rack", absf(rack.get_center().x - frame.global_position.x) < 0.01 and rack.position.y > 0.12 and rack.end.y < 0.62, rack)


# --- When they aren't there -------------------------------------------------------
func _test_room_extras_hide() -> void:
	_finish("irl", 1)
	saves.set_setting(LabExtras.SETTING, "hide")
	var scene := await _open()
	check("Room extras: Hide leaves the lab as it was", _extras(scene) == null and scene.find_child("WallClock", true, false) == null)
	saves.set_setting(LabExtras.SETTING, "show")
	check("Show brings them back", _extras(await _open()) != null)


func _test_a_real_desk_hides_them() -> void:
	var room := await _open()
	var extras := _extras(room)
	check("the extras are part of the virtual room", room.virtual_room().has(extras))
	Passthrough.dress(true, root, null, room.virtual_room())
	check("over the player's own room they're gone, clock too", not extras.is_visible_in_tree() and not extras.clock.is_visible_in_tree())
	Passthrough.dress(false, root, null, room.virtual_room())
	check("and back in the virtual room", extras.is_visible_in_tree())


func _test_desk_height_moves_them() -> void:
	var room := await _open()
	room.in_vr = true
	saves.set_setting("desk_height", "110")
	room.apply_comfort()
	check("Desk height moves them with the walls they hang on",
		is_equal_approx(_extras(room).position.y, room.get_node("BackWall").position.y) and _extras(room).position.y < -0.15, _extras(room).position)
	saves.set_setting("desk_height", "90")
	room.in_vr = false


# --- In nobody's way ----------------------------------------------------------------
func _test_nothing_can_be_grabbed() -> void:
	var extras := _extras(await _open())
	var solid := extras.find_children("*", "CollisionObject3D", true, false) + extras.find_children("*", "SnapZone", true, false)
	check("nothing in the extras can be touched or grabbed", solid.is_empty(), solid)
	check("nor does any of it cast a shadow", extras.find_children("*", "GeometryInstance3D", true, false).all(
		func(m: GeometryInstance3D) -> bool: return m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))


## The extras stay out of the space from the desk to the player, and every
## part and slot of every mission is inside it, so no extra covers one.
func _test_nothing_covers_the_work() -> void:
	var inside := []
	var corners := _corners(_extras(await _open()))
	for mesh in corners:
		if corners[mesh].any(func(p: Vector3) -> bool: return PLAY_SPACE.has_point(p)):
			inside.append(mesh.name)
	check("no extra reaches into the space where the player works", inside.is_empty() and corners.size() > 8, inside)
	var outside := []
	for module in manager.registry.modules:
		for id in module.mission_ids:
			if id.begins_with("cloud_"):
				continue
			var scene := await _open(manager.registry.mission(id).scene)
			for node in scene.find_children("*", "Node3D", true, false):
				if (node is GrabbablePart or node is SnapZone) \
						and not PLAY_SPACE.has_point(node.global_position):
					outside.append("%s: %s" % [id, node.name])
	check("and every part and slot of every mission is in that space", outside.is_empty(), outside)


func _test_they_are_cheap() -> void:
	var extras := _extras(await _open())
	var draws := 0
	var triangles := 0
	for mesh: MeshInstance3D in extras.find_children("*", "MeshInstance3D", true, false):
		draws += mesh.mesh.get_surface_count()
		var arrays := mesh.mesh.surface_get_arrays(0)
		triangles += (arrays[Mesh.ARRAY_INDEX].size() if arrays[Mesh.ARRAY_INDEX] else arrays[Mesh.ARRAY_VERTEX].size()) / 3
	check("all the extras together are at most %d draw calls (%d) and %d triangles (%d)" % [DRAWS_MOST, draws, TRIANGLES_MOST, triangles],
		draws <= DRAWS_MOST and triangles <= TRIANGLES_MOST)
	check("with no lights, no screens and nothing that runs every frame",
		extras.find_children("*", "Light3D", true, false).is_empty() and extras.find_children("*", "SubViewport", true, false).is_empty()
		and not extras.is_processing() and not extras.clock.is_processing())
	for path in ["res://models/room/lab_prints.png", "res://models/room/lab_pieces.png", "res://models/room/lab_pieces_orm.png"]:
		var texture: Texture2D = load(path)
		check("%s is compressed and has mipmaps" % path.get_file(),
			texture.get_format() >= Image.FORMAT_DXT1 and texture.get_image().has_mipmaps(), texture.get_format())


func _test_the_board_hangs_without_clamps() -> void:
	var room := await _open()
	var frame := room.find_child("tool_rack_frame", true, false) as MeshInstance3D
	var arrays := frame.mesh.surface_get_arrays(0)
	var lowest := 1.0
	for corner in arrays[Mesh.ARRAY_INDEX]:
		lowest = minf(lowest, arrays[Mesh.ARRAY_VERTEX][corner].y)
	check("the tool board's desk clamps are gone", lowest > -0.005, lowest)
	check("and its uprights are still there", frame.mesh.get_aabb().end.y > 1.0 and frame.mesh.get_aabb().size.x > 1.4)


# --- The clock --------------------------------------------------------------------
func _binary(hour: int, minute: int, twelve: bool) -> String:
	return " ".join(WallClock.digits_of(hour, minute, twelve).map(
		func(d: String) -> String: return "".join(WallClock.bits_of(d).map(func(b: int) -> String: return str(b)))))


func _test_clock_digits() -> void:
	for row in [[10, 42, true, "10:42"], [0, 0, true, "12:00"], [0, 0, false, "00:00"], [12, 5, true, "12:05"], [13, 5, true, "1:05"],
			[9, 5, true, "9:05"], [9, 5, false, "09:05"], [23, 59, false, "23:59"], [23, 59, true, "11:59"]]:
		var d := WallClock.digits_of(row[0], row[1], row[2])
		check("%02d:%02d on a %d hour clock is %s" % [row[0], row[1], 12 if row[2] else 24, row[3]], "%s%s:%s%s" % d == row[3] and d.size() == 4, d)
	check("the US reads 12 hours", WallClock.is_twelve_hour("en_US") and WallClock.is_twelve_hour("en-US.UTF-8"))
	check("Germany and an unknown place read 24", not WallClock.is_twelve_hour("de_DE") and not WallClock.is_twelve_hour("en"))


func _test_clock_shows_binary() -> void:
	check("10:42 is 0001 0000 0100 0010", _binary(10, 42, true) == "0001 0000 0100 0010", _binary(10, 42, true))
	check("midnight on a 24 hour clock is all zeros", _binary(0, 0, false) == "0000 0000 0000 0000")
	check("19:58 is 0001 1001 0101 1000", _binary(19, 58, false) == "0001 1001 0101 1000", _binary(19, 58, false))


func _test_clock_keeps_time() -> void:
	var clock := WallClock.new()
	clock.twelve_hour = false
	var time := {"hour": 9, "minute": 59, "second": 59.9}
	clock.now = func() -> Dictionary: return time
	root.add_child(clock)
	check("it shows the player's own time", clock.digits == ["0", "9", "5", "9"], clock.digits)
	time = {"hour": 10, "minute": 0, "second": 0}
	clock.now = func() -> Dictionary: return time
	await create_timer(0.8).timeout
	check("and the next minute when it comes", clock.digits == ["1", "0", "0", "0"], clock.digits)
	clock.queue_free()


func _test_clock_makes_way() -> void:
	for row in [["build_computer.install_ram", true], ["build_computer.diagnose_failure", false], ["setup_pc.go_online", false]]:
		var scene := await _open(manager.registry.mission(row[0]).scene)
		check("%s: the clock is %s" % [row[0], "up" if row[1] else "down, as the Back plate is in front of it"], _extras(scene).clock.visible == row[1])
	check("Open World has the extras too", _extras(await _open(OPEN_WORLD)) != null)


# --- The words and facts ------------------------------------------------------------
func _test_the_words_match_the_game() -> void:
	var data := LabExtras.data()
	var acts: Array = LabExtras.Progress.acts(LabExtras.Progress._story_map(), saves.profile)
	check("the shelf has a spot for every act that can be played", data.shelf.size() == acts.size() and range(acts.size()).all(func(i: int) -> bool:
		return data.shelf[i].chapter == acts[i].chapter and int(data.shelf[i].act) == acts[i].number), acts)
	for thing in data.shelf:
		var title: String = LabExtras.Progress._story_map().chapter(thing.chapter).title
		check("the plate says %s" % thing.plate, thing.plate == "%s Act %d" % [title, int(thing.act)])
	var words := JSON.stringify(data)
	check("no exclamation marks and no long dashes", not "!" in words and not "—" in words and not "–" in words)
	var board: Dictionary = data.whiteboard
	for i in 2:
		check("the whiteboard and %s agree on its address" % data.screens[i].name,
			board.pcs[i][0] == data.screens[i].name.to_upper() and "192.168.1" + board.pcs[i][1] == data.screens[i].address)
	check("and on the router's", board.router.ends_with(".1") and data.tags[0] == "Router 192.168.1.1")


func _test_the_pictures_are_up_to_date() -> void:
	var made: Node = load(LabExtras.MESHES).instantiate()
	check("the pictures were made from these words (if this fails, run tools/make_lab_extras.gd and import)",
		made.get_meta("made_from", "") == LabExtras.fingerprint())
	made.free()


func _test_the_wall_facts() -> void:
	check("A is 01000001 and Z is 01011010 in ASCII", Prints.byte_of(65) == "01000001" and Prints.byte_of(90) == "01011010")
	check("the whiteboard's corner spells OCS", LabExtras.data().whiteboard.code == "OCS"
		and Prints.byte_of("O".unicode_at(0)) == "01001111" and Prints.byte_of("C".unicode_at(0)) == "01000011" and Prints.byte_of("S".unicode_at(0)) == "01010011")
	# T568B, pin 1 to 8: white-orange, orange, white-green, blue, white-blue, green, white-brown, brown.
	var orange: String = Prints.WIRES[0][0]
	var green: String = Prints.WIRES[2][0]
	var blue: String = Prints.WIRES[3][0]
	var brown: String = Prints.WIRES[6][0]
	check("the Ethernet plug's wires are in T568B order", Prints.WIRES == [[orange, true], [orange, false], [green, true], [blue, false],
		[blue, true], [green, false], [brown, true], [brown, false]] and orange != green and blue != brown)
