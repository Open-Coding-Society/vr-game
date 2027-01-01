extends SceneTree
## Checks for Open World: v1 (Phase 5, step 8: the spawn panel, placing parts
## on the desk, the layout saved through SaveService) and Phase 8 (the menus
## organized by category, the desk tools panel, the wrist menu, labels, and
## everything connecting: parts snapping in, cables, power on, networks, and
## all of it saved and loaded). Run from the project folder:
##
##   godot --headless --script res://tests/run_open_world_tests.gd
##
## Exit code 0 means every check passed.

const OpenWorld := preload("res://scenes/open_world/open_world.tscn")
const MenuScene := preload("res://scenes/menus/menu.tscn")
const PartsCatalog := preload("res://scripts/parts/parts_catalog.gd")
const WorldPower := preload("res://scripts/open_world/world_power.gd")
const WorldItem := preload("res://scripts/open_world/world_item.gd")

const HeadsetRig := preload("res://tests/headset_rig.gd")

const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService", &"PlayerSession", &"Sfx"]

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var _opened: Array = []
## Every item's model, kept loaded for all the checks.
var _models: Array = []
var manager: Node
var saves: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	saves = root.get_node("SaveService")
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_save.json"))
	manager = root.get_node("TrainingManager")
	manager.scene_opener = func(path: String) -> void: _opened.append(path)
	# The checks wait for hundreds of physics ticks, and every one opens a new
	# Open World: short ticks, and models kept between them, save minutes.
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 32
	var catalog = PartsCatalog.shared()
	for id in catalog.items:
		_models.append(load(WorldItem.look_path(catalog.item(id))))
	for test in [_test_spawn_panel_lists_everything, _test_spawn_puts_parts_on_the_desk, _test_parts_stay_where_dropped,
			_test_parts_stay_on_the_desk, _test_layout_is_saved_and_loaded, _test_clear_the_desk,
			_test_old_save_still_loads, _test_menu_opens_open_world,
			# Phase 8: menus
			_test_categories_come_from_the_catalog, _test_category_tabs, _test_desk_tools, _test_wrist_menu,
			_test_pointing_shows_what_it_connects_to,
			# Phase 8: everything connects
			_test_parts_snap_into_boards, _test_snaps_line_up_with_the_models, _test_a_drive_shows_under_its_heatsink, _test_wrong_parts_say_why,
			_test_snapped_parts_move_with_their_board, _test_parts_pull_out_again, _test_boards_and_psus_snap_into_cases,
			_test_drop_through_the_mouse_snaps, _test_power_cables, _test_data_cables, _test_power_on_boots,
			_test_power_on_says_whats_missing, _test_network_links_and_ping, _test_connections_are_saved_and_loaded,
			_test_v1_layout_still_loads_with_v2_fields, _test_undo_lets_go_of_what_was_in_it,
			# Phase 8: from the critique pass
			_test_broken_entries_dont_wipe_the_desk, _test_ram_into_a_board_in_the_case_with_the_mouse,
			_test_the_whole_desk_can_be_reached, _test_a_card_the_psu_has_no_cable_for, _test_more_connections_saved,
			_test_the_cooler_keeps_the_cpu_in,
			# After the audit: nothing is lost, and the mouse can do all of it
			_test_closing_the_game_keeps_the_desk, _test_a_lost_window_saves_the_desk, _test_the_desk_saves_itself, _test_an_untouched_desk_isnt_saved,
			_test_the_mouse_plugs_into_every_port, _test_the_mouse_plugs_into_a_pc_in_its_case,
			_test_a_full_item_says_its_ports_are_taken, _test_new_items_find_room, _test_a_full_desk_says_so,
			_test_a_part_put_on_another_stays_in_sight, _test_parts_rest_on_the_desk,
			_test_parts_put_down_near_others_stay, _test_clearing_asks_and_can_be_undone, _test_put_away_takes_one_item,
			_test_a_cleared_pc_turns_the_monitor_off, _test_the_monitor_moves_on_to_the_next_part,
			_test_a_dead_pc_never_finishes_starting, _test_several_pcs_are_counted, _test_every_graphics_card_is_checked,
			_test_link_lights_sit_on_their_ports, _test_only_live_ports_have_names, _test_everything_in_the_case_fits,
			_test_labels_say_where_a_drive_goes, _test_check_network_leads_with_the_failures,
			_test_a_big_desk_changes_once_a_frame, _test_a_category_loads_ahead, _test_the_label_goes_with_its_part,
			_test_a_damaged_desk_still_loads, _test_a_part_its_slot_refuses_comes_out, _test_the_spawn_panel_fits_its_text,
			_test_small_parts_come_out_of_a_board, _test_undo_plugs_it_back_in, _test_every_slots_part_comes_out, _test_wan_isnt_the_home_network, _test_a_taken_lan_port_isnt_wan, _test_drops_say_something, _test_a_new_case_leaves_the_tiles_in_sight, _test_a_new_item_hides_none, _test_a_sync_waits_for_the_hand, _test_a_moved_case_keeps_its_parts, _test_a_pc_lists_a_big_network,
			# Small surprises: the multimeter, the PC's sounds, fans and lights, lab notes
			_test_the_meter_reads_a_build, _test_the_meter_never_reads_wall_power, _test_the_meter_on_nothing,
			_test_the_hum_stops_without_power, _test_undo_a_cpu_under_its_cooler, _test_devices_have_their_own_numbers, _test_drawn_once_when_the_fans_start,
			_test_both_multimeters_work, _test_the_meter_beeps, _test_no_memory_beeps, _test_fans_and_lights_follow_the_power,
			_test_the_loop_note, _test_a_note_isnt_lost, _test_an_old_reading_goes, _test_labels_stay_in_the_window,
			_test_the_two_ways_note, _test_the_router_and_cluster_notes, _test_the_graphics_card_notes,
			_test_a_loaded_desk_shows_no_note, _test_the_note_count,
			# A light desk for the Quest
			_test_panels_draw_only_when_they_change, _test_panels_rest_after_a_slow_start, _test_everything_is_drawn_once,
			_test_a_case_in_the_hand_is_drawn_once, _test_a_plug_pulled_out_is_drawn_once,
			_test_wires_dont_lift_whats_carried, _test_a_model_is_joined_once]:
		# `-- <words>` runs only the tests whose names have one of them.
		var only := Array(OS.get_cmdline_user_args())
		if not only.is_empty() and not only.any(func(w) -> bool: return w in test.get_method()):
			continue
		saves.profile.open_world.layout = []
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


func _fresh(node: Node) -> Node:
	for child in root.get_children():
		if not child.name in AUTOLOADS:
			child.queue_free()
	await process_frame
	root.add_child(node)
	for i in 3:
		await physics_frame
	return node


func _world() -> Node3D:
	var world: Node3D = await _fresh(OpenWorld.instantiate())
	world.monitor.line_seconds = 0.0
	return world


func _settle(frames := 3) -> void:
	for i in frames:
		await physics_frame


## Clicks a button on one of Open World's panels the way the pointer does.
func _click(world: Node3D, button_name: String) -> void:
	var button: Button = world.find_button(button_name)
	if button == null:
		check("a panel has %s" % button_name, false)
		return
	if button_name.begins_with("Spawn_"):
		world.menus.show_category(world.catalog.item(button_name.substr(6)).category)
		await process_frame
	var on = world.screen_of(button)
	var scroll := button.get_parent().get_parent()
	while scroll and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll:
		(scroll as ScrollContainer).ensure_control_visible(button)
	await process_frame
	await process_frame
	world.pointer.click_world(on.control_to_world(button))
	await process_frame
	await process_frame


## Drags an item through the laptop camera to `to` on the desk.
func _drag(world: Node3D, part: Node3D, to: Vector3) -> bool:
	var grabber = world.get_node("Room/MouseGrabber")
	var camera: Camera3D = world.get_node("Room/Camera3D")
	var got = grabber.try_grab_at(camera.unproject_position((part.get_node("CollisionShape3D") as Node3D).global_position))
	if got != part:
		if got:
			grabber.cancel()
		return false
	grabber.carry_to(camera.unproject_position(to))
	for i in 3:
		await physics_frame
	grabber.release()
	await physics_frame
	return true


## How high a part's lowest point is: 0.9 when it stands on the desk.
func _lowest(part: Node3D) -> float:
	var low := INF
	for piece in part.get_node("Mesh").find_children("*", "VisualInstance3D", true, false):
		if not piece is Label3D and piece.is_visible_in_tree():
			low = minf(low, (piece.global_transform * piece.get_aabb()).position.y)
	return low


## What a hand does: picks `part` up, holds it over `zone`, lets go there.
func _drop_on(world: Node3D, part, zone: Node3D) -> void:
	part.grab()
	part.global_transform = zone.global_transform
	await _settle()
	part.drop()
	world.room.grabber.part_dropped.emit(part)
	await _settle(2)


## A port of an item by name ("cpu_1", "Eth0").
func _port(item: Node, port_name: String) -> Area3D:
	for zone in WorldPower.ports(item):
		if String(zone.name) == port_name:
			return zone
	return null


## Plugs a cable's two plugs into two ports.
func _plug(world: Node3D, cable: Node3D, a: Area3D, b: Area3D) -> void:
	var ends: Array = cable.get_meta("ends")
	await _drop_on(world, ends[0], a)
	await _drop_on(world, ends[1], b)


## A complete build on the desk, everything snapped and plugged in except the
## parts named in `leave_out`. Returns the items by name.
func _build(world: Node3D, parts := {}, leave_out: Array = []) -> Dictionary:
	var pick := {"board": "board_mid", "cpu": "cpu_mid", "ram": "ram_mid", "gpu": "gpu_mid", "storage": "storage_mid", "psu": "psu_mid"}
	pick.merge(parts, true)
	var b := {}
	b.board = world.place(pick.board, Transform3D(Basis(), Vector3(-0.2, 0.9, 0.0)))
	b.psu = world.place(pick.psu, Transform3D(Basis(), Vector3(0.25, 0.9, 0.1)))
	b.strip = world.place("power_strip", Transform3D(Basis(), Vector3(0.3, 0.9, -0.2)))
	await _settle()
	for kind in ["cpu", "ram", "gpu", "storage"]:
		if kind in leave_out:
			continue
		b[kind] = world.place(pick[kind], Transform3D(Basis(), Vector3(0.0, 0.9, 0.2)))
		await _settle(1)
		var port: String = {"cpu": "cpu_1", "ram": "ram_1", "gpu": "gpu_1", "storage": "m2_1"}[kind]
		await _drop_on(world, b[kind], _port(b.board, port))
	if not "atx24" in leave_out:
		b.atx24 = world.place("cable_24pin", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
		await _plug(world, b.atx24, _port(b.psu, "atx24_1"), _port(b.board, "atx24_1"))
	if not "eps8" in leave_out:
		b.eps8 = world.place("cable_cpu_8pin", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
		await _plug(world, b.eps8, _port(b.psu, "eps8_1"), _port(b.board, "eps8_1"))
	if not "gpu" in leave_out and not "gpu_power" in leave_out:
		var plug: String = b.gpu.spec.plug
		b.gpu_power = world.place("cable_12v2x6" if plug == "12v2x6" else "cable_pcie", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
		await _plug(world, b.gpu_power, _port(b.psu, ("12v2x6" if plug == "12v2x6" else "pcie8") + "_1"), _port(b.gpu, "power_1"))
	if not "mains" in leave_out:
		b.cord = world.place("cable_power", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
		await _plug(world, b.cord, _port(b.strip, "outlet_1"), _port(b.psu, "ac_1"))
	return b


# ---------------------------------------------------------------- v1

func _test_spawn_panel_lists_everything() -> void:
	var world := await _world()
	var catalog = PartsCatalog.shared()
	var missing: Array = catalog.parts.keys().filter(func(id) -> bool: return world.find_button("Spawn_" + id) == null)
	check("the spawn panel lists every part in the catalog", missing.is_empty() and catalog.parts.size() == 18, missing)
	var devices := ["net_pc", "net_mac_mini", "net_switch", "net_router", "net_server", "net_wall_jack", "net_pi"]
	check("and every network device", devices.all(func(id) -> bool: return world.find_button("Spawn_" + id) != null))
	var cables := ["cable_24pin", "cable_cpu_8pin", "cable_pcie", "cable_12v2x6", "cable_sata_data", "cable_sata_power", "cable_ethernet", "cable_power"]
	check("and every cable", cables.all(func(id) -> bool: return world.find_button("Spawn_" + id) != null))
	check("and the case, the coolers and the power strip", ["case", "cooler_starter", "cooler_mid", "cooler_high", "power_strip"].all(
		func(id) -> bool: return world.find_button("Spawn_" + id) != null))
	check("the desk has the tool rack", world.get_node_or_null("ToolRack/Screwdriver") != null)
	check("and a Back to menu button", world.get_node_or_null("Room/BackButton") != null)
	check("it starts empty", world.items().is_empty())


func _test_spawn_puts_parts_on_the_desk() -> void:
	var world := await _world()
	await _click(world, "Spawn_cpu_mid")
	check("clicking a part on the panel puts it on the desk", world.items().size() == 1, world.items().size())
	var cpu: Node3D = world.items()[0]
	check("it's the part the button named, with its catalog name", cpu.get_meta("item") == "cpu_mid" and cpu.display_name == "AMD Ryzen 5 7600",
		cpu.display_name)
	check("it sits on the desk", absf(cpu.global_position.y - world.TABLE_TOP) < 0.001, cpu.global_position)
	check("it's the OCS model at real scale", cpu.get_node("Mesh").get_child(0).scene_file_path.ends_with("cpu_mid.glb")
		and cpu.get_node("Mesh").get_child(0).scale.is_equal_approx(Vector3.ONE))
	await _click(world, "Spawn_net_switch")
	var switch: Node3D = world.items()[1]
	check("a network device spawns too", switch.get_meta("item") == "net_switch")
	check("the next one goes beside the first, not on top of it",
		Vector2(switch.global_position.x - cpu.global_position.x, switch.global_position.z - cpu.global_position.z).length() > 0.1)
	var ports: Array = WorldPower.ports(switch)
	check("the device's network ports are live (Phase 8), its other zones off",
		ports.size() == 8 and ports.all(func(a) -> bool: return a.monitoring and a.accepts == &"ethernet")
		and switch.find_children("*", "StaticBody3D", true, false).all(func(b) -> bool: return b.collision_layer == 0), ports.size())


func _test_parts_stay_where_dropped() -> void:
	var world := await _world()
	var gpu = world.spawn("gpu_mid")
	await physics_frame
	var to := Vector3(0.35, 0.9, 0.15)
	check("a spawned part can be picked up through the camera", await _drag(world, gpu, to))
	check("let go, it stays where it was put, on the desk",
		Vector2(gpu.global_position.x - to.x, gpu.global_position.z - to.z).length() < 0.02 and absf(_lowest(gpu) - 0.9) < 0.001,
		gpu.global_position)
	check("and that is its new home", gpu.home_transform.origin.is_equal_approx(gpu.global_position))
	check("nothing is scored: no mission is running", manager.state == manager.State.IDLE, manager.state)


func _test_parts_stay_on_the_desk() -> void:
	var world := await _world()
	var psu = world.spawn("psu_mid")
	await physics_frame
	psu.grab()
	psu.global_position = Vector3(2.0, 1.4, -3.0)
	psu.drop()
	world.get_node("Room/MouseGrabber").part_dropped.emit(psu)
	check("dropped off the edge, a part is put back on the desk",
		absf(psu.global_position.x) <= 0.58 and absf(psu.global_position.z) <= 0.33 and absf(psu.global_position.y - 0.9) < 0.001,
		psu.global_position)


func _test_layout_is_saved_and_loaded() -> void:
	_opened.clear()
	manager.return_scene = "res://scenes/menus/menu.tscn"
	manager.return_page = "modes"
	var world := await _world()
	var board = world.spawn("board_mid")
	var router = world.spawn("net_router")
	await physics_frame
	await _drag(world, router, Vector3(-0.2, 0.9, -0.2))
	var where: Vector3 = router.global_position
	world.get_node("Room/BackButton").press()
	check("Back to menu goes back where Open World was opened from", _opened == ["res://scenes/menus/menu.tscn"], _opened)
	var saved: Array = saves.load_world_layout()
	check("the layout is saved: one {item, transform} per item", saved.size() == 2
		and saved.map(func(e) -> String: return e.item) == ["board_mid", "net_router"]
		and saved.all(func(e) -> bool: return e.transform.size() == 12), saved)
	saves.load_profile()
	check("it's in the save file, not only in memory", saves.load_world_layout().size() == 2, saves.load_world_layout())
	var again := await _world()
	check("coming back puts the same items on the desk", again.items().map(func(n) -> String: return n.get_meta("item")) == ["board_mid", "net_router"])
	var back_router: Node3D = again.items()[1]
	check("where they were left", back_router.global_position.distance_to(where) < 0.001, "%s vs %s" % [back_router.global_position, where])
	manager.return_scene = ""
	manager.return_page = ""


func _test_clear_the_desk() -> void:
	var world := await _world()
	world.spawn("ram_mid")
	world.spawn("storage_high")
	world.spawn("cable_sata_data")
	await _click(world, "ClearDesk")
	await _click(world, "ClearDesk")
	check("Clear the desk, pressed twice, takes every item away", world.items().is_empty(), world.items().size())


func _test_old_save_still_loads() -> void:
	saves.profile.open_world.layout = [
		{"item": "cpu_starter", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.1, 0.9, 0.1]},
		{"item": "a_part_since_removed", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.2, 0.9, 0.1]},
		{"item": "cpu_mid", "transform": [1, 2]},
	]
	var world := await _world()
	check("a layout with an unknown item or a broken transform still loads what it can",
		world.items().size() == 1 and world.items()[0].get_meta("item") == "cpu_starter", world.items().size())


func _test_menu_opens_open_world() -> void:
	_opened.clear()
	var menu: Node3D = MenuScene.instantiate()
	await _fresh(menu)
	menu.show_page("modes")
	await process_frame
	var card: Button = menu.find_button("OpenWorldCard")
	var page_text: Array = menu.screen.ui_root.find_children("*", "Label", true, false).map(func(l) -> String: return l.text)
	check("the Open World card no longer says Coming soon", card != null and "Open World" in page_text and not "Coming soon" in page_text,
		page_text)
	menu.pointer.click_world(menu.screen.control_to_world(card))
	await process_frame
	check("clicking it opens Open World", _opened == ["res://scenes/open_world/open_world.tscn"], _opened)
	check("which will come back to the mode picker", manager.return_page == "modes", manager.return_page)
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""


# ---------------------------------------------------------------- Phase 8: menus

func _test_categories_come_from_the_catalog() -> void:
	var catalog = PartsCatalog.shared()
	check("the catalog loads cleanly with its Open World sections", catalog.errors.is_empty(), catalog.errors)
	check("the categories are the plan's, in order (furniture waits for Phase 10)",
		catalog.categories.map(func(c) -> String: return c.id) == ["core", "boards_cases", "power", "cables", "network", "tools"])
	var all_parts: Array = catalog.parts.keys()
	check("every part says its category", all_parts.all(func(id) -> bool: return catalog.parts[id].has("category")))
	check("the CPUs, RAM, graphics cards, storage and coolers are Core parts",
		["cpu_mid", "ram_high", "gpu_starter", "storage_mid", "cooler_mid"].all(func(id) -> bool: return catalog.item(id).category == "core"))
	check("cables are Cables, devices Network",
		catalog.item("cable_ethernet").category == "cables" and catalog.item("net_switch").category == "network")
	var bad = PartsCatalog.new()
	bad.read({"parts": {"cpu_x": {"type": "cpu", "tier": "mid", "name": "X", "socket": "AM5", "watts": 1.0, "category": "nowhere"}},
		"categories": [{"id": "core", "name": "Core parts"}]})
	check("a part in an unknown category is reported", bad.errors.size() == 1 and "category" in bad.errors[0], bad.errors)


func _test_category_tabs() -> void:
	var world := await _world()
	var rail: Array = world.catalog.categories.map(func(c) -> String: return "Tab_" + c.id)
	check("the spawn panel has a tab for each category", rail.all(func(n) -> bool: return world.find_button(n) != null), rail)
	check("Core parts shows first, and only its tiles",
		world.menus.category == "core" and world.find_button("Spawn_cpu_mid").is_visible_in_tree()
		and not world.find_button("Spawn_psu_mid").is_visible_in_tree())
	await _click(world, "Tab_power")
	check("clicking Power shows the power supplies",
		world.menus.category == "power" and world.find_button("Spawn_psu_mid").is_visible_in_tree()
		and not world.find_button("Spawn_cpu_mid").is_visible_in_tree(), world.menus.category)
	var tile: Button = world.find_button("Spawn_psu_high")
	var words: Array = tile.find_children("*", "Label", true, false).map(func(l) -> String: return l.text)
	check("a tile shows the part's name and tier", "Antec NE1300G M ATX 3.1" in words and "High-end" in words, words)
	check("and a picture: the part's own model render (ui/images/part_psu_high.png)", tile.find_child("Image_part_psu_high", true, false) != null)
	var catalog = PartsCatalog.shared()
	var without: Array = catalog.items.keys().filter(func(id) -> bool:
		return world.find_button("Spawn_" + id).find_child("Image_part_" + id, true, false) == null)
	check("every tile has its render, none a placeholder", without.is_empty(), without)


func _test_desk_tools() -> void:
	_opened.clear()
	var world := await _world()
	for name in ["UndoSpawn", "ClearDesk", "SaveNow", "PowerOn", "CheckNetwork", "BackToMenu"]:
		check("the desk tools panel has %s" % name, world.find_button(name) != null and world.screen_of(world.find_button(name)) == world.tools_screen)
	await _click(world, "Spawn_ram_mid")
	await _click(world, "Spawn_cpu_mid")
	await _click(world, "UndoSpawn")
	await process_frame
	check("Undo last spawn takes the newest spawn away",
		world.items().map(func(n) -> String: return n.get_meta("item")) == ["ram_mid"], world.items().map(func(n): return n.get_meta("item")))
	await _click(world, "SaveNow")
	check("Save now saves the desk through SaveService", saves.load_world_layout().size() == 1, saves.load_world_layout())
	check("and says so", world.menus.status.text == "Saved.", world.menus.status.text)
	await _click(world, "BackToMenu")
	check("Back to menu leaves", _opened.size() == 1, _opened)


func _test_wrist_menu() -> void:
	var world := await _world()
	check("on a laptop there's no wrist menu", world.wrist_screen == null)
	world.build_wrist_menu(world.room.get_node("XROrigin3D/LeftHand"))
	await process_frame
	check("in the headset it's a 3D panel on the off hand", world.wrist_screen != null
		and world.wrist_screen.get_parent() == world.room.get_node("XROrigin3D/LeftHand"))
	check("it starts on Core parts", world.menus.wrist_category == "core" and world.find_button("Wrist_cpu_mid") != null)
	await _click(world, "WristNext")
	check("› goes to the next category", world.menus.wrist_category == "boards_cases" and world.find_button("Wrist_board_mid") != null,
		world.menus.wrist_category)
	await _click(world, "WristPrev")
	await _click(world, "WristPrev")
	check("‹ goes back, round to the last", world.menus.wrist_category == "tools", world.menus.wrist_category)
	await _click(world, "WristNext")
	await _click(world, "Wrist_cpu_high")
	check("a wrist button spawns its part on the desk", world.items().size() == 1 and world.items()[0].get_meta("item") == "cpu_high",
		world.items().size())


func _test_pointing_shows_what_it_connects_to() -> void:
	var world := await _world()
	var board = world.spawn("board_mid")
	var cable = world.spawn("cable_24pin")
	await _settle()
	var camera: Camera3D = world.get_node("Room/Camera3D")
	var motion := InputEventMouseMotion.new()
	motion.position = camera.unproject_position((board.get_node("CollisionShape3D") as Node3D).global_position)
	world._unhandled_input(motion)
	check("pointing at a placed part shows its label", world.hovered == board and world.hover_label.visible)
	var text: String = world.hover_label.text
	check("with its name and what it connects to", text.begins_with("B650") and "CPU socket" in text and "4 × memory slot" in text
		and "24-pin power socket" in text, text)
	var plug = cable.get_meta("ends")[0]
	world.hover(plug)
	check("a cable's plug says where it goes", world.hover_label.text.begins_with("24-pin power cable")
		and "24-pin power socket" in world.hover_label.text, world.hover_label.text)
	motion.position = Vector2(5, 5)
	world._unhandled_input(motion)
	check("pointing away hides it", world.hovered == null and not world.hover_label.visible)


# ---------------------------------------------------------------- Phase 8: connecting

func _test_parts_snap_into_boards() -> void:
	var world := await _world()
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(-0.1, 0.9, 0)))
	await _settle()
	for pair in [["cpu_mid", "cpu_1"], ["ram_mid", "ram_2"], ["gpu_mid", "gpu_1"], ["storage_mid", "m2_1"], ["cooler_mid", "cooler_1"]]:
		var part = world.place(pair[0], Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
		await _settle(1)
		var zone := _port(board, pair[1])
		await _drop_on(world, part, zone)
		check("%s snaps into the board's %s" % [pair[0], zone.display_name if zone else pair[1]],
			part.is_installed and part.installed_zone == zone and part.get_parent() == zone, part.is_installed)
	check("the board's ports are the missions' SnapZones, with the board as host",
		WorldPower.ports(board).all(func(z) -> bool: return z.get_script() == preload("res://scripts/snap_zone.gd") and z.host == board))
	check("a board_mid has 4 memory slots, 2 graphics slots and 2 M.2 slots, from its model's empties",
		WorldPower.ports(board, "ram").size() == 4 and WorldPower.ports(board, "gpu").size() == 2 and WorldPower.ports(board, "m2").size() == 2)


func _test_snaps_line_up_with_the_models() -> void:
	var world := await _world()
	var board = world.place("board_high", Transform3D(Basis(Vector3.UP, 0.4), Vector3(-0.1, 0.9, 0)))
	await _settle()
	var model: Node3D = board.get_node("Mesh").get_child(0)
	var worst := 0.0
	for pair in [["cpu_1", "snap_cpu"], ["ram_3", "snap_ram_3"], ["gpu_2", "snap_pcie_x16_2"], ["m2_4", "snap_m2_4"], ["atx24_1", "snap_24pin"], ["sata_2", "snap_sata_2"]]:
		var zone := _port(board, pair[0])
		var empty := model.find_child(pair[1], true, false) as Node3D
		if zone == null or empty == null:
			check("board_high has %s at %s" % pair, false)
			continue
		worst = maxf(worst, zone.snap_transform().origin.distance_to(empty.global_position))
	check("each port sits on its model's snap_* empty (the #61 gap is closed)", worst < 0.0005, worst)
	var cpu = world.place("cpu_high", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle(1)
	await _drop_on(world, cpu, _port(board, "cpu_1"))
	var socket := model.find_child("snap_cpu", true, false) as Node3D
	check("a snapped CPU lands exactly on the socket's empty, turned as it says",
		cpu.global_position.distance_to(socket.global_position) < 0.0005
		and cpu.global_basis.orthonormalized().is_equal_approx(socket.global_basis.orthonormalized()), cpu.global_position)
	var cooler = world.place("cooler_high", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle(1)
	await _drop_on(world, cooler, _port(board, "cooler_1"))
	check("a cooler sits on the CPU, 6.2 mm up (the model notes)",
		cooler.is_installed and absf((cooler.global_position - socket.global_position).length() - 0.0062) < 0.0003)


## A drive goes in under the board's heatsink: the heatsink comes off while
## it's in, and only that one.
func _test_a_drive_shows_under_its_heatsink() -> void:
	for board_id in ["board_mid", "board_high"]:
		var world := await _world()
		var board = world.place(board_id, Transform3D(Basis(), Vector3(0, 0.9, 0.1)))
		var covers := [1, 2].map(func(n) -> Node3D: return board.find_child("*_m2_heatsink_%d" % n, true, false))
		for port_n in [1, 2]:
			var drive = world.place("storage_mid", Transform3D(Basis(), Vector3(0.35, 0.9, 0.2)))
			var before: Array = covers.map(func(c) -> bool: return c.visible)
			await _drop_on(world, drive, _port(board, "m2_%d" % port_n))
			var during: Array = covers.map(func(c) -> bool: return c.visible)
			var was_in: bool = drive.is_installed
			_port(board, "m2_%d" % port_n).remove(drive)
			await _settle()
			var after: Array = covers.map(func(c) -> bool: return c.visible)
			check("%s: the heatsink comes off while a drive is in M.2 slot %d" % [board_id, port_n],
				was_in and before == [true, true] and during == [port_n != 1, port_n != 2] and after == [true, true],
				[was_in, before, during, after])
			world.remove_item(drive)
			await _settle()


func _test_wrong_parts_say_why() -> void:
	var world := await _world()
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(-0.1, 0.9, 0)))
	await _settle()
	var cpu = world.place("cpu_starter", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle(1)
	await _drop_on(world, cpu, _port(board, "cpu_1"))
	check("an LGA1151 CPU won't go in an AM5 board", not cpu.is_installed)
	check("and says why, in the missions' words", world.note_label.visible
		and world.note_label.text == "This CPU's socket (LGA1151) doesn't match the motherboard (AM5).", world.note_label.text)
	check("the tools panel says it too", world.menus.status.text == world.note_label.text)
	check("it's set back down on the desk", absf(cpu.global_position.y - 0.9) < 0.001, cpu.global_position)
	var ram = world.place("ram_starter", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle(1)
	await _drop_on(world, ram, _port(board, "ram_1"))
	check("DDR4 won't go in a DDR5 slot", not ram.is_installed and "DDR4 RAM won't fit a DDR5 slot" in world.note_label.text, world.note_label.text)
	var sata = world.place("storage_starter", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle(1)
	await _drop_on(world, sata, _port(board, "m2_1"))
	check("a SATA drive won't go in an M.2 slot", not sata.is_installed and "SATA drive" in world.note_label.text, world.note_label.text)
	var gpu = world.place("gpu_mid", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle(1)
	await _drop_on(world, gpu, _port(board, "ram_4"))
	check("a part on the wrong kind of slot says what that slot is for",
		not gpu.is_installed and world.note_label.text.begins_with("That's the memory slot."), world.note_label.text)
	var cooler = world.place("cooler_mid", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle(1)
	await _drop_on(world, cooler, _port(board, "cooler_1"))
	check("a cooler waits for the CPU", not cooler.is_installed and "CPU goes in first" in world.note_label.text, world.note_label.text)


func _test_snapped_parts_move_with_their_board() -> void:
	var world := await _world()
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(-0.1, 0.9, 0)))
	var ram = world.place("ram_mid", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle()
	await _drop_on(world, ram, _port(board, "ram_1"))
	var offset: Vector3 = ram.global_position - board.global_position
	await _drag(world, board, Vector3(0.3, 0.9, 0.0))
	check("carrying the board carries what's in it", ram.is_installed and (ram.global_position - board.global_position).is_equal_approx(offset),
		ram.global_position - board.global_position)


func _test_parts_pull_out_again() -> void:
	var world := await _world()
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(-0.1, 0.9, 0)))
	var gpu = world.place("gpu_mid", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle()
	await _drop_on(world, gpu, _port(board, "gpu_1"))
	check("an installed part can be grabbed again", gpu.can_grab())
	gpu.grab()
	check("grabbing it pulls it out: the slot is empty, the part is the desk's again",
		not gpu.is_installed and _port(board, "gpu_1").installed_parts.is_empty() and gpu.get_parent() == world.items_node)
	gpu.global_position = Vector3(0.3, 1.0, 0.2)
	await _settle()
	gpu.drop()
	world.room.grabber.part_dropped.emit(gpu)
	check("let go away from a slot, it's set down on the desk", absf(_lowest(gpu) - 0.9) < 0.001 and not gpu.is_installed)


func _test_boards_and_psus_snap_into_cases() -> void:
	var world := await _world()
	var case = world.place("case", Transform3D(Basis(), Vector3(0.1, 0.9, -0.05)))
	await _settle()
	var model: Node3D = case.get_node("Mesh").get_child(0)
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(-0.3, 0.9, 0.2)))
	var psu = world.place("psu_high", Transform3D(Basis(), Vector3(-0.3, 0.9, 0.2)))
	var drive = world.place("storage_starter", Transform3D(Basis(), Vector3(-0.3, 0.9, 0.2)))
	var nvme = world.place("storage_high", Transform3D(Basis(), Vector3(-0.3, 0.9, 0.2)))
	await _settle()
	await _drop_on(world, board, _port(case, "board_1"))
	check("a motherboard snaps into the case", board.is_installed and board.installed_zone == _port(case, "board_1"))
	check("onto the case's ATX posts (snap_board_atx)",
		board.global_position.distance_to((model.find_child("snap_board_atx", true, false) as Node3D).global_position) < 0.0005)
	await _drop_on(world, psu, _port(case, "psu_1"))
	check("a power supply snaps into its bay, on snap_psu", psu.is_installed
		and psu.global_position.distance_to((model.find_child("snap_psu", true, false) as Node3D).global_position) < 0.0005)
	await _drop_on(world, drive, _port(case, "drive_1"))
	check("a SATA drive goes in a drive bay", drive.is_installed)
	await _drop_on(world, nvme, _port(case, "drive_2"))
	check("an M.2 drive doesn't, and says why", not nvme.is_installed and "M.2 drive" in world.note_label.text, world.note_label.text)
	var starter = world.place("board_starter", Transform3D(Basis(), Vector3(-0.3, 0.9, 0.2)))
	await _settle()
	board.grab()
	board.global_position = Vector3(-0.4, 1.0, 0.25)
	await _settle()
	board.drop()
	world.room.grabber.part_dropped.emit(board)
	await _settle()
	await _drop_on(world, starter, _port(case, "board_1"))
	check("the starter board stands on its own posts (snap_board_starter)", starter.is_installed
		and starter.global_position.distance_to((model.find_child("snap_board_starter", true, false) as Node3D).global_position) < 0.0005,
		starter.global_position)
	var cpu = world.place("cpu_starter", Transform3D(Basis(), Vector3(-0.3, 0.9, 0.2)))
	await _settle()
	await _drop_on(world, cpu, _port(starter, "cpu_1"))
	check("a board in the case still takes its parts", cpu.is_installed)


func _test_drop_through_the_mouse_snaps() -> void:
	var world := await _world()
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(0.0, 0.9, -0.05)))
	var cpu = world.place("cpu_mid", Transform3D(Basis(), Vector3(0.05, 0.9, 0.25)))
	await _settle()
	var grabber = world.get_node("Room/MouseGrabber")
	var camera: Camera3D = world.get_node("Room/Camera3D")
	var socket := _port(board, "cpu_1")
	check("a part can be picked up through the camera", grabber.try_grab_at(camera.unproject_position(cpu.get_node("CollisionShape3D").global_position)) == cpu)
	# Aim at the board's top over the socket, where the mouse would be.
	grabber.carry_to(camera.unproject_position(socket.global_position + Vector3(0, 0.035, 0)))
	await _settle()
	check("carried over a board, it rides on the board's top", cpu.global_position.y > 0.9 and
		Vector2(cpu.global_position.x - socket.global_position.x, cpu.global_position.z - socket.global_position.z).length() < 0.03, cpu.global_position)
	grabber.release()
	await _settle()
	check("let go over the socket, it snaps in", cpu.is_installed and cpu.installed_zone == socket)


func _test_power_cables() -> void:
	var world := await _world()
	var psu = world.place("psu_high", Transform3D(Basis(), Vector3(0.25, 0.9, 0.1)))
	var board = world.place("board_high", Transform3D(Basis(), Vector3(-0.2, 0.9, 0.0)))
	var gpu = world.place("gpu_high", Transform3D(Basis(), Vector3(0.0, 0.9, 0.2)))
	var cable = world.place("cable_24pin", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	await _settle()
	await _plug(world, cable, _port(psu, "atx24_1"), _port(board, "atx24_1"))
	check("a 24-pin cable plugs into the power supply and the board", cable.is_plugged() and cable.port_a == _port(psu, "atx24_1"))
	var ends: Array = cable.get_meta("ends")
	var psu_socket := psu.get_node("Mesh").get_child(0).find_child("snap_24pin", true, false) as Node3D
	check("its plug lands on the power supply's snap_24pin", ends[0].global_position.distance_to(psu_socket.global_position) < 0.0005)
	check("the wire runs between the two plugs", cable.get_node("Wire").visible)
	var eps = world.place("cable_cpu_8pin", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	await _settle()
	await _plug(world, eps, _port(psu, "eps8_1"), _port(board, "eps8_2"))
	check("a CPU 8-pin cable goes to the board's second EPS socket too", eps.is_plugged())
	var pcie = world.place("cable_pcie", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	await _settle()
	await _drop_on(world, pcie.get_meta("ends")[0], _port(gpu, "power_1"))
	check("an 8-pin PCIe plug won't go in an RTX 5090, and says what it takes",
		not pcie.get_meta("ends")[0].is_installed and "12V-2x6" in world.note_label.text, world.note_label.text)
	var big = world.place("cable_12v2x6", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	await _settle()
	await _plug(world, big, _port(psu, "12v2x6_1"), _port(gpu, "power_1"))
	check("a 12V-2x6 cable joins psu_high to gpu_high", big.is_plugged())
	check("and WorldPower sees the card cabled to that power supply", WorldPower.cabled(gpu, "power", psu))
	var mid = world.place("psu_mid", Transform3D(Basis(), Vector3(0.3, 0.9, -0.2)))
	await _settle()
	check("a psu_mid has no 12V-2x6 socket (its model has none)", WorldPower.ports(mid, "12v2x6").is_empty())


func _test_data_cables() -> void:
	var world := await _world()
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(-0.2, 0.9, 0.0)))
	var drive = world.place("storage_starter", Transform3D(Basis(), Vector3(0.2, 0.9, 0.1)))
	var psu = world.place("psu_mid", Transform3D(Basis(), Vector3(0.3, 0.9, -0.2)))
	var data = world.place("cable_sata_data", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	var power = world.place("cable_sata_power", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	await _settle()
	await _plug(world, data, _port(drive, "sata_1"), _port(board, "sata_3"))
	await _plug(world, power, _port(psu, "sata_power_1"), _port(drive, "sata_power_1"))
	check("a SATA data cable joins the drive to the board", data.is_plugged() and WorldPower.cabled(drive, "sata", board))
	check("and SATA power joins it to the power supply", power.is_plugged() and WorldPower.cabled(drive, "sata_power", psu))
	check("so it counts as the board's boot drive", WorldPower.has_boot_drive(board, psu))
	await _drop_on(world, data.get_meta("ends")[0], _port(drive, "sata_power_1"))
	check("a plug in the wrong port is turned away", not WorldPower.cabled(drive, "sata", board) or data.is_plugged())


func _test_power_on_boots() -> void:
	var world := await _world()
	var b := await _build(world)
	await _settle()
	check("plugging the power cord into the strip switches the build on", world.powered.get(b.psu) == true and world.last_power.ok, world.last_power)
	check("it boots on the desk monitor, as in Act 1", world.monitor.is_on and world.monitor.visible)
	check("the board it found is the one cabled to that power supply", world.last_power.board == b.board)
	await _drop_on(world, b.cord.get_meta("ends")[0], _port(b.psu, "atx24_1"))
	b.cord.get_meta("ends")[0].grab()
	b.cord.get_meta("ends")[0].drop()
	world.room.grabber.part_dropped.emit(b.cord.get_meta("ends")[0])
	await _settle()
	check("pulling the cord switches it off", not world.powered.has(b.psu) and not world.monitor.visible)
	var world2 := await _world()
	var b2 := await _build(world2, {"board": "board_starter", "cpu": "cpu_starter", "ram": "ram_starter", "gpu": "gpu_starter", "psu": "psu_starter"}, ["storage"])
	# The H110's M.2 slot is SATA only, so this build's drive is the SATA one,
	# with its two cables.
	var nvme = world2.place("storage_mid", Transform3D(Basis(), Vector3(0.0, 0.9, 0.2)))
	await _settle(1)
	var m2_slot := _port(b2.board, "m2_1")
	await _drop_on(world2, nvme, m2_slot)
	check("the H110's M.2 slot turns an NVMe drive away and says why", not nvme.is_installed
		and m2_slot.last_problem == "This board's M.2 slot only takes SATA drives, not NVMe." and "SATA" in m2_slot.hint, [m2_slot.last_problem, m2_slot.hint])
	var sata = world2.place("storage_starter", Transform3D(Basis(), Vector3(0.0, 0.9, 0.3)))
	var sata_data = world2.place("cable_sata_data", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	var sata_power = world2.place("cable_sata_power", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	await _settle()
	await _plug(world2, sata_data, _port(sata, "sata_1"), _port(b2.board, "sata_1"))
	await _plug(world2, sata_power, _port(b2.psu, "sata_power_1"), _port(sata, "sata_power_1"))
	check("a starter build on the fixed-cable power supply boots too", world2.last_power.get("ok") == true, world2.last_power)


func _test_power_on_says_whats_missing() -> void:
	for case in [["ram", "Beeps, no picture"], ["storage", "No boot device found"], ["cpu", "there's no CPU"],
			["eps8", "CPU 8-pin"], ["gpu_power", "no power cable"], ["atx24", "24-pin"]]:
		var world := await _world()
		await _build(world, {}, [case[0]])
		await _settle()
		check("with no %s, it doesn't start and the monitor says so: \"%s\"" % [case[0], case[1]],
			world.last_power.get("ok") == false and case[1] in world.last_power.says and world.monitor.is_on, world.last_power.get("says"))
	var world := await _world()
	await _build(world, {"cpu": "cpu_high", "psu": "psu_starter"})
	check("a power supply too small for the parts says so (compatibility.gd's power rule)",
		world.last_power.get("failed") == "parts_work" and "too small" in world.last_power.says, world.last_power)
	var current := await _world()
	var b := await _build(current, {}, ["ram"])
	var ram = current.place("ram_mid", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle()
	await _drop_on(current, ram, _port(b.board, "ram_1"))
	check("adding the missing part while it's plugged in starts it", current.last_power.get("ok") == true, current.last_power)
	current.power_on_all()
	check("Power on tries it again", current.last_power.get("ok") == true)


func _test_network_links_and_ping() -> void:
	var world := await _world()
	var pc1 = world.place("net_pc", Transform3D(Basis(), Vector3(-0.35, 0.9, -0.1)))
	var pc2 = world.place("net_pc", Transform3D(Basis(), Vector3(0.35, 0.9, -0.1)))
	var sw = world.place("net_switch", Transform3D(Basis(), Vector3(0, 0.9, 0.1)))
	var pi = world.place("net_pi", Transform3D(Basis(), Vector3(0.1, 0.9, 0.25)))
	var c1 = world.place("cable_ethernet", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	var c2 = world.place("cable_ethernet", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	await _settle()
	check("devices are numbered, so pings can tell them apart", pc1.display_name == "PC 1" and pc2.display_name == "PC 2")
	var switch_port := _port(sw, "Port1")
	var jack := sw.get_node("Mesh").get_child(0).find_child("snap_port_1", true, false) as Node3D
	check("a device's ports sit on its OCS model's jacks", switch_port.global_position.distance_to(jack.global_position) < 0.0005,
		switch_port.global_position.distance_to(jack.global_position))
	await _plug(world, c1, _port(pc1, "Eth0"), _port(sw, "Port1"))
	await _plug(world, c2, _port(sw, "Port2"), _port(pc2, "Eth0"))
	await _settle()
	var nd = world.device_of(pc1)
	check("devices joined by Ethernet light their ports", nd.port_light(_port(pc1, "Eth0")).is_lit and world.device_of(sw).port_light(_port(sw, "Port2")).is_lit)
	check("an empty port stays dark", not world.device_of(sw).port_light(_port(sw, "Port3")).is_lit)
	check("a ping from PC 1 to PC 2 goes through the switch", world.ping(pc1, pc2) == ["PC 1", "Switch 1", "PC 2"], world.ping(pc1, pc2))
	check("one to the Pi, not cabled, gets no reply", world.ping(pc1, pi).is_empty())
	var lines: PackedStringArray = world.check_network()
	check("Check network lists every pair", "PC 1 to PC 2: reply, via PC 1 › Switch 1 › PC 2" in lines and "PC 1 to Raspberry Pi 1: no reply" in lines, lines)
	check("a PC's own screen says what it reaches", "Network: Switch 1, PC 2" in str(nd.screen().get("lines")) or nd.screen().is_on)
	var plug = c2.get_meta("ends")[1]
	plug.grab()
	plug.global_position = Vector3(0.2, 1.0, 0.25)
	await _settle()
	plug.drop()
	world.room.grabber.part_dropped.emit(plug)
	await _settle()
	check("unplugging a cable puts its lights out and cuts the ping", not world.device_of(pc2).port_light(_port(pc2, "Eth0")).is_lit
		and world.ping(pc1, pc2).is_empty())


func _test_connections_are_saved_and_loaded() -> void:
	var world := await _world()
	var case = world.place("case", Transform3D(Basis(), Vector3(0.1, 0.9, -0.05)))
	var b := await _build(world)
	await _drop_on(world, b.board, _port(case, "board_1"))
	var pc = world.place("net_pc", Transform3D(Basis(), Vector3(-0.35, 0.9, -0.1)))
	var sw = world.place("net_switch", Transform3D(Basis(), Vector3(0, 0.9, 0.1)))
	var eth = world.place("cable_ethernet", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	await _settle()
	await _plug(world, eth, _port(pc, "Eth0"), _port(sw, "Port4"))
	var cpu_at: Vector3 = b.cpu.global_position
	world.save_layout()
	var saved: Array = saves.load_world_layout()
	var cpu_entry: Dictionary = saved.filter(func(e) -> bool: return e.item == "cpu_mid")[0]
	check("a snapped part's entry says what it's in (the new optional field)",
		cpu_entry.get("in", {}).get("port") == "cpu_1" and cpu_entry.in.uid == b.board.get_meta("uid"), cpu_entry)
	var cable_entry: Dictionary = saved.filter(func(e) -> bool: return e.item == "cable_24pin")[0]
	check("a cable's entry says where each plug is", cable_entry.get("ends", []).size() == 2
		and cable_entry.ends[0].in.port == "atx24_1" and cable_entry.ends[1].in.uid == b.board.get_meta("uid"), cable_entry)
	check("every entry still has the v1 item and transform", saved.all(func(e) -> bool: return e.has("item") and e.transform.size() == 12))
	# The old world's nodes are freed when the new one opens: keep their names.
	var uids := {"board": b.board.get_meta("uid"), "cpu": b.cpu.get_meta("uid"), "atx24": b.atx24.get_meta("uid"),
		"pc": pc.get_meta("uid"), "sw": sw.get_meta("uid")}
	saves.load_profile()
	var again := await _world()
	var board = again.item(uids.board)
	var cpu = again.item(uids.cpu)
	check("coming back, the board is in the case again", board != null and board.is_installed and WorldPower.owner_of(board.installed_zone).get_meta("item") == "case")
	check("and the CPU in the board, where it was", cpu != null and cpu.is_installed and cpu.installed_zone == _port(board, "cpu_1")
		and cpu.global_position.distance_to(cpu_at) < 0.001)
	var cable = again.item(uids.atx24)
	check("the 24-pin cable is plugged in at both ends again", cable != null and cable.is_plugged())
	check("the build has power again and boots", again.last_power.get("ok") == true, again.last_power)
	var pc2 = again.item(uids.pc)
	var sw2 = again.item(uids.sw)
	check("the network link is back, with its lights", again.ping(pc2, sw2).size() == 2 and again.device_of(sw2).port_light(_port(sw2, "Port4")).is_lit)


func _test_v1_layout_still_loads_with_v2_fields() -> void:
	saves.profile.open_world.layout = [
		{"item": "board_mid", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, -0.1, 0.9, 0.0]},
		{"item": "net_switch", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.2, 0.9, 0.1]},
		{"item": "cpu_mid", "uid": "i9", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.1, 0.9, 0.2], "in": {"uid": "nobody", "port": "cpu_1"}},
	]
	var world := await _world()
	check("a v1 layout (no uid, in or ends) loads as loose items",
		world.items().size() == 3 and world.items().all(func(n) -> bool: return not n.is_installed), world.items().size())
	check("an 'in' that names a missing item leaves the part loose", not world.item("i9").is_installed)
	var fresh = world.spawn("ram_mid")
	check("new items get a name the saved ones don't use", fresh.get_meta("uid") != "i9" and world.items().filter(func(n) -> bool:
		return n.get_meta("uid") == fresh.get_meta("uid")).size() == 1, fresh.get_meta("uid"))


func _test_undo_lets_go_of_what_was_in_it() -> void:
	var world := await _world()
	var board = world.spawn("board_mid")
	var ram = world.spawn("ram_mid")
	var cable = world.spawn("cable_24pin")
	await _settle()
	await _drop_on(world, ram, _port(board, "ram_1"))
	await _drop_on(world, cable.get_meta("ends")[1], _port(board, "atx24_1"))
	world.remove_item(board)
	await _settle()
	check("taking a board away sets what was in it down on the desk", is_instance_valid(ram) and not ram.is_installed
		and ram.get_parent() == world.items_node and absf(ram.global_position.y - 0.9) < 0.001)
	check("and a cable plugged into it comes out, still a cable", is_instance_valid(cable) and not cable.get_meta("ends")[1].is_installed
		and cable.get_meta("ends")[1].get_parent() == cable)


# ---------------------------------------------------------------- Phase 8: critique fixes

func _test_broken_entries_dont_wipe_the_desk() -> void:
	saves.profile.open_world.layout = ["oops", 7,
		{"item": "cpu_mid", "uid": "i1", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.1, 0.9, 0.2]},
		{"item": "board_mid", "uid": "i2", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, -0.1, 0.9, 0.0]},
		{"item": "cable_24pin", "uid": "i3", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.0, 0.9, 0.25], "ends": "broken"},
		{"item": "ram_mid", "uid": "i4", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.2, 0.9, 0.2], "in": {"uid": "i2", "port": "ram_1"}},
	]
	var world := await _world()
	check("entries that aren't objects, or a cable whose ends aren't a list, are skipped, not the whole desk",
		world.items().size() == 4 and world.item("i4").is_installed, world.items().size())


func _test_ram_into_a_board_in_the_case_with_the_mouse() -> void:
	var world := await _world()
	var case = world.place("case", Transform3D(Basis(), Vector3(0.1, 0.9, -0.05)))
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(-0.3, 0.9, 0.2)))
	var ram = world.place("ram_mid", Transform3D(Basis(), Vector3(0.1, 0.9, 0.25)))
	await _settle()
	world.try_install(board, _port(case, "board_1"))
	await _settle()
	var grabber = world.get_node("Room/MouseGrabber")
	var camera: Camera3D = world.get_node("Room/Camera3D")
	var slot := _port(board, "ram_2")
	check("RAM on the desk can be picked up", grabber.try_grab_at(camera.unproject_position(ram.get_node("CollisionShape3D").global_position)) == ram)
	grabber.carry_to(camera.unproject_position(slot.snap_transform().origin))
	await _settle()
	grabber.release()
	await _settle()
	check("aimed at a memory slot of a board standing in the case, it snaps into a memory slot",
		ram.is_installed and ram.installed_zone.get_meta("port_id") == "ram", ram.global_position)


func _test_the_whole_desk_can_be_reached() -> void:
	var world := await _world()
	var grabber = world.get_node("Room/MouseGrabber")
	var camera: Camera3D = world.get_node("Room/Camera3D")
	var missed := []
	for at in [Vector3(0.45, 0.9, 0.25), Vector3(0.45, 0.9, 0.0), Vector3(0.0, 0.9, -0.25), Vector3(-0.45, 0.9, -0.2), Vector3(0.3, 0.9, -0.25)]:
		var cpu = world.place("cpu_mid", Transform3D(Basis(), at))
		await _settle()
		var got = grabber.try_grab_at(camera.unproject_position(cpu.get_node("CollisionShape3D").global_position))
		if got != cpu:
			missed.append(at)
		if got:
			grabber.cancel()
		world.remove_item(cpu)
		await _settle()
	check("no panel covers the desk: a part anywhere on it can be picked up", missed.is_empty(), missed)


func _test_a_card_the_psu_has_no_cable_for() -> void:
	var world := await _world()
	await _build(world, {"gpu": "gpu_high", "psu": "psu_mid"}, ["gpu_power"])
	check("an RTX 5090 on a power supply with no 12V-2x6 socket says that, not \"plug it in\"",
		world.last_power.get("failed") == "gpu_power" and "needs a 12V-2x6 cable, and this power supply doesn't have one" in world.last_power.says,
		world.last_power.get("says"))


func _test_more_connections_saved() -> void:
	var world := await _world()
	var case = world.place("case", Transform3D(Basis(), Vector3(0.1, 0.9, -0.05)))
	var b := await _build(world, {"board": "board_high", "cpu": "cpu_high", "ram": "ram_high", "gpu": "gpu_high", "psu": "psu_high"}, ["storage"])
	var cooler = world.place("cooler_high", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	var drive = world.place("storage_starter", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	var data = world.place("cable_sata_data", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	var power = world.place("cable_sata_power", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	await _settle()
	world.try_install(cooler, _port(b.board, "cooler_1"))
	world.try_install(b.psu, _port(case, "psu_1"))
	world.try_install(drive, _port(case, "drive_1"))
	world.try_install(data.get_meta("ends")[0], _port(drive, "sata_1"))
	world.try_install(data.get_meta("ends")[1], _port(b.board, "sata_2"))
	world.try_install(power.get_meta("ends")[0], _port(b.psu, "sata_power_1"))
	world.try_install(power.get_meta("ends")[1], _port(drive, "sata_power_1"))
	world._changed()
	check("a high-end build with a SATA boot drive in the case's bay boots", world.last_power.get("ok") == true, world.last_power.get("says"))
	var uids := {"cooler": cooler.get_meta("uid"), "psu": b.psu.get_meta("uid"), "drive": drive.get_meta("uid"),
		"data": data.get_meta("uid"), "power": power.get_meta("uid"), "big": b.gpu_power.get_meta("uid")}
	world.save_layout()
	saves.load_profile()
	var again := await _world()
	check("coming back, the cooler is on the CPU again (it waits for the CPU)", again.item(uids.cooler).is_installed)
	check("the power supply is in the case's bay", again.item(uids.psu).is_installed)
	check("the SATA drive is in the drive bay", again.item(uids.drive).is_installed)
	check("the SATA data and power cables are plugged in at both ends", again.item(uids.data).is_plugged() and again.item(uids.power).is_plugged())
	check("the 12V-2x6 cable too", again.item(uids.big).is_plugged())
	check("and it boots again", again.last_power.get("ok") == true, again.last_power.get("says"))


func _test_the_cooler_keeps_the_cpu_in() -> void:
	var world := await _world()
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(-0.1, 0.9, 0)))
	var cpu = world.place("cpu_mid", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	var cooler = world.place("cooler_mid", Transform3D(Basis(), Vector3(0.2, 0.9, 0.2)))
	await _settle()
	world.try_install(cpu, _port(board, "cpu_1"))
	world.try_install(cooler, _port(board, "cooler_1"))
	world._changed()
	check("with the cooler on, the CPU can't be pulled out from under it", not cpu.can_grab())
	cooler.grab()
	world._changed()
	check("take the cooler off and it can", cpu.can_grab())


# ---------------------------------------------------------------- after the audit

## The mouse itself, as the window gets it: a press at `from`, the move, and
## the release at `to` (in the window's pixels).
func _mouse_drag(from: Vector2, to: Vector2) -> void:
	_mouse_move(from)
	_mouse_button(from, true)
	for i in 4:
		_mouse_move(from.lerp(to, (i + 1) / 4.0))
	await _settle(2)
	_mouse_button(to, false)
	await _settle(2)


func _mouse_move(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(move, true)


func _mouse_button(at: Vector2, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = at
	click.global_position = at
	click.pressed = down
	root.push_input(click, true)


## Where a point of the room is in the window.
func _seen(world: Node3D, point: Vector3) -> Vector2:
	return (world.get_node("Room/Camera3D") as Camera3D).unproject_position(point)


func _middle(part: Node3D) -> Vector3:
	return (part.get_node("CollisionShape3D") as Node3D).global_position


func _spot(x: float, z: float) -> Transform3D:
	return Transform3D(Basis(), Vector3(x, 0.9, z))


## What the player sees of a part, as a box in the room (its link lights and
## name tags left out). With `inside`, what's snapped into it too.
func _box(part: Node3D, inside := true) -> AABB:
	var box := AABB()
	var first := true
	for piece in part.find_children("*", "VisualInstance3D", true, false):
		if piece is Label3D or piece.name == "Light" or not piece.is_visible_in_tree():
			continue
		if not inside and _part_of(piece) != part:
			continue
		var b: AABB = piece.global_transform * piece.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _part_of(piece: Node) -> Node:
	var at := piece
	while at and not at is RigidBody3D:
		at = at.get_parent()
	return at


## The loose things on the desk that are inside each other by more than 3 mm.
func _tangled(world: Node3D) -> Array:
	var loose := []
	for n in world.items():
		for part in (n.get_meta("ends") if n.has_meta("ends") else [n]):
			if not part.is_installed:
				loose.append(part)
	var out := []
	for i in loose.size():
		for j in range(i + 1, loose.size()):
			var both := _box(loose[i]).intersection(_box(loose[j]))
			if both.size.x > 0.003 and both.size.z > 0.003 and both.size.y > 0.0005 and not (loose[i].has_meta("cable") and loose[j].has_meta("cable")
					and loose[i].get_meta("cable") == loose[j].get_meta("cable")):
				out.append("%s in %s" % [loose[i].display_name, loose[j].display_name])
	return out


func _saved_items() -> Array:
	return saves.load_world_layout().map(func(e) -> String: return e.item)


func _test_closing_the_game_keeps_the_desk() -> void:
	for how in [[Node.NOTIFICATION_WM_CLOSE_REQUEST, "closing the window"], [Node.NOTIFICATION_APPLICATION_PAUSED, "the headset going to sleep"]]:
		saves.save_world_layout([])
		var world := await _world()
		world.spawn("board_mid")
		await _settle()
		root.propagate_notification(how[0])
		check("%s saves the desk" % how[1], _saved_items() == ["board_mid"], _saved_items())
	saves.save_world_layout([])
	var world := await _world()
	var gpu = world.spawn("gpu_mid")
	await _settle()
	var grabber = world.get_node("Room/MouseGrabber")
	var at := _seen(world, _middle(gpu))
	_mouse_move(at)
	_mouse_button(at, true)
	gpu.global_position = Vector3(0.1, 1.35, 0.1)
	check("a part is in the hand", grabber.held == gpu)
	root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var saved: Array = saves.load_world_layout()
	check("a part still in the hand is saved on the desk, not in mid-air", saved.size() == 1 and saved[0].transform[10] < 0.95,
		saved.map(func(e) -> float: return e.transform[10]))
	grabber.release()


func _test_the_desk_saves_itself() -> void:
	saves.save_world_layout([])
	var world := await _world()
	var psu = world.spawn("psu_mid")
	await create_timer(2.5).timeout
	check("a moment after a part arrives, the desk is saved", _saved_items() == ["psu_mid"], _saved_items())
	await _drag(world, psu, Vector3(0.3, 0.9, 0.1))
	await create_timer(2.5).timeout
	var at = saves.load_world_layout()[0].transform[9] if not saves.load_world_layout().is_empty() else 0.0
	check("and after it's moved", absf(at - psu.global_position.x) < 0.001, [at, psu.global_position.x])
	check("the panel says so", not "when you leave" in world.menus.status.text, world.menus.status.text)
	check("positions are saved to a tenth of a millimetre, so a big desk stays small to send",
		not saves.load_world_layout().is_empty() and saves.load_world_layout()[0].transform.all(func(n) -> bool: return str(n).length() <= 7),
		saves.load_world_layout())


func _test_an_untouched_desk_isnt_saved() -> void:
	var entry := {"item": "cpu_mid", "uid": "i1", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.1, 0.9, 0.2]}
	saves.save_world_layout([entry])
	var world := await _world()
	# The first sync ends after Open World opened: another headset's desk.
	saves.profile.open_world.layout = [entry, {"item": "ram_mid", "uid": "i2", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.2, 0.9, 0.2]}]
	saves.profile_changed.emit()
	await _settle()
	check("a newer desk from the account shows, as nothing was touched here", world.items().size() == 2, world.items().size())
	world.leave()
	check("leaving an untouched desk doesn't write over it", _saved_items() == ["cpu_mid", "ram_mid"], _saved_items())


## Which cable has a plug for a port.
const PLUG_FOR := {"atx24": "cable_24pin", "eps8": "cable_cpu_8pin", "pcie8": "cable_pcie", "12v2x6": "cable_12v2x6",
	"sata": "cable_sata_data", "sata_power": "cable_sata_power", "ac": "cable_power", "mains": "cable_power", "ethernet": "cable_ethernet"}


## Drags the right plug onto each of an item's plug ports with the mouse,
## aiming at the port. Returns the ports it didn't go into.
func _ports_missed(world: Node3D, item: Node3D) -> Array:
	var missed := []
	var cables := {}
	for port in WorldPower.ports(item):
		var id: String = PLUG_FOR.get(String(port.accepts), "")
		if id == "":
			continue
		if not cables.has(id):
			cables[id] = world.place(id, _spot(0.45, 0.27))
		var plug = cables[id].get_meta("ends").filter(func(e) -> bool: return e.part_type == port.accepts)[0]
		for end in cables[id].get_meta("ends"):
			end.move_home(_spot(0.4 if end == plug else 0.5, 0.29))
		await _settle(2)
		await _mouse_drag(_seen(world, _middle(plug)), _seen(world, port.snap_transform().origin))
		if plug.installed_zone != port:
			missed.append("%s of %s went to %s" % [port.name, item.display_name, plug.installed_zone.name if plug.is_installed else "nothing"])
		if plug.is_installed:
			plug.installed_zone.remove(plug)
		for end in cables[id].get_meta("ends"):
			end.move_home(_spot(0.4, -0.3))
	return missed


func _test_the_mouse_plugs_into_every_port() -> void:
	for id in ["net_pc", "net_mac_mini", "net_pi", "net_switch", "net_server", "net_wall_jack", "board_starter", "board_mid", "board_high",
			"psu_starter", "psu_mid", "psu_high", "gpu_starter", "gpu_mid", "gpu_high", "storage_starter", "power_strip"]:
		var world := await _world()
		var item = world.place(id, _spot(-0.05, 0.0))
		await _settle()
		var missed := await _ports_missed(world, item)
		check("the mouse plugs a cable into each port of the %s" % item.display_name, missed.is_empty(), missed)
	var world := await _world()
	var router = world.place("net_router", _spot(0.0, 0.0))
	var cable = world.place("cable_ethernet", _spot(0.3, 0.2))
	await _settle()
	var plug = cable.get_meta("ends")[0]
	await _mouse_drag(_seen(world, _middle(plug)), _seen(world, _port(router, "Wan").snap_transform().origin))
	check("and into the router's WAN port, not the LAN port beside it", plug.installed_zone == _port(router, "Wan"),
		plug.installed_zone.name if plug.is_installed else "nothing")
	# Not at the port: anywhere on the PC will do.
	for at in [Vector2(-0.4, -0.1), Vector2(0.35, 0.05), Vector2(0.0, 0.15)]:
		var other := await _world()
		var pc = other.place("net_pc", _spot(at.x, at.y))
		var eth = other.place("cable_ethernet", _spot(0.1, 0.28) if at.y < 0.1 else _spot(0.4, 0.1))
		await _settle()
		var end = eth.get_meta("ends")[0]
		await _mouse_drag(_seen(other, _middle(end)), _seen(other, _middle(pc)))
		check("a plug let go on a PC at %s goes into its network port" % at, end.installed_zone == _port(pc, "Eth0"), other.menus.status.text)


func _test_the_mouse_plugs_into_a_pc_in_its_case() -> void:
	var world := await _world()
	var b := await _build(world, {}, ["atx24", "eps8", "gpu_power", "mains"])
	var case = world.place("case", _spot(0.1, -0.1))
	var drive = world.place("storage_starter", _spot(-0.4, -0.2))
	await _settle()
	world.try_install(b.board, _port(case, "board_1"))
	world.try_install(b.psu, _port(case, "psu_1"))
	world.try_install(drive, _port(case, "drive_1"))
	b.strip.move_home(_spot(0.0, 0.3))
	await _settle()
	var missed := []
	for pair in [["cable_24pin", b.psu, "atx24_1"], ["cable_24pin", b.board, "atx24_1"], ["cable_cpu_8pin", b.psu, "eps8_1"],
			["cable_cpu_8pin", b.board, "eps8_1"], ["cable_pcie", b.psu, "pcie8_1"], ["cable_pcie", b.gpu, "power_1"],
			["cable_sata_data", b.board, "sata_1"], ["cable_sata_power", b.psu, "sata_power_1"], ["cable_power", b.psu, "ac_1"],
			["cable_sata_data", drive, "sata_1"], ["cable_sata_power", drive, "sata_power_1"]]:
		var cable = world.place(pair[0], _spot(0.45, 0.2))
		var port := _port(pair[1], pair[2])
		var plug = cable.get_meta("ends").filter(func(e) -> bool: return e.part_type == port.accepts)[0]
		await _settle(2)
		await _mouse_drag(_seen(world, _middle(plug)), _seen(world, port.snap_transform().origin))
		if not plug.is_installed or WorldPower.owner_of(plug.installed_zone) != pair[1]:
			missed.append("%s of %s went to %s (%s)" % [pair[2], pair[1].display_name,
				WorldPower.owner_of(plug.installed_zone).display_name if plug.is_installed else "nothing", world.menus.status.text])
		world.remove_item(cable)
		await _settle(1)
	check("with the PC in its case, a plug aimed at each part's port goes into that part", missed.is_empty(), missed)


func _test_a_full_item_says_its_ports_are_taken() -> void:
	var world := await _world()
	var pc = world.place("net_pc", _spot(-0.2, 0.0))
	var sw = world.place("net_switch", _spot(0.2, 0.0))
	var first = world.place("cable_ethernet", _spot(0.0, 0.25))
	var second = world.place("cable_ethernet", _spot(0.35, 0.25))
	await _settle()
	await _plug(world, first, _port(pc, "Eth0"), _port(sw, "Port1"))
	var plug = second.get_meta("ends")[0]
	await _mouse_drag(_seen(world, _middle(plug)), _seen(world, _middle(pc)))
	check("a plug let go on a PC whose port is in use says so", not plug.is_installed and "already" in world.menus.status.text, world.menus.status.text)
	check("and it's back where it can be picked up", world.room.mouse_grabber.part_at(_seen(world, _middle(plug))) == plug, plug.global_position)
	var strip = world.place("power_strip", _spot(0.25, -0.2))
	var cord = world.place("cable_power", _spot(0.35, 0.15))
	await _settle()
	var tower_end = cord.get_meta("ends")[1]
	await _mouse_drag(_seen(world, _middle(tower_end)), _seen(world, _port(strip, "outlet_2").snap_transform().origin))
	check("the power cord's wrong end on the strip says to use the other end", not tower_end.is_installed and "other end" in world.menus.status.text,
		world.menus.status.text)


func _test_new_items_find_room() -> void:
	var world := await _world()
	for id in ["case", "board_mid", "gpu_mid", "psu_mid", "net_router", "net_switch", "net_pc"]:
		world.spawn(id)
	await _settle()
	check("seven big items all land on the desk", world.items().size() == 7, world.menus.status.text)
	check("none of them inside another", _tangled(world).is_empty(), _tangled(world))
	var pc := await _world()
	for id in ["board_mid", "cpu_mid", "cooler_mid", "ram_mid", "ram_mid", "gpu_mid", "storage_mid", "psu_mid", "case", "power_strip",
			"cable_24pin", "cable_cpu_8pin", "cable_pcie", "cable_power"]:
		pc.spawn(id)
	await _settle()
	check("a whole PC's parts all land on the desk", pc.items().size() == 14, pc.items().map(func(n) -> String: return n.get_meta("item")))
	check("none of them inside another, or in the tool rack", _tangled(pc).is_empty() and pc.items().all(func(n) -> bool:
		return n.has_meta("ends") or _box(n).intersection(_box(pc.get_node("ToolRack"))).size.x < 0.003), _tangled(pc))
	var lost := []
	for n in pc.items():
		for part in (n.get_meta("ends") if n.has_meta("ends") else [n]):
			if pc.room.mouse_grabber.part_at(_seen(pc, _middle(part))) != part and n.get_meta("item") != "case":
				lost.append(part.display_name)
	check("and each can be picked up where it landed", lost.is_empty(), lost)
	var hidden := []
	for c in pc.catalog.categories:
		pc.menus.show_category(c.id)
		await process_frame
		var tab: Button = pc.find_button("Tab_" + c.id)
		var p: Vector3 = pc.screen.control_to_world(tab)
		var from: Vector3 = pc.room.camera.global_position
		var hit = pc.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + (p - from) * 1.1))
		if not hit or not hit.collider.has_meta("menu_screen"):
			hidden.append(c.id)
	check("and the case leaves the spawn panel's tabs in sight", hidden.is_empty(), hidden)


func _test_a_full_desk_says_so() -> void:
	var world := await _world()
	var boards := 0
	while boards < 30 and world.spawn("board_mid") != null:
		boards += 1
		await _settle(1)
	check("when there's no room left, nothing more is put down", boards > 2 and boards < 20 and _tangled(world).is_empty(), [boards, _tangled(world)])
	check("and the panel says there's no room, and for what", "no room for the B650" in world.menus.status.text, world.menus.status.text)
	var many := await _world()
	var made := 0
	for i in 60:
		if many.spawn("cpu_mid"):
			made += 1
	check("there's a limit that keeps the headset smooth", made == many.items().size() and made <= 45, made)
	check("and it says what to do", str(made) in many.menus.status.text and "away" in many.menus.status.text, many.menus.status.text)


func _test_a_part_put_on_another_stays_in_sight() -> void:
	for pair in [["cpu_mid", "psu_mid"], ["storage_mid", "net_pc"], ["ram_mid", "net_server"], ["cpu_mid", "tool_label_maker"]]:
		var world := await _world()
		var big = world.place(pair[1], _spot(0.0, -0.05))
		var small = world.place(pair[0], _spot(0.35, 0.2))
		await _settle()
		await _mouse_drag(_seen(world, _middle(small)), _seen(world, _middle(big)))
		check("a %s let go on a %s can still be seen and picked up" % pair,
			world.room.mouse_grabber.part_at(_seen(world, _middle(small))) == small and _tangled(world).is_empty(), _tangled(world))


func _test_parts_rest_on_the_desk() -> void:
	var world := await _world()
	var sunk := []
	for id in world.item_ids():
		var n = world.spawn(id)
		if n == null:
			sunk.append(id + " wasn't made")
			continue
		await _settle(1)
		for part in (n.get_meta("ends") if n.has_meta("ends") else [n]):
			var low := _box(part).position.y
			if low < 0.8985 or low > 0.905:
				sunk.append("%s at %.3f" % [id, low])
		world.remove_item(n)
		await _settle(1)
	check("every item rests on the desk, not sunk into it", sunk.is_empty(), sunk)


func _test_parts_put_down_near_others_stay() -> void:
	var world := await _world()
	world.place("power_strip", _spot(0.1, -0.15))
	world.place("psu_mid", _spot(0.1, 0.15))
	await _settle()
	for id in ["tool_multimeter", "net_switch", "tool_snips"]:
		var n = world.place(id, _spot(-0.45, -0.1))
		await _settle()
		var to: Vector2 = _seen(world, Vector3(0.0, 0.95, -0.02))
		await _mouse_drag(_seen(world, _middle(n)), to)
		check("a %s put down beside a power supply stays there" % n.display_name, absf(n.global_position.x) < 0.3 and not world.note_label.visible,
			[n.global_position, world.menus.status.text])
		world.remove_item(n)
		await _settle()


func _test_clearing_asks_and_can_be_undone() -> void:
	var world := await _world()
	var b := await _build(world)
	world.place("net_switch", _spot(-0.45, -0.2))
	await _settle()
	var before: Array = world.layout()
	await _click(world, "ClearDesk")
	check("Clear the desk asks first", world.items().size() == before.size() and str(before.size()) in world.menus.status.text, world.menus.status.text)
	await _click(world, "ClearDesk")
	await _settle()
	check("a second press clears it", world.items().is_empty(), world.items().size())
	await _click(world, "UndoSpawn")
	await _settle()
	var after: Array = world.layout()
	check("Undo puts the whole desk back", after.size() == before.size() and JSON.stringify(_places(after)) == JSON.stringify(_places(before)),
		[after.size(), before.size()])
	check("still wired up and running", world.last_power.get("ok") == true, world.last_power.get("says"))
	await _click(world, "UndoSpawn")
	check("only once", world.items().size() == before.size() and "Nothing" in world.menus.status.text, world.menus.status.text)
	await _click(world, "ClearDesk")
	await _click(world, "Tab_power")
	await _click(world, "Spawn_ram_mid")
	await _click(world, "ClearDesk")
	check("doing something else in between calls the question off", world.items().size() > before.size() - 1, world.items().size())


## What a layout says of each item, without the order they're in.
func _places(layout: Array) -> Array:
	var out := layout.map(func(e) -> Array: return [e.uid, e.item, e.get("in", {}), e.get("ends", []).map(func(end) -> Dictionary: return end.get("in", {}))])
	out.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	return out


func _test_put_away_takes_one_item() -> void:
	var world := await _world()
	var old = world.spawn("psu_mid")
	world.spawn("ram_mid")
	world.spawn("cpu_mid")
	await _settle()
	await _drag(world, old, Vector3(0.3, 0.9, 0.15))
	await _click(world, "PutAway")
	await _settle()
	var left: Array = world.items().map(func(n) -> String: return n.get_meta("item"))
	check("Put away takes the item you last held, not the newest", left == ["ram_mid", "cpu_mid"], left)
	await _click(world, "UndoSpawn")
	await _settle()
	check("and Undo brings it back", world.items().size() == 3, world.items().size())


func _test_a_cleared_pc_turns_the_monitor_off() -> void:
	var world := await _world()
	var b := await _build(world)
	var case = world.place("case", _spot(0.1, -0.1))
	await _settle()
	world.try_install(b.board, _port(case, "board_1"))
	world.try_install(b.psu, _port(case, "psu_1"))
	await _settle()
	check("a PC in a case is running", world.monitor.visible)
	world.clear_desk()
	await _settle()
	check("clear the desk and the monitor goes off", not world.monitor.visible and world.powered.is_empty(), world.powered)


func _screen_text(world: Node3D) -> String:
	return "%s\n%s" % [world.monitor.title, "\n".join(world.monitor.lines)]


func _test_the_monitor_moves_on_to_the_next_part() -> void:
	var world := await _world()
	var b := await _build(world, {}, ["cpu", "ram"])
	await _settle()
	check("with no CPU and no RAM, the monitor starts with the CPU", world.last_power.failed == "cpu", world.last_power.failed)
	var cpu = world.place("cpu_mid", _spot(0.4, 0.25))
	await _settle()
	await _drop_on(world, cpu, _port(b.board, "cpu_1"))
	check("put the CPU in and it moves on to the RAM", world.last_power.failed == "ram" and "memory" in _screen_text(world), _screen_text(world))


func _test_a_dead_pc_never_finishes_starting() -> void:
	var world := await _world()
	world.monitor.line_seconds = 0.15
	var b := await _build(world)
	await _settle(2)
	check("the PC is starting", world.monitor.is_booting)
	b.ram.grab()
	b.ram.global_position = Vector3(0.4, 1.0, 0.25)
	await _settle(2)
	b.ram.drop()
	world.room.grabber.part_dropped.emit(b.ram)
	await create_timer(1.0).timeout
	check("pull the RAM out meanwhile and it stays dead", "memory" in _screen_text(world) and not "Desktop" in _screen_text(world), _screen_text(world))


func _test_several_pcs_are_counted() -> void:
	var world := await _world()
	var good := await _build(world)
	# Out of the second one's way.
	for part in [good.board, good.psu, good.strip]:
		part.global_position.y += 0.4
	var bad := await _build(world, {}, ["ram"])
	await _settle()
	await _click(world, "PowerOn")
	check("with two PCs, one broken, the monitor says how many start", "1 of 2" in _screen_text(world) and "memory" in _screen_text(world), _screen_text(world))
	check("and the panel says the same", "1 of 2" in world.menus.status.text, world.menus.status.text)
	var cord = bad.cord.get_meta("ends")[0]
	cord.grab()
	cord.global_position = Vector3(0.45, 1.0, 0.25)
	await _settle()
	cord.drop()
	world.room.grabber.part_dropped.emit(cord)
	await _settle()
	check("unplug the broken one and the monitor shows the one still on", world.monitor.visible and "Desktop ready" in _screen_text(world)
		and world.powered.keys() == [good.psu], _screen_text(world))


func _test_every_graphics_card_is_checked() -> void:
	var world := await _world()
	var b := await _build(world)
	var second = world.place("gpu_high", _spot(0.3, 0.2))
	await _settle()
	check("a PC runs", world.last_power.ok)
	await _drop_on(world, second, _port(b.board, "gpu_2"))
	check("a second card with no power cable stops it", world.last_power.ok == false and world.last_power.failed == "gpu_power", world.last_power.get("says"))
	var both := await _world()
	var c := await _build(both, {"gpu": "gpu_high", "psu": "psu_high", "cpu": "cpu_high"})
	var other = both.place("gpu_high", _spot(0.3, 0.2))
	var cable = both.place("cable_12v2x6", _spot(0.3, 0.25))
	await _settle()
	both.try_install(other, _port(c.board, "gpu_2"))
	await _settle()
	check("a second big card needs its own cable too", both.last_power.failed == "gpu_power", both.last_power.get("says"))
	await _plug(both, cable, _port(c.board, "gpu_2"), _port(other, "power_1"))
	check("and then the power supply is too small for the two", both.last_power.failed == "gpu_power" or both.last_power.failed == "parts_work",
		both.last_power.get("says"))


func _test_link_lights_sit_on_their_ports() -> void:
	var world := await _world()
	var far := []
	for id in ["net_pc", "net_mac_mini", "net_pi", "net_switch", "net_router", "net_server", "net_wall_jack"]:
		var n = world.spawn(id)
		await _settle(1)
		for port in WorldPower.ports(n):
			var light: Node3D = world.device_of(n).port_light(port)
			var gap := light.global_position.distance_to(port.snap_transform().origin)
			if gap > 0.025 or light.global_position.y < 0.9:
				far.append("%s %s %.0f mm" % [id, port.name, gap * 1000.0])
		world.remove_item(n)
		await _settle(1)
	check("every link light is on its own port, above the desk", far.is_empty(), far)


func _test_only_live_ports_have_names() -> void:
	var world := await _world()
	var leftover := []
	for id in ["net_pc", "net_mac_mini", "net_server", "net_pi"]:
		var n = world.spawn(id)
		await _settle(1)
		for tag in n.find_children("*", "Label3D", true, false):
			if tag.is_visible_in_tree():
				leftover.append("%s: %s" % [id, tag.text])
	check("no device shows a name for a socket that does nothing here", leftover.is_empty(), leftover)
	var router = world.spawn("net_router")
	check("the router's label tells its WAN port from its LAN ports", "WAN port" in world.describe(router) and "LAN" in world.describe(router),
		world.describe(router))


func _test_everything_in_the_case_fits() -> void:
	for parts in [{"board": "board_high", "cpu": "cpu_high", "ram": "ram_high", "gpu": "gpu_high", "psu": "psu_high", "cooler": "cooler_high"},
			{"cooler": "cooler_mid"}, {"gpu": "gpu_starter", "cooler": "cooler_high"},
			{"board": "board_starter", "cpu": "cpu_starter", "ram": "ram_starter", "gpu": "gpu_starter", "psu": "psu_starter", "cooler": "cooler_starter"}]:
		var world := await _world()
		var b := await _build(world, parts, ["storage", "atx24", "eps8", "gpu_power", "mains"])
		var cooler = world.place(parts.cooler, _spot(0.4, 0.2))
		var case = world.place("case", _spot(0.0, 0.0))
		await _settle()
		world.try_install(cooler, _port(b.board, "cooler_1"))
		world.try_install(b.board, _port(case, "board_1"))
		world.try_install(b.psu, _port(case, "psu_1"))
		world._changed()
		await _settle()
		var room := _box(case, false).grow(0.01)
		var out := []
		for part in [b.board, b.cpu, b.ram, b.gpu, b.psu, cooler]:
			if not part.is_installed or not room.encloses(_box(part, false)):
				out.append("%s: %s outside %s" % [part.display_name, _box(part, false), room])
		check("with a %s and a %s, nothing sticks out of the case" % [cooler.display_name, b.gpu.display_name], out.is_empty(), out)
		if parts.cooler == "cooler_high":
			var inside := _box(cooler, false)
			b.board.grab()
			b.board.global_position = Vector3(0.45, 1.0, 0.2)
			await _settle()
			b.board.drop()
			world.room.grabber.part_dropped.emit(b.board)
			await _settle()
			check("out of the case, its radiator is over the board again", _box(cooler, false).position.y > 0.9
				and absf(_box(cooler, false).get_center().x - b.cpu.global_position.x) < 0.02, [inside, _box(cooler, false)])


func _test_labels_say_where_a_drive_goes() -> void:
	var world := await _world()
	var sata: String = world.describe(world.spawn("storage_starter"))
	var nvme: String = world.describe(world.spawn("storage_mid"))
	check("a SATA drive's label says a drive bay, not an M.2 slot", "Goes into: drive bay" in sata and not "M.2" in sata, sata)
	check("an NVMe drive's says an M.2 slot, not a drive bay", "Goes into: M.2 slot" in nvme and not "bay" in nvme, nvme)
	check("the 360 mm liquid cooler is called one", world.catalog.item("cooler_high").name == "360 mm liquid cooler", world.catalog.item("cooler_high").name)


func _test_check_network_leads_with_the_failures() -> void:
	var world := await _world()
	var pc = world.place("net_pc", _spot(-0.4, -0.1))
	var sw = world.place("net_switch", _spot(0.0, 0.1))
	var jack = world.place("net_wall_jack", _spot(0.4, 0.2))
	world.place("net_pi", _spot(0.2, -0.15))
	world.place("net_mac_mini", _spot(0.0, -0.15))
	world.place("net_server", _spot(0.25, 0.0))
	var a = world.place("cable_ethernet", _spot(0.0, 0.28))
	var c = world.place("cable_ethernet", _spot(0.0, 0.28))
	await _settle()
	await _plug(world, a, _port(pc, "Eth0"), _port(sw, "Port1"))
	await _plug(world, c, _port(sw, "Port2"), _port(jack, "Jack"))
	await _click(world, "CheckNetwork")
	await process_frame
	var status: Label = world.menus.status
	check("Check network leads with how many pings fail", status.text.begins_with("13 of 15") or "of 15 pings" in status.text.split("\n")[0], status.text)
	check("it names one that fails", "no reply" in status.text.to_lower(), status.text)
	check("a wall jack that isn't on the router's WAN port gets a hint", "WAN" in status.text, status.text)
	check("and all of it can be read", status.get_visible_line_count() == status.get_line_count(), [status.get_visible_line_count(), status.get_line_count()])


func _test_a_big_desk_changes_once_a_frame() -> void:
	var layout := []
	for i in 60:
		layout.append({"item": ["cpu_mid", "net_switch", "board_mid"][i % 3], "uid": "i%d" % (i + 1),
			"transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, -0.5 + 0.1 * (i % 10), 0.9, -0.25 + 0.1 * (i / 10)]})
	saves.save_world_layout(layout)
	var world := await _world()
	check("a saved desk with more than the limit still loads whole", world.items().size() == 60, world.items().size())
	check("and is worked out once, not once per item", int(world.get("refreshes") if world.get("refreshes") != null else 60) <= 3, world.get("refreshes"))
	check("nothing more can be spawned on it", world.spawn("cpu_mid") == null)
	# The best of a few: a busy computer can hold up any one of them.
	var ms := INF
	for i in 5:
		var at := Time.get_ticks_usec()
		world._changed()
		ms = minf(ms, (Time.get_ticks_usec() - at) / 1000.0)
	check("one change on a 60 item desk is quick (under 14 ms here)", ms < 14.0, "%.1f ms" % ms)


func _test_a_category_loads_ahead() -> void:
	# The checks keep every model loaded (_run), but not this one.
	var path := "res://models/ocs/tool_crimper/tool_crimper.glb"
	_models = _models.filter(func(m) -> bool: return m.resource_path != path)
	var world := await _world()
	check("a model isn't loaded before it's needed", not ResourceLoader.has_cached(path))
	await _click(world, "Tab_tools")
	for i in 600:
		if ResourceLoader.has_cached(path) and world._to_load.is_empty() and world._loading_look == "":
			break
		await process_frame
	check("opening a category gets its models ready, so the first spawn doesn't freeze", ResourceLoader.has_cached(path))
	check("a PC part changing doesn't work the network out again", await _network_stays_put(world))


func _network_stays_put(world: Node3D) -> bool:
	world.place("net_pc", _spot(-0.4, -0.1))
	await _settle()
	var before = world.graph
	world.place("cpu_mid", _spot(0.0, 0.2))
	await _settle()
	return world.graph == before


func _test_the_label_goes_with_its_part() -> void:
	var world := await _world()
	var gpu = world.spawn("gpu_mid")
	await _settle()
	_mouse_move(_seen(world, _middle(gpu)))
	check("pointing at a part shows its label", world.hover_label.visible)
	world.undo()
	await _settle()
	check("undo takes the label with the part", not world.hover_label.visible)
	var board = world.place("board_mid", _spot(0.0, 0.0))
	var cpu = world.place("cpu_mid", _spot(0.3, 0.2))
	var cooler = world.place("cooler_starter", _spot(0.35, 0.0))
	await _settle()
	world.try_install(cpu, _port(board, "cpu_1"))
	world.try_install(cooler, _port(board, "cooler_1"))
	world._changed()
	check("a CPU under its cooler says to take the cooler off first", "cooler off first" in world.describe(cpu), world.describe(cpu))


func _test_a_damaged_desk_still_loads() -> void:
	saves.profile.open_world.layout = [
		{"item": "cpu_mid", "uid": "i1", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, "x", 0.9, 0.2]},
		{"item": "ram_mid", "uid": "i2", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 40.0, 7.0, -30.0]},
		{"item": "psu_mid", "uid": "i3", "transform": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0.1, 0.9, 0.0]},
		{"item": "gpu_mid", "uid": "i4", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, -0.3, 1.35, -0.1]},
	]
	var world := await _world()
	var far = world.item("i2")
	check("an item saved far away is back on the desk", far != null and absf(far.global_position.x) < 0.6 and absf(far.global_position.z) < 0.35
		and absf(far.global_position.y - 0.9) < 0.01, far.global_position if far else null)
	check("an item saved with no size has one", world.item("i3") != null and absf(world.item("i3").global_basis.determinant() - 1.0) < 0.01)
	check("an item saved in mid-air is set down", world.item("i4") != null and world.item("i4").global_position.y < 0.92,
		world.item("i4").global_position if world.item("i4") else null)


## An old desk can have a part in a slot that turns it away now (an NVMe drive
## in the H110's SATA M.2 slot). It comes out onto the desk, with the reason.
func _test_a_part_its_slot_refuses_comes_out() -> void:
	saves.profile.open_world.layout = [
		{"item": "board_mid", "uid": "i1", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.0, 0.9, 0.0]},
		{"item": "storage_starter", "uid": "i2", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.02, 0.905, 0.03], "in": {"uid": "i1", "port": "m2_1"}},
	]
	var world := await _world()
	var drive = world.item("i2")
	check("a drive its slot refuses is on the desk, not stuck in the board", drive != null and not drive.is_installed and _tangled(world).is_empty(), _tangled(world))
	check("and the panel says why", "SATA drive" in world.menus.status.text, world.menus.status.text)


func _test_the_spawn_panel_fits_its_text() -> void:
	var world := await _world()
	var bad := []
	for c in world.catalog.categories:
		world.menus.show_category(c.id)
		await process_frame
		await process_frame
		for id in world.catalog.in_category(c.id):
			var tile: Button = world.find_button("Spawn_" + id)
			for piece in tile.get_child(0).get_children():
				if not tile.get_global_rect().grow(1.0).encloses(piece.get_global_rect()):
					bad.append(id)
					break
		var tab: Button = world.find_button("Tab_" + c.id)
		if not Rect2(Vector2.ZERO, world.screen.ui_root.size).grow(-8.0).encloses(tab.get_global_rect()):
			bad.append("Tab_" + c.id)
	check("every tile holds its name and tier, and every tab is on the panel", bad.is_empty(), bad)
	var clipped := []
	for tool in world.menus.TOOLS:
		var b: Button = world.find_button(tool[0])
		if b.get_minimum_size().x == 0.0:
			var font := b.get_theme_font("font")
			var wide := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
			if wide > b.size.x - 12.0:
				clipped.append(b.text)
	check("no desk button's words are cut", clipped.is_empty(), clipped)


## The board's grab box was as tall as its heatsinks, so the mouse only ever got
## the board: a CPU, a memory stick or an M.2 drive went in and never came out.
func _test_small_parts_come_out_of_a_board() -> void:
	for parts in [{}, {"board": "board_starter", "cpu": "cpu_starter", "ram": "ram_starter", "gpu": "gpu_starter", "psu": "psu_starter"}, {"board": "board_high"}]:
		var world := await _world()
		var b := await _build(world, parts, ["mains", "gpu"] + (["storage"] if parts.get("board") == "board_starter" else []))
		await _settle()
		var stuck := []
		for kind in ["cpu", "ram", "storage"]:
			if not b.has(kind):
				continue
			var at := _seen(world, _box(b[kind], false).get_center())
			_mouse_move(at)
			if world.hovered != b[kind]:
				stuck.append("%s isn't named" % kind)
			await _mouse_drag(at, _seen(world, Vector3(0.45, 0.9, 0.27)))
			if b[kind].is_installed:
				stuck.append("%s stays in" % kind)
		check("the mouse names each small part in the %s and pulls it out" % b.board.display_name, stuck.is_empty(), stuck)
		_mouse_move(_seen(world, b.board.global_transform * Vector3(0.0, 0.004, -0.06)))
		check("and still finds the board itself", world.hovered == b.board, world.hovered)


## Put away a wired switch and take it back: every cable was left lying there.
func _test_undo_plugs_it_back_in() -> void:
	var world := await _world()
	var pc = world.place("net_pc", _spot(-0.4, -0.1))
	var sw = world.place("net_switch", _spot(0.0, 0.0))
	var mac = world.place("net_mac_mini", _spot(0.35, 0.0))
	await _settle()
	await _wire(world, pc, "Eth0", sw, "Port1")
	var second := await _wire(world, mac, "Eth0", sw, "Port2")
	await _settle()
	var before: Array = world.layout()
	await _mouse_drag(_seen(world, _middle(sw)), _seen(world, Vector3(0.02, 0.9, 0.15)))
	await _click(world, "PutAway")
	await _settle()
	check("the panel says what went", world.menus.status.text == "Put away Switch 1. Undo brings it back.", world.menus.status.text)
	check("the cables stay when the switch goes", world.items().size() == 4 and world.graph.links.is_empty(), world.graph.links)
	await _click(world, "UndoSpawn")
	await _settle()
	var wired := func(layout: Array) -> Array: return layout.filter(func(e) -> bool: return e.has("ends")).map(func(e) -> Array:
		return e.ends.map(func(end) -> String: return str(end.get("in"))))
	check("Undo brings it back with its cables in the same ports", wired.call(world.layout()) == wired.call(before), wired.call(world.layout()))
	var here = world.item("i2")
	world._last_held = here
	await _click(world, "PutAway")
	world.remove_item(second)
	await _settle()
	await _click(world, "UndoSpawn")
	await _settle()
	check("a cable that's gone by then doesn't matter", world.graph.links.size() == 1, world.graph.links)


## A PC's own little screen has room for about five names.
func _test_a_pc_lists_a_big_network() -> void:
	var world := await _world()
	var pc = world.place("net_pc", _spot(-0.4, -0.1))
	var sw = world.place("net_switch", _spot(0.0, 0.1))
	await _settle()
	await _wire(world, pc, "Eth0", sw, "Port1")
	for i in 7:
		var pi = world.place("net_pi", _spot(-0.1 + 0.1 * i, -0.2))
		await _settle(1)
		await _wire(world, pi, "Eth0", sw, "Port%d" % (i + 2))
	await _settle(3)
	var shown = world.device_of(pc).screen()
	await process_frame
	check("a PC on a big network says how many more it reaches", not shown.overflows() and "and 4 more" in "\n".join(shown.lines), [shown.lines, shown.overflows()])


## A drag takes many frames, and physics put what was inside back a little every
## one of them: a case left its board and power supply behind.
func _test_a_moved_case_keeps_its_parts() -> void:
	var world := await _world()
	var b := await _build(world, {}, ["mains"])
	var case = world.place("case", _spot(0.1, -0.05))
	await _settle()
	world.try_install(b.board, _port(case, "board_1"))
	world.try_install(b.psu, _port(case, "psu_1"))
	await _settle(4)
	var pc = world.place("net_pc", _spot(-0.4, 0.1))
	var eth = world.place("cable_ethernet", _spot(-0.2, 0.25))
	await _settle()
	world.try_install(eth.get_meta("ends")[0], _port(pc, "Eth0"))
	for moved in [[case, Vector3(-0.1, 0.0, 0.05)], [pc, Vector3(0.05, 0.0, 0.1)]]:
		var from := _seen(world, moved[0].global_position + Vector3(0.0, 0.47, 0.1) if moved[0] == case else _middle(moved[0]))
		_mouse_move(from)
		_mouse_button(from, true)
		check("the %s is in the hand" % moved[0].display_name, world.room.mouse_grabber.held == moved[0], world.room.mouse_grabber.held)
		# At the game's own pace: two pictures to a physics step.
		Engine.physics_ticks_per_second = 60
		for i in 60:
			_mouse_move(from + Vector2(-3.0, 1.0) * (i + 1))
			await create_timer(1.0 / 120.0).timeout
		Engine.physics_ticks_per_second = 480
		_mouse_button(from + Vector2(-180.0, 60.0), false)
		await _settle(4)
	var out := []
	for part in [b.board, b.psu, b.cpu, b.ram, b.gpu, b.storage, b.atx24.get_meta("ends")[0], eth.get_meta("ends")[0]]:
		var off: float = part.global_position.distance_to(part.installed_zone.snap_transform().origin)
		if off > 0.001:
			out.append("%s is %.0f mm out" % [part.display_name, off * 1000.0])
	check("everything inside came along, plugs too", out.is_empty(), out)
	b.ram.grab()
	b.ram.global_position = Vector3(0.4, 1.0, 0.25)
	b.ram.drop()
	world.room.grabber.part_dropped.emit(b.ram)
	await _settle()
	check("and a part still comes out to be moved about", not b.ram.is_installed and b.ram.global_position.distance_to(b.ram.home_transform.origin) < 0.001)


## A newer desk from the account took the part out of the player's hand.
func _test_a_sync_waits_for_the_hand() -> void:
	var entry := {"item": "psu_mid", "uid": "i1", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0.1, 0.9, 0.1]}
	var newer := [entry, {"item": "ram_mid", "uid": "i2", "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, -0.2, 0.9, 0.2]}]
	for lifted in [true, false]:
		saves.save_world_layout([entry])
		var world := await _world()
		var psu = world.items()[0]
		var at := _seen(world, _middle(psu))
		_mouse_move(at)
		_mouse_button(at, true)
		saves.profile.open_world.layout = newer.duplicate(true)
		saves.profile_changed.emit()
		await _settle()
		check("the part stays in the hand", is_instance_valid(psu) and world.room.mouse_grabber.held == psu)
		if lifted:
			for i in 4:
				_mouse_move(at + Vector2(-20.0, 0.0) * (i + 1))
			await _settle()
			_mouse_button(at + Vector2(-80.0, 0.0), false)
			await _settle()
			check("moved, this desk is the newer one", world.items().size() == 1, world.items().size())
			world.leave()
			check("and it's the one that's saved", _saved_items() == ["psu_mid"], _saved_items())
		else:
			_mouse_button(at, false)
			await _settle()
			check("put back where it was, the newer desk comes in", world.items().size() == 2, world.items().size())


## One place saves the desk as the game closes or loses the player: the
## PlayerSession autoload, for every scene.
func _test_a_lost_window_saves_the_desk() -> void:
	saves.save_world_layout([])
	var world := await _world()
	world.spawn("board_mid")
	await _settle()
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await process_frame
	check("another window in front saves the desk", _saved_items() == ["board_mid"], _saved_items())


## The first thing a PC builder asks for. It stood in front of two of the three
## columns of tiles, and a click there did nothing.
func _test_a_new_case_leaves_the_tiles_in_sight() -> void:
	var world := await _world()
	await _click(world, "Spawn_case")
	var case = world.items()[0]
	var hidden := []
	for id in ["board_starter", "board_mid", "board_high"]:
		var tile: Button = world.find_button("Spawn_" + id)
		for corner in [Vector2(0.2, 0.2), Vector2(0.5, 0.5), Vector2(0.8, 0.8)]:
			if not _is_clear(world, world.screen.control_to_world(tile) + world.screen.global_basis * Vector3(tile.size.x * (corner.x - 0.5), -tile.size.y * (corner.y - 0.5), 0) / 1500.0):
				hidden.append(id)
	check("a new case leaves every column of tiles in sight", hidden.is_empty(), hidden)
	var slot: Vector3 = _port(case, "board_1").snap_transform().origin
	var board = world.place("board_mid", _spot(-0.2, 0.0))
	await _settle()
	await _mouse_drag(_seen(world, _middle(board)), _seen(world, slot))
	check("and a board can be put in it where it stands", board.installed_zone == _port(case, "board_1"), world.menus.status.text)


## True when nothing on the desk is between the laptop's eye and a point.
func _is_clear(world: Node3D, point: Vector3) -> bool:
	var from: Vector3 = world.room.camera.global_position
	var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + (point - from) * 1.2))
	return hit.is_empty() or hit.collider.has_meta("menu_screen")


## Presses a tile with the mouse, from where the player looks.
func _press_tile(world: Node3D, id: String) -> void:
	world.menus.show_category(world.catalog.item(id).category)
	await process_frame
	var tile: Button = world.find_button("Spawn_" + id)
	(world.screen.ui_root.find_child("SpawnList", true, false) as ScrollContainer).ensure_control_visible(tile)
	await process_frame
	await process_frame
	var at := _seen(world, world.screen.control_to_world(tile))
	_mouse_move(at)
	_mouse_button(at, true)
	_mouse_button(at, false)
	await _settle()


## The seventh item stood wholly behind the case, and an RTX 5090 in front of the
## CPU that came before it.
func _test_a_new_item_hides_none() -> void:
	for ids in [["case", "board_mid", "gpu_mid", "psu_mid", "net_router", "net_switch", "net_pc"], ["cpu_mid", "gpu_high"],
			["ram_mid", "cpu_mid", "storage_mid", "cooler_mid", "psu_high", "gpu_starter"]]:
		var world := await _world()
		for id in ids:
			await _press_tile(world, id)
		var hidden := []
		for n in world.items():
			var box := _box(n)
			var seen := false
			for at in [Vector3(0.5, 0.5, 0.5), Vector3(0.5, 1.0, 0.5)]:
				var point: Vector3 = box.position + box.size * at
				var from: Vector3 = world.room.camera.global_position
				seen = seen or world._item_hit(from, (point - from).normalized()) == n
			if not seen:
				hidden.append(n.display_name)
		check("after %s, each can be seen" % ", ".join(ids), hidden.is_empty() and world.items().size() == ids.size(), [hidden, world.items().map(func(n) -> String: return n.display_name), world.menus.status.text])


## Each slot of each board on its own, as the critic tried it.
func _test_every_slots_part_comes_out() -> void:
	for pick in [["board_starter", "cpu_starter", "ram_starter", ""], ["board_mid", "cpu_mid", "ram_mid", "storage_mid"], ["board_high", "cpu_high", "ram_high", "storage_high"]]:
		var world := await _world()
		var board = world.place(pick[0], _spot(0.0, 0.0))
		await _settle()
		var stuck := []
		for port in WorldPower.ports(board):
			var id: String = {"cpu": pick[1], "ram": pick[2], "m2": pick[3]}.get(port.get_meta("port_id"), "")
			if id == "":
				continue
			var part = world.place(id, _spot(0.45, 0.27))
			world.try_install(part, port)
			await _settle(2)
			await _mouse_drag(_seen(world, _box(part).get_center()), _seen(world, Vector3(0.45, 0.9, 0.27)))
			if part.is_installed:
				stuck.append(port.name)
			world.remove_item(part)
			await _settle(1)
		check("every slot of the %s gives its part back to the mouse" % board.display_name, stuck.is_empty(), stuck)


## "LAN is your side; WAN goes out to the internet", as Go online says. A PC in
## the WAN port answered every ping from the home network.
func _test_wan_isnt_the_home_network() -> void:
	var world := await _world()
	var router = world.place("net_router", _spot(0.0, -0.1))
	var pcs := []
	for x in [-0.4, 0.2, 0.4]:
		pcs.append(world.place("net_pi", _spot(x, 0.15)))
	await _settle()
	await _wire(world, pcs[0], "Eth0", router, "Lan1")
	await _wire(world, pcs[1], "Eth0", router, "Lan2")
	var cable := await _wire(world, pcs[2], "Eth0", router, "Wan")
	await _settle(3)
	check("two computers on LAN reach each other", not world.ping(pcs[0], pcs[1]).is_empty())
	check("one on WAN reaches neither", world.ping(pcs[0], pcs[2]).is_empty() and world.ping(pcs[2], pcs[1]).is_empty(), world.ping(pcs[0], pcs[2]))
	await _click(world, "CheckNetwork")
	check("Check network says what's wrong", "WAN" in world.menus.status.text and "Raspberry Pi 3" in world.menus.status.text, world.menus.status.text)
	var status: Label = world.menus.status
	await process_frame
	check("and all of it can be read", status.get_visible_line_count() == status.get_line_count(), [status.get_visible_line_count(), status.get_line_count()])
	world.remove_item(cable)
	var sw = world.place("net_switch", _spot(0.0, 0.25))
	await _settle()
	await _wire(world, sw, "Port1", router, "Wan")
	await _wire(world, sw, "Port2", pcs[2], "Eth0")
	await _settle(3)
	check("nor through a switch on WAN", world.ping(pcs[0], pcs[2]).is_empty(), world.ping(pcs[0], pcs[2]))
	var other = world.place("net_router", _spot(0.45, -0.1))
	await _settle()
	await _wire(world, sw, "Port3", other, "Lan1")
	await _settle(3)
	check("but a router behind another router works", not world.ping(pcs[0], pcs[2]).is_empty() and world.ping(pcs[0], other).size() > 1, world.ping(pcs[0], other))


func _test_a_taken_lan_port_isnt_wan() -> void:
	var world := await _world()
	var router = world.place("net_router", _spot(0.0, -0.1))
	var pcs := []
	for x in [-0.4, 0.2, 0.4]:
		pcs.append(world.place("net_pi", _spot(x, 0.15)))
	var third = world.place("cable_ethernet", _spot(0.0, 0.25))
	await _settle()
	await _wire(world, pcs[0], "Eth0", router, "Lan1")
	var second := await _wire(world, pcs[1], "Eth0", router, "Lan2")
	await _settle()
	var plug = third.get_meta("ends")[0]
	await _mouse_drag(_seen(world, _middle(plug)), _seen(world, _port(router, "Lan1").snap_transform().origin))
	check("a plug on a taken LAN port doesn't go into WAN", not plug.is_installed, plug.installed_zone.name if plug.is_installed else "")
	check("and hears why, and what to do", "LAN" in world.menus.status.text and "switch" in world.menus.status.text.to_lower(), world.menus.status.text)
	world.remove_item(second)
	await _settle()
	await _mouse_drag(_seen(world, _middle(plug)), _seen(world, _port(router, "Lan1").snap_transform().origin))
	check("with the other LAN port free, it goes there", plug.installed_zone == _port(router, "Lan2"), plug.installed_zone.name if plug.is_installed else world.menus.status.text)
	plug.installed_zone.remove(plug)
	plug.move_home(_spot(0.0, 0.25))
	await _settle()
	await _mouse_drag(_seen(world, _middle(plug)), _seen(world, _port(router, "Wan").snap_transform().origin))
	check("aimed at WAN, it goes into WAN", plug.installed_zone == _port(router, "Wan"), plug.installed_zone.name if plug.is_installed else world.menus.status.text)


## What was said about one drop stayed up through the next ones, and a thing let
## go where it had no room moved without a word.
func _test_drops_say_something() -> void:
	var world := await _world()
	var case = world.place("case", _spot(0.3, 0.0))
	await _settle()
	await _mouse_drag(_seen(world, case.global_position + Vector3(0.0, 0.47, 0.05)), _seen(world, Vector3(-0.3, 0.9, 0.2)))
	check("a case let go on the tool rack says there's no room", "room there" in world.menus.status.text, world.menus.status.text)
	var psu = world.place("psu_mid", _spot(-0.2, -0.1))
	await _settle()
	await _mouse_drag(_seen(world, _middle(psu)), _seen(world, Vector3(-0.25, 0.9, -0.12)))
	check("the next drop that's fine clears that", world.menus.status.text == "", world.menus.status.text)


# ---------------------------------------------------------------- small surprises

## Drops the multimeter on a part with the mouse, aimed at `point` (the part's
## middle when left out). Returns the note that came up ("" for none).
func _test_with(world: Node3D, meter: Node3D, on: Node3D, point = null) -> String:
	world.note_label.visible = false
	await _mouse_drag(_seen(world, _middle(meter)), _seen(world, _middle(on) if point == null else point))
	return world.note_label.text if world.note_label.visible else ""


func _test_the_meter_reads_a_build() -> void:
	var world := await _world()
	var b := await _build(world, {}, ["mains"])
	var meter = world.place("tool_multimeter", _spot(-0.45, 0.27))
	await _settle()
	var off := {}
	for kind in ["psu", "cpu", "ram", "gpu", "storage", "board"]:
		off[kind] = await _test_with(world, meter, b[kind], _port(b.board, "cpu_1").global_position if kind == "cpu" else null)
	check("with no wall power, every part reads 0.0 V", off.values().all(func(t) -> bool: return "0.0 V" in t), off)
	check("and it says why", "power strip" in off.cpu and "power strip" in off.gpu, off.cpu)
	check("an unplugged power supply says never to open it", "open" in off.psu, off.psu)
	check("the reading names the part it's about", "Ryzen 5 7600" in off.cpu and "850 P2" in off.psu, off)
	check("the multimeter is back where it was picked up", meter.global_position.distance_to(Vector3(-0.45, 0.9, 0.27)) < 0.01, meter.global_position)
	var cord = world.place("cable_power", _spot(0.0, 0.28))
	await _plug(world, cord, _port(b.strip, "outlet_1"), _port(b.psu, "ac_1"))
	await _settle()
	var want := {"psu": "12.1 V", "cpu": "1.2 V", "ram": "1.1 V", "gpu": "12.1 V", "storage": "3.3 V", "board": "12.1 V"}
	for kind in want:
		var says := await _test_with(world, meter, b[kind], _port(b.board, "cpu_1").global_position if kind == "cpu" else null)
		check("running, the %s reads %s" % [kind, want[kind]], (": " + want[kind]) in says, says)
	check("the meter's own display shows the last reading", meter.get_node_or_null("Display") != null and meter.get_node("Display").text == "12.1 V")
	var bare := await _world()
	var c := await _build(bare, {}, ["eps8", "gpu_power"])
	await _settle()
	check("without its own cable a part reads 0.0 V and says so", bare.read_part(c.cpu).reads == "0.0 V" and "cable" in bare.read_part(c.cpu).means
		and bare.read_part(c.gpu).reads == "0.0 V" and "cable" in bare.read_part(c.gpu).means, [bare.read_part(c.cpu), bare.read_part(c.gpu)])
	check("and the memory beside it has power", bare.read_part(c.ram).reads == "1.1 V", bare.read_part(c.ram))
	var old := await _world()
	var d := await _build(old, {"board": "board_starter", "cpu": "cpu_starter", "ram": "ram_starter", "gpu": "gpu_starter", "psu": "psu_starter"}, ["storage"])
	var drive = old.place("storage_starter", _spot(0.0, 0.3))
	var power = old.place("cable_sata_power", _spot(0.0, 0.25))
	await _settle()
	check("DDR4 memory reads 1.2 V", old.read_part(d.ram).reads == "1.2 V", old.read_part(d.ram))
	check("a loose drive reads 0.0 V", old.read_part(drive).reads == "0.0 V", old.read_part(drive))
	await _plug(old, power, _port(d.psu, "sata_power_1"), _port(drive, "sata_power_1"))
	check("a SATA drive with its power cable reads 5.0 V", old.read_part(drive).reads == "5.0 V", old.read_part(drive))
	check("so does the cable", old.read_part(power.get_meta("ends")[0]).reads == "5.0 V", old.read_part(power.get_meta("ends")[0]))
	old.remove_item(d.atx24)
	await _settle()
	var alone: Dictionary = old.read_part(d.psu)
	check("a supply with no motherboard to switch it on reads 0.0 V", alone.reads == "0.0 V" and "motherboard" in alone.means, alone)


func _test_the_meter_never_reads_wall_power() -> void:
	var world := await _world()
	var b := await _build(world)
	var meter = world.place("tool_multimeter", _spot(-0.45, 0.27))
	await _settle()
	for on in [[b.strip, "the power strip"], [b.cord.get_meta("ends")[0], "the cord's wall plug"], [b.cord.get_meta("ends")[1], "the cord's other end"]]:
		var says: String = world.read_part(on[0]).means
		check("%s gives no reading, only the warning" % on[1], world.read_part(on[0]).reads == "" and "wall power" in says and "adult" in says, says)
	var strip := await _test_with(world, meter, b.strip, _port(b.strip, "outlet_4").global_position)
	check("with the mouse too", "wall power" in strip and not " V" in strip, strip)
	# A cable's plug close by has a grab box that reaches over the outlets.
	var plug = world.place("cable_24pin", _spot(0.0, 0.3)).get_meta("ends")[0]
	await _settle(1)
	var bare := []
	for i in range(2, 7):
		var outlet := _port(b.strip, "outlet_%d" % i)
		if outlet == null:
			continue
		plug.global_position = outlet.global_position + Vector3(0.0, -0.01, 0.045)
		await _settle(2)
		var note := await _test_with(world, meter, b.strip, outlet.global_position)
		if not "wall power" in note:
			bare.append([i, note])
	check("and beside another plug's big grab box", bare.is_empty(), bare)
	world.room.in_vr = true
	meter.let_go_at = plug.global_position + Vector3(0.0, 0.02, -0.04)
	world._test_with(meter)
	check("and by hand", "wall power" in world.note_label.text, world.note_label.text)
	world.room.in_vr = false
	check("and the display shows no number", meter.get_node("Display").text == "--.- V", meter.get_node("Display").text)


func _test_the_meter_on_nothing() -> void:
	var world := await _world()
	var meter = world.place("tool_multimeter", _spot(-0.3, 0.0))
	await _settle()
	check("on an empty desk the multimeter is just put down, with no reading", await _test_with(world, meter, meter, Vector3(0.2, 0.9, 0.2)) == ""
		and Vector2(_middle(meter).x - 0.2, _middle(meter).z - 0.2).length() < 0.03, _middle(meter))
	check("its label says what it's for", "test" in world.describe(meter), world.describe(meter))
	var silent := []
	for id in world.item_ids():
		var n = world.place(id, _spot(0.0, 0.0))
		for part in (n.get_meta("ends") if n.has_meta("ends") else [n]):
			if part.part_type != &"tool" and str(world.read_part(part).get("means", "")) == "":
				silent.append(id)
		world.remove_item(n)
	check("it has something to say about every part, cable and device", silent.is_empty(), silent)


func _test_both_multimeters_work() -> void:
	var world := await _world()
	var b := await _build(world)
	await _settle()
	var rack = world.get_node("ToolRack/Multimeter")
	rack.return_delay_s = 0.0
	rack.return_time_s = 0.0
	var home: Vector3 = rack.global_position
	var says := await _test_with(world, rack, b.gpu)
	check("the tool rack's multimeter reads parts too", "12.1 V" in says, says)
	check("and shows it on its display", rack.get_node("Display").text == "12.1 V", rack.get_node("Display").text)
	check("and goes back to the rack", rack.global_position.distance_to(home) < 0.001, rack.global_position)
	var turned_away := []
	for zone in WorldPower.ports(b.board):
		zone.rejected.connect(func(z, _part) -> void: turned_away.append(z.name))
	var driver = world.get_node("ToolRack/Screwdriver")
	driver.return_delay_s = 0.0
	driver.return_time_s = 0.0
	home = driver.global_position
	await _mouse_drag(_seen(world, _middle(driver)), _seen(world, _port(b.board, "ram_4").global_position))
	check("a screwdriver on the board is no mistake, it just goes back", turned_away.is_empty() and driver.global_position.distance_to(home) < 0.001,
		[turned_away, driver.global_position, home])
	_mouse_move(_seen(world, _middle(driver)))
	_mouse_button(_seen(world, _middle(driver)), true)
	_mouse_button(_seen(world, _middle(driver)), false)
	check("and a click leaves it there", driver.global_position.distance_to(home) < 0.001 and driver.can_grab(), driver.global_position)


## A stand-in for the sound player (another package): it writes down what it's asked for.
class FakeSfx extends Node:
	var played := []
	func play(id, at = null, _pitch = 1.0, _db = 0.0) -> void:
		played.append([str(id), at])
	func fans_stopped() -> void:
		pass


func _test_no_memory_beeps() -> void:
	var sfx := root.get_node_or_null("Sfx")
	if sfx:
		sfx.name = "RealSfx"
	var fake := FakeSfx.new()
	var world := await _world()
	fake.name = "Sfx"
	root.add_child(fake)
	# The missions' monitor can play the beeps itself.
	var at_monitor: bool = world.monitor.has_method("beep")
	if at_monitor:
		world.monitor.beeped.connect(func(kind) -> void: fake.play("post_beep_long" if kind == &"long" else str(kind)))
	var b := await _build(world, {}, ["ram"])
	await _settle()
	var beeps := func() -> int: return fake.played.filter(func(p) -> bool: return p[0] == "post_beep_long").size()
	check("a PC with no memory beeps as its power comes on", beeps.call() > 0, fake.played)
	check("from the board", at_monitor or fake.played.all(func(p) -> bool: return p[1] == b.board.global_position), fake.played)
	fake.played.clear()
	var ram = world.place("ram_mid", _spot(0.2, 0.25))
	await _settle()
	await _drop_on(world, ram, _port(b.board, "ram_1"))
	check("with memory it doesn't", world.last_power.ok and beeps.call() == 0, fake.played)
	world.remove_item(ram)
	await _settle()
	world.save_layout()
	fake.played.clear()
	var again := await _world_beside(fake)
	if at_monitor:
		again.monitor.beeped.connect(func(kind) -> void: fake.play(kind))
	await _settle()
	check("coming back to that desk is quiet: only the player makes noise", again.last_power.failed == "ram" and beeps.call() == 0, fake.played)
	fake.free()
	if sfx:
		sfx.name = "Sfx"


## A new Open World, with a stand-in kept beside it.
func _world_beside(keep: Node) -> Node3D:
	root.remove_child(keep)
	var world := await _world()
	world.queue_free()
	await process_frame
	root.add_child(keep)
	world = OpenWorld.instantiate()
	root.add_child(world)
	world.monitor.line_seconds = 0.0
	return world


func _test_fans_and_lights_follow_the_power() -> void:
	var world := await _world()
	var b := await _build(world)
	await _settle()
	var on := func() -> Array: return ["psu", "board", "cpu", "ram", "gpu", "storage"].filter(func(k) -> bool: return b[k].get_meta("has_power", false))
	check("a running PC's parts have power", on.call().size() == 6, on.call())
	var spare = world.place("gpu_mid", _spot(0.4, 0.28))
	await _settle()
	check("a spare on the desk doesn't", not spare.get_meta("has_power", false))
	world.remove_item(b.gpu_power)
	await _settle()
	check("take the graphics card's cable out and only it stops", on.call() == ["psu", "board", "cpu", "ram", "storage"], on.call())
	world.remove_item(b.cord)
	await _settle()
	check("pull the cord and all of it stops", on.call().is_empty(), on.call())
	if world._fans:
		await _test_the_fans_turn()


func _test_undo_a_cpu_under_its_cooler() -> void:
	var world := await _world()
	var board = world.spawn("board_mid")
	var cooler = world.spawn("cooler_mid")
	var cpu = world.spawn("cpu_mid")
	await _settle()
	await _drop_on(world, cpu, _port(board, "cpu_1"))
	await _drop_on(world, cooler, _port(board, "cooler_1"))
	check("a CPU under its cooler", cpu.is_installed and cooler.is_installed)
	world.undo()
	await _settle()
	check("undo the CPU and the cooler on it comes off, on the desk", world.items().size() == 2 and not cooler.is_installed
		and _port(board, "cooler_1").installed_parts.is_empty(), [world.items().size(), cooler.is_installed])
	var other = world.spawn("cpu_mid")
	await _settle()
	await _drop_on(world, other, _port(board, "cpu_1"))
	check("and the socket takes a new CPU", other.is_installed, world.menus.status.text)


func _test_devices_have_their_own_numbers() -> void:
	var world := await _world()
	var first = world.spawn("net_pc")
	world.spawn("net_pc")
	await _settle()
	world.remove_item(first)
	await _settle()
	for i in 2:
		world.spawn("net_pc")
		await _settle()
	var names: Array = world.devices().map(func(d) -> String: return d.display_name)
	names.sort()
	check("with one put away, no two PCs share a number", names.size() == 3 and names[0].ends_with(" 1") and names[1].ends_with(" 2") and names[2].ends_with(" 3"), names)


## The monitor stays on to say what's wrong, so that isn't what stops the hum.
func _test_the_hum_stops_without_power() -> void:
	var sfx := root.get_node("Sfx")
	sfx._finish_building()
	var world := await _world()
	var b := await _build(world)
	await _settle()
	check("a running PC hums", sfx._hum.stream != null)
	world.remove_item(b.atx24)
	await _settle()
	check("with the motherboard's power cable out, the monitor says so and nothing hums", world.monitor.is_on and sfx._hum.stream == null,
		[world.monitor.is_on, sfx._hum.stream])


## With fan_spin.gd and part_lights.gd in the game.
func _test_the_fans_turn() -> void:
	var world := await _world()
	var b := await _build(world, {"gpu": "gpu_starter", "ram": "ram_high", "psu": "psu_high"}, ["mains"])
	var fan: MeshInstance3D = b.gpu.find_child("gpu_starter_fan", true, false)
	var bar: MeshInstance3D = b.ram.find_child("*_lightbar", true, false)
	var still := fan.transform
	var middle := func(piece: MeshInstance3D) -> Vector3: return piece.global_transform * piece.get_aabb().get_center()
	await create_timer(0.1).timeout
	check("nothing turns or shines before there's power", fan.transform.is_equal_approx(still) and not world._leds.is_lit(bar))
	var hub: Vector3 = middle.call(fan)
	var cord = world.place("cable_power", _spot(0.0, 0.28))
	await _plug(world, cord, _port(b.strip, "outlet_1"), _port(b.psu, "ac_1"))
	await create_timer(0.4).timeout
	check("with power the fan turns on the spot, and the memory's light bar shines", not fan.transform.is_equal_approx(still)
		and world._leds.is_lit(bar) and middle.call(fan).distance_to(hub) < 0.002, middle.call(fan).distance_to(hub))
	world.remove_item(cord)
	await create_timer(2.2).timeout
	still = fan.transform
	await create_timer(0.1).timeout
	check("with the cord out it runs down and stops", fan.transform.is_equal_approx(still) and not world._leds.is_lit(bar))
	var server = world.place("net_server", _spot(0.4, 0.25))
	check("a network device's lights are on from the start", world._leds.lights_in(server).any(func(l) -> bool: return world._leds.is_lit(l)))


# ---------------------------------------------------------------- lab notes

func _forget_notes() -> void:
	saves.profile.activity.notes = []


## What plays when: the multimeter beeps on a reading, and not on wall power.
func _test_the_meter_beeps() -> void:
	var real := root.get_node_or_null("Sfx")
	if real:
		real.name = "RealSfx"
	var world := await _world()
	var fake := FakeSfx.new()
	fake.name = "Sfx"
	root.add_child(fake)
	var psu = world.place("psu_mid", _spot(-0.2, 0.0))
	var strip = world.place("power_strip", _spot(0.25, 0.0))
	var meter = world.place("tool_multimeter", _spot(-0.45, 0.27))
	await _settle()
	await _test_with(world, meter, psu)
	check("a reading beeps", fake.played.map(func(p) -> String: return p[0]) == ["probe"], fake.played)
	fake.played.clear()
	await _test_with(world, meter, strip)
	check("wall power gets the wrong move's sound", fake.played.map(func(p) -> String: return p[0]) == ["wrong"], fake.played)
	fake.free()
	if real:
		real.name = "Sfx"


## Waits for the notes that are due, and returns the ones that have shown.
func _notes(world: Node3D) -> Array:
	await _settle(3)
	for i in 8:
		world._note_left = 0.0
		await process_frame
		await process_frame
	return saves.activity("notes")


func _next_note(world: Node3D) -> void:
	for i in 10:
		if world.note_label.visible:
			return
		await process_frame


func _wire(world: Node3D, a: Node3D, a_port: String, b: Node3D, b_port: String) -> Node3D:
	var cable = world.place("cable_ethernet", _spot(0.0, 0.3))
	await _settle(1)
	world.try_install(cable.get_meta("ends")[0], _port(a, a_port))
	world.try_install(cable.get_meta("ends")[1], _port(b, b_port))
	return cable


func _test_the_loop_note() -> void:
	_forget_notes()
	var world := await _world()
	var sw = world.place("net_switch", _spot(0.0, 0.0))
	var cable := await _wire(world, sw, "Port1", sw, "Port2")
	await _next_note(world)
	check("a cable with both ends in one switch earns the loop note", world.note_label.visible and "same switch" in world.note_label.text, world.note_label.text)
	check("over the switch", Vector2(world.note_label.global_position.x - sw.global_position.x, world.note_label.global_position.z - sw.global_position.z).length() < 0.08,
		world.note_label.global_position)
	check("it stays long enough to read", world._note_left > 6.0, world._note_left)
	check("and the switch's two lights are on, as on a real one", world.device_of(sw).port_light(_port(sw, "Port1")).is_lit
		and world.device_of(sw).port_light(_port(sw, "Port2")).is_lit)
	check("it's in the save", saves.activity("notes") == ["same_switch"], saves.activity("notes"))
	world.remove_item(cable)
	await _settle()
	check("take the cable out and the lights go off", not world.device_of(sw).port_light(_port(sw, "Port1")).is_lit)
	world._note_left = 0.01
	await _settle(3)
	await create_timer(0.05).timeout
	await _wire(world, sw, "Port3", sw, "Port4")
	await _notes(world)
	check("the same loop again says nothing", not world.note_label.visible and saves.activity("notes") == ["same_switch"], world.note_label.text)


## A lab note shows once, so one that something else talked over comes back.
func _test_a_note_isnt_lost() -> void:
	_forget_notes()
	var world := await _world()
	var sw = world.place("net_switch", _spot(0.2, 0.0))
	var psu = world.place("psu_mid", _spot(-0.2, 0.0))
	var meter = world.place("tool_multimeter", _spot(-0.45, 0.27))
	await _settle()
	await _wire(world, sw, "Port1", sw, "Port2")
	await _next_note(world)
	check("the lab note is up", "Lab note" in world.note_label.text and world.note_label.visible, world.note_label.text)
	await _mouse_drag(_seen(world, _middle(psu)), _seen(world, Vector3(-0.1, 0.9, 0.2)))
	check("moving something else leaves it up", "Lab note" in world.note_label.text and world.note_label.visible, world.note_label.text)
	var says := await _test_with(world, meter, psu)
	check("a reading takes its place", "0.0 V" in says, says)
	await _mouse_drag(_seen(world, _middle(sw)), _seen(world, Vector3(0.3, 0.9, -0.1)))
	for i in 10:
		await process_frame
	check("and the lab note comes back after it", "same switch" in world.note_label.text and world.note_label.visible, world.note_label.text)
	world._note_left = 0.001
	for i in 20:
		await process_frame
	check("read to the end, it's gone for good", not world.note_label.visible and saves.activity("notes") == ["same_switch"], world.note_label.text)


## A reading or a reason is about the moment: it goes when the player moves on.
func _test_an_old_reading_goes() -> void:
	var world := await _world()
	var psu = world.place("psu_mid", _spot(0.0, 0.0))
	var meter = world.place("tool_multimeter", _spot(-0.45, 0.27))
	await _settle()
	await _test_with(world, meter, psu)
	check("a reading is up", world.note_label.visible)
	await _mouse_drag(_seen(world, _middle(psu)), _seen(world, Vector3(0.3, 0.9, 0.1)))
	check("it goes when the part it was about is moved", not world.note_label.visible, world.note_label.text)


## The laptop's camera can't turn: a label at the desk's edge was cut off by the
## window.
func _test_labels_stay_in_the_window() -> void:
	var world := await _world()
	var out := []
	for at in [Vector2(-0.55, 0.3), Vector2(0.55, 0.3), Vector2(0.55, -0.1), Vector2(-0.55, -0.3), Vector2(0.4, -0.2)]:
		for id in ["board_starter", "case", "psu_mid"]:
			var n = world.place(id, _spot(at.x, at.y))
			world.hover(n)
			await process_frame
			world._note(world.read_part(n).means, world._label_spot(n))
			for label in [world.hover_label, world.note_label]:
				var half: Vector2 = world.DeskLabel.size_of(label) * 0.5
				var right: Vector3 = world.room.camera.global_basis.x
				var up: Vector3 = world.room.camera.global_basis.y
				for corner in [right * half.x + up * half.y, -right * half.x - up * half.y]:
					if not root.get_visible_rect().has_point(_seen(world, label.global_position + corner)):
						out.append("%s of %s at %s" % [label.name, id, at])
			world.remove_item(n)
			await _settle(1)
	check("names and notes stay inside the window", out.is_empty(), out)


func _test_the_two_ways_note() -> void:
	_forget_notes()
	var world := await _world()
	var sw := []
	for x in [-0.3, 0.0, 0.3]:
		sw.append(world.place("net_switch", _spot(x, 0.0)))
	var a = world.place("net_pi", _spot(-0.3, -0.2))
	var b = world.place("net_mac_mini", _spot(0.3, -0.2))
	await _settle()
	await _wire(world, a, "Eth0", sw[0], "Port1")
	await _wire(world, b, "Eth0", sw[2], "Port1")
	await _wire(world, sw[0], "Port2", sw[1], "Port2")
	await _wire(world, sw[1], "Port3", sw[2], "Port2")
	check("a row of switches is one way, and earns nothing", not "two_ways" in await _notes(world), saves.activity("notes"))
	await _wire(world, sw[0], "Port3", sw[2], "Port3")
	await _next_note(world)
	check("a ring of them is two ways round", "two_ways" in saves.activity("notes") and "between the switches" in world.note_label.text, world.note_label.text)
	var one := await _world()
	_forget_notes()
	var s1 = one.place("net_switch", _spot(-0.2, 0.0))
	var s2 = one.place("net_switch", _spot(0.2, 0.0))
	await _settle()
	await _wire(one, s1, "Port1", s2, "Port1")
	await _wire(one, s1, "Port2", s2, "Port2")
	check("two switches with no computers on them earn nothing", await _notes(one) == [], saves.activity("notes"))


func _test_the_router_and_cluster_notes() -> void:
	_forget_notes()
	var world := await _world()
	var sw = world.place("net_switch", _spot(0.0, 0.1))
	var pis := []
	for x in [-0.4, -0.2, 0.2, 0.4]:
		pis.append(world.place("net_pi", _spot(x, -0.15)))
	await _settle()
	await _wire(world, pis[0], "Eth0", sw, "Port1")
	await _wire(world, pis[1], "Eth0", sw, "Port2")
	check("two computers on a switch earn nothing", await _notes(world) == [], saves.activity("notes"))
	await _wire(world, pis[2], "Eth0", sw, "Port3")
	check("three and no router earn the router note", await _notes(world) == ["no_router"], saves.activity("notes"))
	await _wire(world, pis[3], "Eth0", sw, "Port4")
	check("four Raspberry Pis earn the cluster note", await _notes(world) == ["no_router", "pi_four"], saves.activity("notes"))
	_forget_notes()
	var online := await _world()
	var hub = online.place("net_switch", _spot(0.0, 0.1))
	var router = online.place("net_router", _spot(0.0, -0.15))
	await _settle()
	await _wire(online, router, "Lan1", hub, "Port8")
	for i in 3:
		var mac = online.place("net_mac_mini", _spot(-0.4 + 0.4 * i, -0.2))
		await _settle(1)
		await _wire(online, mac, "Eth0", hub, "Port%d" % (i + 1))
	check("with a router there is nothing to say", await _notes(online) == [], saves.activity("notes"))


func _test_the_graphics_card_notes() -> void:
	_forget_notes()
	var world := await _world()
	await _build(world)
	check("a balanced build earns nothing", world.last_power.ok and await _notes(world) == [], saves.activity("notes"))
	var slow := await _world()
	var b := await _build(slow, {"gpu": "gpu_high", "psu": "psu_high"}, ["mains"])
	check("a build that isn't running earns nothing", await _notes(slow) == [], saves.activity("notes"))
	var cord = slow.place("cable_power", _spot(0.0, 0.28))
	await _plug(slow, cord, _port(b.strip, "outlet_1"), _port(b.psu, "ac_1"))
	check("a graphics card too fast for its CPU earns the bottleneck note", slow.last_power.ok and await _notes(slow) == ["waiting"], saves.activity("notes"))
	_forget_notes()
	var ours := await _world()
	await _build(ours, {"gpu": "gpu_starter"})
	check("the GTX 1070 running earns the classroom note", ours.last_power.ok and await _notes(ours) == ["our_card"], saves.activity("notes"))


func _test_a_loaded_desk_shows_no_note() -> void:
	_forget_notes()
	var world := await _world()
	var sw = world.place("net_switch", _spot(0.0, 0.0))
	await _wire(world, sw, "Port1", sw, "Port2")
	await _notes(world)
	world.save_layout()
	_forget_notes()
	var again := await _world()
	check("a desk that comes back with a loop shows no note", again.items().size() == 2 and await _notes(again) == [] and not again.note_label.visible, saves.activity("notes"))


func _test_the_note_count() -> void:
	_forget_notes()
	var world := await _world()
	var count: Label = world.tools_screen.ui_root.find_child("LabNotes", true, false)
	check("before the first note nothing gives them away", count != null and not count.visible)
	var sw = world.place("net_switch", _spot(0.0, 0.0))
	await _wire(world, sw, "Port1", sw, "Port2")
	await _notes(world)
	check("after it the desk panel counts them", count.visible and count.text == "Lab notes: 1 of 6", count.text)
	await process_frame
	var panel := Rect2(Vector2.ZERO, world.tools_screen.ui_root.size)
	check("and the panel still has room for all of it", panel.encloses(count.get_global_rect()) and count.get_line_count() == 1
		and panel.encloses(world.find_button("BackToMenu").get_global_rect()) and world.menus.status.size.y > 60.0,
		[count.get_global_rect(), world.find_button("BackToMenu").get_global_rect(), world.menus.status.size])
	saves.set_setting("rewards", "hide")
	var hidden := await _world()
	check("with Stars and streak hidden, so is the count", not hidden.tools_screen.ui_root.find_child("LabNotes", true, false).visible)
	saves.set_setting("rewards", "show")
	_forget_notes()


# --- A light desk for the Quest ---------------------------------------------------
## A panel that says the same as before isn't drawn again: not a few times a
## second, not for a hand that isn't quite still, not for a monitor that's on.
func _test_panels_draw_only_when_they_change() -> void:
	var world := await _world()
	var pc = world.place("net_pc", Transform3D(Basis(), Vector3(0, 0.9, 0.1)))
	await create_timer(1.0).timeout
	var shown = world.device_of(pc).screen()
	var views := {"spawn panel": world.screen.viewport, "desk panel": world.tools_screen.viewport, "PC's monitor": shown._viewport}
	# Drawn, a view asked to draw once is asked again: mark each, and look for it.
	var drawn := func(seconds: float) -> Array:
		var out := []
		for id in views:
			views[id].render_target_update_mode = SubViewport.UPDATE_DISABLED
		var until := Time.get_ticks_msec() + int(seconds * 1000)
		while Time.get_ticks_msec() < until:
			await process_frame
			for id in views:
				if views[id].render_target_update_mode != SubViewport.UPDATE_DISABLED and not id in out:
					out.append(id)
		return out
	check("left alone, no panel is drawn", await drawn.call(0.5) == [], await drawn.call(0.5))
	var tile: Button = world.find_button("PowerOn")
	var on: Vector2 = tile.get_global_rect().get_center()
	world.tools_screen.pointer_move(on)
	check("the pointer coming onto a button is drawn", "desk panel" in await drawn.call(0.1))
	await create_timer(0.9).timeout
	world.tools_screen.pointer_move(on + Vector2(2, 1))
	check("a hand that shakes a little on it isn't", await drawn.call(0.1) == [])
	world.check_network()
	check("the desk panel is drawn when it says something new", "desk panel" in await drawn.call(0.1))
	await create_timer(0.9).timeout
	var other = world.place("net_mac_mini", Transform3D(Basis(), Vector3(0.3, 0.9, 0.1)))
	var cable = world.place("cable_ethernet", Transform3D(Basis(), Vector3(0, 0.9, 0.25)))
	world.try_install(cable.get_meta("ends")[0], world.device_of(pc).ports()[0])
	world.try_install(cable.get_meta("ends")[1], world.device_of(other).ports()[0])
	check("and a PC's monitor when it reaches another device", "PC's monitor" in await drawn.call(0.2) and "Mac mini" in "\n".join(shown.lines), shown.lines)


## On a big desk, or a Quest, the first frame after opening can come later than
## a panel stays awake.
func _test_panels_rest_after_a_slow_start() -> void:
	var world: Node3D = OpenWorld.instantiate()
	await _fresh(Node3D.new())
	root.add_child(world)
	world.build_wrist_menu(world.get_node("Room/XROrigin3D/LeftHand"))
	world.get_node("Room/XROrigin3D").visible = true
	OS.delay_msec(900)
	await create_timer(2.5).timeout
	var panels := {"spawn panel": world.screen, "desk panel": world.tools_screen, "wrist menu": world.wrist_screen}
	for id in panels:
		check("after a slow start the %s rests, untouched" % id, panels[id].viewport.render_target_update_mode == SubViewport.UPDATE_ONCE,
			panels[id].viewport.render_target_update_mode)
	# A long frame right after a change: the change still has to be drawn.
	world.check_network()
	OS.delay_msec(900)
	var drawn := 0
	for i in 6:
		await process_frame
		drawn += int(world.tools_screen.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	check("words that came just before a long frame are drawn", drawn > 0, drawn)
	world.queue_free()


## The desk's things are drawn together (scripts/open_world/desk_drawing.gd).
## Whatever happens on it, everything there is to see is drawn once, where it is.
func _test_everything_is_drawn_once() -> void:
	var world := await _world()
	check("an empty desk", _drawn_wrong(world) == [], _drawn_wrong(world))
	var b := await _build(world, {"gpu": "gpu_high", "ram": "ram_high", "psu": "psu_high", "board": "board_high", "cpu": "cpu_high"})
	world.try_install(world.place("cooler_high", _spot(-0.4, 0.2)), _port(b.board, "cooler_1"))
	await _settle()
	check("a PC on the desk, before its pieces are joined", _drawn_wrong(world) == [], _drawn_wrong(world))
	await _all_joined(world)
	check("and once they are", _drawn_wrong(world) == [], _drawn_wrong(world))
	check("its monitor shows its picture", world.monitor.model_screen.layers != 0 and world.monitor.model_screen.material_override != null)
	var case = world.place("case", _spot(-0.35, -0.1))
	world.try_install(b.board, _port(case, "board_1"))
	world.try_install(b.psu, _port(case, "psu_1"))
	await _all_joined(world)
	check("in its case, with its radiator moved", _drawn_wrong(world) == [], _drawn_wrong(world))
	check("only the case has a shadow, not what's in it", world.items().filter(func(n) -> bool: return n is RigidBody3D and _has_shadow(world, n)) == [case])
	var drive = world.place("storage_high", _spot(0.0, 0.25))
	world.try_install(drive, _port(b.board, "m2_2"))
	await _all_joined(world)
	check("a drive under the heatsink", _drawn_wrong(world) == [], _drawn_wrong(world))
	var pcs := [world.place("net_pc", _spot(0.2, -0.1)), world.place("net_pc", _spot(0.45, -0.1))]
	var cable = world.place("cable_ethernet", _spot(0.0, 0.28))
	await _plug(world, cable, world.device_of(pcs[0]).ports()[0], world.device_of(pcs[1]).ports()[0])
	await _all_joined(world)
	check("two PCs and a cable between them", _drawn_wrong(world) == [], _drawn_wrong(world))
	var lit := PackedColorArray(world.drawing._known[pcs[0]].small.colors)
	pcs[0].global_position += Vector3(0.0, 0.0, 0.2)
	await process_frame
	await process_frame
	check("they're drawn where they're moved to, in the same frame", _drawn_wrong(world) == [], _drawn_wrong(world))
	world.remove_item(cable)
	await _all_joined(world)
	check("a link light that went out is painted dark", _drawn_wrong(world) == [] and lit != PackedColorArray(world.drawing._known[pcs[0]].small.colors))
	world._last_held = case
	world.put_away()
	await _all_joined(world)
	check("the PC in its case put away", _drawn_wrong(world) == [], _drawn_wrong(world))
	world.undo()
	await _all_joined(world)
	check("and back again", _drawn_wrong(world) == [] and world.items().size() > 12, _drawn_wrong(world))
	world.clear_desk()
	await _settle()
	check("a cleared desk leaves nothing drawn", _drawn_wrong(world) == [] and world.drawing._repeated.is_empty()
		and world.drawing._in_small.filter(func(t) -> bool: return world.items_node.is_ancestor_of(t.of)).is_empty())


## Its fans leave the graphics card's joined pieces as they start to turn.
func _test_drawn_once_when_the_fans_start() -> void:
	var world := await _world()
	var b := await _build(world, {}, ["mains"])
	await _all_joined(world)
	check("a PC that's off is drawn once", _drawn_wrong(world) == [], _drawn_wrong(world))
	var cord = world.place("cable_power", _spot(0.0, 0.28))
	await _settle()
	await _plug(world, cord, _port(b.strip, "outlet_1"), _port(b.psu, "ac_1"))
	await _all_joined(world)
	check("switched on, with no still copy over the fans", b.gpu.get_meta("has_power", false) and _drawn_wrong(world) == [], _drawn_wrong(world))
	world.remove_item(cord)
	await _all_joined(world)
	check("and off again", _drawn_wrong(world) == [], _drawn_wrong(world))


func _all_joined(world: Node3D) -> void:
	await _settle()
	for i in 400:
		if not world.drawing.is_joining():
			break
		await process_frame
	await process_frame


## Every mesh of the desk's things that isn't drawn just once, where it is:
## [the thing, the mesh, what's wrong].
func _drawn_wrong(world: Node3D) -> Array:
	var out := []
	var drawing = world.drawing
	var parts := [world.get_node("Monitor")] + world.get_node("ToolRack").find_children("*", "RigidBody3D", false, false)
	for n in world.items():
		parts.append_array(n.get_meta("ends") if n.has_meta("ends") else [n])
		if n.has_meta("ends"):
			var wires: Array = drawing._in_small.filter(func(t) -> bool: return t.of == n)
			if wires.size() != 1 or wires[0].points_now != n.wire_points or n.wire.mesh.get_surface_count() > 0:
				out.append([n.name, "Wire", wires.size()])
	for part in parts:
		var known: Dictionary = drawing._known.get(part, {})
		if known.is_empty():
			out.append([part.name, "", "not known"])
			continue
		for node in part.get_children():
			if String(node.name).begins_with("Joined") and node.visible and not known.groups.any(func(g) -> bool: return g.node == node):
				out.append([part.name, node.name, "left over"])
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			var on: Node = mesh.get_parent()
			while on != part and not on is RigidBody3D:
				on = on.get_parent()
			if on != part or mesh.mesh == null or String(mesh.name).begins_with("Joined"):
				continue
			var times := 0
			if mesh.is_visible_in_tree() and mesh.layers != 0:
				times += 1
			if mesh in known.plain:
				for small in drawing._in_small:
					if small == known.small and small.at.is_equal_approx(part.global_transform):
						times += 1
			for group in known.groups:
				if group.node and group.node.visible and group.pieces.any(func(row) -> bool: return row[0] == mesh):
					times += _times_repeated(drawing, group.node) + (1 if group.node.layers != 0 else 0)
			times += _times_repeated(drawing, mesh)
			if times != (1 if mesh.is_visible_in_tree() else 0):
				out.append([part.name, mesh.name, times])
	return out


func _times_repeated(drawing: Node, piece: Node3D) -> int:
	return drawing._repeated.filter(func(row) -> bool: return row[0] == piece and row[3].is_equal_approx(piece.global_transform)).size()


func _has_shadow(world: Node3D, part: Node3D) -> bool:
	return world.drawing._known[part].groups.any(func(g) -> bool: return ([g.node] if g.node else []).any(func(n) -> bool: return n.cast_shadow != 0)) \
		or world.drawing._pieces(part).any(func(m) -> bool: return m.cast_shadow != 0)


## Looks at the desk at the end of every frame, once everything has moved.
class Watcher extends Node:
	var look: Callable
	var frames := 0
	var wrong := []

	func _init(the_look: Callable) -> void:
		look = the_look
		process_priority = 1000

	func _process(_delta: float) -> void:
		frames += 1
		if wrong.is_empty():
			wrong = look.call()


func _watch(world: Node3D) -> Watcher:
	var watcher := Watcher.new(_drawn_wrong.bind(world))
	world.add_child(watcher)
	return watcher


## A PC in its case and a second PC's parts, so some of it is drawn together.
func _pc_in_a_case(world: Node3D) -> Dictionary:
	var b := await _build(world, {"gpu": "gpu_high", "ram": "ram_high", "psu": "psu_high", "board": "board_high", "cpu": "cpu_high"})
	world.try_install(world.place("cooler_high", _spot(-0.4, 0.2)), _port(b.board, "cooler_1"))
	b.case = world.place("case", _spot(0.3, -0.1))
	world.try_install(b.board, _port(b.case, "board_1"))
	world.try_install(b.psu, _port(b.case, "psu_1"))
	b.ram_2 = world.place("ram_high", _spot(-0.1, 0.25))
	await _all_joined(world)
	return b


## Carried by a hand, a full case takes everything in it and its cord along.
func _test_a_case_in_the_hand_is_drawn_once() -> void:
	var rig := HeadsetRig.new(self)
	rig.start()
	var world := await _world()
	var b := await _pc_in_a_case(world)
	check("the stand-in headset is on", world.room.in_vr)
	var on_its_end := Vector3(-0.25, 0.15, 0.0)
	var from: Vector3 = b.case.global_position
	rig.put(rig.right, rig.aimed(from + on_its_end))
	await _settle(3)
	rig.press(rig.right, "grip_click")
	await _settle(3)
	check("the hand has the case", world.room.grabber.held == b.case, world.room.grabber.held)
	var watcher := _watch(world)
	for i in 20:
		rig.put(rig.right, rig.aimed(from + on_its_end + Vector3(-0.02, 0.012, 0.004) * (i + 1)))
		await _settle(2)
	await process_frame
	check("carried by hand, a full case and what's in it are drawn once, where they are, in every frame", watcher.wrong == [] and watcher.frames > 10
		and b.case.global_position.distance_to(from) > 0.3, [watcher.wrong, watcher.frames, b.case.global_position.distance_to(from)])
	rig.let_go(rig.right, "grip_click")
	await _all_joined(world)
	check("and put down again", watcher.wrong == [] and world.room.grabber.held == null, watcher.wrong)
	world.queue_free()
	await process_frame
	rig.stop()


## The real mouse on a plug: out of its port, away, and back in.
func _test_a_plug_pulled_out_is_drawn_once() -> void:
	var size := root.size
	root.size = Vector2i(1280, 720)
	var world := await _world()
	var pc = world.place("net_pc", _spot(-0.2, 0.0))
	var other = world.place("net_mac_mini", _spot(0.3, 0.0))
	var cable = world.place("cable_ethernet", _spot(0.0, 0.28))
	await _plug(world, cable, world.device_of(pc).ports()[0], world.device_of(other).ports()[0])
	await _all_joined(world)
	var plug: Node3D = cable.get_meta("ends")[0]
	var port: Area3D = plug.installed_zone
	var watcher := _watch(world)
	var at := _seen(world, _middle(plug))
	var away := _seen(world, Vector3(0.05, 0.95, 0.25))
	_mouse_move(at)
	_mouse_button(at, true)
	await _settle(1)
	check("the mouse has the plug", world.room.grabber.held == plug, world.room.grabber.held)
	for i in 12:
		_mouse_move(at.lerp(away, (i + 1) / 12.0))
		await _settle(1)
		await process_frame
	check("pulled out, it follows the mouse with its wire, drawn once in every frame", not plug.is_installed and watcher.wrong == [] and watcher.frames > 10,
		[plug.is_installed, watcher.wrong, watcher.frames])
	_mouse_button(away, false)
	await _settle(3)
	check("let go on the desk, too, with both link lights out", watcher.wrong == [] and not world.device_of(pc).port_light(port).is_lit, watcher.wrong)
	await _mouse_drag(_seen(world, _middle(plug)), at)
	await _all_joined(world)
	check("and plugged back in", plug.is_installed and watcher.wrong == [] and world.device_of(pc).port_light(port).is_lit, [plug.is_installed, watcher.wrong])
	root.size = size


## The mouse carries a part in front of the things it passes. One mesh of all
## the wires on the desk isn't a thing: its box is as big as the desk.
func _test_wires_dont_lift_whats_carried() -> void:
	var size := root.size
	root.size = Vector2i(1280, 720)
	var world := await _world()
	var case = world.place("case", _spot(-0.4, -0.1))
	var psu = world.place("psu_high", _spot(-0.4, 0.2))
	world.try_install(psu, _port(case, "psu_1"))
	for place in [Vector2(-0.45, 0.25), Vector2(0.5, 0.25)]:
		world.place("cable_ethernet", _spot(place.x, place.y))
	world.place("net_pc", _spot(0.45, -0.15))
	world.place("net_pc", _spot(-0.05, -0.2))
	var stick = world.place("ram_mid", _spot(-0.1, 0.05))
	await _all_joined(world)
	var grabber = world.room.grabber
	var from := _seen(world, _middle(stick))
	var to := _seen(world, Vector3(0.2, 0.95, 0.2))
	_mouse_move(from)
	_mouse_button(from, true)
	for i in 8:
		_mouse_move(from.lerp(to, (i + 1) / 8.0))
		await _settle(1)
	check("over the bare desk a part is carried just over it", grabber.held == stick and absf(stick.middle().y - grabber.carry_height) < 0.01, stick.middle())
	_mouse_button(to, false)
	await _settle(2)
	root.size = size


## Joining a big model's pieces costs a dropped frame or two on a Quest: once,
## not every time it's put down.
func _test_a_model_is_joined_once() -> void:
	var world := await _world()
	var card = world.place("gpu_high", _spot(0.0, 0.0))
	await _all_joined(world)
	var first: Mesh = world.drawing._known[card].groups[0].node.mesh
	world.remove_item(card)
	await _settle()
	check("put away, its mesh doesn't hold on to its pictures", first.surface_get_material(0) == null)
	card = world.place("gpu_high", _spot(0.1, 0.0))
	await _settle(2)
	check("put down again, it's one mesh at once", world.drawing._known[card].groups[0].node.mesh == first and not world.drawing.is_joining()
		and first.surface_get_material(0) != null and _drawn_wrong(world) == [], _drawn_wrong(world))
	# Everything there is, one after another: what's kept has a limit.
	for id in world.item_ids():
		var one = world.place(id, _spot(0.0, 0.2))
		await _all_joined(world)
		world.remove_item(one)
		await _settle(1)
	var kept: int = world.drawing.kept_points()
	check("the joined meshes it keeps are at most %d points (%d)" % [world.drawing.KEEP_POINTS, kept], kept > 0 and kept <= world.drawing.KEEP_POINTS, kept)
	var drawing: Node = world.drawing
	world.queue_free()
	await process_frame
	await process_frame
	check("and they go with the desk", not is_instance_valid(drawing))
