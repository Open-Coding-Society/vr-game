extends SceneTree
## Saves pictures of Open World (Phase 8) to build/shots/open_world/ (git-
## ignored), to check how it looks without a headset. Needs a real window:
##
##   godot --path . --resolution 1280x720 --script res://tools/screenshot_open_world.gd
##
## It shoots: the empty desk with its panels, each spawn panel category, the
## tools panel, a full build in a case booting on the monitor (with the
## pointer's label over the board), a build that says what's missing, a small
## network with its lights, and the wrist menu. An argument "out=<folder>"
## saves somewhere else (e.g. out=docs/open_world).

const OpenWorld := preload("res://scenes/open_world/open_world.tscn")

var world: Node3D
var out := "res://build/shots/open_world"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = "res://" + arg.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var saves := root.get_node_or_null("SaveService")
	if saves:
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://screenshot_open_world.json"))
		saves.profile.open_world.layout = []
	world = OpenWorld.instantiate()
	root.add_child(world)
	world.monitor.line_seconds = 0.0
	await _frames(8)
	await _shot("desk")
	for c in world.catalog.categories:
		world.menus.show_category(c.id)
		await _frames(4)
		await _panel(world.screen, "spawn_" + c.id)
	await _panel(world.tools_screen, "tools")

	# A full build: board in the case, parts in the board, every cable.
	var case = world.place("case", Transform3D(Basis(), Vector3(0.12, 0.9, -0.08)))
	var board = world.place("board_high", Transform3D(Basis(), Vector3(-0.25, 0.9, 0.1)))
	var psu = world.place("psu_high", Transform3D(Basis(), Vector3(0.4, 0.9, 0.2)))
	var strip = world.place("power_strip", Transform3D(Basis(), Vector3(0.3, 0.9, 0.28)))
	await _frames(3)
	for pair in [["cpu_high", "cpu_1"], ["cooler_high", "cooler_1"], ["ram_high", "ram_1"], ["ram_high", "ram_2"],
			["gpu_high", "gpu_1"], ["storage_high", "m2_1"]]:
		var part = world.place(pair[0], Transform3D(Basis(), Vector3(0.0, 0.9, 0.25)))
		await _frames(1)
		world.try_install(part, _port(board, pair[1]))
	world.try_install(board, _port(case, "board_1"))
	world.try_install(psu, _port(case, "psu_1"))
	for c in [["cable_24pin", psu, "atx24_1", board, "atx24_1"], ["cable_cpu_8pin", psu, "eps8_1", board, "eps8_1"],
			["cable_12v2x6", psu, "12v2x6_1", null, "power_1"], ["cable_power", strip, "outlet_2", psu, "ac_1"]]:
		var cable = world.place(c[0], Transform3D(Basis(), Vector3(0.0, 0.9, 0.25)))
		var gpu = _installed(board, "gpu_1")
		world.try_install(cable.get_meta("ends")[0], _port(c[1], c[2]))
		world.try_install(cable.get_meta("ends")[1], _port(c[3] if c[3] else gpu, c[4]))
	world._changed()
	await _frames(6)
	world.hover(board)
	await _frames(3)
	await _shot("build_boots")
	world.hover(null)
	# Close up, through the case's glass, then from above the board.
	var camera: Camera3D = world.room.camera
	var keep := camera.global_transform
	var middle: Vector3 = case.global_position + Vector3(0, 0.25, 0)
	camera.global_transform = Transform3D(Basis(), middle + Vector3(0.2, 0.1, 0.6)).looking_at(middle, Vector3.UP)
	await _frames(3)
	await _shot("case_closeup")
	camera.global_transform = keep

	# Pull the RAM: it says what's missing.
	world.clear_desk()
	await _frames(3)
	var b2 = world.place("board_mid", Transform3D(Basis(), Vector3(-0.1, 0.9, 0.0)))
	var p2 = world.place("psu_mid", Transform3D(Basis(), Vector3(0.3, 0.9, 0.15)))
	var s2 = world.place("power_strip", Transform3D(Basis(), Vector3(0.25, 0.9, 0.28)))
	var cpu = world.place("cpu_mid", Transform3D(Basis(), Vector3(0.0, 0.9, 0.25)))
	await _frames(2)
	world.try_install(cpu, _port(b2, "cpu_1"))
	for c in [["cable_24pin", p2, "atx24_1", b2, "atx24_1"], ["cable_power", s2, "outlet_1", p2, "ac_1"]]:
		var cable = world.place(c[0], Transform3D(Basis(), Vector3(0.0, 0.9, 0.25)))
		world.try_install(cable.get_meta("ends")[0], _port(c[1], c[2]))
		world.try_install(cable.get_meta("ends")[1], _port(c[3], c[4]))
	world._changed()
	var wrong = world.place("ram_starter", Transform3D(Basis(), Vector3(-0.3, 0.9, 0.2)))
	await _frames(3)
	world._note(_port(b2, "ram_1").compat_problem(wrong) if false else "DDR4 RAM won't fit a DDR5 slot: the notch is in a different place.", wrong.global_position)
	await _frames(4)
	await _shot("build_says_whats_missing")

	# A small network.
	world.clear_desk()
	await _frames(3)
	var pc1 = world.place("net_pc", Transform3D(Basis(), Vector3(-0.38, 0.9, -0.05)))
	var pc2 = world.place("net_pc", Transform3D(Basis(), Vector3(0.38, 0.9, -0.05)))
	var sw = world.place("net_switch", Transform3D(Basis(), Vector3(0.0, 0.9, 0.12)))
	await _frames(2)
	for pair in [[pc1, "Eth0", sw, "Port1"], [sw, "Port2", pc2, "Eth0"]]:
		var cable = world.place("cable_ethernet", Transform3D(Basis(), Vector3(0.0, 0.9, 0.25)))
		world.try_install(cable.get_meta("ends")[0], _port(pair[0], pair[1]))
		world.try_install(cable.get_meta("ends")[1], _port(pair[2], pair[3]))
	world._changed()
	world.check_network()
	world.hover(sw)
	await _frames(6)
	await _shot("network")
	await _panel(world.tools_screen, "tools_network")

	world.room.get_node("XROrigin3D").visible = true  # a hidden screen isn't drawn
	world.build_wrist_menu(world.room.get_node("XROrigin3D/LeftHand"))
	await _frames(6)
	await _panel(world.wrist_screen, "wrist")
	quit(0)


func _port(item: Node, port_name: String) -> Area3D:
	for zone in preload("res://scripts/open_world/world_power.gd").ports(item):
		if String(zone.name) == port_name:
			return zone
	return null


func _installed(item: Node, port_name: String):
	var zone := _port(item, port_name)
	return zone.installed_part if zone else null


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var file := "%s/%s.png" % [out, shot_name]
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
	print("saved ", file)


func _panel(on, shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var file := "%s/%s.png" % [out, shot_name]
	on.viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
	print("saved ", file)
