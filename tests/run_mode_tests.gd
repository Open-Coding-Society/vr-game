extends SceneTree
## Checks for the Phase 2 game modes: the cables, the "Set up a pre-built PC"
## missions (Story IRL Act 1) and "Build your own PC". Run from the project
## folder:
##
##   godot --headless --script res://tests/run_mode_tests.gd
##
## Exit code 0 means every check passed. Like tests/run_tests.gd, the tests
## load real scenes, move parts the way a grabber does and step physics, so
## the SnapZones see the overlaps exactly as in the game.

const Cable := preload("res://scenes/parts/cable.tscn")
const Unbox := preload("res://scenes/setup_pc/unbox.tscn")
const ConnectPeripherals := preload("res://scenes/setup_pc/connect_peripherals.tscn")
const PowerOn := preload("res://scenes/setup_pc/power_on.tscn")
const GoOnline := preload("res://scenes/setup_pc/go_online.tscn")
const PartsShelf := preload("res://scenes/build_pc/parts_shelf.tscn")
const BuildYourOwn := preload("res://scenes/build_pc/build_your_own.tscn")
const MonitorScreen := preload("res://scripts/parts/monitor_screen.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const Mission := preload("res://scripts/missions/mission.gd")
const PartsCatalog := preload("res://scripts/parts/parts_catalog.gd")
const Compatibility := preload("res://scripts/parts/compatibility.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const SnapZone := preload("res://scripts/snap_zone.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")
const PortChecks := preload("res://tests/port_checks.gd")
const TrainingManagerScript := preload("res://scripts/training_manager.gd")

## Nodes under the root that stay between tests.
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService", &"Sfx"]

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Missions finished here would be recorded in the player's real save; use a
	# throwaway file instead.
	var saves := root.get_node_or_null("SaveService")
	if saves:
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_save.json"))
		# Nor does a best time from the last run count in this one.
		saves.profile = saves.new_profile()
	manager = root.get_node_or_null("TrainingManager")
	if manager == null:
		manager = TrainingManagerScript.new()
		manager.name = "TrainingManager"
		root.add_child(manager)
	for test in _tests():
		manager.use_registry(ModuleRegistry.load_from())
		manager.now_ms = Time.get_ticks_msec
		manager.auto_advance = false
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func _tests() -> Array:
	return [_test_cable_wire_follows_its_ends, _test_wire_leaves_a_plug_by_its_back, _test_wire_can_end_beside_its_plug, _test_two_cables_are_two_lines, _test_cable_end_fits_its_port_only,
		_test_cable_requires_order, _test_cable_fixed_to_a_device,
		_test_setup_pc_is_in_the_registry, _test_unbox_perfect_run, _test_unbox_wrong_spot,
		_test_connect_perfect_run, _test_connect_wrong_ports, _test_long_title_fits_the_panel,
		_test_cable_fixed_at_both_ends, _test_registry_checks_on_complete, _test_monitor_screen_boot,
		_test_power_wall_goes_last, _test_power_on_boots, _test_boot_needs_a_monitor_screen,
		_test_go_online, _test_go_online_other_way_round, _test_pads_are_drawn_under_the_names, _test_no_plain_box_stands_in_for_a_model,
		_test_parts_catalog_loads, _test_parts_catalog_catches_mistakes, _test_rule_cpu_socket,
		_test_rule_ram_type, _test_rule_storage_slot, _test_rule_gpu_plug, _test_rule_enough_power,
		_test_rules_by_name, _test_matching_builds_pass, _test_every_build_matches_the_facts, _test_balanced_builds,
		_test_shelf_parts_load_their_specs, _test_shelf_layout, _test_part_variants,
		_test_bonus_points, _test_swappable_zone, _test_zone_compat_rule, _test_registry_checks_slot_rules,
		_test_registry_catalog_parts, _test_panel_body_size, _test_long_lists_are_cut_short,
		_test_monitor_screen_message, _test_build_scene, _test_build_board_goes_first,
		_test_build_matching_tiers_boot, _test_build_parts_that_do_not_fit, _test_build_power_rules,
		_test_build_swapping_the_board, _test_build_monitor_says_why, _test_build_balanced_bonus,
		_test_build_results_card, _test_big_parts_are_grabbed_by_the_middle,
		_test_build_is_frozen_once_it_boots, _test_finished_mission_takes_no_more_parts,
		_test_swap_empties_the_whole_chain, _test_cable_keeps_its_plugs_when_it_comes_back,
		_test_mistyped_variant_is_a_mission_problem, _test_monitor_text_is_in_the_registry,
		_test_build_near_misses_on_the_board, _test_build_parts_land_on_the_board_model,
		_test_part_tags_can_be_read, _test_part_tags_say_what_fits, _test_built_parts_can_be_pulled_out, _test_the_long_slots_are_told_by_place, _test_installed_parts_hide_their_tags, _test_seated_cards_stay_over_the_case,
		_test_a_memory_kit_fills_two_slots,
		_test_panel_draws_real_steps, _test_panel_title_row, _test_panel_hint_box, _test_panel_miss_fades,
		_test_panel_success_screen, _test_success_panel_fits_every_mission, _test_success_panel_can_be_left_at_once,
		_test_success_panel_counts_down, _test_a_new_player_is_told_the_controls, _test_the_last_lines_are_big_enough_to_read,
		_test_panel_notes_keep_their_brackets, _test_no_title_is_cut, _test_panel_long_checklists_fit,
		_test_panel_draws_only_when_it_changes, _test_panel_keeps_its_rows, _test_panel_corners_are_clear,
		_test_parts_have_prices_and_numbers, _test_build_stats_come_from_the_parts, _test_challenges_judge_builds,
		_test_every_challenge_has_a_choice,
		_test_registry_reads_challenges, _test_monitor_shows_the_stats, _test_challenge_mission_plays,
		_test_monitor_and_keyboard_are_the_ocs_models, _test_act1_ports_are_the_models_own,
		_test_wrong_ports_that_teach, _test_grabbing_never_reaches_the_back_button,
		_test_monitor_turns_to_face_the_player, _test_diagnose_screen_shows_the_fault,
		_test_photo_opens_on_the_screen, _test_nothing_covers_the_instructions,
		_test_power_cable_ends_in_the_power_supply, _test_parts_in_the_wrong_socket,
		_test_names_can_be_read_at_the_end, _test_hints_start_with_what_to_do,
		_test_opening_a_pc_is_taught_safely, _test_missed_challenge_can_be_tried_again,
		_test_build_results_fit_the_panel,
		_test_the_pc_wakes_up, _test_reduce_motion_keeps_the_fans_still, _test_only_the_build_wakes_up,
		_test_the_word_power_is_the_button, _test_the_power_strip_has_one_name, _test_a_click_presses_the_power_button,
		_test_the_power_buttons_text_says_click, _test_success_panel_has_stars,
		_test_success_panel_has_your_best_time, _test_success_panel_says_an_act_is_complete, _test_success_panel_leads_to_the_ending,
		_test_wires_hang_by_their_length, _test_desk_wires_go_round_things, _test_wires_stay_off_the_keyboard, _test_a_seated_player_reads_the_panel, _test_the_desks_words_are_big_enough, _test_build_parts_are_one_size, _test_an_ssd_on_the_board_has_a_name, _test_every_slot_takes_a_part_held_upright, _test_a_filled_slots_mark_goes_away, _test_the_build_shows_whats_in,
		_test_sorted_jobs_keep_their_names, _test_a_held_shelf_part_can_be_read]


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


## Clears the last test's nodes, then adds `node` under the root.
func _fresh(node: Node) -> Node:
	for child in root.get_children():
		if not child.name in AUTOLOADS:
			child.queue_free()
	await process_frame
	root.add_child(node)
	await _settle()
	return node


func _settle(frames := 3) -> void:
	for i in frames:
		await physics_frame


## Picks a part up, carries it to `to` and lets go, as a grabber does.
func _carry_and_drop(part: GrabbablePart, to: Vector3) -> void:
	part.grab()
	part.global_position = to
	await _settle()
	part.drop()
	await _settle()


## Where a slot's part goes: the place the player sees and aims at.
func _over(mission: Node3D, slot_path: String) -> Vector3:
	return mission.get_node(slot_path).snap_transform().origin


## The real input path, as the mouse does it: press on the part through the
## camera, carry it until the cursor is on `to`, let go. The press is on the
## middle of the part's grab shape, moved by `press` for a part that is partly
## under another.
func _drag(mission: Node3D, part_path: String, to: Vector3, press := Vector3.ZERO) -> void:
	var part: GrabbablePart = mission.get_node(part_path)
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	var middle: Vector3 = (part.get_node("CollisionShape3D") as Node3D).global_position + press
	if grabber.try_grab_at(camera.unproject_position(middle)) != part:
		check("pressing on %s through the camera picks it up" % part_path, false)
		return
	grabber.carry_to(camera.unproject_position(to))
	await _settle()
	grabber.release()
	await _settle()


## Drags each [part, slot] pair in turn.
func _drag_all(mission: Node3D, pairs: Array) -> void:
	for pair in pairs:
		await _drag(mission, pair[0], _over(mission, pair[1]))


## A port made in code: a SnapZone at `at` that takes parts of `type`.
func _port(parent: Node3D, port_name: String, type: String, at: Vector3) -> SnapZone:
	var zone := Area3D.new()
	zone.set_script(SnapZone)
	zone.name = port_name
	zone.position = at
	zone.accepts = StringName(type)
	zone.display_name = port_name
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.06, 0.06, 0.06)
	shape.shape = box
	zone.add_child(shape)
	parent.add_child(zone)
	return zone


## A bench with one cable whose two ends are both of `type`.
func _bench_with_cable(type: String) -> Array:
	var bench := Node3D.new()
	bench.name = "Bench"
	var cable := Cable.instantiate()
	cable.end_a_position = Vector3(-0.2, 0.0, 0.0)
	cable.end_b_position = Vector3(0.2, 0.0, 0.0)
	bench.add_child(cable)
	await _fresh(bench)
	for end_name in ["EndA", "EndB"]:
		var end: GrabbablePart = cable.get_node(end_name)
		end.part_type = StringName(type)
	return [bench, cable]


# ---- Step 1: cables ----

func _test_cable_wire_follows_its_ends() -> void:
	var made := await _bench_with_cable("hdmi")
	var cable: Node3D = made[1]
	var a: GrabbablePart = cable.get_node("EndA")
	var b: GrabbablePart = cable.get_node("EndB")
	check("a cable's ends start where the scene put them, and that is their home",
		a.global_position.is_equal_approx(Vector3(-0.2, 0, 0)) and b.home_transform.origin.is_equal_approx(Vector3(0.2, 0, 0)),
		"%s %s" % [a.global_position, b.home_transform.origin])
	await process_frame
	var wire: MeshInstance3D = cable.get_node("Wire")
	var ends: Array = cable.wire_ends()
	check("the wire runs from one plug to the other", cable.wire_point(0.0).is_equal_approx(ends[0]) and cable.wire_point(1.0).is_equal_approx(ends[1])
		and _wire_reaches(wire, ends), "%s %s" % [wire.global_position, wire.get_aabb()])
	var drawn := [0]
	wire.mesh.changed.connect(func() -> void: drawn[0] += 1)
	for i in 3:
		await process_frame
	check("a cable that lies still isn't drawn again", drawn[0] == 0, drawn[0])
	b.grab()
	b.global_position = Vector3(0.2, 0.3, 0.4)
	await process_frame
	await process_frame
	check("carrying one plug stretches the wire after it",
		drawn[0] > 0 and _wire_reaches(wire, cable.wire_ends()), wire.get_aabb())
	b.drop()


## True when the wire's mesh starts and ends at these two points (its corners
## are a wire's thickness off).
func _wire_reaches(wire: MeshInstance3D, ends: Array) -> bool:
	var box := wire.global_transform * wire.get_aabb()
	return ends.all(func(at) -> bool: return box.grow(0.001).has_point(at)) and box.get_longest_axis_size() < ends[0].distance_to(ends[1]) + 0.02


## Two cables between the same two devices are two lines, whichever way they
## run; and carrying one end round never makes the wire jump.
func _test_two_cables_are_two_lines() -> void:
	var bench := Node3D.new()
	bench.name = "Bench"
	var cables := []
	for i in 3:
		var cable := Cable.instantiate()
		cable.end_a_position = Vector3(-0.2, 0.0, 0.3 + 0.1 * i)
		cable.end_b_position = Vector3(0.2, 0.0, 0.3 + 0.1 * i)
		bench.add_child(cable)
		cables.append(cable)
	await _fresh(bench)
	for cable in cables:
		cable.get_node("EndA").part_type = &"hdmi"
		cable.get_node("EndB").part_type = &"hdmi"
	var left := Node3D.new()
	var right := Node3D.new()
	bench.add_child(left)
	bench.add_child(right)
	var close := []
	for turn in [0, 30, 60, 90, 135, 180, 270]:
		var ports := []
		for i in 3:
			# All on one line, as on two switches side by side.
			ports.append(_port(left, "A%d" % i, "hdmi", Vector3(-0.2 - 0.02 * i, 0, 0)))
			ports.append(_port(right, "B%d" % i, "hdmi", Vector3(0.2 + 0.02 * i, 0, 0)))
		bench.rotation_degrees.y = turn
		await _settle()
		for i in 3:
			# One of them the other way round.
			ports[i * 2 + (1 if i == 1 else 0)].judge(cables[i].get_node("EndA"))
			ports[i * 2 + (0 if i == 1 else 1)].judge(cables[i].get_node("EndB"))
		for i in 3:
			for j in i:
				var gap: float = cables[i].wire_point(0.5).distance_to(cables[j].wire_point(0.5))
				if not cables[i].is_plugged() or gap < 0.02:
					close.append("%d and %d at %d degrees: %.0f mm" % [i, j, turn, gap * 1000.0])
		for port in ports:
			port.eject_all()
			port.free()
	check("cables between the same two devices are at least 2 cm apart in the middle", close.is_empty(), "; ".join(close))
	bench.rotation_degrees.y = 0
	var b: GrabbablePart = cables[1].get_node("EndB")
	var jumped := 0.0
	cables[1]._beside = 1
	b.global_position = Vector3(0.2, 0.0, 0.0)
	var last: Vector3 = cables[1].wire_point(0.5) - b.global_position * 0.5
	for degree in 360:
		b.global_position = cables[1].get_node("EndA").global_position + Vector3(0.3, 0, 0).rotated(Vector3.UP, deg_to_rad(degree))
		var now: Vector3 = cables[1].wire_point(0.5) - b.global_position * 0.5
		if degree > 0:
			jumped = maxf(jumped, now.distance_to(last))
		last = now
	check("carried round in a circle, the wire's bow never jumps", jumped < 0.004, jumped)


func _test_wire_leaves_a_plug_by_its_back() -> void:
	# A plug in a real port can lie on its side. The wire starts at the plug's
	# back (its own up), so it doesn't come out of the plug's flank.
	var made := await _bench_with_cable("hdmi")
	var cable: Node3D = made[1]
	var a: GrabbablePart = cable.get_node("EndA")
	var lift: float = cable.wire_lift
	check("an upright plug's wire leaves it straight up", cable.wire_ends()[0].is_equal_approx(a.global_position + Vector3(0, lift, 0)), cable.wire_ends())
	a.rotation_degrees = Vector3(90, 0, 0)
	check("a plug lying in its port has its wire at its back, not above it",
		cable.wire_ends()[0].is_equal_approx(a.global_position + Vector3(0, 0, lift)), cable.wire_ends()[0] - a.global_position)
	var made_fixed := Node3D.new()
	made_fixed.rotation_degrees = Vector3(0, 0, -90)
	made_fixed.scale = Vector3.ONE * 3.0
	cable.add_child(made_fixed)
	cable._from = made_fixed
	check("the same for a fixed end, whatever its size",
		cable.wire_ends()[0].is_equal_approx(made_fixed.global_position + Vector3(lift, 0, 0)), cable.wire_ends()[0] - made_fixed.global_position)


func _test_wire_can_end_beside_its_plug() -> void:
	var made := await _bench_with_cable("hdmi")
	var cable: Node3D = made[1]
	var foot := Node3D.new()
	foot.position = Vector3(0.2, 0.0, -0.3)
	made[0].add_child(foot)
	var before: Array = cable.wire_ends()
	cable.lead_out(cable.get_node("EndB"), foot)
	check("a wire led out behind its device ends there, its other end unmoved",
		cable.wire_ends()[1].is_equal_approx(foot.global_position + Vector3(0, cable.wire_lift, 0)) and cable.wire_ends()[0] == before[0], cable.wire_ends())


func _test_cable_end_fits_its_port_only() -> void:
	var made := await _bench_with_cable("hdmi")
	var bench: Node3D = made[0]
	var cable: Node3D = made[1]
	var hdmi := _port(bench, "HdmiPort", "hdmi", Vector3(0.0, 0.0, -0.3))
	var usb := _port(bench, "UsbPort", "usb", Vector3(0.0, 0.0, 0.3))
	await _settle()
	var turned_away := [0]
	usb.rejected.connect(func(_zone, _part) -> void: turned_away[0] += 1)
	var a: GrabbablePart = cable.get_node("EndA")
	await _carry_and_drop(a, usb.global_position)
	check("an HDMI plug dropped on a USB port is turned away and goes home",
		turned_away[0] == 1 and not a.is_installed and a.global_position.is_equal_approx(a.home_transform.origin), a.global_position)
	await _carry_and_drop(a, hdmi.global_position)
	check("the same plug goes into an HDMI port", a.is_installed and hdmi.is_filled() and hdmi.installed_part == a)
	var b: GrabbablePart = cable.get_node("EndB")
	check("the other end is still free to plug in somewhere else", b.can_grab() and not b.is_installed)


func _test_cable_requires_order() -> void:
	var made := await _bench_with_cable("power")
	var bench: Node3D = made[0]
	var cable: Node3D = made[1]
	var inlet := _port(bench, "PowerIn", "power", Vector3(0.0, 0.0, -0.3))
	var wall := _port(bench, "WallSocket", "power", Vector3(0.0, 0.0, 0.3))
	wall.prerequisites.append(inlet)
	await _settle()
	var too_early := [0]
	wall.blocked.connect(func(_zone, _part) -> void: too_early[0] += 1)
	var a: GrabbablePart = cable.get_node("EndA")
	var b: GrabbablePart = cable.get_node("EndB")
	await _carry_and_drop(b, wall.global_position)
	check("the wall end is blocked while the device end is out", too_early[0] == 1 and not b.is_installed and not wall.is_filled())
	await _carry_and_drop(a, inlet.global_position)
	await _carry_and_drop(b, wall.global_position)
	check("once the device end is in, the wall end goes in", a.is_installed and b.is_installed and wall.is_filled())


func _test_cable_fixed_to_a_device() -> void:
	var bench := Node3D.new()
	bench.name = "Bench"
	var device := Node3D.new()
	device.name = "Keyboard"
	device.position = Vector3(-0.3, 0.0, 0.1)
	bench.add_child(device)
	var cable := Cable.instantiate()
	cable.fixed_end = NodePath("../Keyboard")
	cable.end_b_position = Vector3(0.1, 0.0, 0.0)
	bench.add_child(cable)
	await _fresh(bench)
	await process_frame
	check("a device's cable has one plug only", cable.get_node_or_null("EndA") == null and cable.get_node_or_null("EndB") is GrabbablePart)
	var ends: Array = cable.wire_ends()
	check("its wire runs from the device to the plug",
		ends.size() == 2 and ends[0].is_equal_approx(device.global_position + Vector3(0, cable.wire_lift, 0))
			and ends[1].is_equal_approx(cable.get_node("EndB").global_position + Vector3(0, cable.wire_lift, 0)), ends)


# ---- Step 2: unbox the PC, then connect the monitor, keyboard and mouse ----

func _test_setup_pc_is_in_the_registry() -> void:
	var registry = ModuleRegistry.load_from()
	check("data/modules.json still loads with no problems", registry.errors.is_empty(), "; ".join(registry.errors))
	var setup := {}
	for module in registry.modules:
		if module.id == "setup_pc":
			setup = module
	check("it has a Set up a pre-built PC module, listed with the Computer tasks",
		setup.get("title") == "Set up a pre-built PC" and setup.get("category") == "computer", str(setup))
	var ids: Array = setup.get("mission_ids", [])
	check("its four missions come in the order they are played",
		ids == ["setup_pc.unbox", "setup_pc.connect_peripherals", "setup_pc.power_on", "setup_pc.go_online"], str(ids))
	var thin := []
	for id in ids:
		var m: Dictionary = registry.mission(id)
		if m.description == "" or m.topic == "" or m.difficulty == "":
			thin.append(id)
	check("each one has the description, topic and difficulty Free Play shows", thin.is_empty(), str(thin))
	check("three are Beginner tasks; power, where the order matters, is Intermediate",
		ids.map(func(id) -> String: return registry.mission(id).difficulty) == ["Beginner", "Beginner", "Intermediate", "Beginner"])


func _test_unbox_perfect_run() -> void:
	var mission := await _fresh(Unbox.instantiate())
	check("Unbox the PC loads with nothing out of place", mission.problems.is_empty(), "; ".join(mission.problems))
	var tower: GrabbablePart = mission.get_node("Tower")
	var monitor: GrabbablePart = mission.get_node("Monitor")
	check("the tower and the monitor start lying down in the box",
		absf(tower.global_transform.basis.y.y) < 0.01 and absf(monitor.global_transform.basis.y.y) < 0.01,
		"%s %s" % [tower.global_transform.basis.y, monitor.global_transform.basis.y])
	await _drag_all(mission, [["Tower", "Desk/TowerSpot"], ["Monitor", "Desk/MonitorSpot"], ["Keyboard", "Desk/KeyboardSpot"]])
	check("three of the four out of the box is not finished yet", manager.state == manager.State.ACTIVE, manager.state)
	check("the panel ticks off the spots that are filled",
		"[x] tower spot" in mission.panel.text() and "[x] keyboard spot" in mission.panel.text() and "[  ] mouse spot" in mission.panel.text(),
		mission.panel.text())
	check("the tower and the monitor stand up on their spots",
		tower.is_installed and monitor.is_installed and tower.global_transform.basis.y.is_equal_approx(Vector3.UP)
			and monitor.global_transform.basis.y.is_equal_approx(Vector3.UP),
		"%s %s" % [tower.global_transform.basis.y, monitor.global_transform.basis.y])
	check("placing a part says what it is for", "Yes! The keyboard is an input device" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "Mouse", _over(mission, "Desk/MouseSpot"))
	check("with all four on the desk the mission is complete, at full score",
		manager.state == manager.State.SUCCESS and manager.mistakes == 0 and manager.score == 100,
		"%s %s %s" % [manager.state, manager.mistakes, manager.score])
	check("the success panel says what each part does",
		"Lesson complete!" in mission.panel.text() and "Unboxed!" in mission.panel.text(), mission.panel.text())


func _test_unbox_wrong_spot() -> void:
	var mission := await _fresh(Unbox.instantiate())
	var keyboard: GrabbablePart = mission.get_node("Keyboard")
	await _drag(mission, "Keyboard", _over(mission, "Desk/TowerSpot"))
	check("the keyboard on the tower's spot is turned away: a mistake, and it goes back in the box",
		manager.mistakes == 1 and not keyboard.is_installed and keyboard.global_position.is_equal_approx(keyboard.home_transform.origin),
		"%s %s" % [manager.mistakes, keyboard.global_position])
	check("the panel says what that spot is for",
		"The keyboard doesn't go there. Put the tower on the spot marked Tower" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "Mouse", _over(mission, "Desk/KeyboardSpot"))
	check("so is the mouse on the keyboard's spot", manager.mistakes == 2 and not mission.get_node("Mouse").is_installed, manager.mistakes)
	await _drag_all(mission, [["Mouse", "Desk/MouseSpot"], ["Keyboard", "Desk/KeyboardSpot"],
		["Monitor", "Desk/MonitorSpot"], ["Tower", "Desk/TowerSpot"]])
	check("finishing after two mistakes scores 80", manager.state == manager.State.SUCCESS and manager.score == 80,
		"%s %s" % [manager.state, manager.score])


func _test_connect_perfect_run() -> void:
	var mission := await _fresh(ConnectPeripherals.instantiate())
	check("Connect the monitor, keyboard and mouse loads with nothing out of place", mission.problems.is_empty(), "; ".join(mission.problems))
	check("the keyboard's and the mouse's cables have one plug each, the HDMI cable has two",
		mission.get_node_or_null("KeyboardCable/EndA") == null and mission.get_node_or_null("MouseCable/EndA") == null
			and mission.get_node_or_null("HdmiCable/EndA") is GrabbablePart and mission.get_node_or_null("HdmiCable/EndB") is GrabbablePart)
	await _drag_all(mission, [["HdmiCable/EndA", "Tower/GpuHdmi"], ["HdmiCable/EndB", "Monitor/HdmiIn"], ["KeyboardCable/EndB", "Tower/Usb1"]])
	check("three of the four plugs in is not finished yet", manager.state == manager.State.ACTIVE, manager.state)
	check("the panel ticks off the ports that are filled",
		"[x] graphics card HDMI port" in mission.panel.text() and "[x] monitor HDMI port" in mission.panel.text()
			and "[x] first USB port" in mission.panel.text() and "[  ] second USB port" in mission.panel.text(),
		mission.panel.text())
	var plug: GrabbablePart = mission.get_node("KeyboardCable/EndB")
	var port: SnapZone = mission.get_node("Tower/Usb1")
	check("a plug let go in front of the tower goes up into its port",
		plug.is_installed and plug.global_position.is_equal_approx(port.snap_transform().origin) and plug.global_position.y > 1.1,
		plug.global_position)
	await _drag(mission, "MouseCable/EndB", _over(mission, "Tower/Usb2"))
	check("with every cable in, the mission is complete at full score",
		manager.state == manager.State.SUCCESS and manager.mistakes == 0 and manager.score == 100,
		"%s %s %s" % [manager.state, manager.mistakes, manager.score])
	await process_frame
	var ends: Array = mission.get_node("HdmiCable").wire_ends()
	check("the HDMI cable's wire now runs from the tower to the monitor",
		ends.size() == 2 and ends[0].distance_to(mission.get_node("Tower/GpuHdmi").snap_transform().origin) < 0.02
			and ends[1].distance_to(mission.get_node("Monitor/HdmiIn").snap_transform().origin) < 0.02, str(ends))


func _test_connect_wrong_ports() -> void:
	var mission := await _fresh(ConnectPeripherals.instantiate())
	var hdmi: GrabbablePart = mission.get_node("HdmiCable/EndA")
	await _drag(mission, "HdmiCable/EndA", _over(mission, "Tower/Usb1"))
	check("an HDMI plug on a USB port is turned away: a mistake, and it goes back to the desk",
		manager.mistakes == 1 and not hdmi.is_installed and hdmi.global_position.is_equal_approx(hdmi.home_transform.origin),
		"%s %s" % [manager.mistakes, hdmi.global_position])
	check("the panel says what USB ports are for",
		"The HDMI plug doesn't go there. Plug the keyboard and the mouse into the USB ports" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "MouseCable/EndB", _over(mission, "Monitor/HdmiIn"))
	check("the mouse's plug on the monitor's HDMI port is turned away too",
		manager.mistakes == 2 and not mission.get_node("MouseCable/EndB").is_installed, manager.mistakes)
	check("and the panel says what that port takes",
		"The mouse plug doesn't go there. Plug the HDMI cable into the monitor's port" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "KeyboardCable/EndB", _over(mission, "Tower/GpuHdmi"))
	check("the keyboard's plug on the graphics card's port gets the hint about that port",
		manager.mistakes == 3 and "the one lower down on the tower's back" in mission.panel.text(), mission.panel.text())
	# Either end of the HDMI cable fits either HDMI port, and either USB port
	# takes the keyboard or the mouse.
	await _drag_all(mission, [["MouseCable/EndB", "Tower/Usb1"], ["KeyboardCable/EndB", "Tower/Usb2"],
		["HdmiCable/EndB", "Tower/GpuHdmi"], ["HdmiCable/EndA", "Monitor/HdmiIn"]])
	check("the cables go in either way round, and three mistakes leave a score of 70",
		manager.state == manager.State.SUCCESS and manager.score == 70, "%s %s" % [manager.state, manager.score])


func _test_long_title_fits_the_panel() -> void:
	var mission := await _fresh(ConnectPeripherals.instantiate())
	var panel = mission.panel
	check("a mission title too long for the panel is drawn smaller, so it fits on one line",
		panel.title_size() < panel.TITLE_SIZE and panel.title_size() >= panel.TITLE_SIZE_MIN and panel.title_width() <= panel.title_room(),
		"%s %s %s" % [panel.title_size(), panel.title_width(), panel.title_room()])
	panel.show_text("Unbox the PC", PackedStringArray(["A short title."]))
	check("a short title keeps its full size", panel.title_size() == panel.TITLE_SIZE, panel.title_size())


# ---- Step 3: power and the boot sequence, the network and the link light ----

func _test_cable_fixed_at_both_ends() -> void:
	var bench := Node3D.new()
	bench.name = "Bench"
	for spot in [["Tower", Vector3(-0.3, 0.2, 0.0)], ["Monitor", Vector3(0.3, 0.1, -0.1)]]:
		var node := Node3D.new()
		node.name = spot[0]
		node.position = spot[1]
		bench.add_child(node)
	var cable := Cable.instantiate()
	cable.fixed_end = NodePath("../Tower")
	cable.fixed_end_b = NodePath("../Monitor")
	bench.add_child(cable)
	await _fresh(bench)
	await process_frame
	check("a cable that is already plugged in at both ends has no plugs to grab",
		cable.get_node_or_null("EndA") == null and cable.get_node_or_null("EndB") == null)
	var ends: Array = cable.wire_ends()
	var lift := Vector3(0, cable.wire_lift, 0)
	check("its wire joins the two things it is plugged into",
		ends.size() == 2 and ends[0].is_equal_approx(Vector3(-0.3, 0.2, 0.0) + lift) and ends[1].is_equal_approx(Vector3(0.3, 0.1, -0.1) + lift)
			and cable.get_node("Wire").visible, str(ends))


## The registry's errors after `mutate` has changed the power_on mission.
func _bad_power_on(mutate: Callable) -> PackedStringArray:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	for module in data.modules:
		if module.id == "setup_pc":
			for m in module.missions:
				if m.id == "power_on":
					mutate.call(m)
	var registry = ModuleRegistry.new()
	registry.read(data)
	return registry.errors


## The registry's errors after `mutate` has changed the Build your own PC mission.
func _bad_build(mutate: Callable) -> PackedStringArray:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	# The Build Challenges are "like" Build your own PC, so they'd repeat its
	# mistake; leave them out so each mistake is reported once.
	data.modules = data.modules.filter(func(module) -> bool: return module.id != "build_challenges")
	for module in data.modules:
		for m in module.missions:
			if m.id == "build_your_own":
				mutate.call(m)
	var registry = ModuleRegistry.new()
	registry.read(data)
	return registry.errors


func _test_registry_checks_on_complete() -> void:
	var power: Dictionary = ModuleRegistry.load_from().mission("setup_pc.power_on")
	check("the power mission asks for a boot, with its lines in the registry",
		power.get("on_complete") == "boot" and power.get("boot_lines", []).size() == 4, str(power.get("boot_lines")))
	var errors := _bad_power_on(func(m): m.on_complete = "reboot")
	check("an on_complete the game doesn't know is caught",
		errors.size() == 1 and "setup_pc.power_on.on_complete: must be one of boot" in errors[0], "; ".join(errors))
	errors = _bad_power_on(func(m): m.erase("boot_lines"))
	check("a boot with no lines is caught",
		errors.size() == 1 and "setup_pc.power_on.boot_lines: must be a non-empty list of text" in errors[0], "; ".join(errors))
	errors = _bad_power_on(func(m): m.erase("on_complete"))
	check("boot lines with no on_complete are caught too", errors.size() == 1 and "on_complete" in errors[0], "; ".join(errors))


func _test_monitor_screen_boot() -> void:
	var screen := Node3D.new()
	screen.set_script(MonitorScreen)
	screen.line_seconds = 0.03
	await _fresh(screen)
	check("a monitor's screen starts off", not screen.visible and not screen.is_on)
	var seen := []
	screen.play_boot(PackedStringArray(["one", "two", "three", "Desktop ready"]))
	check("starting a boot turns the screen on", screen.visible and screen.is_on and screen.is_booting)
	while screen.is_booting:
		if seen.is_empty() or seen[-1] != screen.text():
			seen.append(screen.text())
		await process_frame
	seen.append(screen.text())
	check("the boot lines come up one after another, and the last one is left as the desktop",
		seen == ["\none", "\none\ntwo", "\none\ntwo\nthree", "Desktop ready\n"], str(seen))
	screen.line_seconds = 0.0
	screen.play_boot(PackedStringArray(["a", "b"]))
	check("with no wait between lines the boot is over at once", not screen.is_booting and screen.text() == "b\n", screen.text())
	screen.line_seconds = 0.03
	screen.play_boot(PackedStringArray(["one", "two", "three"]))
	root.remove_child(screen)
	await create_timer(0.1).timeout
	check("a screen taken away mid-boot stops booting and shows no more lines", not screen.is_booting and screen.text() == "\none", screen.text())
	screen.free()


func _test_power_wall_goes_last() -> void:
	var mission := await _fresh(PowerOn.instantiate())
	check("Plug in power loads with nothing out of place", mission.problems.is_empty(), "; ".join(mission.problems))
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	var wall_plug: GrabbablePart = mission.get_node("TowerPower/EndB")
	await _drag(mission, "TowerPower/EndB", _over(mission, "Wall/Socket"))
	check("power into the wall before the tower is blocked: a mistake, and the plug goes back",
		manager.mistakes == 1 and not wall_plug.is_installed and wall_plug.global_position.is_equal_approx(wall_plug.home_transform.origin),
		"%s %s" % [manager.mistakes, wall_plug.global_position])
	check("the panel says what has to come first, and why",
		"Not yet. First finish: power socket on the tower, power socket on the monitor. Always plug into wall power last" in mission.panel.text(), mission.panel.text())
	check("and the checklist marks the wall socket as waiting",
		"[  ] power strip (0 of 2)  (after: power socket on the tower, power socket on the monitor)" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "TowerPower/EndA", _over(mission, "Tower/PowerIn"))
	await _drag(mission, "TowerPower/EndB", _over(mission, "Wall/Socket"))
	check("with only the tower's cable in, the wall is still blocked: the monitor's comes first too",
		manager.mistakes == 2 and "First finish: power socket on the monitor." in mission.panel.text(), mission.panel.text())
	await _drag(mission, "MonitorPower/EndA", _over(mission, "Wall/Socket"))
	check("the end that goes into a device doesn't fit the wall",
		manager.mistakes == 3 and "The monitor power plug doesn't go there." in mission.panel.text(), mission.panel.text())
	check("and it says which end goes where, not when to plug in the wall", "That end goes in the tower or the monitor" in mission.panel.text()
		and not "wall power last" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "MonitorPower/EndB", _over(mission, "Monitor/PowerIn"))
	check("the other end on the monitor says so too", manager.mistakes == 4 and "That end goes in the power strip" in mission.panel.text(), mission.panel.text())
	await _drag_all(mission, [["MonitorPower/EndA", "Monitor/PowerIn"], ["MonitorPower/EndB", "Wall/Socket"]])
	check("once both devices have their cable, a wall plug goes in",
		mission.get_node("MonitorPower/EndB").is_installed and "[  ] power strip (1 of 2)" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "TowerPower/EndB", _over(mission, "Wall/Socket"))
	await _drag(mission, "Finger", _over(mission, "Tower/PowerButton"))
	check("both wall plugs in and the button pressed finishes the mission, four mistakes down",
		manager.state == manager.State.SUCCESS and manager.score == 60, "%s %s" % [manager.state, manager.score])
	check("the two plugs sit side by side in the strip",
		absf(wall_plug.global_position.x - mission.get_node("MonitorPower/EndB").global_position.x) > 0.05, wall_plug.global_position)


func _test_power_on_boots() -> void:
	var mission := await _fresh(PowerOn.instantiate())
	var screen = mission.get_node("Monitor/MonitorScreen")
	screen.line_seconds = 0.05
	check("before power the monitor is off", not screen.visible and not screen.is_on)
	await _drag_all(mission, [["TowerPower/EndA", "Tower/PowerIn"], ["MonitorPower/EndA", "Monitor/PowerIn"], ["TowerPower/EndB", "Wall/Socket"]])
	check("with one wall plug still out, nothing boots", not screen.is_on and manager.state == manager.State.ACTIVE)
	await _drag(mission, "Finger", _over(mission, "Tower/PowerButton"))
	check("the power button does nothing without power: that comes first", not screen.is_on and manager.mistakes == 1
		and "First finish: power strip." in mission.panel.text(), mission.panel.text())
	await _drag(mission, "MonitorPower/EndB", _over(mission, "Wall/Socket"))
	check("with the power in, the PC still waits for its button, and the panel says so", not screen.is_on
		and manager.state == manager.State.ACTIVE and "Press the power button" in mission.panel.hint, mission.panel.hint)
	await _drag(mission, "Finger", _over(mission, "Tower/PowerButton"))
	check("pressing it starts the boot: the monitor comes on with the registry's first boot line",
		manager.state == manager.State.SUCCESS and screen.is_booting and "POST: checking CPU, memory, storage" in screen.text(), screen.text())
	check("the success panel waits while it plays, with the checklist all ticked",
		not "Lesson complete!" in mission.panel.text() and "[x] power strip (2 of 2)" in mission.panel.text()
			and "[x] power button" in mission.panel.text(), mission.panel.text())
	if screen.is_booting:
		await screen.boot_finished
	await process_frame
	check("the boot ends on the desktop", screen.text() == "Desktop ready\n" and not screen.is_booting, screen.text())
	check("and then the success panel comes up, with the score",
		"Lesson complete!" in mission.panel.text() and "It boots!" in mission.panel.text() and "Score: 90" in mission.panel.text(),
		mission.panel.text())


## Every cable in, then the power button: the whole of Plug in power.
func _boot_power_on(mission: Node3D) -> void:
	await _drag_all(mission, [["TowerPower/EndA", "Tower/PowerIn"], ["MonitorPower/EndA", "Monitor/PowerIn"],
		["TowerPower/EndB", "Wall/Socket"], ["MonitorPower/EndB", "Wall/Socket"], ["Finger", "Tower/PowerButton"]])


func _test_boot_needs_a_monitor_screen() -> void:
	# A registry that asks for a boot in a scene with no monitor screen is
	# reported when the mission loads, like any other scene/registry mismatch.
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	for module in data.modules:
		if module.id == "setup_pc":
			module.missions[0].on_complete = "boot"
			module.missions[0].boot_lines = ["one", "two"]
	var registry = ModuleRegistry.new()
	registry.read(data)
	manager.use_registry(registry)
	var mission := await _fresh(Unbox.instantiate())
	check("asking for a boot in a scene with no monitor screen is reported",
		mission.problems.size() == 1 and "no MonitorScreen" in mission.problems[0], "; ".join(mission.problems))
	await _drag_all(mission, [["Tower", "Desk/TowerSpot"], ["Monitor", "Desk/MonitorSpot"], ["Keyboard", "Desk/KeyboardSpot"], ["Mouse", "Desk/MouseSpot"]])
	check("and the mission still finishes without it",
		manager.state == manager.State.SUCCESS and "Lesson complete!" in mission.panel.text(), mission.panel.text())


func _test_go_online() -> void:
	var mission := await _fresh(GoOnline.instantiate())
	check("Connect to the network loads with nothing out of place", mission.problems.is_empty(), "; ".join(mission.problems))
	var screen = mission.get_node("Monitor/MonitorScreen")
	var light = mission.get_node("Router/Lan1Light")
	check("the PC is on, and says it has no network", screen.is_on and screen.text() == "Desktop\nNetwork: not connected", screen.text())
	check("the router's link light starts dark", not light.is_lit and not light.material_override.emission_enabled)
	var from_port: float = light.global_position.distance_to(mission.get_node("Router/Lan1").global_position)
	check("and it's at its port, not up on the lid", from_port < 0.02, "%.0f mm" % (from_port * 1000.0))
	await _drag(mission, "EthernetCable/EndA", _over(mission, "Tower/Ethernet"))
	check("one end in is no link yet: the light stays dark and the PC is still offline",
		not light.is_lit and "not connected" in screen.text() and manager.state == manager.State.ACTIVE, screen.text())
	check("the panel says what the port is for", "Yes! The network port is how the PC sends and receives data" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "EthernetCable/EndB", _over(mission, "Router/Lan1"))
	check("with both ends in, the link light turns green",
		light.is_lit and light.material_override.emission_enabled and light.material_override.albedo_color.is_equal_approx(light.on_color))
	check("the monitor shows Connected", screen.text() == "Connected\nThis PC is on the network.", screen.text())
	check("and the mission is complete at full score",
		manager.state == manager.State.SUCCESS and manager.score == 100 and "Connected! The cable links the PC to the router" in mission.panel.text(), mission.panel.text())


## A plain box more than 10 cm by 10 cm stood in for the case, the rack and the
## monitors, next to detailed models. What's left on purpose is named here.
func _test_no_plain_box_stands_in_for_a_model() -> void:
	const FINE := ["Room/", "CloudSpace/Platform/", "Laptop/Mesh/",  # Cloud's floor and laptop, drawn in its own style
		"Box/Floor",  # the open carton: models/ocs/shipping_box is a closed one
		"SwitchUnit/Mesh/Bracket",  # the thin shelf the switch is on
		"Shelf/"]  # the build levels' parts lie on three cream boards
	var boxes := []
	for module in manager.registry.modules:
		for id in module.mission_ids:
			var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
			for look: MeshInstance3D in mission.find_children("*", "MeshInstance3D", true, false):
				var path := str(mission.get_path_to(look))
				if not look.mesh is BoxMesh or not look.is_visible_in_tree() or FINE.any(func(start: String) -> bool: return path.begins_with(start)):
					continue
				var size: Vector3 = look.mesh.size * look.global_basis.get_scale()
				var sides := [size.x, size.y, size.z]
				sides.sort()
				if sides[1] > 0.1:
					boxes.append("%s: %s" % [id, path])
	check("no plain box stands in for a model we have", boxes.is_empty(), "; ".join(boxes))


## The pads and the tool mat are see-through. Drawn after a name that hangs over
## them, they dimmed it ("Screwdriver" was grey on the mat).
func _test_pads_are_drawn_under_the_names() -> void:
	var over := []
	var seen := 0
	for module in manager.registry.modules:
		for id in module.mission_ids:
			var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
			for look: MeshInstance3D in mission.find_children("*", "MeshInstance3D", true, false):
				var paint := look.get_active_material(0) as ShaderMaterial if look.mesh and look.mesh.get_surface_count() > 0 else null
				if paint and paint.shader and paint.shader.resource_path == "res://scenes/parts/pad.gdshader":
					seen += 1
					if paint.render_priority >= 0:
						over.append("%s: %s" % [id, mission.get_path_to(look)])
	check("every pad is drawn before the names on it", over.is_empty() and seen > 10, "%d of %d: %s" % [over.size(), seen, "; ".join(over)])


func _test_go_online_other_way_round() -> void:
	var mission := await _fresh(GoOnline.instantiate())
	var light = mission.get_node("Router/Lan1Light")
	await _drag(mission, "EthernetCable/EndA", _over(mission, "Router/Lan1"))
	check("the router end first works too, and the light waits for the other end",
		mission.get_node("EthernetCable/EndA").is_installed and not light.is_lit and manager.mistakes == 0)
	await _drag(mission, "EthernetCable/EndB", _over(mission, "Tower/Ethernet"))
	check("then the tower end brings the link up", light.is_lit and manager.state == manager.State.SUCCESS)


# ---- Step 5: the parts catalog and the compatibility rules (no scene) ----

## A part's specs from the real catalog.
func _spec(id: String) -> Dictionary:
	return PartsCatalog.shared().spec(id)


func _test_parts_catalog_loads() -> void:
	var catalog = PartsCatalog.load_from()
	check("data/parts_catalog.json loads with no problems", catalog.errors.is_empty(), "; ".join(catalog.errors))
	check("it has 18 parts", catalog.parts.size() == 18, catalog.parts.size())
	var uneven := []
	for type in PartsCatalog.FIELDS:
		var tiers: Array = catalog.of_type(type).map(func(id) -> String: return catalog.spec(id).tier)
		if tiers != PartsCatalog.TIERS:
			uneven.append("%s: %s" % [type, tiers])
	check("every type of part comes in the three tiers, lowest first", uneven.is_empty(), str(uneven))
	var cpu: Dictionary = catalog.spec("cpu_mid")
	check("a part keeps its id and its specs",
		cpu.get("id") == "cpu_mid" and cpu.get("name") == "AMD Ryzen 5 7600" and cpu.get("socket") == "AM5" and cpu.get("watts") == 65, str(cpu))
	var no_card: Array = catalog.power_on.checks.filter(func(c) -> bool: return c.id == "gpu")
	check("with no graphics card the monitor doesn't say nothing else can make a picture: all three CPUs can",
		"this monitor gets its picture from a graphics card" in no_card[0].says, no_card[0].says)
	check("a part the catalog doesn't have is an empty spec", catalog.spec("cpu_quantum").is_empty())
	check("each tier has a name and a colour",
		PartsCatalog.TIER_NAMES["high"] == "High-end" and PartsCatalog.TIER_COLORS["mid"].is_equal_approx(Color("2F81F7")))


func _bad_catalog(mutate: Callable) -> PackedStringArray:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/parts_catalog.json"))
	mutate.call(data.parts)
	var catalog = PartsCatalog.new()
	catalog.read(data)
	return catalog.errors


func _test_parts_catalog_catches_mistakes() -> void:
	var errors := _bad_catalog(func(parts): parts.cpu_mid.erase("socket"))
	check("a CPU with no socket is caught, naming the field", errors.size() == 1 and errors[0] == "cpu_mid.socket: must be text", "; ".join(errors))
	errors = _bad_catalog(func(parts): parts.psu_mid.watts = "850 W")
	check("watts that aren't a number are caught", errors.size() == 1 and errors[0] == "psu_mid.watts: must be a number", "; ".join(errors))
	errors = _bad_catalog(func(parts): parts.gpu_high.tier = "ultra")
	check("a tier the game doesn't have is caught", errors.size() == 1 and "gpu_high.tier: must be one of starter, mid, high" in errors[0], "; ".join(errors))
	errors = _bad_catalog(func(parts): parts.ram_mid.type = "memory")
	check("a type the game doesn't have is caught", errors.size() == 1 and "ram_mid.type: must be one of" in errors[0], "; ".join(errors))
	errors = _bad_catalog(func(parts): parts.board_starter.m2_nvme = "no")
	check("an m2_nvme that isn't true or false is caught", errors.size() == 1 and errors[0] == "board_starter.m2_nvme: must be true or false", "; ".join(errors))


func _test_rule_cpu_socket() -> void:
	check("an AM5 CPU fits an AM5 board", Compatibility.cpu_socket(_spec("cpu_mid"), _spec("board_mid")) == "")
	check("so does the high-end AM5 CPU in the mid board", Compatibility.cpu_socket(_spec("cpu_high"), _spec("board_mid")) == "")
	check("an AM5 CPU in an LGA1151 board is refused, with both sockets named",
		Compatibility.cpu_socket(_spec("cpu_mid"), _spec("board_starter")) == "This CPU's socket (AM5) doesn't match the motherboard (LGA1151).",
		Compatibility.cpu_socket(_spec("cpu_mid"), _spec("board_starter")))
	check("and the other way round",
		Compatibility.cpu_socket(_spec("cpu_starter"), _spec("board_high")) == "This CPU's socket (LGA1151) doesn't match the motherboard (AM5).")


func _test_rule_ram_type() -> void:
	check("DDR4 RAM fits a DDR4 board", Compatibility.ram_type(_spec("ram_starter"), _spec("board_starter")) == "")
	check("DDR5 RAM fits either DDR5 board",
		Compatibility.ram_type(_spec("ram_mid"), _spec("board_high")) == "" and Compatibility.ram_type(_spec("ram_high"), _spec("board_mid")) == "")
	check("DDR5 RAM in a DDR4 board is refused",
		Compatibility.ram_type(_spec("ram_mid"), _spec("board_starter")) == "DDR5 RAM won't fit a DDR4 slot: the notch is in a different place.",
		Compatibility.ram_type(_spec("ram_mid"), _spec("board_starter")))
	check("and DDR4 RAM in a DDR5 board",
		Compatibility.ram_type(_spec("ram_starter"), _spec("board_mid")) == "DDR4 RAM won't fit a DDR5 slot: the notch is in a different place.")


func _test_rule_storage_slot() -> void:
	var no_m2 := {"type": "motherboard", "tier": "starter", "name": "An old board", "socket": "LGA1151", "ram": "DDR4", "m2": false}
	check("an M.2 drive fits a board with an M.2 slot", Compatibility.storage_slot(_spec("storage_mid"), _spec("board_mid")) == "")
	check("a SATA drive fits a board with an M.2 slot", Compatibility.storage_slot(_spec("storage_starter"), _spec("board_high")) == "")
	check("a SATA drive fits a board with no M.2 slot", Compatibility.storage_slot(_spec("storage_starter"), no_m2) == "")
	check("an M.2 drive on a board with no M.2 slot is refused",
		Compatibility.storage_slot(_spec("storage_high"), no_m2) == "This board has no M.2 slot for that drive.",
		Compatibility.storage_slot(_spec("storage_high"), no_m2))
	# The H110's one M.2 slot is wired for SATA only (ASRock's page).
	var wrong := []
	for rule in ["storage_slot", "m2_slot"]:
		for board in ["board_starter", "board_mid", "board_high"]:
			for drive in ["storage_mid", "storage_high"]:
				var want := "This board's M.2 slot only takes SATA drives, not NVMe." if board == "board_starter" else ""
				var said := Compatibility.check(rule, _spec(drive), [_spec(board)])
				if said != want:
					wrong.append("%s %s on %s: %s" % [rule, drive, board, said])
	check("the H110's M.2 slot turns both NVMe drives away, and the B650's and X870E's take them", wrong.is_empty(), wrong)
	check("the H110 takes the SATA drive", Compatibility.storage_slot(_spec("storage_starter"), _spec("board_starter")) == "")


func _test_rule_gpu_plug() -> void:
	check("a card with an 8-pin plug works with a supply that has one", Compatibility.gpu_plug(_spec("gpu_mid"), _spec("psu_starter")) == "")
	check("the RTX 5090 works with the supply that has a 12V-2x6 cable", Compatibility.gpu_plug(_spec("gpu_high"), _spec("psu_high")) == "")
	var hungry := {"type": "gpu", "name": "Old card", "watts": 200.0, "plug": "pcie8"}
	var bare := {"type": "psu", "name": "Bare supply", "watts": 600.0, "plugs": []}
	check("the message uses the right article for each cable",
		Compatibility.gpu_plug(hungry, bare) == "The Old card needs an 8-pin PCIe cable, and this power supply doesn't have one.",
		Compatibility.gpu_plug(hungry, bare))
	check("the RTX 5090 with a supply that has no 12V-2x6 cable is refused",
		Compatibility.gpu_plug(_spec("gpu_high"), _spec("psu_mid")) == "The RTX 5090 needs a 12V-2x6 cable, and this power supply doesn't have one.",
		Compatibility.gpu_plug(_spec("gpu_high"), _spec("psu_mid")))


func _test_rule_enough_power() -> void:
	check("a starter CPU and card need about 394 W", is_equal_approx(Compatibility.watts_needed(_spec("cpu_starter"), _spec("gpu_starter")), 393.75),
		Compatibility.watts_needed(_spec("cpu_starter"), _spec("gpu_starter")))
	check("so the 500 W supply is enough", Compatibility.enough_power(_spec("cpu_starter"), _spec("gpu_starter"), _spec("psu_starter")) == "")
	check("the high-end CPU and card (1056 W) run on the 1300 W supply",
		Compatibility.enough_power(_spec("cpu_high"), _spec("gpu_high"), _spec("psu_high")) == "")
	check("a supply exactly as big as needed is enough",
		Compatibility.enough_power({"watts": 100.0}, {"watts": 200.0}, {"watts": 500.0}) == "")
	check("the high-end CPU with a mid card is too much for 500 W, and the message says how much is needed",
		Compatibility.enough_power(_spec("cpu_high"), _spec("gpu_mid"), _spec("psu_starter"))
			== "The power supply is too small: the PC shuts off under load. You need about 550 W.",
		Compatibility.enough_power(_spec("cpu_high"), _spec("gpu_mid"), _spec("psu_starter")))
	check("the high-end CPU and card are too much for 850 W",
		Compatibility.enough_power(_spec("cpu_high"), _spec("gpu_high"), _spec("psu_mid"))
			== "The power supply is too small: the PC shuts off under load. You need about 1100 W.")


func _test_rules_by_name() -> void:
	var starter_board := [_spec("board_starter")]
	check("a slot's rule is called by name with the parts already in",
		Compatibility.check("cpu_socket", _spec("cpu_mid"), starter_board) == Compatibility.cpu_socket(_spec("cpu_mid"), _spec("board_starter"))
			and Compatibility.check("ram_type", _spec("ram_mid"), starter_board) != ""
			and Compatibility.check("storage_slot", _spec("storage_mid"), starter_board) == Compatibility.storage_slot(_spec("storage_mid"), _spec("board_starter")))
	check("with no motherboard in yet there is nothing to clash with", Compatibility.check("cpu_socket", _spec("cpu_mid"), []) == "")
	var build := [_spec("board_high"), _spec("cpu_high"), _spec("ram_high"), _spec("storage_high"), _spec("gpu_high"), _spec("psu_mid")]
	check("the power check finds the missing cable first",
		Compatibility.check("power", {}, build) == "The RTX 5090 needs a 12V-2x6 cable, and this power supply doesn't have one.",
		Compatibility.check("power", {}, build))
	build[4] = _spec("gpu_mid")
	build[5] = _spec("psu_starter")
	check("then a supply that is too small",
		Compatibility.check("power", {}, build) == "The power supply is too small: the PC shuts off under load. You need about 550 W.",
		Compatibility.check("power", {}, build))
	build[5] = _spec("psu_mid")
	check("and passes when both are right", Compatibility.check("power", {}, build) == "")
	check("every rule the game uses has a name", Compatibility.RULES == Compatibility.ON_DROP + Compatibility.ON_POWER + ["power"])


## The six parts of one tier.
func _tier_build(tier: String) -> Array:
	return ["board", "cpu", "ram", "storage", "gpu", "psu"].map(func(kind) -> Dictionary: return _spec("%s_%s" % [kind, tier]))


func _test_matching_builds_pass() -> void:
	for tier in PartsCatalog.TIERS:
		var build := _tier_build(tier)
		var failed := []
		for part in build:
			for rule in Compatibility.ON_DROP:
				if part.type == rule.split("_")[0] and Compatibility.check(rule, part, build) != "":
					failed.append(rule)
		if Compatibility.check("power", {}, build) != "":
			failed.append("power")
		check("a build with every part from the %s tier passes every rule" % tier, failed.is_empty(), str(failed))


## What the real parts do, from the makers' pages and not from the catalog, so
## a wrong spec in data/parts_catalog.json shows up here.
const FACTS := {
	"socket": {"cpu_starter": "LGA1151", "cpu_mid": "AM5", "cpu_high": "AM5", "board_starter": "LGA1151", "board_mid": "AM5", "board_high": "AM5"},
	"ddr": {"ram_starter": 4, "ram_mid": 5, "ram_high": 5, "board_starter": 4, "board_mid": 5, "board_high": 5},
	"watts": {"cpu_starter": 65, "cpu_mid": 65, "cpu_high": 170, "gpu_starter": 150, "gpu_mid": 160, "gpu_high": 575,
		"psu_starter": 500, "psu_mid": 850, "psu_high": 1300},
	"nvme_drives": ["storage_mid", "storage_high"], "nvme_boards": ["board_mid", "board_high"],
	"12v2x6_cards": ["gpu_high"], "12v2x6_supplies": ["psu_high"],
}


## All 729 builds: three tiers of each of the six parts, as part ids.
func _every_build() -> Array:
	var builds := [[]]
	for kind in ["board", "cpu", "ram", "storage", "gpu", "psu"]:
		var longer := []
		for build in builds:
			for tier in PartsCatalog.TIERS:
				longer.append(build + ["%s_%s" % [kind, tier]])
		builds = longer
	return builds


## True when the game's rules let this build (specs in _every_build's order)
## be put together and switched on.
func _build_works(parts: Array) -> bool:
	return Compatibility.check("cpu_socket", parts[1], parts) == "" and Compatibility.check("ram_type", parts[2], parts) == "" \
		and Compatibility.check("storage_slot", parts[3], parts) == "" and Compatibility.check("power", {}, parts) == ""


func _test_every_build_matches_the_facts() -> void:
	var builds := _every_build()
	var working := 0
	var wrong := []
	for b in builds:
		var fits: bool = FACTS.socket[b[0]] == FACTS.socket[b[1]] and FACTS.ddr[b[0]] == FACTS.ddr[b[2]]
		var drive_ok: bool = not b[3] in FACTS.nvme_drives or b[0] in FACTS.nvme_boards
		var cable_ok: bool = not b[4] in FACTS["12v2x6_cards"] or b[5] in FACTS["12v2x6_supplies"]
		var power_ok: bool = FACTS.watts[b[5]] >= (FACTS.watts[b[1]] + FACTS.watts[b[4]] + 100) * 1.25
		var works := _build_works(_build_of(b))
		working += int(works)
		if works != (fits and drive_ok and cable_ok and power_ok):
			wrong.append(", ".join(b))
	check("all 729 builds are judged as the real parts would be", builds.size() == 729 and wrong.is_empty(),
		"%d wrong, e.g. %s" % [wrong.size(), "; ".join(wrong.slice(0, 2))])
	check("and 151 of them work", working == 151, working)


func _test_balanced_builds() -> void:
	check("a build from one tier is balanced", Compatibility.is_balanced(_tier_build("mid")))
	var build := _tier_build("mid")
	build[5] = _spec("psu_high")
	build[2] = _spec("ram_high")
	check("so is one that mixes neighbouring tiers", Compatibility.is_balanced(build))
	build[3] = _spec("storage_starter")
	check("a starter part beside a high-end one is not", not Compatibility.is_balanced(build))
	check("nothing at all is not a build", not Compatibility.is_balanced([]))


# ---- Step 6: the parts shelf, and a part's `variant` ----

const SHELF_ROWS := [["Starter", "starter"], ["Mid", "mid"], ["High", "high"]]
const SHELF_KINDS := [["Cpu", "cpu"], ["Ram", "ram"], ["Storage", "storage"], ["Gpu", "gpu"], ["Psu", "psu"]]


## The colour a part is drawn in: its Mesh's, or its Mesh's first piece.
func _part_color(part: Node) -> Color:
	var mesh := part.get_node("Mesh")
	var piece: MeshInstance3D = mesh if mesh is MeshInstance3D else mesh.find_children("*", "MeshInstance3D", true, false)[0]
	return piece.material_override.albedo_color if piece.material_override else Color.BLACK


func _test_shelf_parts_load_their_specs() -> void:
	var shelf := await _fresh(PartsShelf.instantiate())
	var catalog = PartsCatalog.shared()
	check("the shelf holds 15 parts: five kinds in three tiers",
		shelf.find_children("*", "RigidBody3D", true, false).size() == 15, shelf.find_children("*", "RigidBody3D", true, false).size())
	var specs := []
	var labels := []
	var colors := []
	for row in SHELF_ROWS:
		for kind in SHELF_KINDS:
			var where := "%s/%s" % [row[0], kind[0]]
			var part: GrabbablePart = shelf.get_node_or_null(where)
			var want: Dictionary = catalog.spec("%s_%s" % [kind[1], row[1]])
			if part == null or want.is_empty():
				specs.append(where + " is missing")
				continue
			if part.spec != want or part.part_type != StringName(kind[1]) or part.display_name != want.name:
				specs.append("%s: %s %s" % [where, part.part_type, part.spec])
			if (part.get_node("Name") as Label3D).text != want.name:
				labels.append("%s: %s" % [where, (part.get_node("Name") as Label3D).text])
			if not _part_color(part).is_equal_approx(PartsCatalog.TIER_COLORS[row[1]]):
				colors.append("%s: %s" % [where, _part_color(part)])
	check("each shelf part has its catalog specs, type and name", specs.is_empty(), str(specs))
	check("each part's label shows its name", labels.is_empty(), str(labels))
	check("each part is drawn in its tier's colour", colors.is_empty(), str(colors))
	var psu: GrabbablePart = shelf.get_node("High/Psu")
	check("for example the high-end power supply",
		psu.display_name == "Antec NE1300G M ATX 3.1" and psu.spec.watts == 1300 and psu.spec.plugs == ["pcie8", "12v2x6"]
			and _part_color(psu).is_equal_approx(Color("3FB950")), str(psu.spec))


func _test_shelf_layout() -> void:
	var shelf := await _fresh(PartsShelf.instantiate())
	check("the rows run Starter, Mid, High-end from the front of the desk to the back",
		shelf.get_node("Starter").position.z > shelf.get_node("Mid").position.z and shelf.get_node("Mid").position.z > shelf.get_node("High").position.z)
	check("each row says which tier it is",
		SHELF_ROWS.map(func(row) -> String: return (shelf.get_node(row[0] + "/Label") as Label3D).text) == ["Starter", "Mid", "High-end"])
	# The row labels are scene text: they must not drift from the catalog's own names and colours.
	var drifted := []
	for row in SHELF_ROWS:
		var label := shelf.get_node(row[0] + "/Label") as Label3D
		var tint: Color = PartsCatalog.TIER_COLORS[row[1]]
		# The scene file keeps four decimals, so compare to within a thousandth.
		var same_tint: bool = absf(label.modulate.r - tint.r) < 0.001 and absf(label.modulate.g - tint.g) < 0.001 and absf(label.modulate.b - tint.b) < 0.001
		if label.text != PartsCatalog.TIER_NAMES[row[1]] or not same_tint:
			drifted.append("%s: %s %s" % [row[0], label.text, label.modulate])
	check("each row's label has its tier's name and colour from the catalog script", drifted.is_empty(), str(drifted))
	await _settle()
	var touching := []
	var parts := shelf.find_children("*", "RigidBody3D", true, false)
	for i in parts.size():
		for j in range(i + 1, parts.size()):
			var a := _grab_box(parts[i])
			var b := _grab_box(parts[j])
			if a.intersects(b):
				touching.append("%s and %s" % [shelf.get_path_to(parts[i]), shelf.get_path_to(parts[j])])
	check("no two parts' grab shapes overlap, so each can be picked up on its own", touching.is_empty(), str(touching))
	var part: GrabbablePart = shelf.get_node("Mid/Gpu")
	await _carry_and_drop(part, Vector3(0.0, 0.5, 0.6))
	check("a shelf part let go away from any slot goes back to its place",
		not part.is_installed and part.global_position.is_equal_approx(part.home_transform.origin), part.global_position)


## A part's grab shape as a box in world space (the shelf's parts aren't turned).
func _grab_box(part: Node3D) -> AABB:
	var shape: CollisionShape3D = part.get_node("CollisionShape3D")
	var size: Vector3 = (shape.shape as BoxShape3D).size
	return AABB(shape.global_position - size * 0.5, size)


func _test_part_variants() -> void:
	var plain := RigidBody3D.new()
	plain.set_script(GrabbablePart)
	plain.part_type = &"hdmi"
	plain.display_name = "HDMI plug"
	await _fresh(plain)
	check("a part with no variant keeps the type and name it was given, and has no specs",
		plain.part_type == &"hdmi" and plain.display_name == "HDMI plug" and plain.spec.is_empty())
	var odd := RigidBody3D.new()
	odd.set_script(GrabbablePart)
	odd.name = "Odd"
	odd.variant = "cpu_quantum"
	await _fresh(odd)
	check("a variant the catalog doesn't have leaves the part as it was (and logs an error)",
		odd.spec.is_empty() and odd.part_type == &"ram")
	var cpu := RigidBody3D.new()
	cpu.set_script(GrabbablePart)
	cpu.variant = "cpu_high"
	var tag := Label3D.new()
	tag.name = "Name"
	cpu.add_child(tag)
	await _fresh(cpu)
	check("a variant gives any part its type, name, label and specs, with or without a mesh",
		cpu.part_type == &"cpu" and cpu.display_name == "AMD Ryzen 9 9950X" and tag.text == "AMD Ryzen 9 9950X" and cpu.spec.socket == "AM5",
		str(cpu.spec))


# ---- Step 7: Build your own PC ----

func _test_bonus_points() -> void:
	manager.begin("setup_pc.unbox")
	manager.add_bonus(10)
	check("a bonus before the mission is under way is ignored", manager.bonus == 0 and manager.score == 100, manager.score)
	manager.note_grab()
	manager.note_mistake()
	manager.add_bonus(5)
	check("a bonus is added on top of what the mistakes leave", manager.bonus == 5 and manager.score == 95, manager.score)
	manager.note_mistake()
	check("and a later mistake doesn't lose it", manager.score == 85 and manager.mistakes == 2, manager.score)
	manager.begin("setup_pc.unbox")
	check("the next mission starts with no bonus", manager.bonus == 0 and manager.score == 100, manager.score)


## A loose part made in code, of `type`, at `at`.
func _loose_part(parent: Node3D, part_name: String, type: String, at: Vector3) -> GrabbablePart:
	var part := RigidBody3D.new()
	part.set_script(GrabbablePart)
	part.name = part_name
	part.position = at
	part.part_type = StringName(type)
	part.display_name = part_name
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.04, 0.04, 0.04)
	shape.shape = box
	part.add_child(shape)
	parent.add_child(part)
	return part


func _test_swappable_zone() -> void:
	var bench := Node3D.new()
	bench.name = "Bench"
	var bay := _port(bench, "PsuBay", "psu", Vector3(0.0, 0.0, -0.3))
	var first := _loose_part(bench, "First", "psu", Vector3(-0.3, 0.0, 0.2))
	var second := _loose_part(bench, "Second", "psu", Vector3(0.0, 0.0, 0.2))
	var gpu := _loose_part(bench, "Card", "gpu", Vector3(0.3, 0.0, 0.2))
	await _fresh(bench)
	await _carry_and_drop(first, bay.global_position)
	await _carry_and_drop(second, bay.global_position)
	check("a full slot that isn't swappable leaves a second part of its type out",
		first.is_installed and not second.is_installed and bay.installed_part == first)
	bay.swappable = true
	var given_up := []
	var order := []
	bay.swapped.connect(func(_zone, old) -> void:
		given_up.append(old)
		order.append("swapped"))
	bay.snapped.connect(func(_zone, _part) -> void: order.append("snapped"))
	await _carry_and_drop(second, bay.global_position)
	check("a swappable slot takes the new part and sends the old one back to where it came from",
		second.is_installed and bay.installed_part == second and bay.installed_parts == [second] and given_up == [first]
			and not first.is_installed and first.global_position.is_equal_approx(first.home_transform.origin), first.global_position)
	check("the swap is announced before the new part's install", order == ["swapped", "snapped"], str(order))
	check("the part that came out can be picked up again", first.can_grab())
	var turned_away := [0]
	bay.rejected.connect(func(_zone, _part) -> void: turned_away[0] += 1)
	await _carry_and_drop(gpu, bay.global_position)
	check("a swappable slot still turns away a part of the wrong type", turned_away[0] == 1 and not gpu.is_installed and bay.installed_part == second)
	bay.eject_all()
	check("emptying a slot sends its part home and leaves it ready for another",
		not bay.is_filled() and bay.installed_part == null and not second.is_installed
			and second.global_position.is_equal_approx(second.home_transform.origin))


## A loose part made in code from the catalog's `variant`.
func _catalog_part(parent: Node3D, variant: String, at: Vector3) -> GrabbablePart:
	var part := _loose_part(parent, variant, "", at)
	part.variant = variant
	return part


func _test_zone_compat_rule() -> void:
	var bench := Node3D.new()
	bench.name = "Bench"
	var tray := _port(bench, "BoardTray", "motherboard", Vector3(-0.3, 0.0, -0.3))
	var socket := _port(bench, "CpuSocket", "cpu", Vector3(0.0, 0.0, -0.3))
	socket.prerequisites.append(tray)
	socket.compat = &"cpu_socket"
	var board := _catalog_part(bench, "board_starter", Vector3(-0.3, 0.0, 0.2))
	var wrong := _catalog_part(bench, "cpu_mid", Vector3(0.0, 0.0, 0.2))
	var right := _catalog_part(bench, "cpu_starter", Vector3(0.3, 0.0, 0.2))
	await _fresh(bench)
	await _carry_and_drop(board, tray.global_position)
	var turned_away := [0]
	socket.rejected.connect(func(_zone, _part) -> void: turned_away[0] += 1)
	await _carry_and_drop(wrong, socket.global_position)
	check("a CPU whose socket doesn't match the board in the slot it needs is turned away",
		turned_away[0] == 1 and not wrong.is_installed and wrong.global_position.is_equal_approx(wrong.home_transform.origin))
	check("the zone keeps the rule's message for the mission to show",
		socket.last_problem == "This CPU's socket (AM5) doesn't match the motherboard (LGA1151).", socket.last_problem)
	await _carry_and_drop(right, socket.global_position)
	check("the CPU that matches goes in, and the message is cleared",
		right.is_installed and socket.installed_part == right and socket.last_problem == "" and turned_away[0] == 1)
	socket.swappable = true
	await _carry_and_drop(wrong, socket.global_position)
	check("a swap for a part that fails the rule is refused, and the part that was in stays",
		turned_away[0] == 2 and socket.installed_part == right and right.is_installed and not wrong.is_installed)


func _test_registry_checks_slot_rules() -> void:
	var errors := _bad_power_on(func(m): m.slots["Tower/PowerIn"].compat = "cpu_sockets")
	check("a slot with a compat rule the game doesn't have is caught, naming the slot",
		errors.size() == 1 and 'slot "Tower/PowerIn" compat must be one of cpu_socket' in errors[0], "; ".join(errors))
	errors = _bad_power_on(func(m): m.slots["Tower/PowerIn"].swappable = "yes")
	check("swappable must be true or false",
		errors.size() == 1 and 'slot "Tower/PowerIn" swappable must be true or false' in errors[0], "; ".join(errors))
	errors = _bad_power_on(func(m): m.slots["Tower/PowerIn"].swappable = true)
	check("a true or false swappable is fine", errors.is_empty(), "; ".join(errors))
	check("the build mission's own rules are all on slots that fit them", ModuleRegistry.load_from().errors.is_empty())
	errors = _bad_build(func(m): m.slots["Case/RamSlots"].compat = "cpu_socket")
	check("a rule on a slot for another kind of part is caught",
		errors.size() == 1 and 'slot "Case/RamSlots" compat cpu_socket is for a slot that accepts cpu' in errors[0], "; ".join(errors))
	errors = _bad_build(func(m): m.slots["Case/CpuSocket"].requires = [])
	check("a rule whose slot doesn't require the part it compares with is caught",
		errors.size() == 1 and 'slot "Case/CpuSocket" compat cpu_socket needs a slot that accepts motherboard in its requires' in errors[0],
		"; ".join(errors))
	errors = _bad_build(func(m): m.slots["Case/PowerButton"].requires = ["Case/BoardTray", "Case/CpuSocket", "Case/GpuSlot"])
	check("the power rule needs the power supply's slot too",
		errors.size() == 1 and 'slot "Case/PowerButton" compat power needs a slot that accepts psu' in errors[0], "; ".join(errors))
	var ram: Dictionary = PartsCatalog.shared().spec("ram_mid")
	check("a rule handed a part of another kind passes it rather than failing on a spec it doesn't have",
		Compatibility.check("cpu_socket", ram, [PartsCatalog.shared().spec("board_starter")]) == "")


func _test_registry_catalog_parts() -> void:
	# A slot that takes a type only the parts catalog has.
	var add_bay := func(m): m.slots["Case/PsuBay"] = {"accepts": "psu", "name": "power supply bay", "hint": "The power supply goes here."}
	var errors := _bad_power_on(add_bay)
	check("a slot for a catalog part type is caught in a mission that doesn't use the catalog",
		not errors.is_empty() and 'slot "Case/PsuBay" accepts "psu", but no part has that type' in errors[0], "; ".join(errors))
	errors = _bad_power_on(func(m):
		add_bay.call(m)
		m.catalog_parts = true)
	check("with catalog_parts the catalog's part types can fill slots", errors.is_empty(), "; ".join(errors))
	errors = _bad_power_on(func(m): m.catalog_parts = "yes")
	check("catalog_parts must be true or false",
		errors.size() == 1 and "setup_pc.power_on.catalog_parts: must be true or false" in errors[0], "; ".join(errors))
	check("a mission says whether it uses the catalog",
		ModuleRegistry.load_from().mission("setup_pc.power_on").catalog_parts == false)


func _test_panel_body_size() -> void:
	var holder := Node3D.new()
	var small := Node3D.new()
	small.set_script(preload("res://scripts/ui/info_panel.gd"))
	small.name = "Small"
	small.body_size = 30
	holder.add_child(small)
	var usual := Node3D.new()
	usual.set_script(preload("res://scripts/ui/info_panel.gd"))
	usual.name = "Usual"
	holder.add_child(usual)
	await _fresh(holder)
	check("a panel draws its lines at the size it is given, 40 unless told otherwise",
		small._body_label.get_theme_font_size("font_size") == 30 and usual._body_label.get_theme_font_size("font_size") == 40,
		"%s %s" % [small._body_label.get_theme_font_size("font_size"), usual._body_label.get_theme_font_size("font_size")])


func _test_long_lists_are_cut_short() -> void:
	check("up to three names are all listed", Mission.name_list(["tray", "PSU bay", "drive bay"]) == "tray, PSU bay, drive bay")
	check("one name is just that name", Mission.name_list(["tray"]) == "tray")
	check("a longer list names the first two and counts the rest",
		Mission.name_list(["tray", "socket", "slots", "bay", "card slot", "PSU bay"]) == "tray, socket and 4 more",
		Mission.name_list(["tray", "socket", "slots", "bay", "card slot", "PSU bay"]))


func _test_monitor_screen_message() -> void:
	var screen := Node3D.new()
	screen.set_script(MonitorScreen)
	await _fresh(screen)
	screen.show_message(PackedStringArray(["The power supply is too small."]))
	check("a message turns the screen on and shows only its lines",
		screen.visible and screen.is_on and not screen.is_booting and screen.text() == "\nThe power supply is too small.", screen.text())
	check("on the dark start-up screen, not the desktop", screen._style.bg_color.is_equal_approx(MonitorScreen.BOOT_COLOR))
	screen.show_desktop("Desktop ready", PackedStringArray())
	check("the desktop replaces it once the PC starts",
		screen.text() == "Desktop ready\n" and screen._style.bg_color.is_equal_approx(MonitorScreen.DESKTOP_COLOR))


const BUILD_SLOTS := {"board": "Case/BoardTray", "cpu": "Case/CpuSocket", "ram": "Case/RamSlots",
	"storage": "Case/StorageBay", "gpu": "Case/GpuSlot", "psu": "Case/PsuBay"}
const BUILD_NODES := {"cpu": "Cpu", "ram": "Ram", "storage": "Storage", "gpu": "Gpu", "psu": "Psu"}
const BUILD_ROWS := {"starter": "Starter", "mid": "Mid", "high": "High"}
const BUILD_ORDER := ["board", "cpu", "ram", "storage", "gpu", "psu"]


## Build your own PC, loaded fresh, with a monitor that doesn't wait between boot lines.
func _build_mission() -> Node3D:
	var mission := await _fresh(BuildYourOwn.instantiate())
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	return mission


## The `tier` version of a kind of part: a board on the stand or a part on the shelf.
func _build_part(mission: Node3D, kind: String, tier: String) -> GrabbablePart:
	if kind == "board":
		return mission.get_node("Boards/" + BUILD_ROWS[tier])
	return mission.get_node("Shelf/%s/%s" % [BUILD_ROWS[tier], BUILD_NODES[kind]])


## Carries the `tier` version of `kind` to its slot, with the mouse. A board
## is pressed on its front edge, the part of it the stand leaves showing.
func _fit(mission: Node3D, kind: String, tier: String) -> void:
	var path := str(mission.get_path_to(_build_part(mission, kind, tier)))
	await _drag(mission, path, _over(mission, BUILD_SLOTS[kind]), Vector3(0, 0, 0.1) if kind == "board" else Vector3.ZERO)


## Fits a whole build: `tiers` gives each kind's tier, and any kind left out gets `tier`.
func _fit_all(mission: Node3D, tier: String, tiers := {}) -> void:
	for kind in BUILD_ORDER:
		await _fit(mission, kind, tiers.get(kind, tier))


func _press_power(mission: Node3D) -> void:
	await _drag(mission, "Finger", _over(mission, "Case/PowerButton"))


## What the plugs go in is a strip on the desk, called the same on its label and
## in the hints.
func _test_the_power_strip_has_one_name() -> void:
	for scene in [PowerOn, GoOnline]:
		var mission := await _fresh(scene.instantiate())
		check("%s: the power strip's label says so" % mission.name, mission.get_node("Wall/Label").text == "Power strip", mission.get_node("Wall/Label").text)


## The word Power beside the button is part of the button: a finger let go on it
## presses it, in Build your own PC and in the challenges.
func _test_the_word_power_is_the_button() -> void:
	for id in ["build_computer.build_your_own", "build_challenges.gaming_800", "build_challenges.editing_1500", "build_challenges.cheapest"]:
		var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
		var button: SnapZone = mission.get_node("Case/PowerButton")
		var word := button.get_node("Label") as Label3D
		var box := word.get_aabb()
		for x in [0.05, 0.5, 0.95]:
			for y in [0.1, 0.5, 0.9]:
				var at: Vector3 = word.global_transform * (box.position + box.size * Vector3(x, y, 0.5))
				var on: Array = mission.zones.filter(func(z: SnapZone) -> bool: return z.gap_to(at) == 0.0)
				check("%s: %d%% along the word Power and %d%% up is the button's, and only the button's" % [id, x * 100, y * 100], on == [button],
					[button.gap_to(at), on.map(func(z) -> String: return z.name)])


## Clicks where `at` is seen, with real mouse events.
func _click_at(mission: Node3D, at: Vector3) -> void:
	var seen: Vector2 = mission.get_node("Room/Camera3D").unproject_position(at)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = seen
		event.global_position = seen
		root.push_input(event)
		await _settle()


## The red button is there to be pressed: a click on it, or on its word, does
## what dropping the finger on it does.
func _test_a_click_presses_the_power_button() -> void:
	var boots := await _fresh(PowerOn.instantiate())
	boots.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	await _drag_all(boots, [["TowerPower/EndA", "Tower/PowerIn"], ["MonitorPower/EndA", "Monitor/PowerIn"], ["TowerPower/EndB", "Wall/Socket"]])
	await _click_at(boots, _over(boots, "Tower/PowerButton"))
	check("a click on the button before the power is in says what's first", manager.mistakes == 1
		and "First finish: power strip." in boots.panel.text(), boots.panel.text())
	await _drag(boots, "MonitorPower/EndB", _over(boots, "Wall/Socket"))
	await _click_at(boots, _over(boots, "Tower/PowerButton"))
	check("a click on the power button starts the PC", manager.state == manager.State.SUCCESS and manager.mistakes == 1,
		[manager.state, manager.mistakes])
	await _click_at(boots, _over(boots, "Tower/PowerButton"))
	check("and a click after that does nothing more", manager.state == manager.State.SUCCESS and manager.mistakes == 1)
	for id in ["build_computer.build_your_own", "build_challenges.gaming_800", "build_challenges.editing_1500", "build_challenges.cheapest"]:
		var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
		mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
		await _fit_all(mission, "high" if "editing" in id else "mid")
		check("%s: nothing pressed the button by itself" % id, manager.state == manager.State.ACTIVE and manager.mistakes == 0, [manager.state, manager.mistakes])
		var word := mission.get_node("Case/PowerButton/Label") as Label3D
		await _click_at(mission, word.global_position if id == "build_computer.build_your_own" else _over(mission, "Case/PowerButton"))
		check("%s: a click on the button starts the PC" % id, mission.get_node("Monitor/MonitorScreen").is_on, mission.panel.text())
	# A part lying in front of the button is what a click there picks up.
	var build := await _build_mission()
	build.get_node("Finger").global_position = _over(build, "Case/PowerButton") + Vector3(0, 0.02, 0.02)
	await _settle()
	await _click_at(build, build.get_node("Finger/CollisionShape3D").global_position)
	check("a click on a part in front of the button is about the part", manager.mistakes == 0, build.panel.text())


## Nobody has to guess that the finger is only one way to press it.
func _test_the_power_buttons_text_says_click() -> void:
	for id in manager.registry.missions:
		var entry: Dictionary = manager.registry.mission(id)
		for path in entry.slots:
			if entry.slots[path].get("accepts", "") == "finger":
				var intro := " ".join(PackedStringArray(entry.intro))
				var hint: String = entry.slots[path].hint
				check("%s says how to press the power button" % id, "Click" in hint and "touch" in hint
					and (not "power button" in intro or ("click" in intro and "touch" in intro)), "%s / %s" % [intro, hint])


func _test_build_scene() -> void:
	var mission := await _build_mission()
	check("Build your own PC loads with nothing out of place", mission.problems.is_empty(), "; ".join(mission.problems))
	check("it has seven slots and nineteen parts: three boards, the shelf's fifteen and the finger",
		mission.zones.size() == 7 and mission.parts.size() == 19, "%s %s" % [mission.zones.size(), mission.parts.size()])
	var boards := ["Starter", "Mid", "High"].map(func(row) -> String: return mission.get_node("Boards/" + row).display_name)
	check("the stand holds the three motherboards", boards == ["ASRock H110 Pro BTC+", "B650", "X870E"], str(boards))
	check("the registry lists it with the Computer tasks, with the plan's card text",
		mission.config.description == "Pick parts from three tiers and build a PC that works."
			and mission.config.topic == "Compatibility" and mission.config.difficulty == "Intermediate" and mission.config.category == "computer")
	check("the monitor is off until the PC starts", not mission.get_node("Monitor/MonitorScreen").is_on)


func _test_build_board_goes_first() -> void:
	var mission := await _build_mission()
	await _fit(mission, "cpu", "mid")
	check("a CPU before any motherboard is blocked: a mistake, and it goes back to the shelf",
		manager.mistakes == 1 and not _build_part(mission, "cpu", "mid").is_installed
			and "Not yet. First finish: motherboard tray." in mission.panel.text(), mission.panel.text())
	await _press_power(mission)
	check("the power button waits for every part, and the long list is cut short",
		manager.mistakes == 2 and "Not yet. First finish: motherboard tray, CPU socket and 4 more." in mission.panel.text(), mission.panel.text())
	await _fit(mission, "board", "mid")
	check("the motherboard goes in the tray, lying flat",
		_build_part(mission, "board", "mid").is_installed and "[x] motherboard tray" in mission.panel.text()
			and "Yes! The motherboard joins every part together." in mission.panel.text(), mission.panel.text())
	await _fit(mission, "gpu", "mid")
	await _drag(mission, "Shelf/Mid/Psu", _over(mission, "Case/CpuSocket"))
	check("a power supply on the CPU socket is turned away with the socket's hint",
		manager.mistakes == 3 and "The EVGA SuperNOVA 850 P2 doesn't go there. The socket takes the processor" in mission.panel.text(),
		mission.panel.text())


func _test_build_matching_tiers_boot() -> void:
	for tier in PartsCatalog.TIERS:
		var mission := await _build_mission()
		var screen = mission.get_node("Monitor/MonitorScreen")
		await _fit_all(mission, tier)
		check("%s tier: all six parts go in with no mistakes, and nothing starts yet" % tier,
			manager.mistakes == 0 and manager.state == manager.State.ACTIVE and not screen.is_on
				and BUILD_ORDER.all(func(kind) -> bool: return _build_part(mission, kind, tier).is_installed), mission.panel.text())
		await _press_power(mission)
		check("%s tier: pressing power boots the PC and finishes the mission" % tier,
			manager.state == manager.State.SUCCESS and screen.title == "Desktop ready" and "It boots!" in mission.panel.text(),
			"%s | %s" % [screen.text(), mission.panel.text()])


func _test_build_parts_that_do_not_fit() -> void:
	var mission := await _build_mission()
	await _fit(mission, "board", "starter")
	await _fit(mission, "cpu", "mid")
	check("an AM5 CPU on the LGA1151 board is turned away with the socket message, and counts as a mistake",
		manager.mistakes == 1 and not _build_part(mission, "cpu", "mid").is_installed
			and "This CPU's socket (AM5) doesn't match the motherboard (LGA1151)." in mission.panel.text(), mission.panel.text())
	await _fit(mission, "ram", "high")
	check("DDR5 memory on the DDR4 board is turned away with the notch message",
		manager.mistakes == 2 and not _build_part(mission, "ram", "high").is_installed
			and "DDR5 RAM won't fit a DDR4 slot: the notch is in a different place." in mission.panel.text(), mission.panel.text())
	await _fit(mission, "storage", "high")
	check("an NVMe drive on the H110 is turned away: its M.2 slot is SATA only",
		manager.mistakes == 3 and not _build_part(mission, "storage", "high").is_installed
			and "This board's M.2 slot only takes SATA drives, not NVMe." in mission.panel.text(), mission.panel.text())
	await _fit(mission, "cpu", "starter")
	await _fit(mission, "ram", "starter")
	await _fit(mission, "storage", "starter")
	check("the parts that match the board go in",
		["cpu", "ram", "storage"].all(func(kind) -> bool: return _build_part(mission, kind, "starter").is_installed) and manager.mistakes == 3)


func _test_build_power_rules() -> void:
	var mission := await _build_mission()
	var screen = mission.get_node("Monitor/MonitorScreen")
	var finger: GrabbablePart = mission.get_node("Finger")
	await _fit_all(mission, "high", {"psu": "mid"})
	await _press_power(mission)
	check("an RTX 5090 on a supply with no 12V-2x6 cable won't start: a mistake, with the reason on the panel",
		manager.mistakes == 1 and manager.state == manager.State.ACTIVE and not finger.is_installed
			and "The RTX 5090 needs a 12V-2x6 cable, and this power supply doesn't have one." in mission.panel.text(), mission.panel.text())
	await _fit(mission, "psu", "high")
	check("the player can swap the power supply: the new one goes in and the old one is back on the shelf",
		_build_part(mission, "psu", "high").is_installed and not _build_part(mission, "psu", "mid").is_installed
			and _build_part(mission, "psu", "mid").global_position.is_equal_approx(_build_part(mission, "psu", "mid").home_transform.origin)
			and manager.mistakes == 1)
	await _press_power(mission)
	check("with the right supply it boots, one mistake down",
		manager.state == manager.State.SUCCESS and screen.title == "Desktop ready" and manager.mistakes == 1, screen.text())
	mission = await _build_mission()
	await _fit_all(mission, "mid", {"cpu": "high", "psu": "starter"})
	await _press_power(mission)
	check("a supply that is too small won't start either, and the message says how big it should be",
		manager.mistakes == 1 and manager.state == manager.State.ACTIVE
			and "The power supply is too small: the PC shuts off under load. You need about 550 W." in mission.panel.text(), mission.panel.text())
	await _fit(mission, "cpu", "mid")
	await _press_power(mission)
	check("swapping the CPU for one that draws less also fixes it", manager.state == manager.State.SUCCESS and manager.mistakes == 1)


func _test_build_swapping_the_board() -> void:
	var mission := await _build_mission()
	await _fit(mission, "board", "mid")
	await _fit(mission, "cpu", "mid")
	await _fit(mission, "ram", "mid")
	await _fit(mission, "psu", "mid")
	await _fit(mission, "board", "starter")
	check("a different motherboard takes the tray, and the first one goes back to the stand",
		_build_part(mission, "board", "starter").is_installed and not _build_part(mission, "board", "mid").is_installed
			and _build_part(mission, "board", "mid").global_position.is_equal_approx(_build_part(mission, "board", "mid").home_transform.origin))
	check("the parts that were on the old board go back to the shelf, with no mistake counted",
		not _build_part(mission, "cpu", "mid").is_installed and not _build_part(mission, "ram", "mid").is_installed
			and not mission.get_node("Case/CpuSocket").is_filled() and not mission.get_node("Case/RamSlots").is_filled() and manager.mistakes == 0)
	check("the power supply isn't on the board, so it stays in the case", _build_part(mission, "psu", "mid").is_installed)
	check("and the panel says where the other parts went", "The parts from the old board went back to the shelf." in mission.panel.text(), mission.panel.text())
	await _fit(mission, "cpu", "starter")
	check("only once", not "went back to the shelf" in mission.panel.text(), mission.panel.text())
	await _fit(mission, "board", "mid")
	await _fit(mission, "board", "high")
	check("a board with nothing on it says nothing about parts", not "went back to the shelf" in mission.panel.text(), mission.panel.text())
	await _fit(mission, "board", "starter")
	check("and the checklist shows them as still to do",
		"[x] motherboard tray" in mission.panel.text() and "[  ] CPU socket" in mission.panel.text() and "[  ] memory slots" in mission.panel.text(),
		mission.panel.text())


func _test_build_monitor_says_why() -> void:
	var mission := await _build_mission()
	var screen = mission.get_node("Monitor/MonitorScreen")
	await _fit(mission, "board", "starter")
	await _fit(mission, "cpu", "mid")
	check("a part that doesn't fit is explained on the panel only: the PC isn't on", not screen.is_on and manager.mistakes == 1)
	await _fit_all(mission, "high", {"psu": "mid"})
	await _press_power(mission)
	check("a press of the power button that fails puts the reason on the monitor as well",
		screen.is_on and screen.text() == "\nThe RTX 5090 needs a 12V-2x6 cable, and this power supply doesn't have one."
			and "The RTX 5090 needs a 12V-2x6 cable" in mission.panel.text(), screen.text())
	await _fit(mission, "psu", "high")
	check("once a part is swapped the old message is gone: the screen is off", not screen.is_on and not screen.visible, screen.text())
	await _press_power(mission)
	check("once it starts, the desktop replaces the message", manager.state == manager.State.SUCCESS and screen.title == "Desktop ready", screen.text())


func _test_build_balanced_bonus() -> void:
	var scoring: Dictionary = ModuleRegistry.load_from().mission("build_computer.build_your_own").scoring
	check("the registry scores a working build at 90, with 10 more for a balanced one",
		scoring.full == 90 and scoring.per_mistake == 10 and scoring.balanced_bonus == 10, str(scoring))
	check("missions with no bonus have a bonus of zero", ModuleRegistry.load_from().mission("setup_pc.unbox").scoring.balanced_bonus == 0)
	var errors := _bad_power_on(func(m): m.scoring.balanced_bonus = 2.5)
	check("a bonus that isn't a whole number is caught",
		errors.size() == 1 and "setup_pc.power_on.scoring.balanced_bonus: must be a whole number" in errors[0], "; ".join(errors))
	var mission := await _build_mission()
	await _fit_all(mission, "mid")
	check("nothing is added before the PC starts", manager.bonus == 0 and manager.score == 90, manager.score)
	await _press_power(mission)
	check("a build from one tier is balanced: 90 plus the bonus is 100",
		manager.state == manager.State.SUCCESS and manager.bonus == 10 and manager.score == 100, "%s %s" % [manager.bonus, manager.score])
	mission = await _build_mission()
	await _fit_all(mission, "mid", {"cpu": "high", "ram": "high", "psu": "high"})
	await _press_power(mission)
	check("mixing neighbouring tiers is still balanced", manager.state == manager.State.SUCCESS and manager.score == 100, manager.score)
	mission = await _build_mission()
	await _fit_all(mission, "mid", {"storage": "starter", "psu": "high"})
	await _press_power(mission)
	check("a starter part beside a high-end one works but earns no bonus: 90",
		manager.state == manager.State.SUCCESS and manager.bonus == 0 and manager.score == 90, "%s %s" % [manager.bonus, manager.score])
	mission = await _build_mission()
	await _fit(mission, "cpu", "starter")
	await _fit_all(mission, "starter")
	await _press_power(mission)
	check("a mistake on the way still costs its points: a balanced build after one mistake is 90",
		manager.state == manager.State.SUCCESS and manager.mistakes == 1 and manager.score == 90, "%s %s" % [manager.mistakes, manager.score])


func _test_build_results_card() -> void:
	check("a build is summed up by its parts' names, CPU and graphics card first",
		Compatibility.summary(_tier_build("mid")) == "AMD Ryzen 5 7600, RTX 4060 Ti, DDR5-5600 2x16 GB, 1 TB NVMe Gen4, B650, EVGA SuperNOVA 850 P2",
		Compatibility.summary(_tier_build("mid")))
	check("a name that ends in a plus sign still reads clearly",
		"ASRock H110 Pro BTC+, 500 W Bronze" in Compatibility.summary(_tier_build("starter")), Compatibility.summary(_tier_build("starter")))
	check("the rules and the catalog share one list of tiers", Compatibility.TIERS == PartsCatalog.TIERS)
	check("a part that is missing is left out", Compatibility.summary([_spec("psu_high"), _spec("cpu_starter")]) == "Intel Core i5-6500, Antec NE1300G M ATX 3.1")
	var mission := await _build_mission()
	await _fit_all(mission, "mid")
	await _press_power(mission)
	check("the success panel lists the build",
		"Your build: AMD Ryzen 5 7600, RTX 4060 Ti, DDR5-5600 2x16 GB, 1 TB NVMe Gen4, B650, EVGA SuperNOVA 850 P2" in mission.panel.text(),
		mission.panel.text())
	check("with the bonus and the score", "Balanced build: +10" in mission.panel.text() and "Score: 100" in mission.panel.text(), mission.panel.text())
	mission = await _build_mission()
	await _fit_all(mission, "mid", {"storage": "starter", "psu": "high"})
	await _press_power(mission)
	check("a build with no bonus lists its parts and its score only",
		"Your build: AMD Ryzen 5 7600, RTX 4060 Ti, DDR5-5600 2x16 GB, Samsung 860 EVO 250 GB (SATA), B650, Antec NE1300G M ATX 3.1" in mission.panel.text()
			and not "Balanced build" in mission.panel.text() and "Score: 90" in mission.panel.text(), mission.panel.text())
	var other := await _fresh(Unbox.instantiate())
	check("other missions add nothing of their own to the success panel", other._result_extras().is_empty())


# ---- The headset: reaching for a big part ----

func _test_big_parts_are_grabbed_by_the_middle() -> void:
	var mission := await _fresh(Unbox.instantiate())
	var hands = mission.get_node("Room/VRGrabber")
	var tower: GrabbablePart = mission.get_node("Tower")
	var keyboard: GrabbablePart = mission.get_node("Keyboard")
	var middle: Vector3 = (tower.get_node("CollisionShape3D") as Node3D).global_position
	check("the boxed tower's origin is at one end, too far from its middle for a hand there",
		tower.global_position.distance_to(middle) > hands.grab_radius, tower.global_position.distance_to(middle))
	check("so it has a grab point at its middle", tower.grab_position().is_equal_approx(middle), tower.grab_position())
	check("a part with no grab point is reached for at its origin", keyboard.grab_position() == keyboard.global_position)
	# The headset's grabber looks through the scene being played.
	current_scene = mission
	check("a hand at the middle of the tower picks the tower", hands.part_near(middle) == tower, hands.part_near(middle))
	check("a hand over the keyboard picks the keyboard", hands.part_near(keyboard.global_position + Vector3(0, 0.03, 0)) == keyboard)
	check("a hand away from every part picks nothing", hands.part_near(Vector3(0, 1.5, 0)) == null)
	current_scene = null


# ---- After review: a finished mission stays as it ended ----

func _test_build_is_frozen_once_it_boots() -> void:
	var mission := await _fresh(BuildYourOwn.instantiate())
	var screen = mission.get_node("Monitor/MonitorScreen")
	screen.line_seconds = 0.2
	await _fit_all(mission, "mid")
	await _press_power(mission)
	check("the PC is starting up, so there is time to reach for another part",
		manager.state == manager.State.SUCCESS and screen.is_booting, manager.state)
	await _fit(mission, "gpu", "high")
	check("a graphics card dropped in during the boot is not swapped in",
		_build_part(mission, "gpu", "mid").is_installed and not _build_part(mission, "gpu", "high").is_installed
			and mission.get_node("Finger").is_installed)
	await _fit(mission, "board", "high")
	check("nor is another motherboard: every part stays in the case",
		BUILD_ORDER.all(func(kind) -> bool: return _build_part(mission, kind, "mid").is_installed))
	if screen.is_booting:
		await screen.boot_finished
	await process_frame
	check("the results card lists the build that booted, with its bonus",
		"Your build: AMD Ryzen 5 7600, RTX 4060 Ti" in mission.panel.text() and not "RTX 5090" in mission.panel.text()
			and "Balanced build: +10" in mission.panel.text() and manager.score == 100, mission.panel.text())
	await _fit(mission, "psu", "starter")
	check("and the case stays as it was after the card is up", _build_part(mission, "psu", "mid").is_installed
		and not _build_part(mission, "psu", "starter").is_installed and manager.mistakes == 0)


func _test_finished_mission_takes_no_more_parts() -> void:
	var mission := await _fresh(ConnectPeripherals.instantiate())
	await _drag_all(mission, [["HdmiCable/EndA", "Tower/GpuHdmi"], ["HdmiCable/EndB", "Monitor/HdmiIn"],
		["KeyboardCable/EndB", "Tower/Usb1"], ["MouseCable/EndB", "Tower/Usb2"]])
	check("when a mission ends its slots are locked",
		manager.state == manager.State.SUCCESS and mission.zones.all(func(z) -> bool: return z.locked))
	var bench_part := _loose_part(mission, "Spare", "usb", Vector3(0.0, 0.9, 0.3))
	await _settle()
	var port: SnapZone = mission.get_node("Tower/Usb1")
	port.swappable = true
	await _carry_and_drop(bench_part, _over(mission, "Tower/Usb1"))
	check("a locked slot takes nothing and counts nothing, even one that could swap",
		not bench_part.is_installed and port.installed_part == mission.get_node("KeyboardCable/EndB") and manager.mistakes == 0)


func _test_swap_empties_the_whole_chain() -> void:
	# A registry where the graphics card waits on the CPU, not on the board.
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	for module in data.modules:
		for m in module.missions:
			if m.id == "build_your_own":
				m.slots["Case/GpuSlot"].requires = ["Case/CpuSocket"]
	var registry = ModuleRegistry.new()
	registry.read(data)
	check("that registry is still a valid one", registry.errors.is_empty(), "; ".join(registry.errors))
	manager.use_registry(registry)
	var mission := await _build_mission()
	await _fit(mission, "board", "mid")
	await _fit(mission, "cpu", "mid")
	await _fit(mission, "gpu", "mid")
	await _fit(mission, "board", "high")
	check("swapping the motherboard sends the CPU back, and the graphics card that was waiting on the CPU",
		not _build_part(mission, "cpu", "mid").is_installed and not _build_part(mission, "gpu", "mid").is_installed
			and not mission.get_node("Case/GpuSlot").is_filled() and manager.mistakes == 0)
	check("the checklist shows the graphics card slot as waiting on the CPU again",
		"[  ] graphics card slot  (after: CPU socket)" in mission.panel.text(), mission.panel.text())


func _test_cable_keeps_its_plugs_when_it_comes_back() -> void:
	var made := await _bench_with_cable("hdmi")
	var bench: Node3D = made[0]
	var cable: Node3D = made[1]
	var port := _port(bench, "HdmiPort", "hdmi", Vector3(0.0, 0.0, -0.3))
	await _settle()
	var plug: GrabbablePart = cable.get_node("EndB")
	await _carry_and_drop(plug, port.global_position)
	bench.remove_child(cable)
	bench.add_child(cable)
	await _settle()
	check("a cable taken out of the scene and put back keeps its plug in the port",
		plug.is_installed and plug.global_position.is_equal_approx(port.snap_transform().origin), plug.global_position)


func _test_mistyped_variant_is_a_mission_problem() -> void:
	# The part's variant has to be wrong before the scene loads, as a typo in the
	# scene file would be.
	var mission: Node3D = BuildYourOwn.instantiate()
	mission.get_node("Shelf/Mid/Cpu").variant = "cpu_mdi"
	await _fresh(mission)
	check("a part whose variant isn't in the catalog is reported when the mission loads, naming the part",
		mission.problems.size() == 1 and 'part "Shelf/Mid/Cpu" has the variant "cpu_mdi"' in mission.problems[0], "; ".join(mission.problems))


func _test_monitor_text_is_in_the_registry() -> void:
	var online: Dictionary = ModuleRegistry.load_from().mission("setup_pc.go_online")
	check("the network mission's monitor text is data: what it shows at the start and once the link is up",
		online.get("monitor") == {"start": ["Desktop", "Network: not connected"], "linked": ["Connected", "This PC is on the network."]},
		str(online.get("monitor")))
	var errors := _bad_power_on(func(m): m.monitor = {"start": []})
	check("monitor text with no lines is caught", errors.size() == 1 and "setup_pc.power_on.monitor.start: must be a non-empty list of text" in errors[0], "; ".join(errors))
	errors = _bad_power_on(func(m): m.monitor = {"online": ["Connected"]})
	check("so is a kind of monitor text the game doesn't have", errors.size() == 1 and "setup_pc.power_on.monitor.online" in errors[0], "; ".join(errors))
	errors = _bad_power_on(func(m): m.monitor = {"fault": ["No signal"], "beeps": "loud"})
	check("and a beep the PC's speaker can't do", errors.size() == 1 and "setup_pc.power_on.monitor.beeps: must be one of short, long" in errors[0], "; ".join(errors))
	errors = _bad_power_on(func(m): m.slots["Tower/PowerIn"].beeps = 3)
	check("on a slot too", errors.size() == 1 and 'slot "Tower/PowerIn" beeps must be one of short, long' in errors[0], "; ".join(errors))
	# Monitor text in a scene with no monitor screen is a scene/registry mismatch.
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	for module in data.modules:
		if module.id == "setup_pc":
			module.missions[0].monitor = {"start": ["Desktop"]}
	var registry = ModuleRegistry.new()
	registry.read(data)
	manager.use_registry(registry)
	var mission := await _fresh(Unbox.instantiate())
	check("monitor text for a scene with no monitor screen is reported when the mission loads",
		mission.problems.size() == 1 and "monitor text but the scene has no MonitorScreen" in mission.problems[0], "; ".join(mission.problems))
	manager.use_registry(ModuleRegistry.load_from())
	var power := await _fresh(PowerOn.instantiate())
	check("a mission with no monitor text leaves the screen off", not power.get_node("Monitor/MonitorScreen").is_on)


func _test_build_near_misses_on_the_board() -> void:
	var mission := await _build_mission()
	await _fit(mission, "board", "mid")
	var socket: SnapZone = mission.get_node("Case/CpuSocket")
	var slots: SnapZone = mission.get_node("Case/RamSlots")
	# The corner of the board nearest the CPU's spot, well off the socket itself.
	var board: Basis = _build_part(mission, "board", "mid").global_basis
	var off_the_socket: Vector3 = socket.snap_transform().origin + board * Vector3(-0.03, 0.0, -0.026)
	await _drag(mission, "Shelf/Mid/Cpu", off_the_socket)
	check("a CPU let go on its part of the board, off the socket, still goes into the socket with no mistake",
		_build_part(mission, "cpu", "mid").is_installed and socket.is_filled() and manager.mistakes == 0, manager.mistakes)
	# The far side of the memory slots from the socket (Phase 8: the slots are
	# the board model's own, a few centimeters apart).
	await _drag(mission, "Shelf/High/Cpu", slots.snap_transform().origin + board * Vector3(-0.026, 0.0, 0.0))
	check("a CPU on the memory side of the board is told what that side is for",
		manager.mistakes == 1 and "The AMD Ryzen 9 9950X doesn't go there. The slots to the left of the CPU take memory (RAM)" in mission.panel.text(),
		mission.panel.text())
	var tray: SnapZone = mission.get_node("Case/BoardTray")
	# The board's front edge, clear of the real slots' catch boxes (Phase 8).
	await _drag(mission, "Shelf/Mid/Ram", tray.global_transform * Vector3(0.05, 0.0, 0.1))
	check("a part on the board's name strip is told every part has its own place",
		manager.mistakes == 2 and "This tray holds the motherboard. Every other part has its own place" in mission.panel.text(), mission.panel.text())


## Phase 8: in Build your own PC, parts land on the board model's own slots
## (its snap_* empties), at the board's scale, not where the old slots were.
func _test_build_parts_land_on_the_board_model() -> void:
	var mission := await _build_mission()
	await _fit(mission, "board", "mid")
	var board := _build_part(mission, "board", "mid")
	var model: Node3D = board.get_node("OcsModel")
	var scale: float = model.global_basis.get_scale().x
	var worst := 0.0
	var turned := true
	var sized := true
	for pair in [["cpu", "snap_cpu"], ["ram", "snap_ram_2"], ["gpu", "snap_pcie_x16_1"], ["storage", "snap_m2_1"]]:
		await _fit(mission, pair[0], "mid")
		var part := _build_part(mission, pair[0], "mid")
		var empty := model.find_child(pair[1], true, false) as Node3D
		if not part.is_installed or empty == null:
			check("the %s goes onto the B650" % pair[0], false)
			continue
		worst = maxf(worst, part.global_position.distance_to(empty.global_position))
		turned = turned and part.global_basis.orthonormalized().is_equal_approx(empty.global_basis.orthonormalized())
		var look: Node3D = part.get_node("OcsModel")
		sized = sized and is_equal_approx(look.global_basis.get_scale().x, scale) and look.position.is_zero_approx()
	check("the CPU, RAM, graphics card and M.2 drive land on the board model's own empties", worst < 0.0005, worst)
	check("turned as the empties say (the CPU's notches to the socket keys)", turned)
	check("each shows its OCS model at the board's scale, standing on its slot", sized)
	var socket := mission.get_node("Case/CpuSocket/CollisionShape3D") as CollisionShape3D
	var memory := mission.get_node("Case/RamSlots/CollisionShape3D") as CollisionShape3D
	var gap: Vector3 = (socket.global_position - memory.global_position).abs() - (socket.shape.size + memory.shape.size) / 2.0
	check("the socket's and the memory slots' catch boxes don't overlap", gap.x > 0.0 or gap.z > 0.0, gap)
	check("the old flat slot marks are hidden: the model shows the real slots", not mission.get_node("Case/CpuSocket/Mesh").visible)
	# A SATA drive still goes in the bay, beside the board.
	var bay: SnapZone = mission.get_node("Case/StorageBay")
	var m2 := _build_part(mission, "storage", "mid")
	var sata := _build_part(mission, "storage", "starter")
	sata.grab()
	sata.drop()
	bay.remove(m2)
	bay.put_back(m2, 0)
	check("an M.2 drive put back after the SATA drive was held goes to its own slot again", m2.is_installed
		and m2.global_position.distance_to((model.find_child("snap_m2_1", true, false) as Node3D).global_position) < 0.001, m2.global_position)
	await _fit(mission, "storage", "starter")
	check("a SATA drive swapped in goes to the drive bay, not the M.2 slot",
		sata.is_installed and sata.global_position.distance_to(bay.global_transform * Vector3(0, 0.004, 0)) < 0.001, sata.global_position)
	check("and the M.2 drive it replaced has its shelf look again", not m2.is_installed and not m2.get_node("OcsModel").position.is_zero_approx())
	# A different board: the slots move onto its model, the parts go home.
	await _fit(mission, "board", "starter")
	var starter := _build_part(mission, "board", "starter")
	var cpu := _build_part(mission, "cpu", "mid")
	check("the old board has its M.2 heatsink on again, back on the stand",
		(model.find_child("*_m2_heatsink_1", true, false) as Node3D).visible and not board.is_installed)
	check("swapping the board sends the parts home in their shelf look", not cpu.is_installed and not cpu.get_node("OcsModel").position.is_zero_approx()
		or not cpu.is_installed and cpu.get_node("OcsModel").get_meta("shelf_pose") == cpu.get_node("OcsModel").transform)
	var starter_socket := starter.get_node("OcsModel").find_child("snap_cpu", true, false) as Node3D
	check("and the CPU socket is now on the starter board's snap_cpu",
		mission.get_node("Case/CpuSocket").snap_transform().origin.distance_to(starter_socket.global_position) < 0.0005)


# --- Phase 14: names and prices that can be read, parts that stay in the case ---

const CHALLENGE := "res://scenes/build_pc/challenge_gaming_800.tscn"


## How far apart two colours' brightness is, as WCAG counts it (4.5 is enough
## for text).
func _contrast(a: Color, b: Color) -> float:
	var bright := [a.srgb_to_linear().get_luminance() + 0.05, b.srgb_to_linear().get_luminance() + 0.05]
	return bright.max() / bright.min()


## What a part's tag is read against: its own plate, else the shelf when it
## lies on it, else its outline (it's on the dark part itself).
func _behind_tag(mission: Node3D, tag: Label3D) -> Color:
	var plate := tag.get_node_or_null("Plate") as MeshInstance3D
	if plate:
		return (plate.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color
	if tag.position.y < 0.005:
		return (mission.get_node("Shelf/Mid/Board").mesh.surface_get_material(0) as StandardMaterial3D).albedo_color
	return tag.outline_modulate


func _test_part_tags_can_be_read() -> void:
	var mission := await _fresh(load(CHALLENGE).instantiate())
	var faint := []
	var broken := []
	for part in mission.parts:
		if part.spec.is_empty():
			continue
		var tag: Label3D = part.get_node("Name")
		var contrast := _contrast(tag.modulate, _behind_tag(mission, tag))
		if contrast < 4.5:
			faint.append("%s %.1f" % [part.spec.name, contrast])
		# The price is whole, and so is every word of the name.
		var price := "$%d" % int(part.spec.price)
		for word in tag.text.replace("\n", " ").split(" "):
			if ThemeDB.fallback_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x > tag.width:
				broken.append(part.spec.name)
		if not (tag.text.ends_with("\n" + price) or tag.text.ends_with(" · " + price)):
			broken.append(tag.text)
	check("every name and price stands out from what's behind it", faint.is_empty(), faint)
	check("each price ends its tag, and no word is broken", broken.is_empty(), broken)
	# The three boards stand one behind the other: no board covers a tag.
	var meshes := []
	for board in mission.get_node("Boards").find_children("*", "MeshInstance3D", true, false):
		if board.is_visible_in_tree() and board.name != "Plate":
			meshes.append([board.global_transform.affine_inverse(), board.mesh.generate_triangle_mesh()])
	var hidden := []
	# From the laptop's camera, and from a shorter player's eyes in the headset.
	for eye in [mission.get_node("Room/Camera3D").global_position, Vector3(0.0, 1.45, 0.45)]:
		for row in ["Starter", "Mid", "High"]:
			var tag: Label3D = mission.get_node("Boards/%s/Name" % row)
			var box := tag.get_aabb()
			var seen := 0
			for i in 20:
				for j in 3:
					var spot: Vector3 = tag.global_transform * (box.position + Vector3(box.size.x * (i + 0.5) / 20.0, box.size.y * (j + 0.5) / 3.0, 0.0))
					seen += int(not meshes.any(func(m) -> bool: return not m[1].intersect_segment(m[0] * eye, m[0] * spot).is_empty()))
			if seen < 57:
				hidden.append("%s: %d of 60 points in view from %s" % [tag.text, seen, eye])
	check("the three motherboards' names and prices are in full view", hidden.is_empty(), hidden)


## What decides whether a part fits is on its tag before the first try: the
## socket, the memory type and the watts. On one line, inside its plate.
func _test_part_tags_say_what_fits() -> void:
	for id in ["build_computer.build_your_own", "build_challenges.gaming_800"]:
		var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
		var silent := []
		var hangs := []
		for part in mission.parts:
			var spec: Dictionary = part.spec
			if spec.is_empty():
				continue
			var tag: Label3D = part.get_node("Name")
			var facts: Array = {"motherboard": ["socket", "ram"], "cpu": ["socket"], "ram": ["ram"], "gpu": ["watts"], "psu": ["watts"]}.get(spec.type, [])
			for fact in facts:
				var said: String = "%d W" % int(spec.watts) if fact == "watts" else spec[fact]
				if tag.text.count(said) != 1:
					silent.append("%s: %s" % [tag.text, said])
			# A shelf tag's name may wrap; the line under it, and a board's lines, not.
			var plate := tag.get_node_or_null("Plate") as MeshInstance3D
			var line := tag.text if plate else tag.text.get_slice("\n", 1) if "\n" in tag.text else ""
			var wide := ThemeDB.fallback_font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x
			var room: float = plate.mesh.get_aabb().size.x * plate.scale.x / tag.pixel_size if plate else tag.width
			if wide > room:
				hangs.append("%s: %d in %d" % [tag.text, wide, room])
		check("%s: each tag says its socket, memory type or watts, once" % id, silent.is_empty(), silent)
		check("%s: and it fits its tag" % id, hangs.is_empty(), hangs)


## "The long slot" is also what the white graphics card slot looks like, so the
## hints say where: memory left of the processor (the CPU), the graphics card behind it.
func _test_the_long_slots_are_told_by_place() -> void:
	for row in [["build_computer.install_ram", "Motherboard/RamSlot", ""], ["build_computer.identify_components", "Motherboard/RamSlot", "Motherboard/CpuSocket"]]:
		var bench := await _fresh(load(manager.registry.mission(row[0]).scene).instantiate())
		var ram: Vector3 = _over(bench, row[1])
		var cpu: Vector3 = _over(bench, row[2]) if row[2] != "" else (bench.find_child("snap_cpu", true, false) as Node3D).global_position
		check("%s: the hint says left of the processor, and that's where it is" % row[0], ("left of the processor" in bench.get_node(row[1]).hint or "left of the CPU" in bench.get_node(row[1]).hint) and ram.x < cpu.x - 0.02,
			[bench.get_node(row[1]).hint, ram, cpu])
	var mission := await _build_mission()
	for tier in ["starter", "mid", "high"]:
		await _fit(mission, "board", tier)
		var cpu := _over(mission, "Case/CpuSocket")
		check("%s board: memory is left of the CPU and the graphics card behind it, as the hints say" % tier,
			_over(mission, "Case/RamSlots").x < cpu.x - 0.02 and "left of the CPU" in mission.get_node("Case/RamSlots").hint
			and _over(mission, "Case/GpuSlot").z < cpu.z - 0.02 and "behind the CPU" in mission.get_node("Case/GpuSlot").hint,
			[cpu, _over(mission, "Case/RamSlots"), _over(mission, "Case/GpuSlot")])


## A part in the case can be pulled out again, not only swapped, and that's no
## mistake. It goes back to the shelf with its shelf look.
func _test_built_parts_can_be_pulled_out() -> void:
	var mission := await _fresh(load(CHALLENGE).instantiate())
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	var looks := {}
	for kind in BUILD_ORDER:
		looks[kind] = _build_part(mission, kind, "starter").get_node("OcsModel").transform
	await _fit_all(mission, "starter")
	await _press_power(mission)
	var misses: int = manager.mistakes
	check("the monitor shows what the build can do", mission.get_node("Monitor/MonitorScreen").is_on)
	for kind in ["gpu", "psu", "storage", "ram", "cpu"]:
		var part := _build_part(mission, kind, "starter")
		await _drag(mission, str(mission.get_path_to(part)), Vector3(-0.3, 0.9, 0.35))
		check("the %s can be pulled out of the case" % kind, not part.is_installed and not mission.get_node(BUILD_SLOTS[kind]).is_filled()
			and part.global_position.is_equal_approx(part.home_transform.origin), part.global_position)
		check("and it's its old self on the shelf, tag and all", part.get_node("Name").visible
			and part.get_node("OcsModel").transform.is_equal_approx(looks[kind]))
		check("the monitor is off: that build isn't in the case now", not mission.get_node("Monitor/MonitorScreen").is_on)
	check("pulling parts out costs nothing", manager.mistakes == misses, [manager.mistakes, misses])
	check("the checklist shows them as still to do", mission.panel.progress_text() == "1 of 7", mission.panel.progress_text())
	for kind in ["cpu", "ram", "storage", "gpu", "psu"]:
		await _fit(mission, kind, "mid" if kind == "gpu" else "starter")
	await _press_power(mission)
	check("and the PC can be built again", manager.state == manager.State.SUCCESS, mission.panel.text())


func _test_installed_parts_hide_their_tags() -> void:
	var mission := await _fresh(load(CHALLENGE).instantiate())
	await _fit_all(mission, "starter")
	var showing := []
	for kind in BUILD_ORDER:
		if _build_part(mission, kind, "starter").get_node("Name").visible:
			showing.append("the %s's name" % kind)
		if kind != "psu" and mission.get_node(BUILD_SLOTS[kind] + "/Label").visible:
			showing.append(BUILD_SLOTS[kind])
	check("an installed part's tag and its slot's label are hidden, so they don't pile up on the board (the power supply's stays: it's out of sight)", showing.is_empty(), showing)
	await _fit(mission, "gpu", "mid")
	check("a part that goes back to the shelf has its tag again", _build_part(mission, "gpu", "starter").get_node("Name").visible
		and not _build_part(mission, "gpu", "mid").get_node("Name").visible)
	await _fit(mission, "board", "mid")
	check("and an emptied bay its label", mission.get_node("Case/StorageBay/Label").visible and not mission.get_node("Case/BoardTray/Label").visible)


## The boxes of a node's visible meshes, in the world.
func _mesh_boxes(node: Node3D) -> Array:
	return node.find_children("*", "MeshInstance3D", true, false).filter(func(m) -> bool: return m.is_visible_in_tree()).map(
		func(m) -> AABB: return m.global_transform * m.get_aabb())


func _test_seated_cards_stay_over_the_case() -> void:
	var touching := []
	for tier in PartsCatalog.TIERS:
		var mission := await _build_mission()
		await _fit(mission, "board", "starter")
		await _fit(mission, "gpu", tier)
		var stand := _mesh_boxes(mission.get_node("Boards/Mid")) + _mesh_boxes(mission.get_node("Boards/High"))
		if _mesh_boxes(_build_part(mission, "gpu", tier)).any(func(box) -> bool: return stand.any(func(other) -> bool: return box.intersects(other))):
			touching.append(tier)
		if tier == "starter":
			var cooler := _build_part(mission, "gpu", "starter").find_child("gpu_starter_radiator", true, false) as Node3D
			check("the GTX 1070 is without the water cooler that hangs beside it", not cooler.visible)
	check("no installed graphics card reaches into the motherboards on the stand", touching.is_empty(), touching)


func _test_a_memory_kit_fills_two_slots() -> void:
	# Two sticks go in the second and fourth slots of four (what the B650's and
	# X870E's makers ask for), or in both slots of two.
	for case in [["starter", "starter", 1, 2], ["mid", "mid", 2, 4], ["high", "high", 2, 4]]:
		var mission := await _build_mission()
		await _fit(mission, "board", case[0])
		await _fit(mission, "ram", case[1])
		var ram := _build_part(mission, "ram", case[1])
		var board: Node3D = _build_part(mission, "board", case[0]).get_node("OcsModel")
		var second := ram.get_node_or_null("SecondStick") as Node3D
		var slots := [case[2], case[3]].map(func(n) -> Vector3: return (board.find_child("snap_ram_%d" % n, true, false) as Node3D).global_position)
		check("%s: a kit of two sticks fills slots %d and %d" % [ram.spec.name, case[2], case[3]], second != null and second.visible
			and slots.all(func(at) -> bool: return minf(ram.global_position.distance_to(at), second.global_position.distance_to(at)) < 0.0005),
			[ram.global_position, second.global_position if second else null, slots])
		if case[0] == "mid":
			await _fit(mission, "ram", "high")
			check("the kit it was swapped for goes back to the shelf whole", second != null and not second.visible and not ram.is_installed)


# --- Phase 7: the instruction panel ------------------------------------------

const InfoPanelScript := preload("res://scripts/ui/info_panel.gd")


## A bare InfoPanel, on its own under the root.
func _bare_panel() -> Node3D:
	var panel := Node3D.new()
	panel.set_script(InfoPanelScript)
	return await _fresh(panel)


func _test_panel_draws_real_steps() -> void:
	var panel = await _bare_panel()
	panel.show_steps("Install the RAM", PackedStringArray(["[x] motherboard tray", "[  ] CPU socket",
		"[  ] memory slots  (after: CPU socket)"]))
	check("a checklist is drawn as steps: done, the one you're on, then the rest",
		panel.step_states() == [panel.STEP_DONE, panel.STEP_CURRENT, panel.STEP_TODO], panel.step_states())
	check("each step shows its name, without the [x] marks",
		panel.step_texts() == ["motherboard tray", "CPU socket", "memory slots"], panel.step_texts())
	check("a step that waits on another says so in a smaller line under it",
		panel.step_notes() == ["", "", "after: CPU socket"], panel.step_notes())
	check("the title row counts the steps: 1 of 3", panel.progress_text() == "1 of 3", panel.progress_text())
	check("the panel's plain text is the same checklist as before",
		panel.text() == "Install the RAM\n[x] motherboard tray\n[  ] CPU socket\n[  ] memory slots  (after: CPU socket)", panel.text())
	panel.show_steps("Install the RAM", PackedStringArray(["[x] motherboard tray", "[x] CPU socket"]))
	check("with every step done there's no current step, and it says 2 of 2",
		panel.step_states() == [panel.STEP_DONE, panel.STEP_DONE] and panel.progress_text() == "2 of 2",
		[panel.step_states(), panel.progress_text()])
	panel.show_text("Welcome", PackedStringArray(["Plain lines stay plain."]))
	check("plain text (an intro) has no steps and no count", panel.step_states().is_empty() and panel.progress_text() == "",
		[panel.step_states(), panel.progress_text()])


func _test_panel_title_row() -> void:
	var panel = await _bare_panel()
	panel.show_steps("Install the RAM", PackedStringArray(["[  ] memory slots"]))
	var room_alone: float = panel.title_room()
	panel.set_header("Build a Computer", "task_install_ram")
	check("the title row has the act's name over the title", panel.act_label_text() == "Build a Computer", panel.act_label_text())
	check("and the task's picture", panel.find_child("Image_task_install_ram", true, false) != null)
	check("the title's room leaves space for the picture and the count", panel.title_room() < room_alone,
		[panel.title_room(), room_alone])
	var mission := await _fresh(Unbox.instantiate())
	check("a mission gives its panel its act and its picture",
		mission.panel.act == "Set up a pre-built PC" and mission.panel.icon == "task_unbox", [mission.panel.act, mission.panel.icon])


func _test_panel_hint_box() -> void:
	var mission := await _fresh(Unbox.instantiate())
	await _drag(mission, "Tower", _over(mission, "Desk/TowerSpot"))
	var panel = mission.panel
	var monitor_hint: String = mission.get_node("Desk/MonitorSpot").hint
	check("the step you're on is the monitor's spot", panel.step_states()[1] == panel.STEP_CURRENT, panel.step_states())
	check("its hint is in a quiet box of its own", panel.hint == monitor_hint and panel.hint_showing(), [panel.hint, panel.hint_showing()])
	check("the hint isn't mixed into the checklist", not monitor_hint in panel.text(), panel.text())
	check("the box sits right under the step you're on", panel.hint_follows_step() == 1, panel.hint_follows_step())


func _test_panel_miss_fades() -> void:
	var mission := await _fresh(Unbox.instantiate())
	var panel = mission.panel
	panel.miss_seconds = 0.1
	await _drag(mission, "Keyboard", _over(mission, "Desk/TowerSpot"))
	check("a miss shows with its icon, under the steps", panel.miss_showing and panel.miss.begins_with("The keyboard doesn't go there")
		and panel.find_child("MissIcon", true, false) != null, panel.miss)
	check("the steps stay up while it does", panel.step_states().size() == 4, panel.step_states())
	check("the hint box steps aside while the miss is up (the miss says the hint)", not panel.hint_showing())
	await create_timer(0.8).timeout
	check("then the miss fades away and the hint comes back", not panel.miss_showing and panel.hint_showing(),
		[panel.miss_showing, panel.hint_showing()])
	await _drag(mission, "Tower", _over(mission, "Desk/TowerSpot"))
	check("a part that goes in is not a miss", not panel.miss_showing)


func _test_panel_success_screen() -> void:
	var mission := await _fresh(Unbox.instantiate())
	await _drag_all(mission, [["Tower", "Desk/TowerSpot"], ["Monitor", "Desk/MonitorSpot"],
		["Keyboard", "Desk/KeyboardSpot"], ["Mouse", "Desk/MouseSpot"]])
	await _settle()
	var panel = mission.panel
	var stats: Array = panel.stat_texts()
	check("the success screen shows the score, time and mistakes as three numbers",
		stats.size() == 3 and stats[0] == ["Score", "100"] and stats[1][0] == "Time" and stats[2] == ["Mistakes", "0"], stats)
	var body: PackedStringArray = panel.body_lines()
	check("then what the mission taught, in the registry's words",
		not body.is_empty() and body[0] == str(mission.config.success[0]), body)
	check("and last the saving status", body[body.size() - 1] == manager.registry.say("saving")
		or body[body.size() - 1].contains("aved"), body)
	check("the numbers come before the words", panel.stats_before_body())
	check("no steps or count on the success screen", panel.step_states().is_empty() and panel.progress_text() == "")


## The longest lines the score reporter can put under a result: the outcomes in
## scripts/net/score_reporter.gd and the reasons in training_api.gd, with a
## user ID as long as GitHub allows.
const SAVE_LINES := ["Score saved to test_student_with_a_very_long_account_id's progress.",
	"Score saved to test_student_with_a_very_long_account_id's progress.\nYour teacher can see this result.",
	"Score saved to test_student_with_a_very_long_account_id's progress.\nYour teacher asked for 100. You got 90.",
	"Score kept on this device. test_student_with_a_very_long_account_id signed out, so it will be sent when they sign in again.",
	"Score kept on this device. Your sign-in ran out. Sign in again to send it.",
	"Score kept on this device. OCS VR now uses your normal OCS account. Sign in with that one.",
	"Score kept on this device. It will be sent later. The OCS VR server had a problem. Try again in a few minutes.",
	"Score saved on this device. Sign in before you play to save scores to your OCS account.",
	"Score kept on this device. It will be sent later. The OCS VR server isn't answering. Check the Wi-Fi, or try again in a few minutes.",
	"Score kept on this device. It will be sent later. This Wi-Fi may need you to sign in to it first. A web page answered, not the server."]


## Every mission's success screen, with its real words (what it taught, its
## bonus or how to get it, the job's times, the build), where next and the
## saving line, is all on the panel, in Free Play and in Story Mode.
func _test_success_panel_fits_every_mission() -> void:
	manager.scene_opener = func(_path: String) -> void: pass
	var cut := []
	var small := []
	var short := []
	var seen := 0
	var size := func(panel) -> int: return panel._body_label.get_theme_font_size("font_size")
	var saves := root.get_node("SaveService")
	var had: Dictionary = saves.profile.duplicate(true)
	var story_map = Mission.StoryMap.load_from(manager.registry)
	for id in manager.registry.missions:
		var shown := []
		# In Free Play with a best time to show, or just beaten. In Story Mode as
		# the task that finishes its act, which has the longest last line, and as
		# the one that finishes its chapter.
		for mode in [["Free Play", "free_play", "", {"best_time_s": 700}], ["Free Play", "free_play", "", {"best_time_s": 800}],
				["Story Mode", "story", "cloud" if id.begins_with("cloud_") else "irl", {}, "act"],
				["Story Mode", "story", "cloud" if id.begins_with("cloud_") else "irl", {}, "chapter"]]:
			_finish_the_story(saves)
			if str(mode[-1]) == "act":
				# A task of another act is still to do.
				var other: Array = story_map.chapter(mode[2]).acts.filter(func(act) -> bool:
					return act.tasks[0].mission != "" and not act.tasks.any(func(task) -> bool: return task.id == id))
				saves.profile.story[mode[2]].completed.erase(other[0].tasks[0].id)
			manager.return_scene = Mission.MENU_SCENE
			manager.return_label = mode[0]
			manager.play_mode = mode[1]
			manager.story_chapter = mode[2]
			saves.last_before = mode[3]
			var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
			var panel = mission.panel
			var screen: Node = mission._monitor_screen()
			if screen:
				screen.line_seconds = 0.0
			manager.note_grab()
			for i in 12:
				manager.note_mistake()
			for bonus in ([false, true] if _give_result(mission) else [false]):
				manager.bonus = 20 if bonus else 0
				_give_result(mission, bonus)
				mission._save_message = ""
				await mission._on_module_completed(id, 100, 725)
				for line in [""] + SAVE_LINES:
					mission._save_message = line
					mission._show_result()
					await _settle(2)
					seen += 1
					var what := "%s in %s, %s" % [id, mode[0], [bonus, panel.content_height(), panel.content_room(), size.call(panel)]]
					if panel.overflows():
						cut.append(what)
					if size.call(panel) < panel.BODY_SIZE_MIN:
						small.append(what)
				shown = Array(panel.body_lines())
				if panel.stars_showing() != 3 or (mode[1] == "free_play") != (panel.stat_texts()[1][0] != "Time"):
					cut.append("%s: no stars or best time %s" % [id, panel.stat_texts()])
				var back: Array = shown.filter(func(l) -> bool: return "Back to " + mode[0] in l)
				if (mode[1] == "story" and not id.get_slice(".", 0) in ["build_challenges", "troubleshoot"]) != back.any(func(l) -> bool:
						return " complete. Next: " in l if str(mode[-1]) == "chapter" else l.begins_with("Act ")):
					cut.append("%s in %s: the act's or the ending's line %s" % [id, mode[0], back])
				if back.is_empty() or not (mission.config.practice or shown.has(SAVE_LINES[-1])) or not shown.has(str(mission.config.success[-1])):
					cut.append("%s: a line is missing %s" % [id, shown])
					continue
				# 3 words a second, after 4 to notice it: a slow reader finishes.
				var words := " ".join(shown.filter(func(l) -> bool: return not l in back and not l in SAVE_LINES)).split(" ", false).size()
				var stays := int(back[0].get_slice(" in ", 1))
				if stays < maxi(6, floori(4.0 + words / 3.0)):
					short.append("%s: %d s for %d words" % [id, stays, words])
	check("all 30 missions' success screens fit their panels, in both modes, with every bonus and saving line", cut.is_empty() and seen >= 30 * 3 * (1 + SAVE_LINES.size()),
		[seen, cut])
	check("and no words are smaller than the smallest readable size", small.is_empty(), small)
	check("and each stays up long enough to read, 6 seconds or more", short.is_empty(), short)
	saves.profile = had
	saves.last_before = {}
	manager.return_scene = ""
	manager.return_label = ""
	manager.play_mode = ""
	manager.story_chapter = ""


## A save with every Story task done, for the panel's "Act 2 complete".
func _finish_the_story(saves: Node) -> void:
	for chapter in saves.chapter_tasks():
		if not saves.profile.story.has(chapter):
			saves.profile.story[chapter] = saves.new_chapter()
		saves.profile.story[chapter].completed = saves.chapter_tasks()[chapter]


## Plays Unbox the PC from the menu in this mode, with this many mistakes, in
## `seconds`. Gives back the mission and what it told the sounds.
func _play_unbox(mode: String, mistakes := 0, seconds := 41) -> Array:
	manager.scene_opener = func(_path: String) -> void: pass
	manager.return_scene = Mission.MENU_SCENE
	manager.return_label = "Story Mode" if mode == "story" else "Free Play"
	manager.play_mode = mode
	manager.story_chapter = "irl" if mode == "story" else ""
	var clock := [0]
	manager.now_ms = func() -> int: return clock[0]
	var mission := await _fresh(Unbox.instantiate())
	var heard := []
	if mission.has_signal("result_shown"):
		mission.connect("result_shown", func(stars: int, act_done: bool) -> void: heard.append([stars, act_done]))
	manager.note_grab()
	for i in mistakes:
		manager.note_mistake()
	clock[0] = seconds * 1000
	await _drag_all(mission, [["Tower", "Desk/TowerSpot"], ["Monitor", "Desk/MonitorSpot"],
		["Keyboard", "Desk/KeyboardSpot"], ["Mouse", "Desk/MouseSpot"]])
	return [mission, heard]


func _back_from_play() -> void:
	manager.return_scene = ""
	manager.return_label = ""
	manager.play_mode = ""
	manager.story_chapter = ""
	manager.now_ms = Time.get_ticks_msec


## A save of its own for one test. Gives back the one there was.
func _new_save(saves: Node) -> Dictionary:
	var had: Dictionary = saves.profile
	saves.profile = saves.new_profile()
	return had


func _test_success_panel_has_stars() -> void:
	var saves := root.get_node("SaveService")
	var had := _new_save(saves)
	for t in [[0, 3], [1, 2], [2, 2], [3, 1], [12, 1]]:
		var played := await _play_unbox("free_play", t[0])
		var panel = played[0].panel
		check("%d mistakes: %d of 3 stars beside the title" % t, panel.stars_showing() == t[1] and played[1] == [[t[1], false]],
			[panel.stars_showing(), played[1]])
		check("and the title still fits", panel.title_width() <= panel.title_room(), [panel.title_width(), panel.title_room()])
	var mission: Node = (await _play_unbox("free_play"))[0]
	mission._on_report_finished(true, "Score saved.", "setup_pc.unbox")
	check("they stay when the saving line comes in", mission.panel.stars_showing() == 3, mission.panel.stars_showing())
	mission.panel.show_steps("Unbox the PC", PackedStringArray(["[  ] tower spot"]))
	check("and are gone from anything that isn't a result", mission.panel.stars_showing() == mission.panel.NO_STARS)
	saves.set_setting("rewards", "hide")
	var hidden := await _play_unbox("free_play", 0, 30)
	check("with Stars and streak hidden: no stars, and just Time", hidden[0].panel.stars_showing() == hidden[0].panel.NO_STARS
		and hidden[0].panel.stat_texts()[1] == ["Time", "0:30"] and hidden[1] == [[0, false]], [hidden[0].panel.stat_texts(), hidden[1]])
	saves.profile = had
	_back_from_play()


func _test_success_panel_has_your_best_time() -> void:
	var saves := root.get_node("SaveService")
	var had := _new_save(saves)
	# [mode, seconds, what's under the time]
	for t in [["free_play", 41, "Time"], ["free_play", 55, "Time (best 0:41)"], ["free_play", 41, "Time (best 0:41)"],
			["free_play", 30, "Time, your best yet"], ["story", 50, "Time"], ["story", 45, "Time, your best yet"], ["free_play", 31, "Time (best 0:30)"]]:
		var played := await _play_unbox(t[0], 0, t[1])
		check("%s in %d s says \"%s\"" % t, played[0].panel.stat_texts()[1] == [t[2], "0:%02d" % t[1]], played[0].panel.stat_texts())
	saves.profile = had
	_back_from_play()


func _test_success_panel_says_an_act_is_complete() -> void:
	var saves := root.get_node("SaveService")
	var had := _new_save(saves)
	var last_line := func(mission: Node) -> String: return mission.panel.footer_lines()[0]
	var played := await _play_unbox("story")
	check("the first of four tasks doesn't finish the act", last_line.call(played[0]).begins_with("Back to Story Mode in ") and played[1] == [[3, false]],
		[last_line.call(played[0]), played[1]])
	saves.profile = saves.new_profile()
	for id in ["setup_pc.connect_peripherals", "setup_pc.power_on", "setup_pc.go_online"]:
		saves.record_task_result(id, 100, 30, 1, "story", "irl")
	played = await _play_unbox("free_play")
	check("nor does the last one in Free Play", last_line.call(played[0]).begins_with("Back to Free Play in ") and played[1] == [[3, false]], last_line.call(played[0]))
	played = await _play_unbox("story", 3)
	check("the last one in Story Mode does, and the panel says so", last_line.call(played[0]).begins_with("Act 1 complete. Back to Story Mode in ")
		and played[1] == [[1, true]], [last_line.call(played[0]), played[1]])
	played = await _play_unbox("story")
	check("playing it again doesn't say it again", last_line.call(played[0]).begins_with("Back to Story Mode in ") and played[1] == [[3, false]], last_line.call(played[0]))
	saves.profile = had
	_back_from_play()


## The run that finishes a chapter says that its ending is open, and which one.
func _test_success_panel_leads_to_the_ending() -> void:
	var saves := root.get_node("SaveService")
	var had := _new_save(saves)
	var tasks: Array = saves.chapter_tasks().irl.filter(func(id: String) -> bool: return id != "setup_pc.unbox" and not manager.registry.mission(id).is_empty())
	var last_line := func(mission: Node) -> String: return mission.panel.footer_lines()[0]
	for id in tasks.slice(1):
		saves.record_task_result(id, 100, 30, 1, "story", "irl")
	var played := await _play_unbox("story")
	check("with one task left there's no word of an ending", last_line.call(played[0]).begins_with("Back to Story Mode in "), last_line.call(played[0]))
	saves.profile.story.irl.completed.erase("setup_pc.unbox")
	saves.profile.story.irl.results.erase("setup_pc.unbox")
	saves.record_task_result(tasks[0], 100, 30, 1, "story", "irl")
	saves.set_setting("rewards", "hide")
	played = await _play_unbox("story")
	check("the last task of the chapter leads to its ending, stars hidden or not",
		last_line.call(played[0]).begins_with("IRL complete. Next: Switch it all on. Back to Story Mode in "), last_line.call(played[0]))
	saves.set_setting("rewards", "show")
	played = await _play_unbox("story")
	check("playing it again doesn't say it again", last_line.call(played[0]).begins_with("Back to Story Mode in "), last_line.call(played[0]))
	saves.profile = had
	_back_from_play()


## Fills in what a finished run would have for the missions that add lines of
## their own: a build (the longest names) or tiles handed out. Returns true
## for those.
func _give_result(mission: Node, passed := false) -> bool:
	if mission.has_method("build_specs"):
		mission._booted = _tier_build("high")
		if mission.config.has("challenge"):
			mission.challenge_result = BuildStats.judge(mission._booted, mission.config.challenge)
			mission.challenge_result.passed = passed
		return true
	if "job_zones" in mission and not mission.job_zones.is_empty():
		for id in mission.job_zones:
			mission.job_counts[id] = 3
		if not passed and mission.job_zones.size() > 0:
			# One machine with more tiles than the rest: the longer line.
			var first = mission.job_zones.values()[0]
			first.installed_parts.assign([mission.parts[0], mission.parts[1], mission.parts[2]])
		else:
			for zone in mission.job_zones.values():
				zone.installed_parts.clear()
		return true
	return false


## A player who has finished reading doesn't have to wait: "Back to menu" goes
## on at once, and the panel says so.
func _test_success_panel_can_be_left_at_once() -> void:
	var opened := []
	manager.scene_opener = func(path: String) -> void: opened.append(path)
	manager.return_scene = Mission.MENU_SCENE
	manager.return_label = "Free Play"
	var mission := await _fresh(Unbox.instantiate())
	manager.note_grab()
	manager.complete()
	await _settle()
	check("the success screen says Back to menu goes on now", "press Back to menu" in mission.panel.text(), mission.panel.text())
	check("and waits until it's pressed", opened.is_empty(), opened)
	mission.get_node("Room/BackButton").press()
	check("pressing Back to menu on the success screen goes back at once", opened == [Mission.MENU_SCENE], opened)
	manager.return_scene = ""
	manager.return_label = ""


## "in 13 seconds" is the time that's really left, not where it started.
func _test_success_panel_counts_down() -> void:
	var usual: float = manager.advance_delay_s
	for spec in [["the menu", Mission.MENU_SCENE], ["the next mission", ""]]:
		manager.return_scene = spec[1]
		manager.return_label = "Free Play"
		manager.auto_advance = true
		manager.advance_delay_s = 3.0
		var opened := []
		manager.scene_opener = func(path: String) -> void: opened.append(path)
		var mission := await _fresh(Unbox.instantiate())
		manager.note_grab()
		manager.complete()
		await _settle()
		var first := _seconds_said(mission)
		await create_timer(2.2).timeout
		var later := _seconds_said(mission)
		check("going on to %s, the seconds count down" % spec[0], first >= 3 and later in [first - 2, first - 3], "%d, then %d after 2 seconds" % [first, later])
		check("and that's what the panel draws", mission.panel.footer_drawn().contains("in %d second" % later), mission.panel.footer_drawn())
		await create_timer(maxf(0.1, later - 0.8)).timeout
		check("down to 1 second, in good English", opened.is_empty() and "in 1 second" in mission.panel.text() and not "1 seconds" in mission.panel.text(), mission.panel.text())
	manager.advance_delay_s = usual
	manager.auto_advance = false
	manager.return_scene = ""
	manager.return_label = ""


## Where the game goes next and the saving were in 24 pixel text on every success
## panel, 10 pixels on a laptop's screen, also with half the panel empty.
func _test_the_last_lines_are_big_enough_to_read() -> void:
	manager.scene_opener = func(_path: String) -> void: pass
	manager.return_scene = Mission.MENU_SCENE
	manager.return_label = "Free Play"
	var small := []
	for id in manager.registry.missions:
		var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
		var screen: Node = mission._monitor_screen()
		if screen:
			screen.line_seconds = 0.0
		manager.note_grab()
		_give_result(mission, true)
		await mission._on_module_completed(id, 100, 125)
		mission._save_message = "Score saved to Ada's progress."
		mission._show_result()
		await _settle(2)
		var footer: Label = mission.panel.find_child("Footer", true, false)
		if footer.get_theme_font_size("font_size") < 26 or mission.panel.overflows():
			small.append("%s: %d" % [id, footer.get_theme_font_size("font_size")])
	check("the success panel's last lines are easy to read in every mission", small.is_empty(), small)
	manager.return_scene = ""
	manager.return_label = ""


## The first mission a new player opens, whichever it is, says how to hold a part
## and how to leave, for the laptop or for the headset. Unbox the PC and Install
## the RAM, where people start, always do. (The headset's words are in the tool
## tests, with its other tests.)
func _test_a_new_player_is_told_the_controls() -> void:
	var saves := root.get_node("SaveService")
	var had := _new_save(saves)
	var silent := []
	var cut := []
	for id in manager.registry.missions:
		var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
		var said: String = mission.panel.text()
		if not ("let go" in said and "Esc" in said) or "grip" in said:
			silent.append("%s: %s" % [id, said])
		if mission.panel.overflows():
			cut.append(id)
	check("whichever mission a new player opens first says how to use the mouse, and that Esc leaves", silent.is_empty(), silent)
	check("and it still fits every panel", cut.is_empty(), cut)
	saves.record_task_result("setup_pc.unbox", 100, 30, 1)
	var told := []
	for id in ["setup_pc.unbox", "build_computer.install_ram", "setup_pc.go_online"]:
		var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
		told.append("let go" in mission.panel.text())
	check("after that only the two first missions still do", told == [true, true, false], told)
	saves.profile = had


func _seconds_said(mission: Node) -> int:
	var found := RegEx.create_from_string("in (\\d+) second").search(mission.panel.text())
	return int(found.get_string(1)) if found else -1


## "after: memory (RAM)", not "after: memory RAM)".
func _test_panel_notes_keep_their_brackets() -> void:
	var panel = await _bare_panel()
	panel.show_steps("Build", PackedStringArray(["[  ] memory (RAM)", "[  ] processor (CPU)  (after: memory (RAM))"]))
	check("a step's note keeps the brackets in a part's name", panel.step_notes() == ["", "after: memory (RAM)"], panel.step_notes())
	var faint := []
	for label in panel.find_child("Steps", true, false).find_children("*", "Label", true, false):
		if label.get_theme_color("font_color") == panel.MenuTheme.FAINT:
			faint.append(label.text)
	check("and is in text you can read, not the faint decoration color", faint.is_empty(), faint)


## No mission's title is cut short with "..." once the steps' count shows.
func _test_no_title_is_cut() -> void:
	var cut := []
	var panel = await _bare_panel()
	for id in manager.registry.missions:
		var entry: Dictionary = manager.registry.mission(id)
		panel.set_header(entry.module_title, entry.image)
		panel.show_steps(entry.title, PackedStringArray(["[  ] a step"]))
		if panel.title_width() > panel.title_room():
			cut.append("%s: %d in %d" % [entry.title, panel.title_width(), panel.title_room()])
	check("every mission's title fits beside its picture and the steps' count", cut.is_empty(), cut)


func _test_panel_long_checklists_fit() -> void:
	var panel = await _bare_panel()
	var ten := PackedStringArray()
	for i in 10:
		ten.append(("[x] " if i < 3 else "[  ] ") + "graphics card power cable number %d" % (i + 1))
	panel.set_header("Build a Computer", "task_install_ram")
	panel.show_steps("Connect every power cable in the case", ten, "Yes! The cable goes in the socket.")
	await _settle(4)
	check("a 10 step checklist fits the panel", not panel.overflows(), [panel.content_height(), panel.content_room()])
	check("by drawing its steps smaller, never under the smallest size",
		panel.step_size < panel.body_size and panel.step_size >= panel.BODY_SIZE_MIN, panel.step_size)
	var eighteen := PackedStringArray()
	for i in 18:
		eighteen.append(("[x] " if i < 12 else "[  ] ") + "graphics card power cable number %d" % (i + 1))
	panel.show_steps("Connect every power cable in the case", eighteen, "Yes! The cable goes in the socket.")
	await _settle(4)
	check("an 18 step checklist fits too", not panel.overflows(), [panel.content_height(), panel.content_room()])
	check("by folding the done steps into one row", panel.folded == 12 and panel.step_states()[0] == panel.STEP_DONE
		and panel.step_texts()[0] == "12 done", [panel.folded, panel.step_texts().slice(0, 2)])
	check("the count still counts every step", panel.progress_text() == "12 of 18", panel.progress_text())
	var thirty := PackedStringArray()
	for i in 30:
		thirty.append("[  ] graphics card power cable number %d" % (i + 1))
	panel.show_steps("Connect every power cable in the case", thirty)
	await _settle(4)
	var states: Array = panel.step_states()
	var texts: Array = panel.step_texts()
	check("30 steps still to do fit: the current one first, the rest as \"N more\"", not panel.overflows()
		and states[0] == panel.STEP_CURRENT and texts[texts.size() - 1] == "%d more" % panel.cut and panel.cut > 0,
		[panel.content_height(), texts])


## A panel that nobody changes isn't drawn again every frame (72 times a second
## in the headset, for every panel in the room).
func _test_panel_draws_only_when_it_changes() -> void:
	var panel = await _bare_panel()
	panel.miss_seconds = 0.2
	var drawing := func() -> bool: return panel._viewport.render_target_update_mode in [SubViewport.UPDATE_ALWAYS, SubViewport.UPDATE_WHEN_VISIBLE] or panel.is_processing()
	panel.show_steps("Build", PackedStringArray(["[  ] CPU socket", "[  ] memory slots"]))
	check("a change is drawn", drawing.call())
	for i in 8:
		await process_frame
	check("then the panel rests until the next one", not drawing.call(), panel._viewport.render_target_update_mode)
	panel.set_tone(panel.TONE_DONE)
	check("a new tone is a change too", drawing.call())
	for i in 8:
		await process_frame
	panel.show_steps("Build", PackedStringArray(["[  ] CPU socket", "[  ] memory slots"]), "Not there.", true)
	await create_timer(0.35).timeout
	check("a miss is drawn all the while it fades", panel.miss_showing and drawing.call(), [panel.miss_showing, drawing.call()])
	await create_timer(1.0).timeout
	check("and then the panel rests again", not panel.miss_showing and not drawing.call(), [panel.miss_showing, drawing.call()])
	var screen = await _fresh(MonitorScreen.new())
	check("a monitor's screen draws only while it can be seen", screen._viewport.render_target_update_mode == SubViewport.UPDATE_WHEN_VISIBLE,
		screen._viewport.render_target_update_mode)


## A part going in changes the rows it has to, and makes none again.
func _test_panel_keeps_its_rows() -> void:
	var panel = await _bare_panel()
	var rows := func() -> Array:
		return panel.find_child("Steps", true, false).get_children().filter(func(n) -> bool: return n.name != "Hint").map(func(n) -> int: return n.get_instance_id())
	var said := func() -> Array:
		return panel.find_child("Steps", true, false).find_children("*", "Label", true, false).filter(func(l) -> bool: return l.is_visible_in_tree()).map(func(l) -> String: return l.text)
	panel.show_steps("Build", PackedStringArray(["[  ] CPU socket", "[  ] memory slots  (after: CPU socket)", "[  ] drive bay"]), "", false, "The square one.")
	var before: Array = rows.call()
	check("the rows say the steps, the hint under the first", said.call() == ["CPU socket", "The square one.", "memory slots", "after: CPU socket", "drive bay"], said.call())
	panel.show_steps("Build", PackedStringArray(["[x] CPU socket", "[  ] memory slots", "[  ] drive bay"]), "Yes!", false, "The long ones.")
	check("after a part goes in, the same rows say the new steps", rows.call() == before
		and said.call() == ["CPU socket", "memory slots", "The long ones.", "drive bay"], said.call())
	panel.show_steps("Build", PackedStringArray(["[x] CPU socket", "[  ] memory slots"]))
	check("a shorter list drops the rows it doesn't need", rows.call() == before.slice(0, 2) and said.call() == ["CPU socket", "memory slots"], said.call())
	panel.show_text("Welcome", PackedStringArray(["Hello."]))
	check("and plain text shows none", said.call().is_empty(), said.call())


func _test_panel_corners_are_clear() -> void:
	var panel = await _bare_panel()
	check("outside a panel's rounded corners there's nothing, not a grey square", panel._viewport.transparent_bg)
	var backing := panel.find_child("Backing", true, false) as Panel
	check("and its words stay on a solid backing, whatever the room behind is", backing != null
		and (backing.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a == 1.0)


# --- Phase 9: Build your own PC challenges and the monitor's stats -------------

const BuildStats := preload("res://scripts/parts/build_stats.gd")
const PERF_FIELDS := {"cpu": "cpu_score", "gpu": "gpu_score", "ram": "gb", "storage": "read_mbs"}


func _build_of(ids: Array) -> Array:
	return ids.map(func(id: String) -> Dictionary: return _spec(id))


func _test_parts_have_prices_and_numbers() -> void:
	var missing := []
	for id in PartsCatalog.shared().parts:
		var part: Dictionary = PartsCatalog.shared().spec(id)
		if int(part.get("price", 0)) <= 0:
			missing.append(id + ".price")
		if PERF_FIELDS.has(part.type) and int(part.get(PERF_FIELDS[part.type], 0)) <= 0:
			missing.append("%s.%s" % [id, PERF_FIELDS[part.type]])
	check("every part has a price and its performance number", missing.is_empty(), missing)
	check("a higher tier costs more", ["cpu", "board", "ram", "gpu", "storage", "psu"].all(func(kind: String) -> bool:
		return _spec(kind + "_starter").price < _spec(kind + "_mid").price and _spec(kind + "_mid").price < _spec(kind + "_high").price))


func _test_build_stats_come_from_the_parts() -> void:
	var starter := _tier_build("starter")
	check("a build's price adds up its parts", BuildStats.price(starter) == 350, BuildStats.price(starter))
	check("the starter build runs the game at 56 fps, held back by its graphics card",
		BuildStats.fps(starter) == 56 and BuildStats.bottleneck(starter) == "gpu", [BuildStats.fps(starter), BuildStats.bottleneck(starter)])
	var better_card := _build_of(["board_starter", "cpu_starter", "ram_starter", "storage_starter", "gpu_mid", "psu_starter"])
	check("a better graphics card on the old CPU only reaches 60 fps: now the CPU holds it back",
		BuildStats.fps(better_card) == 60 and BuildStats.bottleneck(better_card) == "cpu", [BuildStats.fps(better_card), BuildStats.bottleneck(better_card)])
	check("a high-end build is fastest", BuildStats.fps(_tier_build("high")) == 160, BuildStats.fps(_tier_build("high")))
	check("a video export is mostly the CPU's work, and 8 GB of memory slows it",
		BuildStats.export_s(starter) == 189 and BuildStats.export_s(_tier_build("mid")) == 60, [BuildStats.export_s(starter), BuildStats.export_s(_tier_build("mid"))])
	check("an NVMe drive boots faster than a SATA one", BuildStats.boot_s(_tier_build("mid")) == 5 and BuildStats.boot_s(starter) == 15,
		[BuildStats.boot_s(_tier_build("mid")), BuildStats.boot_s(starter)])
	check("power draw is the CPU, the graphics card and the rest", BuildStats.power_draw(_tier_build("high")) == 845, BuildStats.power_draw(_tier_build("high")))
	check("a part that draws more runs hotter", BuildStats.gpu_temp(_tier_build("high")) == 80 and BuildStats.gpu_temp(_tier_build("high")) > BuildStats.gpu_temp(starter))


func _test_challenges_judge_builds() -> void:
	var gaming := {"budget": 800, "measure": "fps", "target": 60}
	var cheap_card := _build_of(["board_starter", "cpu_starter", "ram_starter", "storage_starter", "gpu_mid", "psu_starter"])
	var r := BuildStats.judge(cheap_card, gaming)
	check("60 fps for $800: the starter build with a mid graphics card passes ($600, 60 fps)",
		r.passed and r.spent == 600 and r.value == 60, r)
	r = BuildStats.judge(_tier_build("starter"), gaming)
	check("the plain starter build is in budget but misses the fps", not r.passed and r.in_budget and not r.target_met, r)
	r = BuildStats.judge(_tier_build("mid"), gaming)
	check("the mid build makes the fps but is over budget", not r.passed and not r.in_budget and r.target_met, r)
	var editing := {"budget": 1500, "measure": "export_s", "target": 50}
	r = BuildStats.judge(_build_of(["board_mid", "cpu_high", "ram_mid", "storage_starter", "gpu_mid", "psu_mid"]), editing)
	check("editing for $1,500: a high-end CPU on a mid build exports in 46 s for $1,450", r.passed and r.value == 46 and r.spent == 1450, r)
	r = BuildStats.judge(_tier_build("mid"), editing)
	check("a time target is met by being at most the target: 60 s misses 50 s", not r.target_met, r)
	r = BuildStats.judge(_tier_build("starter"), {"budget": 400})
	check("a budget-only challenge passes on the price alone", r.passed and r.spent == 350, r)
	var lines: PackedStringArray = BuildStats.judge_lines(BuildStats.judge(cheap_card, gaming))
	check("its line says the money and the target", lines == PackedStringArray(["Spent $600 of $800. Game: 60 fps (target: 60 or more)."]), lines)
	lines = BuildStats.miss_lines(BuildStats.judge(_tier_build("mid"), gaming), _tier_build("mid"))
	check("over budget, it says by how much, and that the target was met",
		lines == PackedStringArray(["Spent $1040 of $800: $240 over budget.", "Game: 96 fps (target: 60 or more): met."]), lines)
	var almost := _build_of(["board_mid", "cpu_high", "ram_mid", "storage_starter", "gpu_starter", "psu_mid"])
	lines = BuildStats.miss_lines(BuildStats.judge(almost, editing), almost)
	check("a missed export time says which part would help", lines[0] == "Spent $1200 of $1500: in budget."
		and lines[1] == "Video export: 51 s (target: 50 s or less): missed. A faster graphics card would help.", lines)
	lines = BuildStats.miss_lines(BuildStats.judge(_tier_build("starter"), editing), _tier_build("starter"))
	check("too little memory is named first", "Too little memory slows it" in lines[1], lines)


## Every build that meets each challenge, as its tiers in _every_build's order
## (board, cpu, ram, storage, gpu, psu; s, m and h) and its price. Each
## challenge needs a choice: at least two ways to win.
const CHALLENGE_WINNERS := {
	"gaming_800": ["ssssms $600", "ssssmm $685"],
	"editing_1500": ["mhmsmm $1450", "mhmmmm $1490"],
	"cheapest": ["ssssss $350", "sssssm $435"],
}


func _test_every_challenge_has_a_choice() -> void:
	var working := _every_build().filter(func(b) -> bool: return _build_works(_build_of(b)))
	for id in CHALLENGE_WINNERS:
		var mission: Dictionary = ModuleRegistry.load_from().mission("build_challenges." + id)
		var winners := []
		for b in working:
			var r := BuildStats.judge(_build_of(b), mission.challenge)
			if r.passed:
				winners.append("%s $%d" % ["".join(b.map(func(part) -> String: return part.split("_")[1][0])), r.spent])
		winners.sort()
		var want: Array = CHALLENGE_WINNERS[id].duplicate()
		want.sort()
		check("%s: of the 729 builds, these win: %s" % [id, ", ".join(want)], winners == want, winners)
		var budget := "$" + _with_comma(int(mission.challenge.budget))
		check("%s: its title, card and intro all say its %s budget" % [id, budget],
			budget in mission.title and budget in mission.description and budget in mission.intro[0], [mission.title, mission.description, mission.intro[0]])


## 1500 as people write it: "1,500".
func _with_comma(n: int) -> String:
	return str(n) if n < 1000 else "%d,%03d" % [n / 1000, n % 1000]


func _test_registry_reads_challenges() -> void:
	var registry = ModuleRegistry.load_from()
	check("the registry loads the challenges cleanly", registry.errors.is_empty(), "; ".join(registry.errors))
	var gaming: Dictionary = registry.mission("build_challenges.gaming_800")
	check("a challenge starts from Build your own PC's data", gaming.get("catalog_parts") == true
		and gaming.get("slots", {}).size() == registry.mission("build_computer.build_your_own").slots.size()
		and gaming.get("challenge", {}).get("budget") == 800, gaming.keys())
	check("the editing hint names the graphics card too: with the GTX 1070 the best CPU is one second over",
		"The graphics card helps too." in registry.mission("build_challenges.editing_1500").intro[2])
	check("with its own title, scene and scoring", gaming.title == "Challenge: 60 fps for $800"
		and gaming.scene == "res://scenes/build_pc/challenge_gaming_800.tscn" and gaming.scoring.full == 80)
	check("the challenges are in Free Play's Computer list", ["build_challenges.gaming_800", "build_challenges.editing_1500",
		"build_challenges.cheapest"].all(func(id) -> bool: return registry.missions_in("computer").any(func(m) -> bool: return m.full_id == id)))
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	var challenges: Array = data.modules.filter(func(m) -> bool: return m.id == "build_challenges")[0].missions
	var bad := ModuleRegistry.new()
	challenges[0].challenge = {"budget": 0, "measure": "speed", "target": 60}
	challenges[1].like = "build_computer.nope"
	bad.read(data)
	var said := "; ".join(bad.errors)
	check("a bad budget, measure or like is reported", "challenge.budget" in said and "challenge.measure" in said and "like" in said, said)


func _test_monitor_shows_the_stats() -> void:
	var mission := await _build_mission()
	var screen = mission.get_node("Monitor/MonitorScreen")
	await _fit_all(mission, "mid")
	await _press_power(mission)
	await _settle()
	check("once the PC starts, the monitor shows what it can do", screen.title == "Desktop ready"
		and screen.lines == BuildStats.monitor_lines(_tier_build("mid")), screen.text())
	check("each number with why", "Game: 96 fps, set by the graphics card" in screen.text()
		and "Boot: 5 s from an NVMe drive" in screen.text() and "Power: 325 W of the supply's 850 W" in screen.text(), screen.text())
	check("and it all fits the screen", not screen.overflows(), [screen.content_height(), screen.content_room()])


func _test_challenge_mission_plays() -> void:
	var mission := await _fresh(load("res://scenes/build_pc/challenge_gaming_800.tscn").instantiate())
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	check("a challenge loads as its own mission", mission.problems.is_empty() and manager.mission.full_id == "build_challenges.gaming_800",
		"; ".join(mission.problems))
	var tag := _build_part(mission, "gpu", "mid").get_node("Name") as Label3D
	check("each shelf part's tag shows its price", tag.text == "RTX 4060 Ti\n160 W · $400", tag.text)
	await _fit_all(mission, "starter", {"gpu": "mid"})
	await _press_power(mission)
	check("a build that meets the challenge earns its bonus", manager.state == manager.State.SUCCESS and manager.score == 100
		and "Spent $600 of $800." in mission.panel.text() and "Challenge met: +20" in mission.panel.text(), mission.panel.text())
	check("plain Build your own PC shows no prices", _build_part(await _build_mission(), "gpu", "mid").get_node("Name").text == "RTX 4060 Ti\n160 W")


## A build that boots but misses the challenge isn't a finished mission: the
## player sees why, and can swap parts and press power again.
func _test_missed_challenge_can_be_tried_again() -> void:
	var mission := await _fresh(load("res://scenes/build_pc/challenge_gaming_800.tscn").instantiate())
	var screen = mission.get_node("Monitor/MonitorScreen")
	screen.line_seconds = 0.0
	var heard := _listen(screen)
	var finished := []
	var on_finished := func(id: String, score: int, _s: int) -> void: finished.append([id, score])
	manager.module_completed.connect(on_finished)
	await _fit_all(mission, "starter")
	await _press_power(mission)
	var said: String = mission.panel.text()
	check("a build that misses the challenge doesn't finish the mission", manager.state == manager.State.ACTIVE and finished.is_empty()
		and not "Lesson complete!" in said, said)
	check("it counts as one mistake, like any press of the power button that fails", manager.mistakes == 1 and manager.bonus == 0, manager.mistakes)
	check("the panel says it boots, why it missed and what to do next", "It boots" in said and "Spent $350 of $800: in budget" in said
		and "56 fps" in said and "60 or more" in said and "graphics card" in said and "press the power button again" in said, said)
	check("the monitor shows what the build can do", screen.is_on and "Game: 56 fps, set by the graphics card" in screen.text(), screen.text())
	check("no slot is locked and the finger is free again", mission.zones.all(func(z) -> bool: return not z.locked)
		and not mission.get_node("Case/PowerButton").is_filled() and not mission.get_node("Finger").is_installed)
	check("it did start: its fans turn and it beeps once", _fans(mission) == ["case_fan_rear", "gpu_starter_fan", "psu_starter_fan"] and heard == [["short"]], [_fans(mission), heard])
	await _fit(mission, "gpu", "high")
	check("changing a part stops them", _fans(mission).is_empty(), _fans(mission))
	check("a part can be swapped, and the monitor goes off until the next try", _build_part(mission, "gpu", "high").is_installed
		and not screen.is_on and not screen.visible)
	await _fit(mission, "psu", "high")
	await _press_power(mission)
	check("a build over budget is told by how much", manager.state == manager.State.ACTIVE and manager.mistakes == 2
		and "Spent $2455 of $800: $1655 over budget" in mission.panel.text(), mission.panel.text())
	await _fit(mission, "gpu", "mid")
	await _fit(mission, "psu", "starter")
	await _press_power(mission)
	check("meeting it finishes the mission once: 100 less 10 for each miss", manager.state == manager.State.SUCCESS and manager.score == 80
		and finished == [["build_challenges.gaming_800", 80]] and "Challenge met: +20" in mission.panel.text(), [manager.score, finished, mission.panel.text()])
	manager.module_completed.disconnect(on_finished)


## Everything the success panel says fits it, with the menu's "Back to" line
## and the longest saving line.
func _test_build_results_fit_the_panel() -> void:
	manager.return_scene = "res://scenes/menus/menu.tscn"
	manager.return_label = "Free Play"
	var opener: Callable = manager.scene_opener
	manager.scene_opener = func(_path: String) -> void: pass
	for case in [["build_your_own", {"board": "mid", "cpu": "mid", "ram": "mid", "storage": "starter", "gpu": "mid", "psu": "high"}],
			["challenge_gaming_800", {"gpu": "mid"}], ["challenge_editing_1500", {"board": "mid", "cpu": "high", "ram": "mid", "gpu": "mid", "psu": "mid"}],
			["challenge_cheapest", {}]]:
		var mission := await _fresh(load("res://scenes/build_pc/%s.tscn" % case[0]).instantiate())
		mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
		await _fit_all(mission, "starter", case[1])
		await _press_power(mission)
		mission._on_report_finished(false, "Score not saved: no account is set up on this computer.", mission.mission_id)
		await process_frame
		check("%s: every line of the success panel fits" % case[0], manager.state == manager.State.SUCCESS and not mission.panel.overflows()
			and "Back to Free Play" in mission.panel.text(), "%d of %d px: %s" % [mission.panel.content_height(), mission.panel.content_room(), mission.panel.text()])
		check("%s: it says what the build taught" % case[0], not "Every part in this PC works" in mission.panel.text()
			and not "Here's how your build did" in mission.panel.text())
	manager.return_scene = ""
	manager.return_label = ""
	manager.scene_opener = opener


# --- The OCS monitor and keyboard (Dec 11, #82 and #85) ---------------------------

func _test_monitor_and_keyboard_are_the_ocs_models() -> void:
	var monitor: Node = load("res://scenes/setup_pc/props/monitor.tscn").instantiate()
	var keyboard: Node = load("res://scenes/setup_pc/props/keyboard.tscn").instantiate()
	check("the monitor prop is the OCS monitor, the old boxes hidden", monitor.get_node_or_null("OcsModel") != null
		and monitor.get_node("OcsModel").scene_file_path.ends_with("ocs_monitor.glb") and not monitor.get_node("Panel").visible)
	check("the keyboard prop is the OCS keyboard", keyboard.get_node_or_null("OcsModel") != null
		and keyboard.get_node("OcsModel").scene_file_path.ends_with("ocs_keyboard.glb") and not keyboard.get_node("Keys").visible)
	monitor.free()
	keyboard.free()
	var mission := await _build_mission()
	var screen = mission.get_node("Monitor/MonitorScreen")
	check("a monitor's screen finds the OCS monitor's own screen surface", screen.model_screen != null)
	check("while the PC is off, that surface keeps its dark glass", screen.model_screen.material_override == null)
	await _fit_all(mission, "mid")
	await _press_power(mission)
	await _settle()
	var on: StandardMaterial3D = screen.model_screen.material_override
	check("once it boots, the picture is on the model's glass, not a panel behind it",
		on != null and on.albedo_texture == screen._viewport.get_texture() and not screen.get_node("Screen").visible)
	var glass: Vector3 = screen.model_screen.get_aabb().size * screen.model_screen.global_transform.basis.get_scale()
	check("and it's drawn at the model screen's size, so its text fits", is_equal_approx(screen.size.x, maxf(glass.x, maxf(glass.y, glass.z))),
		[screen.size, glass])


# ---- the ports, plugs, lights and labels are where the models have them ----

## Set up a pre-built PC's three cable missions, against the shared checks.
func _test_act1_ports_are_the_models_own() -> void:
	for scene in [ConnectPeripherals, PowerOn, GoOnline]:
		var mission := await _fresh(scene.instantiate())
		var eye: Vector3 = mission.get_node("Room/Camera3D").global_position
		for row in [
			["every port is the model's own port", PortChecks.ports_off_their_models(mission)],
			["the plugs that are already in stand in the models' ports", PortChecks.fixed_plugs_off_their_models(mission)],
			["the link lights sit on their models", PortChecks.lights_off_their_models(mission)],
			["no label is inside or behind something", PortChecks.labels_out_of_sight(mission, eye)],
			["the player can see every port", PortChecks.ports_out_of_sight(mission, eye)],
			["the drop areas of different ports don't overlap", PortChecks.drop_areas_overlap(mission)],
		]:
			check("%s: %s" % [mission.name, row[0]], row[1].is_empty(), "; ".join(row[1]))


## The two look-alike ports beside the right ones: neither takes the plug, and
## each says what it is for.
func _test_wrong_ports_that_teach() -> void:
	var mission := await _fresh(ConnectPeripherals.instantiate())
	var hdmi: GrabbablePart = mission.get_node("HdmiCable/EndA")
	manager.note_grab()
	await _carry_and_drop(hdmi, _over(mission, "Tower/BoardHdmi"))
	check("an HDMI plug on the motherboard's own port is turned away, and the panel says to use the graphics card's",
		not hdmi.is_installed and manager.mistakes == 1 and "graphics card" in mission.panel.text(), mission.panel.text())
	await _carry_and_drop(hdmi, _over(mission, "Tower/GpuHdmi"))
	check("the same plug goes into the graphics card", mission.get_node("Tower/GpuHdmi").installed_part == hdmi)
	mission = await _fresh(GoOnline.instantiate())
	var plug: GrabbablePart = mission.get_node("EthernetCable/EndB")
	manager.note_grab()
	await _carry_and_drop(plug, _over(mission, "Router/Wan"))
	check("the PC's cable on the router's WAN port is turned away: a mistake that says what WAN is for",
		not plug.is_installed and not mission.get_node("Router/Lan1").is_filled() and manager.mistakes == 1
			and "WAN port goes out to the internet" in mission.panel.text(), mission.panel.text())
	await _carry_and_drop(plug, _over(mission, "Router/Lan1"))
	check("and the LAN port beside it takes it", plug.is_installed)


## In the headset the trigger both grabs and presses the Back to menu plate, so
## no part may lie where one hand reaches both.
func _test_grabbing_never_reaches_the_back_button() -> void:
	var apart: float = preload("res://scripts/ui/back_button.gd").POKE_REACH + 0.12
	var near := []
	for scene in [Unbox, ConnectPeripherals, PowerOn, GoOnline]:
		var mission := await _fresh(scene.instantiate())
		var button: Node3D = mission.get_node("Room/BackButton")
		for part in mission.parts:
			var gap: float = part.grab_position().distance_to(button.global_position)
			if gap < apart:
				near.append("%s %s: %.0f cm" % [mission.name, part.name, gap * 100.0])
		if scene == Unbox:
			await _drag_all(mission, [["Tower", "Desk/TowerSpot"], ["Monitor", "Desk/MonitorSpot"]])
			var camera: Camera3D = mission.get_node("Room/Camera3D")
			var hidden := 0
			for x in [-0.08, 0.0, 0.08]:
				for y in [-0.022, 0.022]:
					if not button.is_under(camera.unproject_position(button.global_transform * Vector3(x, y, 0.004))):
						hidden += 1
			check("Unbox: once the tower and the monitor stand, they don't cover Back to menu", hidden == 0, "%d of 6 points" % hidden)
	check("no part lies where the trigger would also press Back to menu", near.is_empty(), "; ".join(near))


## The monitor's sockets are on its back. In Plug in power it stands with its
## back to the player until its cable is in, then turns so they see it boot.
func _test_monitor_turns_to_face_the_player() -> void:
	var moving: bool = MenuTheme.reduce_motion
	MenuTheme.reduce_motion = true
	var mission := await _fresh(PowerOn.instantiate())
	var monitor: Node3D = mission.get_node("Monitor")
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	var to_eye: Vector3 = mission.get_node("Room/Camera3D").global_position - monitor.global_position
	check("the monitor starts with its back to the player", monitor.global_basis.z.dot(to_eye) < 0.0)
	manager.note_grab()
	await _carry_and_drop(mission.get_node("TowerPower/EndA"), _over(mission, "Tower/PowerIn"))
	check("the tower's cable doesn't turn it", monitor.global_basis.z.dot(to_eye) < 0.0)
	await _carry_and_drop(mission.get_node("MonitorPower/EndA"), _over(mission, "Monitor/PowerIn"))
	var plug: GrabbablePart = mission.get_node("MonitorPower/EndA")
	check("its own cable does: the screen faces the player", monitor.global_basis.z.dot(to_eye) > 0.0)
	check("and the plug is still in its socket",
		plug.is_installed and plug.global_position.distance_to(mission.get_node("Monitor/PowerIn").snap_transform().origin) < 0.001, plug.global_position)
	await _carry_and_drop(mission.get_node("TowerPower/EndB"), _over(mission, "Wall/Socket"))
	await _carry_and_drop(mission.get_node("MonitorPower/EndB"), _over(mission, "Wall/Socket"))
	await _carry_and_drop(mission.get_node("Finger"), _over(mission, "Tower/PowerButton"))
	check("with both in the wall and the button pressed it boots", manager.state == manager.State.SUCCESS and mission.get_node("Monitor/MonitorScreen").is_on)
	check("no wire runs through its screen", _wires_through_the_screen(mission).is_empty(), _wires_through_the_screen(mission))
	MenuTheme.reduce_motion = moving
	mission = await _fresh(GoOnline.instantiate())
	check("nor in Connect to the network", _wires_through_the_screen(mission).is_empty(), _wires_through_the_screen(mission))


func _wires_through_the_screen(mission: Node3D) -> Array:
	var screen: Node3D = mission.get_node("Monitor/MonitorScreen")
	var through := []
	for cable in mission.find_children("*", "Node3D", true, false):
		if not cable.has_method("wire_ends") or cable.wire_ends().size() < 2:
			continue
		var a: Vector3 = screen.to_local(cable.wire_ends()[0])
		var b: Vector3 = screen.to_local(cable.wire_ends()[1])
		if a.z * b.z < 0.0:
			var at := a.lerp(b, a.z / (a.z - b.z))
			if absf(at.x) < 0.18 and absf(at.y) < 0.115:
				through.append(String(cable.name))
	return through



# --- Acts 2 and 3: the screens, the sockets and the words --------------------

func _act_2_3(mission_name: String) -> Node3D:
	return await _fresh(load("res://scenes/build_computer/%s.tscn" % mission_name).instantiate())


## Lets go with the cursor on `seen`, a point in the picture, as a player aims.
func _drag_to_sight(mission: Node3D, part_path: String, seen: Vector3) -> void:
	var part: GrabbablePart = mission.get_node(part_path)
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	if grabber.try_grab_at(camera.unproject_position((part.get_node("CollisionShape3D") as Node3D).global_position)) != part:
		check("pressing on %s through the camera picks it up" % part_path, false)
		return
	grabber.carry_to(camera.unproject_position(seen))
	await _settle()
	grabber.release()
	await _settle()


## Diagnose a failure said "no picture" beside a bright desktop. The screen is
## the clue: nothing, then the message, then the PC starts.
## Everything a monitor announces from now on, for the sounds: [signal's
## values], or ["started"] and ["finished"] for a boot.
func _listen(screen: Node) -> Array:
	var heard := []
	if screen.has_signal("beeped"):
		screen.connect("beeped", func(kind) -> void: heard.append([String(kind)]))
	if screen.has_signal("boot_line_shown"):
		screen.connect("boot_line_shown", func(index: int, total: int) -> void: heard.append([index, total]))
	if screen.has_signal("boot_started"):
		screen.connect("boot_started", func(_screen) -> void: heard.append(["started"]))
	screen.boot_finished.connect(func() -> void: heard.append(["finished"]))
	return heard


## The fans turning in a mission, by name, and whether any is on.
func _fans(mission: Node) -> Array:
	var spin = mission.get_node_or_null("FanSpin")
	return spin.fans.map(func(f) -> String: return String(f.mesh.name)) if spin and spin.is_on else []


func _is_lit(mission: Node, piece: String) -> bool:
	var light = mission.find_child(piece, true, false)
	return light != null and light.material_override is StandardMaterial3D and light.material_override.albedo_color == MenuTheme.DONE


## The PC wakes up: fans, then the start-up test, then the picture, and the
## little lights with them.
func _test_the_pc_wakes_up() -> void:
	var mission := await _fresh(PowerOn.instantiate())
	var screen = mission.get_node("Monitor/MonitorScreen")
	screen.line_seconds = 0.0
	var heard := _listen(screen)
	check("before power the lights are dark and the fans still", not _is_lit(mission, "ocs_keyboard_leds")
		and not _is_lit(mission, "ocs_monitor_led") and _fans(mission).is_empty())
	var fan: MeshInstance3D = mission.find_child("pc_tower_fan_rear", true, false)
	var rest: Transform3D = fan.transform if fan else Transform3D()
	await _boot_power_on(mission)
	check("the boot announces its start, each line and its end, in that order",
		heard == [["started"], [0, 4], [1, 4], [2, 4], [3, 4], ["finished"]], heard)
	check("the tower's rear fan turns", _fans(mission) == ["pc_tower_fan_rear"], _fans(mission))
	check("the keyboard's and the monitor's lights are on", _is_lit(mission, "ocs_keyboard_leds") and _is_lit(mission, "ocs_monitor_led"))
	if fan == null:
		return
	await create_timer(0.4).timeout
	check("really turns", not fan.transform.is_equal_approx(rest), fan.transform)
	var spin = mission.get_node("FanSpin")
	var hub: Vector3 = rest * (fan.get_meta("hub") as Vector3)
	var wobble := 0.0
	for i in 24:
		spin.turn_to(TAU * i / 24.0)
		wobble = maxf(wobble, (fan.transform * (fan.get_meta("hub") as Vector3)).distance_to(hub))
	check("round its own middle, not round the tower", wobble < 0.0005, wobble)


func _test_reduce_motion_keeps_the_fans_still() -> void:
	MenuTheme.reduce_motion = true
	var mission := await _fresh(PowerOn.instantiate())
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	await _boot_power_on(mission)
	check("with Reduce motion the fans stay still and the lights still come on", manager.state == manager.State.SUCCESS
		and _fans(mission).is_empty() and _is_lit(mission, "ocs_keyboard_leds"), _fans(mission))
	MenuTheme.reduce_motion = false


## Only what's in the PC has power: not the parts left on the shelf.
func _test_only_the_build_wakes_up() -> void:
	var mission := await _build_mission()
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	var bar := mission.get_node("Shelf/High/Ram").find_child("ram_high_lightbar", true, false) as MeshInstance3D
	await _fit_all(mission, "high")
	check("before power the memory's light bar is dark", bar != null and not _is_lit(mission.get_node("Shelf/High/Ram"), "ram_high_lightbar"))
	await _press_power(mission)
	await _settle()
	var on := _fans(mission)
	on.sort()
	check("the fans in the build turn: the case's, the graphics card's two and the power supply's", on == ["case_fan_rear", "gpu_high_fan_1", "gpu_high_fan_2", "psu_high_fan"], on)
	check("and the memory's light bar comes on", _is_lit(mission.get_node("Shelf/High/Ram"), "ram_high_lightbar"))
	mission = await _build_mission()
	await _fit_all(mission, "mid")
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	await _press_power(mission)
	check("a light bar on the shelf stays dark", manager.state == manager.State.SUCCESS and not _is_lit(mission.get_node("Shelf/High/Ram"), "ram_high_lightbar"))


func _test_diagnose_screen_shows_the_fault() -> void:
	var mission := await _act_2_3("diagnose_failure")
	var screen = mission.get_node("Monitor/MonitorScreen")
	screen.line_seconds = 0.0
	check("a PC with no picture: the monitor is dark and says No signal", screen.text().strip_edges() == "No signal"
		and screen._style.bg_color == screen.BOOT_COLOR, screen.text())
	var heard := _listen(screen)
	await create_timer(1.0).timeout
	check("it beeps as the panel says: three long ones, once", heard == [["long"]] and "three long beeps" in mission.panel.text(), heard)
	var meter = mission.get_node("Multimeter")
	meter.return_delay_s = 0.0
	meter.return_time_s = 0.0
	heard.clear()
	await _drag(mission, "Multimeter", _over(mission, "PsuCheck"))
	check("testing a part that works makes no beep", heard.is_empty(), heard)
	await _drag(mission, "Multimeter", _over(mission, "RamProblem"))
	check("testing the dead RAM beeps again", heard == [["long"]], heard)
	heard.clear()
	await _drag(mission, "Ram", _over(mission, "RamProblem"))
	check("with the RAM fixed the screen says what's still wrong", screen.is_on and "No boot device found" in screen.text(), screen.text())
	check("and one short beep says the memory passed, as the panel does", heard == [["short"]] and "one short beep" in mission.panel.text(), heard)
	await _drag(mission, "Multimeter", _over(mission, "RamProblem"))
	check("the new RAM is quiet under the meter", heard.size() == 1, heard)
	await _drag(mission, "Ssd", _over(mission, "DriveProblem"))
	await _settle()
	check("with the drive fixed the PC starts", manager.state == manager.State.SUCCESS and "Desktop" in screen.text(), screen.text())
	check("and then the success panel comes up", "Fixed!" in mission.panel.text(), mission.panel.text())


## Execute a task: the photo was on the screen before it was opened, and the
## screen itself turned it away.
func _test_photo_opens_on_the_screen() -> void:
	var mission := await _act_2_3("execute_task")
	var screen = mission.get_node("Monitor/MonitorScreen")
	check("the screen is dark until the photo is opened", not screen.is_on and not screen.visible)
	await _drag_all(mission, [["PhotoFile", "MemoryStage"], ["PhotoFile", "CpuStage"]])
	check("and while the CPU works on it", not screen.is_on)
	var photo: GrabbablePart = mission.get_node("PhotoFile")
	var glass: MeshInstance3D = screen.model_screen
	await _drag_to_sight(mission, "PhotoFile", glass.global_transform * glass.get_aabb().get_center())
	check("let go on the monitor, the photo is on the screen", manager.state == manager.State.SUCCESS and manager.mistakes == 0
		and screen.is_on and screen.picture != null, "%s %s" % [manager.state, mission.panel.text()])
	check("and not in front of it any more", not photo.is_visible_in_tree())


## Whatever stands on the desk, the laptop player can read the whole panel:
## the camera can't move to look round it.
func _test_nothing_covers_the_instructions() -> void:
	for mission_name in ["identify_components", "assemble_system", "execute_task", "add_capacity", "diagnose_failure", "swap_ssd", "cooler_paste"]:
		var mission := await _act_2_3(mission_name)
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		var board: Node3D = mission.panel
		var half: Vector2 = board.size / 2.0
		var corners := PackedVector2Array()
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			corners.append(camera.unproject_position(board.global_transform * Vector3(corner.x * half.x, corner.y * half.y, 0)))
		var eye := camera.global_position
		var in_front := {}
		for mesh in mission.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh == null or not mesh.is_visible_in_tree() or board.is_ancestor_of(mesh) or mission.get_node("Room").is_ancestor_of(mesh):
				continue
			for point in mesh.mesh.get_faces():
				var at: Vector3 = mesh.global_transform * point
				if eye.distance_to(at) < eye.distance_to(board.global_position) and Geometry2D.is_point_in_polygon(camera.unproject_position(at), corners):
					in_front[mission.get_path_to(mesh)] = true
					break
		check("%s: nothing stands in front of the instructions" % mission_name, in_front.is_empty(), in_front.keys())


## Assemble the system: the cable lay beside a black cube on the desk. It goes
## into the power supply's own inlet now, and comes from a power strip.
func _test_power_cable_ends_in_the_power_supply() -> void:
	var mission := await _act_2_3("assemble_system")
	await _drag_all(mission, [["Motherboard", "MotherboardTray"], ["Psu", "PsuBay"], ["Ssd", "DriveBay"], ["PowerCable", "PowerSocket"]])
	var cable: GrabbablePart = mission.get_node("PowerCable")
	var inlet: Node3D = mission.get_node("Psu").find_child("snap_ac", true, false)
	check("the power cable is in the power supply's inlet", cable.is_installed and cable.global_position.distance_to(inlet.global_position) < 0.005,
		cable.global_position.distance_to(inlet.global_position))
	check("its plug sticks straight out of it", cable.global_basis.y.normalized().dot(inlet.global_basis.y.normalized()) > 0.99, cable.global_basis.y)
	var ends: Array = mission.get_node("PowerWire").wire_ends()
	var strip: AABB = _box_of(mission.get_node("PowerStrip"))
	check("and its wire comes from the power strip", ends.size() == 2 and strip.grow(0.06).has_point(ends[1]), [ends, strip])


func _box_of(node: Node) -> AABB:
	var out := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree() and mesh.mesh:
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			out = box if first else out.merge(box)
			first = false
	return out


## A part lying across the desk reached over three sockets at once, so a wrong
## socket counted as the right one. Lying the way its slot does, it doesn't.
func _test_parts_in_the_wrong_socket() -> void:
	# The cursor is on the socket the player sees; the part itself rides a few
	# centimetres nearer to the camera than that.
	for row in [["Ram", "Motherboard/CpuSocket"], ["Ram", "Motherboard/M2Slot"], ["Cpu", "Motherboard/RamSlot"], ["Cpu", "Motherboard/M2Slot"],
			["Ssd", "Motherboard/CpuSocket"], ["Ssd", "Motherboard/RamSlot"]]:
		var mission := await _act_2_3("identify_components")
		await _drag_to_sight(mission, row[0], mission.get_node(row[1] + "/SnapPoint").global_position)
		check("the cursor on %s, %s doesn't go in its own slot" % [row[1].get_file(), row[0]], not mission.get_node(row[0]).is_installed, mission.panel.text())
	var right := await _act_2_3("identify_components")
	for row in [["Cpu", "Motherboard/CpuSocket"], ["Ram", "Motherboard/RamSlot"], ["Ssd", "Motherboard/M2Slot"], ["Keyboard", "UsbPad"]]:
		await _drag_to_sight(right, row[0], right.get_node(row[1] + "/SnapPoint").global_position)
	check("and the cursor on the right sockets finishes it with no mistakes", manager.state == manager.State.SUCCESS and manager.mistakes == 0,
		right.panel.text())
	var broken := await _act_2_3("diagnose_failure")
	await _drag_to_sight(broken, "Ram", broken.get_node("CpuCheck/SnapPoint").global_position)
	check("the spare RAM let go over the CPU doesn't fix the RAM", manager.mistakes == 1 and not broken.get_node("Ram").is_installed, broken.panel.text())


## The names of finished work printed over each other ("RAM sticCPU").
func _test_names_can_be_read_at_the_end() -> void:
	for row in [
		["identify_components", [["Cpu", "Motherboard/CpuSocket"], ["Ram", "Motherboard/RamSlot"], ["Ssd", "Motherboard/M2Slot"], ["Keyboard", "UsbPad"]]],
		["add_capacity", [["Gpu", "GpuSlot"], ["GameRules", "CpuJobs"], ["Password", "CpuJobs"], ["Pixels", "GpuJobs"], ["TrainAi", "GpuJobs"]]],
	]:
		var mission := await _act_2_3(row[0])
		await _drag_all(mission, row[1])
		check("%s is finished" % row[0], manager.state == manager.State.SUCCESS, manager.state)
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		var rects := []
		for pair in row[1]:
			var tag: Label3D = mission.get_node(pair[0] + "/Name")
			# A card's name is flat on it (_test_sorted_jobs_keep_their_names).
			if tag.is_visible_in_tree() and tag.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
				rects.append([tag.text, _label_rect(camera, tag)])
		var clashes := []
		for i in rects.size():
			for j in range(i + 1, rects.size()):
				if rects[i][1].intersects(rects[j][1]):
					clashes.append("%s / %s" % [rects[i][0], rects[j][0]])
		check("%s: no name is printed over another" % row[0], clashes.is_empty(), clashes)


## Where a label that faces the camera is on the screen.
func _label_rect(camera: Camera3D, tag: Label3D) -> Rect2:
	var half := ThemeDB.fallback_font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size) * tag.pixel_size / 2.0
	half.y *= 0.7  # the line's height counts room above and below the letters
	var at := tag.global_position
	var a := camera.unproject_position(at - camera.global_basis.x * half.x + camera.global_basis.y * half.y)
	var b := camera.unproject_position(at + camera.global_basis.x * half.x - camera.global_basis.y * half.y)
	return Rect2(a, b - a).abs()


## The words a hint can open with: what to do, not what the slot is.
const HINT_VERBS := ["Put", "Plug", "Drop", "Lay", "Lift", "Use", "Wipe", "Swap", "Give", "Always", "Press"]

func _test_hints_start_with_what_to_do() -> void:
	var registry = ModuleRegistry.load_from()
	var idle := []
	var unnamed := []
	for id in registry.missions:
		if not (id.begins_with("setup_pc.") or id.begins_with("build_computer.")) or id == "build_computer.build_your_own":
			continue
		var slots: Dictionary = registry.mission(id).slots
		for path in slots:
			var slot: Dictionary = slots[path]
			if not slot.get("working", false) and not slot.hint.get_slice(" ", 0) in HINT_VERBS:
				idle.append("%s: %s" % [path, slot.hint])
			# "The old SSD goes in the old SSD out": a step's name isn't a
			# place, so it needs its own sentence for when it's done.
			if not slot.has("tool") and not slot.get("working", false) and not slot.has("role") and slot.name.split(" ")[-1] in ["on", "off", "in", "out", "back", "strap", "found\"", "picture"]:
				unnamed.append(path)
	check("every hint in Acts 1 to 3 starts with what to do", idle.is_empty(), "\n".join(idle))
	check("every step says in its own words that it's done", unnamed.is_empty(), unnamed)


## Switch off and unplug before opening a PC, and a new drive is empty until
## the old one is copied to it.
func _test_opening_a_pc_is_taught_safely() -> void:
	var registry = ModuleRegistry.load_from()
	for id in ["build_computer.swap_ssd", "build_computer.cooler_paste"]:
		check("%s says the PC is off and unplugged" % id, "off and unplugged" in " ".join(registry.mission(id).intro), registry.mission(id).intro)
	check("Swap in an SSD says the files were copied first", "copied" in " ".join(registry.mission("build_computer.swap_ssd").intro),
		registry.mission("build_computer.swap_ssd").intro)


## A long cable hangs, also between two ports at the same height, and lies on
## the desk where it would hang below it. Points along it are evenly spaced, so
## a packet keeps its speed round a bend.
func _test_wires_hang_by_their_length() -> void:
	for row in [["high up", 0.4, true], ["just over the desk", 0.03, false]]:
		var bench := Node3D.new()
		bench.name = "Bench"
		var desk := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(2, 0.1, 2)
		desk.add_child(shape)
		desk.position.y = -0.05
		bench.add_child(desk)
		var cable := Cable.instantiate()
		bench.add_child(cable)
		await _fresh(bench)
		var ports := [_port(bench, "A", "hdmi", Vector3(-0.25, row[1], 0)), _port(bench, "B", "hdmi", Vector3(0.25, row[1], 0))]
		for port in ports:  # facing the player, as a device's jacks do
			port.rotation_degrees.x = 90
		await _settle()
		for i in 2:
			var end: GrabbablePart = cable.get_node(["EndA", "EndB"][i])
			end.part_type = &"hdmi"
			ports[i].judge(end)
		await create_timer(0.6).timeout
		var ends: Array = cable.wire_ends()
		var lowest := INF
		var steps := []
		for i in 100:
			lowest = minf(lowest, cable.wire_point(i / 100.0).y)
			steps.append(cable.wire_point(i / 100.0).distance_to(cable.wire_point((i + 1) / 100.0)))
		check("%s: the wire never goes under the desk" % row[0], lowest > 0.0, lowest)
		if row[2]:
			check("%s: 50 cm of cable hangs at least 2 cm" % row[0], ends[0].y - lowest >= 0.02, "%.0f mm" % ((ends[0].y - lowest) * 1000.0))
		check("%s: points along the wire are evenly spaced" % row[0], steps.max() < steps.min() * 1.25, [steps.min(), steps.max()])


## The desk's own cables: round the router and the keyboard, not through them.
func _test_desk_wires_go_round_things() -> void:
	for row in [
		[ConnectPeripherals, [["HdmiCable/EndA", "Tower/GpuHdmi"], ["HdmiCable/EndB", "Monitor/HdmiIn"], ["KeyboardCable/EndB", "Tower/Usb1"], ["MouseCable/EndB", "Tower/Usb2"]]],
		[PowerOn, [["TowerPower/EndA", "Tower/PowerIn"], ["MonitorPower/EndA", "Monitor/PowerIn"], ["TowerPower/EndB", "Wall/Socket"], ["MonitorPower/EndB", "Wall/Socket"]]],
		[GoOnline, [["EthernetCable/EndA", "Tower/Ethernet"], ["EthernetCable/EndB", "Router/Lan1"]]],
		[load("res://scenes/build_computer/assemble_system.tscn"), [["Motherboard", "MotherboardTray"], ["Psu", "PsuBay"], ["Ssd", "DriveBay"], ["PowerCable", "PowerSocket"]]],
	]:
		var mission := await _fresh(row[0].instantiate())
		await _drag_all(mission, row[1])
		await create_timer(1.0).timeout
		var through := PortChecks.wires_through_things(mission)
		check("%s: no wire goes through anything" % mission.name, through.is_empty() and row[1].all(func(pair) -> bool: return mission.get_node(pair[0]).is_installed), "; ".join(through))


## A seated player's eye (meters): lower than the laptop's camera, so tall
## things on the desk stand in front of the panel.
const SEATED_EYE := Vector3(0, 1.2, 0.55)
## Only the panel's frame may be covered: this share of its height, from below.
const PANEL_FRAME := 0.05


## Assemble's case hid the panel's last lines, and the routers' names printed
## over them in the Cloud.
func _test_a_seated_player_reads_the_panel() -> void:
	for module in ModuleRegistry.load_from().modules:
		for id in module.mission_ids:
			var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
			var hidden := PortChecks.panel_hidden(mission, mission.panel, SEATED_EYE)
			var over := Array(PortChecks.labels_out_of_sight(mission, SEATED_EYE)).filter(func(line: String) -> bool: return line.ends_with("prints over " + str(mission.get_path_to(mission.panel))))
			check("%s: seated, nothing covers the instructions" % id, hidden[0] <= PANEL_FRAME and over.is_empty(), "%.0f%% %s; %s" % [hidden[0] * 100.0, hidden[1], over])


## An RTX 5090 at 0.63 lay beside an RTX 4060 Ti at 0.78, so the smaller card
## looked as big. Every PC part of the build levels has the case's scale.
func _test_build_parts_are_one_size() -> void:
	var mission := await _build_mission()
	var case := mission.get_node_or_null("Case/OcsModel") as Node3D
	var wanted: float = case.global_basis.get_scale().x if case else 0.7
	var other := []
	for part: GrabbablePart in mission.parts:
		if not part.spec.is_empty():
			var size: float = part.get_node("OcsModel").global_basis.get_scale().x
			if absf(size - wanted) > 0.005:
				other.append("%s %.2f" % [part.spec.name, size])
	check("the case and every part to build with have one scale", case != null and other.is_empty(), "case %s; %s" % [case != null, "; ".join(other)])


## The slots' names were 4 to 6 pixels high on a laptop.
func _test_the_desks_words_are_big_enough() -> void:
	root.size = Vector2i(1280, 720)
	for module in ModuleRegistry.load_from().modules:
		for id in module.mission_ids:
			if id.begins_with("cloud_") or id.begins_with("build_network."):
				continue  # run_cloud_tests and run_network_tests look at those
			var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
			# The multimeter's own digits are as big as its screen.
			var small := Array(PortChecks.labels_too_small(mission, mission.get_node("Room/Camera3D"), 7.0)).filter(func(line: String) -> bool: return not "/Display" in line)
			check("%s: every word on the desk is 7 pixels high or more" % id, small.is_empty(), "; ".join(small))


## The screen's, the mouse's and the tower's wires hung across the keys, as the
## player sees them.
func _test_wires_stay_off_the_keyboard() -> void:
	for row in [[ConnectPeripherals, [["HdmiCable/EndA", "Tower/GpuHdmi"], ["HdmiCable/EndB", "Monitor/HdmiIn"], ["MouseCable/EndB", "Tower/Usb2"]]], [GoOnline, []], [PowerOn, []]]:
		var mission := await _fresh(row[0].instantiate())
		await _drag_all(mission, row[1])
		await create_timer(0.6).timeout
		var eye: Vector3 = mission.get_node("Room/Camera3D").global_position
		var over := {}
		var looked := 0
		for mesh: MeshInstance3D in mission.get_node("Keyboard").find_children("*", "MeshInstance3D", true, false):
			if not mesh.is_visible_in_tree():
				continue
			looked += 1
			var into := mesh.global_transform.affine_inverse()
			for cable in mission.find_children("*Cable", "Node3D", true, false) + mission.find_children("*Power", "Node3D", true, false):
				if not cable.has_method("wire_point") or cable.name == &"KeyboardCable" or not cable.get_node("Wire").visible:
					continue
				for i in 101:
					var at: Vector3 = cable.wire_point(i / 100.0)
					if mesh.get_aabb().intersects_segment(into * at, into * (at + (at - eye).normalized())) != null:
						over[cable.name] = true
		check("%s: no wire hangs across the keyboard" % mission.name, over.is_empty() and looked > 0, "%s %d" % [over.keys(), looked])


## Which job went where is the lesson: sorted, the jobs were four yellow cubes
## with no names, on top of the pads' titles.
func _test_sorted_jobs_keep_their_names() -> void:
	var mission := await _act_2_3("add_capacity")
	await _drag_all(mission, [["Gpu", "GpuSlot"], ["GameRules", "CpuJobs"], ["Password", "CpuJobs"], ["Pixels", "GpuJobs"], ["TrainAi", "GpuJobs"]])
	check("the jobs are sorted", manager.state == manager.State.SUCCESS, manager.state)
	var eye: Vector3 = mission.get_node("Room/Camera3D").global_position
	var hidden := []
	for job in ["GameRules", "Password", "Pixels", "TrainAi"]:
		if not mission.get_node(job + "/Name").is_visible_in_tree():
			hidden.append(job)
	check("each sorted job still says which one it is", hidden.is_empty(), hidden)
	var flat := []
	for path in ["GameRules/Name", "Password/Name", "Pixels/Name", "TrainAi/Name", "CpuJobs/Label", "GpuJobs/Label"]:
		var tag: Label3D = mission.get_node(path)
		flat.append([path, _flat_label_rect(tag)])
	var clashes := []
	for i in flat.size():
		for j in range(i + 1, flat.size()):
			if flat[i][1].intersects(flat[j][1]):
				clashes.append("%s / %s" % [flat[i][0], flat[j][0]])
	check("no job's name and no pad's title lie on each other", clashes.is_empty(), clashes)
	var out := PortChecks.labels_out_of_sight(mission, eye)
	check("and nothing covers them", out.is_empty(), "; ".join(out))


## Where a label lying on the desk is, from above (meters).
func _flat_label_rect(tag: Label3D) -> Rect2:
	var text := ThemeDB.fallback_font.get_multiline_string_size(tag.text, HORIZONTAL_ALIGNMENT_CENTER, tag.width if tag.autowrap_mode else -1, tag.font_size) * tag.pixel_size
	return Rect2(Vector2(tag.global_position.x, tag.global_position.z) - text / 2.0, text)


## An M.2 drive on the board is a dark stick on a dark board: once it was in,
## nobody could tell where.
func _test_an_ssd_on_the_board_has_a_name() -> void:
	root.size = Vector2i(1280, 720)
	for row in [["identify_components", "Ssd", [["Ssd", "Motherboard/M2Slot"]]], ["diagnose_failure", "Ssd", [["Ram", "RamProblem"], ["Ssd", "DriveProblem"]]],
			["build_your_own", "Shelf/Mid/Storage", []]]:
		var mission: Node3D
		if row[0] == "build_your_own":
			mission = await _build_mission()
			for kind in ["board", "storage", "gpu"]:
				await _fit(mission, kind, "mid")
		else:
			mission = await _act_2_3(row[0])
			await _drag_all(mission, row[2])
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		var tag: Label3D = mission.get_node(row[1] + "/Name")
		var mine := func(line: String) -> bool: return line.begins_with(row[1] + "/Name")
		var wrong := Array(PortChecks.labels_too_small(mission, camera, 7.0)).filter(mine) + Array(PortChecks.labels_out_of_sight(mission, camera.global_position)).filter(mine)
		check("%s: the SSD on the board has a light name the player can read" % row[0], mission.get_node(row[1]).is_installed and tag.is_visible_in_tree()
			and "SSD" in tag.text and tag.modulate.get_luminance() > 0.8 and tag.outline_size >= 6 and wrong.is_empty(),
			[mission.get_node(row[1]).is_installed, tag.visible, tag.text, wrong])


## A slot's mark: its "Mesh" with the pad look, or null.
func _mark_of(zone: Node) -> MeshInstance3D:
	var look := zone.get_node_or_null("Mesh") as MeshInstance3D
	var paint := look.get_active_material(0) as ShaderMaterial if look and look.mesh else null
	return look if paint and paint.shader.resource_path == "res://scenes/parts/pad.gdshader" else null


## A mark that stays lit under or beside its part says the slot is still empty.
## It goes once the slot is filled, in every mission.
func _test_a_filled_slots_mark_goes_away() -> void:
	var lit := []
	var seen := 0
	for module in ModuleRegistry.load_from().modules:
		for id in module.mission_ids:
			if id.begins_with("build_challenges.") or id in ["build_computer.build_your_own", "troubleshoot.pc"]:
				continue  # below, with parts that fit each other; Fix the PC is that desk, already built
			var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
			manager.note_grab()
			for zone: SnapZone in mission.zones:
				var mark := _mark_of(zone)
				if mark == null:
					continue
				zone.prerequisites.clear()
				zone.gate = Callable()
				if not mark.is_visible_in_tree():
					lit.append("%s: %s has no mark before" % [id, zone.name])
				for part in mission.parts:
					if part.part_type == zone.accepts and not part.is_installed and not zone.is_filled():
						zone.judge(part)
				seen += int(zone.is_filled())
				var done: bool = not mark.visible if zone.capacity == 1 else mark.get_active_material(0).get_shader_parameter("color") == SnapZone.DONE_COLOR
				if not zone.is_filled() or not done:
					lit.append("%s: %s" % [id, zone.name])
	check("a filled slot's mark goes away, or turns green where more than one part goes", lit.is_empty() and seen >= 18, "%d: %s" % [seen, "; ".join(lit)])
	var mission := await _act_2_3("assemble_system")
	await _drag_all(mission, [["Motherboard", "MotherboardTray"], ["Psu", "PsuBay"], ["Ssd", "DriveBay"]])
	check("assemble_system: the power supply is behind the shroud, so its name stays on it", mission.get_node("Psu").is_installed
		and mission.get_node("PsuBay/Label").is_visible_in_tree() and not mission.get_node("DriveBay/Label").visible)


## The same in the build levels, where every part can be pulled out again.
func _test_the_build_shows_whats_in() -> void:
	for id in ["build_computer.build_your_own", "build_challenges.gaming_800", "build_challenges.editing_1500", "build_challenges.cheapest"]:
		for tier in ["starter", "mid"]:  # a SATA drive in its bay, an M.2 one on the board
			var mission := await _fresh(load(manager.registry.mission(id).scene).instantiate())
			await _fit_all(mission, tier)
			var lit := BUILD_SLOTS.values().filter(func(slot: String) -> bool: return mission.get_node(slot + "/Mesh").visible)
			var name_on: Label3D = mission.get_node("Case/PsuBay/Label")
			check("%s, %s tier: no mark stays lit once every part is in" % [id, tier], mission.goals.slice(0, 6).all(func(z) -> bool: return z.is_filled()) and lit.is_empty(), lit)
			check("%s, %s tier: the power supply's name stays on the shroud" % [id, tier], name_on.is_visible_in_tree() and name_on.text == "Power supply")
			# Its name is where the player presses to pull it out.
			var psu := _build_part(mission, "psu", tier)
			var camera: Camera3D = mission.get_node("Room/Camera3D")
			var found = mission.get_node("Room/MouseGrabber").part_at(camera.unproject_position(name_on.global_position))
			check("%s, %s tier: a press on that name takes the power supply" % [id, tier], found == psu, found)
			# The graphics card is in front of the M.2 drive, so it goes first.
			for kind in ["psu", "gpu", "storage"]:
				await _drag(mission, str(mission.get_path_to(_build_part(mission, kind, tier))), Vector3(-0.3, 0.9, 0.35))
			var back := ["Case/PsuBay", "Case/StorageBay"].filter(func(slot: String) -> bool: return mission.get_node(slot + "/Mesh").visible and mission.get_node(slot + "/Label").visible)
			check("%s, %s tier: pulled out, the power supply and the drive leave their marks again" % [id, tier], back.size() == 2 and not psu.is_installed, back)


## A hand holds a part upright while the case leans back. Let go on its slot, or
## a little over it, on any of the three boards, it goes in.
func _test_every_slot_takes_a_part_held_upright() -> void:
	for tier in ["starter", "mid", "high"]:
		var mission := await _build_mission()
		var out := []
		for kind in BUILD_ORDER:
			var part := _build_part(mission, kind, tier)
			await _carry_and_drop(part, mission.get_node(BUILD_SLOTS[kind] + "/CollisionShape3D").global_position)
			if not part.is_installed:
				out.append("%s: %s" % [part.display_name, mission.panel.text().right(90)])
		check("%s tier: each part let go in the middle of its slot's box goes in" % tier, out.is_empty() and manager.mistakes == 0, out)
	for row in [["starter", 0.0], ["mid", 0.0], ["high", 0.0], ["starter", 0.05], ["mid", 0.05], ["high", 0.05]]:
		var tier: String = row[0]
		var mission := await _build_mission()
		var out := []
		for kind in BUILD_ORDER:
			var part := _build_part(mission, kind, tier)
			await _carry_and_drop(part, _over(mission, BUILD_SLOTS[kind]) + Vector3(0, row[1], 0))
			if not part.is_installed:
				out.append("%s: %s" % [part.display_name, mission.panel.text().get_slice("\n", mission.panel.text().get_slice_count("\n") - 1)])
		check("%s tier: each part let go by hand %.0f cm over its slot goes in, with no mistake" % [tier, row[1] * 100.0], out.is_empty() and manager.mistakes == 0, out)
		check("%s tier: and the board covers its mark" % tier, not mission.get_node("Case/BoardTray/Mesh").visible)


## The shelf's names are dark, for its cream boards; in the hand they were dark
## on the dark case, just when the player compares them with the slot.
func _test_a_held_shelf_part_can_be_read() -> void:
	var mission := await _build_mission()
	var wrong := []
	for part: GrabbablePart in mission.parts:
		if part.spec.is_empty():
			continue
		var tag: Label3D = part.get_node("Name")
		var before := [tag.modulate, tag.outline_size]
		part.grab()
		if tag.modulate.get_luminance() < 0.8 or tag.outline_size < 6:
			wrong.append("%s held: %s, outline %d" % [part.spec.name, tag.modulate, tag.outline_size])
		part.drop()
		await _settle()
		if not part.is_installed and before != [tag.modulate, tag.outline_size]:
			wrong.append("%s back on the shelf: %s" % [part.spec.name, tag.modulate])
	check("a shelf part's name is light with an outline while it's held, and as before on the shelf", wrong.is_empty(), "%d: %s" % [wrong.size(), "; ".join(wrong.slice(0, 4))])
