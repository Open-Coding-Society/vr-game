extends SceneTree
## Headless checks. Run from the project folder:
##
##   godot --headless --import          (once, after cloning or adding files)
##   godot --headless --script res://tests/run_tests.gd
##
## Exit code 0 means every check passed. Tests load real scenes, move parts the
## way a grabber does (often through the real mouse grabber and camera) and step
## physics, so the SnapZones' Area3Ds see the overlaps exactly as in the game.

const Workbench := preload("res://scenes/workbench.tscn")
const IdentifyComponents := preload("res://scenes/build_computer/identify_components.tscn")
const AssembleSystem := preload("res://scenes/build_computer/assemble_system.tscn")
const ExecuteTask := preload("res://scenes/build_computer/execute_task.tscn")
const AddCapacity := preload("res://scenes/build_computer/add_capacity.tscn")
const DiagnoseFailure := preload("res://scenes/build_computer/diagnose_failure.tscn")
const CoolerPaste := preload("res://scenes/build_computer/cooler_paste.tscn")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")
const TrainingManagerScript := preload("res://scripts/training_manager.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

## Nodes under the root that stay between tests.
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"PlayerSession", &"Sfx"]

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Ten physics ticks for one: the mouse tests wait for thousands of them.
	Engine.physics_ticks_per_second = 600
	Engine.max_physics_steps_per_frame = 10
	# The game's own window size: a headless one is 64 pixels square, and the
	# mouse tests count pixels.
	root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	# Missions finished here would be recorded in the player's real save; use a
	# throwaway file instead.
	var saves := root.get_node_or_null("SaveService")
	if saves:
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_save.json"))
	# The project's autoloads (TrainingManager, ScoreReporter) are loaded for
	# --script runs too; add the TrainingManager only if it's missing.
	manager = root.get_node_or_null("TrainingManager")
	if manager == null:
		manager = TrainingManagerScript.new()
		manager.name = "TrainingManager"
		root.add_child(manager)
	for test in [
		_test_registry_loads, _test_registry_catches_mistakes, _test_manager_flow,
		_test_right_part_snaps, _test_names_hide_in_their_slots, _test_drop_outside_goes_home, _test_wrong_part_is_rejected,
		_test_installed_part_cannot_be_grabbed, _test_mouse_grabber_end_to_end,
		_test_practice_mission_from_registry_only, _test_mission_intro, _test_mission_perfect_run,
		_test_mission_mistake_gives_hint_and_costs_points, _test_every_mission_scene_is_clean, _test_drop_on_what_you_see,
		_test_a_click_changes_nothing, _test_put_back_where_it_was, _test_too_early_names_the_next_step, _test_quick_flick,
		_test_the_wrong_socket_is_wrong, _test_the_boards_other_slots_turn_parts_away,
		_test_a_plug_on_the_ports_name_goes_in, _test_the_meter_reads_what_it_is_on,
		_test_a_held_tool_stays_in_sight, _test_a_drop_on_something_else, _test_a_taken_port_says_so,
		_test_old_text_goes_with_the_next_drop, _test_a_wire_pulls_its_plug,
		_test_the_clock_stops_while_the_laptop_sleeps,
		_test_plugs_come_out_of_their_ports, _test_the_drag_ends_when_the_mouse_is_lost,
		_test_scoring_is_data, _test_scene_registry_mismatch_is_reported,
		_test_registry_checks_requires, _test_next_mission_order,
		_test_assemble_power_goes_last, _test_assemble_perfect_run,
		_test_execute_task_data_flow, _test_registry_checks_capacity_and_working,
		_test_add_capacity_routes_jobs, _test_diagnose_failure, _test_diagnose_with_the_multimeter,
		_test_registry_checks_slot_screens, _test_registry_checks_hints_by_part, _test_text_means_what_it_says,
		_test_registry_checks_probes, _test_registry_messages, _test_success_panel_order, _test_feedback_reads_the_same,
		_test_board_slots_match_the_board_model,
		_test_a_mistake_is_announced, _test_a_row_of_stars, _test_a_narrow_window_shows_the_whole_desk,
	]:
		manager.use_registry(ModuleRegistry.load_from())
		manager.now_ms = Time.get_ticks_msec
		manager.auto_advance = false
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail := "") -> void:
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or detail == "" else "   [%s]" % detail))
	if not ok:
		_failures.append(label)


func _fresh(scene: PackedScene = Workbench) -> Node3D:
	for child in root.get_children():
		if not child.name in AUTOLOADS:
			child.queue_free()
	await process_frame
	var node := scene.instantiate()
	root.add_child(node)
	await _settle()
	return node


func _fresh_node(node: Node) -> void:
	for child in root.get_children():
		if not child.name in AUTOLOADS:
			child.queue_free()
	await process_frame
	root.add_child(node)
	await _settle()


func _settle(frames := 3) -> void:
	for i in frames:
		await physics_frame


## A fake clock: each call returns the next number from `times` (ms).
func _clock(times: Array) -> Callable:
	return func() -> int: return times.pop_front()


func _above(scene: Node3D, slot_path: String) -> Vector3:
	return (scene.get_node(slot_path) as Node3D).global_position + Vector3(0.0, 0.05, 0.0)


## What a grabber does, without the mouse: pick up, carry to `to`, drop.
func _carry_and_drop(part: GrabbablePart, to: Vector3) -> void:
	part.grab()
	part.global_position = to
	await _settle()
	part.drop()
	await _settle()


## Where a slot's part goes: what the player aims at.
func _on(scene: Node3D, slot_path: String) -> Vector3:
	return (scene.get_node(slot_path) as Node3D).snap_transform().origin


## The real input path, as a player does it: press on the part where it can be
## seen, move, and let go with the cursor on `to`.
func _place(scene: Node3D, part_name: String, to: Vector3) -> void:
	var part: GrabbablePart = scene.get_node(part_name)
	var press = _seen_at(scene, part)
	if press == null:
		check("%s can be seen and pressed on" % part_name, false)
		return
	await _drag_px(press, _cursor_for(scene, part, press, to))
	await _settle()


## Where the cursor ends up when the player brings `part`, picked up at
## `press`, over `to`: on it, or for a small step (one port to the next) moved
## as far as the part has to go.
func _cursor_for(scene: Node3D, part: GrabbablePart, press: Vector2, to: Vector3) -> Vector2:
	var step := _px(scene, to) - _px(scene, part.middle())
	return press + step if step.length() < 40.0 else _px(scene, to)


## A point in the world as the laptop camera sees it (pixels).
func _px(scene: Node3D, point: Vector3) -> Vector2:
	return (scene.get_node("Room/Camera3D") as Camera3D).unproject_position(point)


## A screen position where pressing picks up `part`: the middle of its shape,
## or the nearest spot to it that isn't behind something. Null when there's none.
func _seen_at(scene: Node3D, part: GrabbablePart):
	var grabber = scene.get_node("Room/MouseGrabber")
	var shape: CollisionShape3D = part.get_node("CollisionShape3D")
	var size: Vector3 = (shape.shape as BoxShape3D).size
	var best = null
	var middle := _px(scene, shape.global_position)
	for x in [0.0, -0.3, 0.3, -0.45, 0.45]:
		for y in [0.0, 0.45]:
			for z in [0.0, -0.3, 0.3, -0.45, 0.45]:
				var px := _px(scene, shape.global_transform * (Vector3(x, y, z) * size))
				if (best == null or px.distance_to(middle) < best.distance_to(middle)) and grabber.part_at(px) == part:
					best = px
	return best


## The mouse itself: press, move in a few steps, let go. `wait` is how many
## physics frames pass before the button comes up.
func _drag_px(from: Vector2, to: Vector2, wait := 1) -> void:
	_mouse(from, true)
	for i in 4:
		_move(from.lerp(to, (i + 1) / 4.0))
	await _settle(wait)
	_mouse(to, false)


func _mouse(at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.position = at
	event.global_position = at
	root.push_input(event)


func _move(at: Vector2, mask := MOUSE_BUTTON_MASK_LEFT) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = mask
	event.position = at
	event.global_position = at
	root.push_input(event)


# ---- Step 4: the module registry and the TrainingManager ----

func _test_registry_loads() -> void:
	var registry = ModuleRegistry.load_from()
	check("data/modules.json loads with no problems", registry.errors.is_empty(), "; ".join(registry.errors))
	check("it lists the Build a Computer missions first, in order",
		registry.modules[0].mission_ids == ["build_computer.install_ram",
			"build_computer.identify_components", "build_computer.assemble_system", "build_computer.execute_task",
			"build_computer.add_capacity", "build_computer.diagnose_failure", "build_computer.build_your_own",
			"build_computer.swap_ssd", "build_computer.cooler_paste"],
		str(registry.modules))
	check("a mission keeps its module title and full id",
		registry.mission("build_computer.identify_components").get("module_title") == "Build a Computer")


func _bad(mutate: Callable) -> PackedStringArray:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	mutate.call(data.modules[0].missions[1])
	var registry = ModuleRegistry.new()
	registry.read(data)
	return registry.errors


func _test_registry_catches_mistakes() -> void:
	var errors := _bad(func(m): m.slots["Motherboard/RamSlot"].accepts = "rom")
	check("a slot that accepts a type no part has is caught, naming the slot",
		errors.size() >= 1 and 'slot "Motherboard/RamSlot" accepts "rom"' in errors[0], str(errors))
	errors = _bad(func(m): m.erase("scoring"))
	check("missing scoring is caught", errors.size() == 1 and ".scoring" in errors[0], str(errors))
	errors = _bad(func(m): m.scene = "res://scenes/nope.tscn")
	check("a scene that doesn't exist is caught", errors.size() == 1 and "doesn't exist" in errors[0], str(errors))
	errors = _bad(func(m): m.id = "install_ram")
	check("a mission id used twice is caught", errors.size() == 1 and "used twice" in errors[0], str(errors))
	errors = _bad(func(m): m.slots["Extra"] = {"accepts": "cpu", "name": "2nd socket", "hint": "x"})
	check("two cpu slots with one CPU is caught (it could never finish)", errors.size() == 1 and 'slots need 2 "cpu" part(s)' in errors[0], str(errors))
	errors = _bad(func(m): m.intro = [])
	check("an empty intro is caught", errors.size() == 1 and ".intro" in errors[0], str(errors))


func _test_manager_flow() -> void:
	check("an unknown mission returns nothing and stays idle",
		manager.begin("build_computer.nope").is_empty() and manager.state == manager.State.IDLE)
	manager.now_ms = _clock([5000, 65000])
	var done := []
	var on_done := func(id, score, secs): done.append([id, score, secs])
	manager.module_completed.connect(on_done)
	manager.begin("build_computer.identify_components")
	manager.note_mistake()
	check("mistakes before the first grab don't count", manager.mistakes == 0)
	manager.note_grab()
	manager.note_mistake()
	manager.complete()
	manager.complete()
	manager.module_completed.disconnect(on_done)
	check("module_completed fires once with (module_id, score, duration_s)",
		done == [["build_computer.identify_components", 90, 60]], str(done))
	check("attempts is 1 plus the mistakes", manager.attempts == 2)


## What the sounds and the vibration listen to: one signal for every kind of
## mistake, with how many there have been.
func _test_a_mistake_is_announced() -> void:
	var counts := []
	var note := func(count: int) -> void: counts.append([count, manager.score])
	if manager.has_signal("mistake_noted"):
		manager.connect("mistake_noted", note)
	manager.begin("build_computer.identify_components")
	manager.note_mistake()
	check("a mistake before the first grab isn't announced", counts.is_empty(), str(counts))
	manager.note_grab()
	manager.note_mistake()
	manager.note_mistake()
	check("each mistake is announced once, with the count, after it's scored", counts == [[1, 90], [2, 80]], str(counts))
	manager.complete()
	manager.note_mistake()
	check("nor is one after the end", counts.size() == 2, str(counts))
	var mission := await _fresh(IdentifyComponents)
	counts.clear()
	await _place(mission, "Keyboard", _above(mission, "Motherboard/CpuSocket"))
	check("a wrong part announces one, though it covers three slots", counts.size() == 1 and manager.mistakes == 1, str(counts, manager.mistakes))
	if manager.has_signal("mistake_noted"):
		manager.disconnect("mistake_noted", note)


## The stars on a mission: always three, as many lit as were earned.
func _test_a_row_of_stars() -> void:
	for t in [[0, 0], [1, 1], [3, 3], [5, 3], [-1, 0]]:
		var row: Control = MenuTheme.star_row(t[0], 40)
		check("star_row(%d) lights %d of 3" % t, row.get_meta("stars") == t[1], str(row.get_meta("stars")))
		check("and is as tall as asked, wide enough for three, and lets clicks through", row.custom_minimum_size.y == 40.0
			and row.custom_minimum_size.x >= 120.0 and row.mouse_filter == Control.MOUSE_FILTER_IGNORE, str(row.custom_minimum_size))
		row.free()


# ---- Step 1: snap mechanics, on the install_ram practice mission ----

func _test_right_part_snaps() -> void:
	var bench := await _fresh()
	var ram: GrabbablePart = bench.get_node("RamStick")
	var slot = bench.get_node("Motherboard/RamSlot")
	var events := []
	slot.snapped.connect(func(zone, part): events.append([zone, part]))
	await _carry_and_drop(ram, _above(bench, "Motherboard/RamSlot"))
	check("RAM dropped over the RAM slot snaps in", ram.is_installed and events.size() == 1)
	check("the slot reports the RAM as installed", slot.installed_part == ram)
	var snap: Transform3D = slot.get_node("SnapPoint").global_transform
	check("its name is hidden while it's in, so names don't pile up on the board", not ram.get_node("Name").visible)
	check("the RAM sits exactly on the slot's snap point",
		ram.global_transform.origin.distance_to(snap.origin) < 0.0001, str(ram.global_transform.origin, " vs ", snap.origin))


## A plug's name goes with it: gone while it's in a port, back when it's out.
func _test_names_hide_in_their_slots() -> void:
	for full_id in ["setup_pc.connect_peripherals", "build_network.router"]:
		var mission := await _fresh(load(manager.registry.mission(full_id).scene))
		for part: GrabbablePart in mission.parts:
			if part.is_installed:
				continue
			for zone in mission.zones:
				if zone.can_take(part):
					zone.judge(part)
					break
		var shown: Array = mission.parts.filter(func(p) -> bool: return p.is_installed and p.has_node("Name") and p.get_node("Name").visible)
		check("%s: no plug in a port shows its name" % full_id, shown.is_empty(), str(shown.map(func(p): return p.name)))
		var plug: GrabbablePart = mission.parts.back()
		if plug.can_grab():
			plug.grab()
			check("%s: pulled out, the plug has its name again" % full_id, plug.get_node("Name").visible)


func _test_drop_outside_goes_home() -> void:
	var bench := await _fresh()
	var ram: GrabbablePart = bench.get_node("RamStick")
	var home := ram.global_transform
	await _carry_and_drop(ram, Vector3(0.4, 0.95, 0.2))
	check("RAM dropped away from the slot is not installed", not ram.is_installed)
	check("and goes back where it was picked up", ram.global_transform.is_equal_approx(home))


func _test_wrong_part_is_rejected() -> void:
	var bench := await _fresh()
	var cpu: GrabbablePart = GrabbablePart.new()
	cpu.part_type = &"cpu"
	cpu.display_name = "CPU"
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.04, 0.005, 0.04)
	cpu.add_child(shape)
	cpu.position = Vector3(0.3, 0.9, 0.15)
	bench.add_child(cpu)
	await _settle()
	manager.note_grab()
	var slot = bench.get_node("Motherboard/RamSlot")
	var rejected := []
	slot.rejected.connect(func(zone, part): rejected.append(part))
	var home := cpu.global_transform
	await _carry_and_drop(cpu, _above(bench, "Motherboard/RamSlot"))
	check("a CPU dropped on the RAM slot is rejected", rejected == [cpu] and not cpu.is_installed)
	check("and goes back home", cpu.global_transform.is_equal_approx(home))
	check("the slot stays empty", slot.installed_part == null)
	check("the panel explains with the slot's hint from the registry",
		"The CPU doesn't go there. " + bench.config.slots["Motherboard/RamSlot"].hint in bench.panel.text(), bench.panel.text())


func _test_installed_part_cannot_be_grabbed() -> void:
	var bench := await _fresh()
	var ram: GrabbablePart = bench.get_node("RamStick")
	await _carry_and_drop(ram, _above(bench, "Motherboard/RamSlot"))
	check("an installed part can't be picked up again", not ram.grab() and not ram.is_held)


func _test_mouse_grabber_end_to_end() -> void:
	var bench := await _fresh()
	var ram: GrabbablePart = bench.get_node("RamStick")
	var grabber = bench.get_node("Room/MouseGrabber")
	var camera: Camera3D = bench.get_node("Room/Camera3D")
	var on_ram := camera.unproject_position(ram.global_position + Vector3(0, 0.0155, 0))
	var before := ram.global_position
	var grabbed = grabber.try_grab_at(on_ram)
	check("pressing on the RAM through the camera picks it up", grabbed == ram and ram.is_held, "screen %s" % on_ram)
	check("and it doesn't jump under the cursor", ram.global_position.is_equal_approx(before), str(ram.global_position - before))
	var target := _on(bench, "Motherboard/RamSlot")
	grabber.carry_to(camera.unproject_position(target))
	await _settle()
	check("moving the mouse carries the RAM under the cursor, above the board",
		camera.unproject_position(ram.global_position).distance_to(camera.unproject_position(target)) < 1.0 and ram.global_position.y > target.y + 0.02,
		str(ram.global_position, " vs ", target))
	grabber.release()
	await _settle()
	check("releasing the mouse drops it into the slot", ram.is_installed and grabber.held == null)
	check("pressing on empty table picks up nothing",
		grabber.try_grab_at(camera.unproject_position(Vector3(0.45, 0.9, 0.25))) == null)


func _test_practice_mission_from_registry_only() -> void:
	# The step 1 workbench has no script of its own any more: it's the
	# build_computer.install_ram entry in data/modules.json on mission.gd.
	var bench := await _fresh()
	check("the workbench is a registry mission with no problems", bench.problems.is_empty(), "; ".join(bench.problems))
	check("its part and slot got their names from the registry",
		bench.get_node("RamStick").display_name == "RAM stick" and bench.get_node("Motherboard/RamSlot").accepts == &"ram")
	check("its panel shows the registry's intro", "Put the RAM stick in one of the slots to the left of the CPU." in bench.panel.text()
		and "press on it, drag it to its place and let go" in bench.panel.text(), bench.panel.text())
	await _place(bench, "RamStick", _on(bench, "Motherboard/RamSlot"))
	check("installing the RAM completes it with the registry's success text",
		manager.state == manager.State.SUCCESS and "RAM installed!" in bench.panel.text(), bench.panel.text())


# ---- Step 2: the "Identify components" mission ----

func _test_mission_intro() -> void:
	var mission := await _fresh(IdentifyComponents)
	check("the mission starts in Intro", manager.state == manager.State.INTRO)
	check("it has four slots to fill and four parts, all from the registry",
		mission.goals.size() == 4 and mission.parts.size() == 4 and mission.problems.is_empty(), "; ".join(mission.problems))
	check("the intro panel explains the task", "four things" in mission.panel.text(), mission.panel.text())
	check("the part tags show the registry names", mission.get_node("Keyboard/Name").text == "Keyboard", mission.get_node("Keyboard/Name").text)


func _test_mission_perfect_run() -> void:
	var mission := await _fresh(IdentifyComponents)
	manager.now_ms = _clock([1000, 96000])
	var results := []
	var on_done := func(id, score, secs): results.append([id, score, secs, manager.attempts])
	manager.module_completed.connect(on_done)
	await _place(mission, "Cpu", _on(mission, "Motherboard/CpuSocket"))
	check("first grab starts the mission", manager.state == manager.State.ACTIVE)
	check("the checklist ticks the CPU socket", "[x] CPU socket" in mission.panel.text(), mission.panel.text())
	await _place(mission, "Ram", _on(mission, "Motherboard/RamSlot"))
	await _place(mission, "Ssd", _on(mission, "Motherboard/M2Slot"))
	check("three of four placed is not finished yet", manager.state == manager.State.ACTIVE)
	await _place(mission, "Keyboard", _on(mission, "UsbPad"))
	manager.module_completed.disconnect(on_done)
	check("all four placed: Success", manager.state == manager.State.SUCCESS)
	check("module_completed fires once with the API's fields",
		results == [["build_computer.identify_components", 100, 95, 1]], str(results))
	check("the success panel shows score and time", "Score: 100" in mission.panel.text() and "1:35" in mission.panel.text(), mission.panel.text())


func _test_mission_mistake_gives_hint_and_costs_points() -> void:
	var mission := await _fresh(IdentifyComponents)
	manager.now_ms = _clock([0, 60000])
	var results := []
	var on_done := func(id, score, secs): results.append([score, secs, manager.attempts])
	manager.module_completed.connect(on_done)
	await _place(mission, "Ssd", _on(mission, "Motherboard/RamSlot"))
	check("the SSD on the RAM slot is a mistake", manager.mistakes == 1 and not mission.get_node("Ssd").is_installed)
	check("the panel says why, with the RAM slot's hint", "holds what the CPU is working on" in mission.panel.text(), mission.panel.text())
	await _place(mission, "Keyboard", _on(mission, "Motherboard/CpuSocket"))
	check("the keyboard covers three slots but counts as one mistake", manager.mistakes == 2, str(manager.mistakes))
	check("and the CPU socket is the one that explains", "Put the processor (CPU) in the square socket" in mission.panel.text(), mission.panel.text())
	for pair in [["Cpu", "Motherboard/CpuSocket"], ["Ram", "Motherboard/RamSlot"], ["Ssd", "Motherboard/M2Slot"], ["Keyboard", "UsbPad"]]:
		await _place(mission, pair[0], _on(mission, pair[1]))
	manager.module_completed.disconnect(on_done)
	check("two mistakes: score 80, 3 attempts, 60 s", results == [[80, 60, 3]], str(results))


func _test_every_mission_scene_is_clean() -> void:
	# Every mission in the registry loads with no scene/registry mismatch, and no
	# part starts inside a slot that could take it (it would install itself on
	# its first drop), unless it starts installed there (a network cable that
	# starts plugged in). A part may start inside a slot that can't take it yet:
	# the old SSD in its drive bay, under steps that come first (Phase 5).
	for module in manager.registry.modules:
		for full_id in module.mission_ids:
			var mission := await _fresh(load(manager.registry.mission(full_id).scene))
			var overlapping := []
			for zone in mission.zones:
				for body in zone.get_overlapping_bodies():
					if body is GrabbablePart and body.installed_zone != zone and zone.can_take(body):
						overlapping.append("%s in %s" % [body.name, zone.name])
			check("%s: loads cleanly, no part starts inside a slot" % full_id,
				mission.problems.is_empty() and overlapping.is_empty() and mission.zones.size() > 0,
				"; ".join(mission.problems) + str(overlapping))


## The heart of the game on a laptop: what the player sees is what counts. In
## every mission, for every slot, a part dragged by the mouse onto the slot goes
## in: onto the place the part ends up at, and onto whatever marks the slot (its
## pad, socket, screws or label). No matter that the part is carried above the
## desk, or that the box that catches it is somewhere else.
func _test_drop_on_what_you_see() -> void:
	for module in manager.registry.modules:
		for full_id in module.mission_ids:
			var missed := await _drop_on_every_slot(full_id)
			check("%s: a part let go on the slot you see goes in" % full_id, missed.is_empty(), "; ".join(missed))


func _drop_on_every_slot(full_id: String) -> Array:
	var missed := []
	var mission: Node3D = load(manager.registry.mission(full_id).scene).instantiate()
	for node in mission.find_children("*", "RigidBody3D", true, false):
		if node.get("tool_type") != null:
			node.return_delay_s = 0.0
			node.return_time_s = 0.0
	await _fresh_node(mission)
	# One more step that is never done, so the mission doesn't end under us.
	var never := Area3D.new()
	never.set_script(preload("res://scripts/snap_zone.gd"))
	if not mission.config.has("goal"):
		mission.goals.append(never)
	if "finished" in mission:
		mission.finished = true
	# Nor does a troubleshooting round: its power supply counts as dead too.
	if "dead_psu" in mission:
		mission.dead_psu = mission.get_node("Case/PsuBay").installed_part
	# A monitor that turns round once it has power would take the plug with it
	# just as the check pulls it out.
	for node in mission.find_children("*", "Node3D", true, false):
		if "is_turned" in node:
			node.is_turned = true
	# This is about where the finger lands, not about a build that wins.
	mission.config = mission.config.duplicate()
	mission.config.erase("challenge")
	manager.note_grab()
	for zone in mission.zones:
		if zone.working or zone.accepts == &"":
			continue
		var where := str(mission.get_path_to(zone))
		if zone.is_filled():
			continue  # Starts plugged in: its plug is moved to the free ports.
		zone.gate = Callable()
		var targets := _marks_of(mission, zone)
		for mark in targets:
			var part := _part_for(mission, zone)
			if part == null:
				missed.append("%s: no part for it" % where)
				break
			await _settle()
			var uses: int = zone.installed_parts.size()
			var home := part.home_transform
			var press = _seen_at(mission, part)
			if press == null:
				missed.append("%s can't be pressed on" % part.name)
				break
			await _drag_px(press, _cursor_for(mission, part, press, targets[mark]))
			if zone.installed_parts.size() != uses + 1:
				missed.append("%s on %s's %s: %s" % [part.name, where, mark,
					("in " + str(part.installed_zone.name)) if part.is_installed else mission.panel.text().get_slice("\n", mission.panel.text().get_slice_count("\n") - 1)])
			elif mark != targets.keys().back():
				zone.eject_all()
				part.move_home(home)
		while not zone.is_filled() and zone.installed_parts.size() > 0:
			# The rest of a stack or of the screws, on the same place.
			var part := _part_for(mission, zone)
			await _settle()
			var uses: int = zone.installed_parts.size()
			var press = _seen_at(mission, part)
			await _drag_px(press, _cursor_for(mission, part, press, zone.snap_transform().origin))
			if zone.installed_parts.size() != uses + 1:
				missed.append("%s: number %d doesn't go in" % [where, uses + 1])
				break
	never.free()
	return missed


## What the player can aim at for a slot: {what it is: where}. Its own word
## counts wherever it is: "USB" beside the port is the port.
func _marks_of(_mission: Node3D, zone: Node3D) -> Dictionary:
	var out := {}
	for node in zone.find_children("*", "GeometryInstance3D", true, false):
		if node is Label3D and node.get_parent() == zone and node.is_visible_in_tree() and node.text != "":
			out[str(node.name)] = node.global_transform * node.get_aabb().get_center()
		elif node.is_visible_in_tree() and (node.name in [&"Label", &"Mesh", &"Socket", &"Pins"] or node.get_parent().name == &"Fasteners") \
				and zone.gap_to(node.global_transform * node.get_aabb().get_center()) == 0.0:
			out[str(node.name)] = node.global_transform * node.get_aabb().get_center()
	out["place"] = zone.snap_transform().origin
	return out


## A part that fits the zone, free if there is one, else one that can be pulled out.
func _part_for(mission: Node3D, zone: Node3D) -> GrabbablePart:
	var found: GrabbablePart = null
	for part in mission.parts:
		if part.part_type == zone.accepts and part.can_grab() and zone.compat_problem(part) == "":
			if not part.is_installed:
				return part
			if found == null and part.installed_zone != zone:
				found = part
	return found


## One click on a part, wherever it's pressed, picks it up and puts it back:
## nothing goes in or comes out, and it's never a mistake.
func _test_a_click_changes_nothing() -> void:
	for module in manager.registry.modules:
		for full_id in module.mission_ids:
			var mission := await _fresh(load(manager.registry.mission(full_id).scene))
			var grabber = mission.get_node("Room/MouseGrabber")
			manager.note_grab()
			var wrong := []
			var clicks := 0
			for part: GrabbablePart in mission.parts:
				if mission.sensitive_parts.has(part):
					continue  # Touching one without the wrist strap is the mistake.
				var shape: CollisionShape3D = part.get_node("CollisionShape3D")
				for spot in [Vector3.ZERO, Vector3(0.4, 0.4, 0.4), Vector3(-0.4, 0.4, 0.4), Vector3(0.4, 0.4, -0.4), Vector3(0, -0.3, 0.45)]:
					var px := _px(mission, shape.global_transform * (spot * shape.shape.size))
					if grabber.part_at(px) != part:
						continue
					clicks += 1
					var was: Array = [part.global_transform, part.installed_zone, manager.mistakes]
					await _drag_px(px, px + Vector2(3, -2))
					if part.get("tool_type") != null:
						continue  # Floats back to its rack; checked with the tools.
					if not part.global_transform.is_equal_approx(was[0]) or part.installed_zone != was[1] or manager.mistakes != was[2]:
						wrong.append("%s pressed at %s" % [mission.get_path_to(part), spot])
						part.global_transform = was[0]
					await _settle(1)
			check("%s: a click on a part changes nothing" % full_id, wrong.is_empty() and clicks > 0 and manager.mistakes == 0,
				"%d mistakes, %s" % [manager.mistakes, "; ".join(wrong)])


## Picked up and let go again where it lay, a part is put back. The step whose
## place it's lying on (the side panel goes back on the case last) doesn't call
## that a mistake.
func _test_put_back_where_it_was() -> void:
	for row in [["build_computer.swap_ssd", "SidePanel", "Case/PanelScrews"], ["build_computer.cooler_paste", "Cooler", "CoolerScrews"],
			["build_computer.execute_task", "PhotoFile", ""]]:
		var mission := await _fresh(load(manager.registry.mission(row[0]).scene))
		var part: GrabbablePart = mission.get_node(row[1])
		var home := part.global_transform
		var press = _seen_at(mission, part)
		for step in [Vector2(20, 0), Vector2(-10, 8)]:
			await _drag_px(press, press + step)
			await _settle()
		check("%s: let go close to where it lay costs nothing" % row[1], manager.mistakes == 0 and part.global_transform.is_equal_approx(home),
			"%d mistakes: %s" % [manager.mistakes, mission.panel.text()])
		if row[2] == "":
			continue
		for i in mission.get_node(row[2]).capacity:
			mission.get_node(row[2]).judge(mission.get_node("ToolRack/Screwdriver"))
		await _drag_px(press, press + Vector2(25, 0))
		await _settle()
		check("%s: nor does it with the screws out" % row[1], manager.mistakes == 0 and part.global_transform.is_equal_approx(home),
			"%d mistakes: %s" % [manager.mistakes, mission.panel.text()])


## Too early, a part is told about its own next step, not about the last one
## that happens to be in the same place.
func _test_too_early_names_the_next_step() -> void:
	var mission := await _fresh(load("res://scenes/build_computer/swap_ssd.tscn"))
	manager.note_grab()
	mission.get_node("Case/CloseCase").judge(mission.get_node("SidePanel"))
	check("the side panel, still screwed on: take its screws out first",
		"First finish: side panel screws out. " + mission.config.slots["PanelSpot"].hint in mission.panel.text(), mission.panel.text())
	mission.get_node("PanelSpot").installed_parts.append(mission.get_node("SidePanel"))
	mission.get_node("Case/PanelScrews").installed_parts.append(mission.get_node("ToolRack/Screwdriver"))
	mission.get_node("Case/CloseCase").judge(mission.get_node("SidePanel"))
	check("the side panel back on with the old drive still in: the drive's screw comes out first, it isn't out yet",
		"First finish: drive screw out" in mission.panel.text(), mission.panel.text())
	mission.get_node("PanelSpot").installed_parts.clear()
	mission.get_node("Case/PanelScrews").installed_parts.clear()
	mission.get_node("Case/ScrewDown").judge(mission.get_node("ToolRack/Screwdriver"))
	check("the screwdriver, on a later screw: the side panel's come first",
		"First finish: side panel screws out. " + mission.config.slots["Case/PanelScrews"].hint in mission.panel.text(), mission.panel.text())


## A fast drop counts where it was let go, not where the part was a moment ago.
func _test_quick_flick() -> void:
	var bench := await _fresh()
	var ram: GrabbablePart = bench.get_node("RamStick")
	var on_slot := _px(bench, _on(bench, "Motherboard/RamSlot"))
	var off := _px(bench, Vector3(0.35, 0.9, 0.2))
	await _drag_px(_seen_at(bench, ram), on_slot, 0)
	check("let go the moment it's on the slot, the RAM goes in", ram.is_installed)
	bench = await _fresh()
	ram = bench.get_node("RamStick")
	_mouse(_seen_at(bench, ram), true)
	_move(on_slot)
	await _settle()
	_move(off)
	_mouse(off, false)
	check("carried on past the slot, it doesn't", not ram.is_installed and ram.global_transform.is_equal_approx(ram.home_transform))


## The slot the part is let go on is the one that judges it, however much of
## the part hangs over another.
func _test_the_wrong_socket_is_wrong() -> void:
	for row in [
		["build_computer.identify_components", "Ram", "Motherboard/CpuSocket"], ["build_computer.identify_components", "Ram", "Motherboard/M2Slot"],
		["build_computer.identify_components", "Cpu", "Motherboard/RamSlot"], ["build_computer.identify_components", "Cpu", "Motherboard/M2Slot"],
		["build_computer.assemble_system", "Motherboard", "PsuBay"], ["build_computer.assemble_system", "Motherboard", "DriveBay"],
		["build_computer.diagnose_failure", "Ram", "CpuCheck"],
	]:
		var mission := await _fresh(load(manager.registry.mission(row[0]).scene))
		await _place(mission, row[1], _on(mission, row[2]))
		var hint: String = mission.config.slots[row[2]].hint
		check("%s on %s is one mistake, and that slot explains" % [row[1], row[2]],
			manager.mistakes == 1 and not mission.get_node(row[1]).is_installed and hint in mission.panel.text(),
			"%d mistakes: %s" % [manager.mistakes, mission.panel.text()])


## Install the RAM praised a stick let go on the CPU socket or on the white
## graphics card slot. Both turn it away now, all along them, and say what they
## are for; so does the white slot in Identify the components.
func _test_the_boards_other_slots_turn_parts_away() -> void:
	for row in [["build_computer.install_ram", "RamStick", "CpuSocket", 0.0], ["build_computer.install_ram", "RamStick", "GpuSlot", -0.03],
			["build_computer.install_ram", "RamStick", "GpuSlot", 0.02], ["build_computer.identify_components", "Cpu", "GpuSlot", -0.03],
			["build_computer.identify_components", "Ssd", "GpuSlot", 0.02], ["build_computer.identify_components", "Ram", "GpuSlot", -0.03]]:
		var mission := await _fresh(load(manager.registry.mission(row[0]).scene))
		var model: Node3D = mission.get_node("Motherboard/Mesh/OcsModel")
		var at: Vector3 = model.find_child("snap_cpu" if row[2] == "CpuSocket" else "snap_pcie_x16_1", true, false).global_position + Vector3(row[3], 0, 0)
		manager.note_grab()
		await _place(mission, row[1], at)
		check("%s: %s let go on the board's %s, %.0f cm along it, doesn't go in" % [row[0], row[1], row[2], row[3] * 100.0],
			not mission.get_node(row[1]).is_installed and manager.mistakes == 1, mission.panel.text())


## The word beside a port is what you aim at: the ports are 14 pixels wide.
func _test_a_plug_on_the_ports_name_goes_in() -> void:
	for row in [["setup_pc.connect_peripherals", [["MouseCable/EndB", "Tower/Usb1"], ["KeyboardCable/EndB", "Tower/Usb1"], ["HdmiCable/EndA", "Tower/GpuHdmi"], ["HdmiCable/EndB", "Monitor/HdmiIn"]]],
			["setup_pc.go_online", [["EthernetCable/EndA", "Tower/Ethernet"]]]]:
		var mission := await _fresh(load(manager.registry.mission(row[0]).scene))
		manager.note_grab()
		var out := []
		for pair in row[1]:
			await _place(mission, pair[0], mission.get_node(pair[1] + "/Label").global_position)
			if not mission.get_node(pair[0]).is_installed:
				out.append("%s on \"%s\"" % [pair[0], mission.get_node(pair[1] + "/Label").text])
		check("%s: a plug let go on a port's name goes in" % row[0], out.is_empty() and manager.mistakes == 0, "%s %d" % [out, manager.mistakes])


## A drop on something this mission has no slot for, right beside the slot: the
## board's white graphics card slot, or another cable's plug. It doesn't go in,
## and the panel says where it goes, or what that slot is for.
func _test_a_drop_on_something_else() -> void:
	for row in [
		["build_computer.install_ram", "RamStick", "Motherboard/RamSlot", "snap_pcie_x16_1"],
		["build_computer.install_ram", "RamStick", "Motherboard/RamSlot", "snap_cpu"],
		["build_computer.identify_components", "Ram", "Motherboard/RamSlot", "snap_pcie_x16_1"],
		["build_computer.identify_components", "Cpu", "Motherboard/CpuSocket", "snap_pcie_x16_1"],
		["build_computer.identify_components", "Ssd", "Motherboard/M2Slot", "snap_pcie_x16_1"],
		["setup_pc.go_online", "EthernetCable/EndA", "Tower/Ethernet", "Usb1Plug"],
		["setup_pc.go_online", "EthernetCable/EndA", "Tower/Ethernet", "Usb2Plug"],
	]:
		var wrong := []
		var along := [-0.03, 0.0, 0.03] if "pcie" in row[3] else [0.0]
		for x in along:
			var mission := await _fresh(load(manager.registry.mission(row[0]).scene))
			var other := mission.find_child(row[3], true, false) as Node3D
			await _place(mission, row[1], other.global_position + Vector3(x, 0, 0))
			if mission.get_node(row[1]).is_installed or manager.mistakes != 1 or not (mission.config.slots[row[2]].hint in mission.panel.text() or "Not that one. That" in mission.panel.text()):
				wrong.append("%.2f: %s, %d mistakes, %s" % [x, "went in" if mission.get_node(row[1]).is_installed else "stayed out",
					manager.mistakes, mission.panel.text().get_slice("\n", mission.panel.text().get_slice_count("\n") - 1)])
		check("%s: %s let go on %s doesn't count as %s" % [row[0], row[1], row[3], row[2]], wrong.is_empty(), "; ".join(wrong))


## The other end of the HDMI cable, on the port its first end is in.
func _test_a_taken_port_says_so() -> void:
	var mission := await _fresh(load("res://scenes/setup_pc/connect_peripherals.tscn"))
	await _place(mission, "HdmiCable/EndA", _on(mission, "Tower/GpuHdmi"))
	await _place(mission, "KeyboardCable/EndB", _on(mission, "Monitor/HdmiIn"))
	check("the keyboard plug on the monitor is a mistake", manager.mistakes == 1 and "doesn't go there" in mission.panel.text(), mission.panel.text())
	var there := _px(mission, _on(mission, "Tower/GpuHdmi"))
	var quiet := []
	for off in [Vector2.ZERO, Vector2(0, -6), Vector2(0, 6), Vector2(-6, 0), Vector2(6, 0), Vector2(0, 12), Vector2(0, 18), Vector2(0, 24)]:
		mission._show_checklist("old text doesn't go there", true)
		await _drag_px(_seen_at(mission, mission.get_node("HdmiCable/EndB")), there + off)
		await _settle()
		if manager.mistakes != 1 or not "No room left" in mission.panel.text():
			quiet.append("%s: %d mistakes, %s" % [off, manager.mistakes, mission.panel.text().get_slice("\n", mission.panel.text().get_slice_count("\n") - 1)])
	check("a plug on a taken port, or on the plug that's in it: the panel says it's taken, and it's no mistake", quiet.is_empty(), "; ".join(quiet))
	mission._show_checklist("old text doesn't go there", true)
	await _place(mission, "HdmiCable/EndB", mission.get_node("Tower/GpuHdmi/Label").global_position)
	check("and so does the taken port's word", manager.mistakes == 1 and "No room left" in mission.panel.text(), mission.panel.text())
	var word: Vector3 = mission.get_node("Tower/Usb1/Label").global_position
	await _place(mission, "KeyboardCable/EndB", word)
	await _place(mission, "MouseCable/EndB", word)
	check("the word USB is for both USB ports", mission.get_node("Tower/Usb1").is_filled() and mission.get_node("Tower/Usb2").is_filled(), mission.panel.text())


func _test_old_text_goes_with_the_next_drop() -> void:
	var mission := await _fresh(load("res://scenes/setup_pc/connect_peripherals.tscn"))
	await _place(mission, "KeyboardCable/EndB", _on(mission, "Monitor/HdmiIn"))
	var said: bool = "doesn't go there" in mission.panel.text()
	await _place(mission, "HdmiCable/EndA", Vector3(0.0, 0.9, 0.3))
	check("a part let go on the bare desk: what the panel said about the last one goes",
		said and manager.mistakes == 1 and not "doesn't go there" in mission.panel.text(), mission.panel.text())


## A cable is pulled by its wire too: the plug nearer to where it's pressed.
func _test_a_wire_pulls_its_plug() -> void:
	var mission := await _fresh(load("res://scenes/network/interrupt.tscn"))
	manager.note_grab()
	var cable = mission.get_node("MarkedCable")
	for row in [["EndA", 0.3], ["EndB", 0.7]]:
		var end: GrabbablePart = cable.get_node(row[0])
		var press := _px(mission, cable.wire_point(row[1]))
		_mouse(press, true)
		_mouse(press, false)
		await _settle()
		check("a click on the wire leaves %s in" % row[0], end.is_installed and manager.mistakes == 0)
		await _drag_px(press, press + Vector2(0, 150))
		await _settle()
		check("the marked cable pulled by its wire near %s: that plug comes out" % row[0], not end.is_installed, str(end.is_installed))
		await _drag_px(_seen_at(mission, end), _px(mission, cable.get_node(cable.start_ports[0 if row[0] == "EndA" else 1]).snap_transform().origin))
		await _settle()


## The laptop closed in the middle of a mission: the computer's clock goes on,
## but no frames are drawn. That isn't play time.
func _test_the_clock_stops_while_the_laptop_sleeps() -> void:
	var mission := await _fresh()
	var now := [1000]
	manager.now_ms = manager.play_ms if "ticks_ms" in manager else func() -> int: return now[0]
	if "ticks_ms" in manager:
		manager.ticks_ms = func() -> int: return now[0]
		manager._last_tick_ms = -1
	await process_frame
	manager.note_grab()
	for step in [2000, 2000, 91394000, 3000, 2000]:
		now[0] += step
		await process_frame
		await process_frame
	await _place(mission, "RamStick", _on(mission, "Motherboard/RamSlot"))
	check("a night with the laptop closed isn't in the mission's time", manager.state == manager.State.SUCCESS and manager.duration_s == 9,
		"%d s" % manager.duration_s)
	manager.now_ms = Time.get_ticks_msec
	if "ticks_ms" in manager:
		manager.ticks_ms = Time.get_ticks_msec
		manager._last_tick_ms = -1


## The meter reads the part under the cursor, all along it.
func _test_the_meter_reads_what_it_is_on() -> void:
	var mission := await _fresh(DiagnoseFailure)
	var meter = mission.get_node("Multimeter")
	meter.return_delay_s = 0.0
	meter.return_time_s = 0.0
	var reads := []
	for x in [-0.025, 0.0, 0.025]:
		meter.show_reading("")
		await _place(mission, "Multimeter", _on(mission, "DriveProblem") + Vector3(x, 0, 0))
		reads.append(meter.get_node("Display").text)
	check("the multimeter on the broken drive reads the drive, at either end", reads == ["0.0 V", "0.0 V", "0.0 V"], str(reads))


## The screwdriver on a screw of a closed case is above the side panel, held or
## let go, so it can be seen and picked up again.
func _test_a_held_tool_stays_in_sight() -> void:
	var mission := await _fresh(load("res://scenes/build_computer/swap_ssd.tscn"))
	var grabber = mission.get_node("Room/MouseGrabber")
	var tool: GrabbablePart = mission.get_node("ToolRack/Screwdriver")
	var under := []
	for screw in ["Screw4", "Screw1", ""]:
		var at: Vector3 = mission.get_node("Case/PanelScrews/Fasteners/" + screw).global_position if screw != "" else mission.get_node("SidePanel").global_position
		_mouse(_seen_at(mission, tool), true)
		_move(_px(mission, at))
		if tool.global_position.y < 1.035:
			under.append("held at %s" % screw)
		_mouse(_px(mission, at), false)
		if tool.global_position.y < 1.035:
			under.append("let go at %s" % screw)
		await _settle()
		if _seen_at(mission, tool) == null:
			under.append("lost at %s" % screw)
	check("over the closed case the screwdriver stays above the panel", under.is_empty(), str(under))
	check("and each drop on the panel took a screw out, the one it was on first",
		manager.mistakes == 0 and mission.get_node("Case/PanelScrews").installed_parts.size() == 3
			and not mission.get_node("Case/PanelScrews/Fasteners/Screw4").visible and not mission.get_node("Case/PanelScrews/Fasteners/Screw1").visible,
		"%d mistakes" % manager.mistakes)


## A plug in a tower or a switch can be pulled out again, though the device's
## own box is around it: one wrong plug never ends a level.
func _test_plugs_come_out_of_their_ports() -> void:
	for full_id in ["cloud_internet.follow_a_packet", "cloud_internet.addresses_dns", "cloud_internet.routing", "cloud_parallel.rebuild_route",
			"cloud_parallel.split_job", "build_network.router", "build_network.interrupt", "build_network.redundancy", "build_network.distribute"]:
		var mission := await _fresh(load(manager.registry.mission(full_id).scene))
		manager.note_grab()
		var stuck := []
		for part: GrabbablePart in mission.parts:
			if part.is_installed and part.can_grab() and _seen_at(mission, part) == null:
				stuck.append("%s in %s" % [mission.get_path_to(part), mission.get_path_to(part.installed_zone)])
		check("%s: every plug can be pulled out with the mouse" % full_id, stuck.is_empty(), "; ".join(stuck))
	var routing := await _fresh(load("res://scenes/cloud/routing.tscn"))
	await _place(routing, "SpareLink/EndA", _on(routing, "RouterC/Port2"))
	var end: GrabbablePart = routing.get_node("SpareLink/EndA")
	check("a link plugged into the wrong router comes out again", end.is_installed and _seen_at(routing, end) != null)


## The mouse button can come up where the game doesn't hear it: over another
## window, or after Alt+Tab. The part goes back, it doesn't stick to the mouse.
func _test_the_drag_ends_when_the_mouse_is_lost() -> void:
	var bench := await _fresh()
	var ram: GrabbablePart = bench.get_node("RamStick")
	var grabber = bench.get_node("Room/MouseGrabber")
	var press = _seen_at(bench, ram)
	var on_slot := _px(bench, _on(bench, "Motherboard/RamSlot"))
	_mouse(press, true)
	_move(on_slot)
	_mouse(on_slot, true, MOUSE_BUTTON_RIGHT)
	_mouse(on_slot, false, MOUSE_BUTTON_RIGHT)
	check("the right button does nothing to a drag", grabber.held == ram)
	_move(on_slot, 0)
	check("moving with no button down ends it: the part is back, not dropped on the slot",
		grabber.held == null and not ram.is_held and not ram.is_installed and ram.global_transform.is_equal_approx(ram.home_transform))
	await _settle()
	_mouse(press, true)
	_move(on_slot)
	grabber.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check("so does Alt+Tab", grabber.held == null and not ram.is_installed)
	await _settle()
	_mouse(press, true)
	for at in [Vector2(640, 5), Vector2(5, 5), Vector2(1275, 5)]:
		_move(at)
		check("at the top of the window it stays this side of the wall", ram.global_position.z > -1.15, str(ram.global_position))
	_mouse(Vector2(640, 5), false)
	check("and let go there it goes home", not ram.is_held and ram.global_transform.is_equal_approx(ram.home_transform) and manager.mistakes == 0)


func _test_scoring_is_data() -> void:
	# Changing the registry, not code, changes the game.
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	data.modules[0].missions[1].scoring.per_mistake = 25
	var registry = ModuleRegistry.new()
	registry.read(data)
	manager.use_registry(registry)
	var mission := await _fresh(IdentifyComponents)
	await _place(mission, "Ssd", _on(mission, "Motherboard/RamSlot"))
	check("per_mistake 25 in the registry makes one mistake cost 25 points", manager.score == 75, str(manager.score))


func _test_scene_registry_mismatch_is_reported() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	data.modules[0].missions[1].slots["Motherboard/SoundSlot"] = {"accepts": "cpu", "name": "GPU slot", "hint": "x"}
	data.modules[0].missions[1].parts["Gpu"] = {"type": "cpu", "name": "GPU"}
	var registry = ModuleRegistry.new()
	registry.read(data)
	manager.use_registry(registry)
	var mission := await _fresh(IdentifyComponents)
	check("a registry slot missing from the scene is reported",
		mission.problems.has('slot "Motherboard/SoundSlot" isn\'t a SnapZone in res://scenes/build_computer/identify_components.tscn'),
		"; ".join(mission.problems))
	check("so is a registry part missing from the scene", mission.problems.size() == 2, "; ".join(mission.problems))


# ---- Module 1 missions 3 and 4: requires, pass-through, roles ----

func _test_registry_checks_requires() -> void:
	var errors := _bad(func(m): m.slots["UsbPad"]["requires"] = ["Motherboard/Nope"])
	check("requires naming a slot that doesn't exist is caught", errors.size() == 1 and 'requires "Motherboard/Nope"' in errors[0], str(errors))
	errors = _bad(func(m):
		m.slots["UsbPad"]["requires"] = ["Motherboard/CpuSocket"]
		m.slots["Motherboard/CpuSocket"]["requires"] = ["UsbPad"])
	check("a requires loop is caught (it could never finish)", errors.size() == 2 and "requires loop" in errors[0], str(errors))
	errors = _bad(func(m): m.slots["UsbPad"]["pass_through"] = "yes")
	check("pass_through that isn't true/false is caught", errors.size() == 1 and "pass_through" in errors[0], str(errors))


func _test_next_mission_order() -> void:
	check("missions chain in registry order",
		manager.next_mission_id("build_computer.install_ram") == "build_computer.identify_components"
			and manager.next_mission_id("build_computer.assemble_system") == "build_computer.execute_task")
	var last: String = manager.registry.modules[0].mission_ids.back()
	check("the module's last mission has no next one", manager.next_mission_id(last) == "", last)


func _test_assemble_power_goes_last() -> void:
	var mission := await _fresh(AssembleSystem)
	await _place(mission, "PowerCable", _on(mission, "PowerSocket"))
	check("power before the parts is blocked: a mistake, cable goes home",
		manager.mistakes == 1 and not mission.get_node("PowerCable").is_installed, str(manager.mistakes))
	check("the panel says what has to come first",
		"Not yet. First finish: motherboard tray, PSU bay, drive bay." in mission.panel.text(), mission.panel.text())
	check("and the checklist marks the socket as waiting",
		"[  ] power socket  (after: motherboard tray, PSU bay, drive bay)" in mission.panel.text(), mission.panel.text())


func _test_assemble_perfect_run() -> void:
	var mission := await _fresh(AssembleSystem)
	manager.now_ms = _clock([0, 70000])
	var results := []
	var on_done := func(id, score, secs): results.append([id, score, secs])
	manager.module_completed.connect(on_done)
	await _place(mission, "Psu", _on(mission, "PsuBay"))
	check("installing the PSU explains its role", "The PSU turns wall power into the steady voltages" in mission.panel.text(), mission.panel.text())
	await _place(mission, "Motherboard", _on(mission, "MotherboardTray"))
	await _place(mission, "Ssd", _on(mission, "DriveBay"))
	await _place(mission, "PowerCable", _on(mission, "PowerSocket"))
	manager.module_completed.disconnect(on_done)
	check("power last completes the mission with full marks",
		results == [["build_computer.assemble_system", 100, 70]], str(results))


func _test_execute_task_data_flow() -> void:
	var mission := await _fresh(ExecuteTask)
	manager.now_ms = _clock([0, 45000])
	var results := []
	var on_done := func(id, score, secs): results.append([score, secs, manager.attempts])
	manager.module_completed.connect(on_done)
	var photo: GrabbablePart = mission.get_node("PhotoFile")
	await _place(mission, "PhotoFile", _on(mission, "CpuStage"))
	check("straight from storage to the CPU is blocked (data goes to RAM first)",
		manager.mistakes == 1 and "First finish: memory (RAM)." in mission.panel.text(), mission.panel.text())
	await _place(mission, "PhotoFile", _on(mission, "MemoryStage"))
	var ram_snap: Vector3 = mission.get_node("MemoryStage/SnapPoint").global_position
	check("into memory: the photo sits on the RAM and stays free to move on",
		mission.get_node("MemoryStage").is_filled() and not photo.is_installed and photo.global_position.distance_to(ram_snap) < 0.0001)
	check("the panel explains the step", "copied from storage into memory" in mission.panel.text(), mission.panel.text())
	await _place(mission, "PhotoFile", _on(mission, "ScreenStage"))
	check("memory straight to the screen is blocked (the CPU hasn't processed it)",
		manager.mistakes == 2 and photo.global_position.distance_to(ram_snap) < 0.0001, mission.panel.text())
	await _place(mission, "PhotoFile", _on(mission, "CpuStage"))
	await _place(mission, "PhotoFile", _on(mission, "ScreenStage"))
	manager.module_completed.disconnect(on_done)
	check("RAM, then CPU, then screen completes it: score 80, 45 s, 3 attempts",
		results == [[80, 45, 3]] and photo.is_installed, str(results))


# ---- Module 1 advanced missions: capacity and working slots ----

func _test_registry_checks_capacity_and_working() -> void:
	var errors := _bad(func(m): m.slots["UsbPad"]["capacity"] = 2)
	check("a slot needing 2 parts when only 1 has the type is caught", errors.size() == 1 and 'slots need 2 "input"' in errors[0], str(errors))
	errors = _bad(func(m): m.slots["UsbPad"]["capacity"] = 0)
	check("capacity 0 is caught", errors.size() >= 1 and "capacity" in errors[0], str(errors))
	errors = _bad(func(m): m.slots["Extra"] = {"working": true, "name": "fan", "hint": "The fan is fine."})
	check("a working slot needs no accepts and no part", errors.is_empty(), str(errors))
	errors = _bad(func(m): m.slots["Extra"] = {"working": "yes", "name": "fan", "hint": "x"})
	check("working that isn't true/false is caught", errors.size() >= 1, str(errors))


func _test_add_capacity_routes_jobs() -> void:
	var mission := await _fresh(AddCapacity)
	manager.now_ms = _clock([0, 90000])
	var results := []
	var on_done := func(id, score, secs): results.append([score, secs, manager.attempts])
	manager.module_completed.connect(on_done)
	await _place(mission, "Pixels", _on(mission, "GpuJobs"))
	check("a GPU job before the GPU is installed is blocked",
		manager.mistakes == 1 and "First finish: graphics card slot." in mission.panel.text(), mission.panel.text())
	await _place(mission, "Gpu", _on(mission, "GpuSlot"))
	await _place(mission, "Pixels", _on(mission, "CpuJobs"))
	check("a parallel job on the CPU is turned away with the CPU's hint",
		manager.mistakes == 2 and "The CPU has a few very fast cores" in mission.panel.text(), mission.panel.text())
	await _place(mission, "GameRules", _on(mission, "CpuJobs"))
	check("one of two CPU jobs: the checklist counts it", "[  ] CPU jobs (1 of 2)" in mission.panel.text(), mission.panel.text())
	await _place(mission, "Password", _on(mission, "CpuJobs"))
	var a: Vector3 = mission.get_node("GameRules").global_position
	var b: Vector3 = mission.get_node("Password").global_position
	var card: AABB = mission.get_node("GameRules/Mesh").mesh.get_aabb()
	check("two jobs in one queue lie side by side, not on each other", is_equal_approx(a.y, b.y) and absf(a.x - b.x) > card.size.x and a.distance_to(b) < card.size.x + 0.01, str(a.distance_to(b)))
	await _place(mission, "Pixels", _on(mission, "GpuJobs"))
	await _place(mission, "TrainAi", _on(mission, "GpuJobs"))
	manager.module_completed.disconnect(on_done)
	check("all jobs routed: done with 2 mistakes, score 80, 90 s", results == [[80, 90, 3]], str(results))


## Phase 5, step 7: the multimeter tests a part instead of guessing. The old
## way (drop a spare on the part you think is broken) still works, above.
func _test_diagnose_with_the_multimeter() -> void:
	var mission := await _fresh(DiagnoseFailure)
	var meter = mission.get_node("Multimeter")
	meter.return_delay_s = 0.0
	meter.return_time_s = 0.0
	check("Diagnose a failure has a multimeter, and still loads cleanly", mission.problems.is_empty(), "; ".join(mission.problems))
	check("the intro says to try it", "Test a part with the multimeter" in mission.panel.text(), mission.panel.text())
	await _place(mission, "Multimeter", _on(mission, "PsuCheck"))
	check("on the power supply it reads 12.1 V on its own display", meter.get_node("Display").text == "12.1 V",
		meter.get_node("Display").text)
	check("and the panel says what that means", "Multimeter on the power supply: 12.1 V. The power supply gives a steady 12 V" in mission.panel.text(),
		mission.panel.text())
	check("testing is never a mistake, and the meter goes back to its place",
		manager.mistakes == 0 and meter.global_position.is_equal_approx(meter.home_transform.origin), str(manager.mistakes))
	await _place(mission, "Multimeter", _on(mission, "RamProblem"))
	check("the panel names the part it's on, not the problem", "Multimeter on the memory slot: 1.2 V" in mission.panel.text(), mission.panel.text())
	check("the bad RAM has power, as a DDR4 stick would (the board makes its 1.2 V), and still fails the test", meter.get_node("Display").text == "1.2 V"
		and "fails the memory test" in mission.panel.text() and not "power circuit" in mission.panel.text(),
		mission.panel.text())
	check("and testing fills nothing", not mission.get_node("RamProblem").is_filled())
	await _place(mission, "Ram", _on(mission, "RamProblem"))
	await _place(mission, "Multimeter", _on(mission, "RamProblem"))
	check("once the RAM is swapped, it reads right", meter.get_node("Display").text == "1.2 V" and "new RAM stick" in mission.panel.text(),
		mission.panel.text())
	await _place(mission, "Ssd", _on(mission, "DriveProblem"))
	check("then the spare SSD finishes it, with no mistakes", manager.state == manager.State.SUCCESS and manager.score == 100, str(manager.score))


## Phase 5, step 11: the text every mission shares is in data/modules.json.
func _test_registry_messages() -> void:
	var registry = ModuleRegistry.load_from()
	check("the shared text loads from data/modules.json's messages", registry.errors.is_empty()
		and registry.messages.keys() == ModuleRegistry.MESSAGE_DEFAULTS.keys(), str(registry.errors))
	check("say() fills in the names", registry.say("wrong_part", {"part": "RAM stick", "hint": "Memory goes in the RAM slot."})
		== "The RAM stick doesn't go there. Memory goes in the RAM slot.")
	var bad := func(messages: Dictionary) -> PackedStringArray:
		var r = ModuleRegistry.new()
		r.read({"messages": messages, "modules": [{"id": "t", "title": "T", "missions": [{
			"id": "m", "title": "M", "scene": "res://scenes/workbench.tscn", "intro": ["a"], "success": ["b"],
			"scoring": {"full": 100, "per_mistake": 10}, "parts": {"Ram": {"type": "ram", "name": "RAM"}},
			"slots": {"Slot": {"accepts": "ram", "name": "slot", "hint": "h"}}}]}]})
		return r.errors
	check("a message can be reworded", bad.call({"saving": "Sending your score..."}).is_empty())
	var unknown: PackedStringArray = bad.call({"hello": "Hi"})
	check("an unknown message is caught", unknown.size() == 1 and "not a message the game shows" in unknown[0], str(unknown))
	var lost: PackedStringArray = bad.call({"wrong_part": "Wrong! {hint}"})
	check("rewording that drops a {name} is caught", lost.size() == 1 and "must keep {part}" in lost[0], str(lost))


func _test_success_panel_order() -> void:
	var mission := await _fresh(IdentifyComponents)
	manager.return_scene = "res://scenes/menus/menu.tscn"
	manager.return_label = "Free Play"
	var old_opener: Callable = manager.scene_opener
	manager.scene_opener = func(_path: String) -> void: pass
	manager.note_grab()
	manager.complete()
	await _settle()
	var lines: PackedStringArray = mission.panel.lines
	check("the success panel's title, then the score, time and mistakes first",
		mission.panel.title == "Mission complete!" and lines[0].begins_with("Score: ") and "Mistakes: 0" in lines[0], str(lines))
	check("then what the mission taught", lines[1] == mission.config.success[0], str(lines))
	check("then where it goes next, with the saving status last",
		lines[lines.size() - 2].begins_with("Back to Free Play") and (lines[lines.size() - 1].begins_with("Saving your score") or lines[lines.size() - 1].contains("Score")), str(lines))
	manager.return_scene = ""
	manager.return_label = ""
	manager.scene_opener = old_opener


## Every kind of feedback starts the same way: "Yes!" for a part that went
## in (pass-through steps too), and what happened before the hint for a miss.
func _test_feedback_reads_the_same() -> void:
	var mission := await _fresh(ExecuteTask)
	var first: Node = mission.zones[0]
	check("a pass-through step says Yes! like any other", first.pass_through and mission._installed_text(first, mission.parts[0]).begins_with("Yes! "),
		mission._installed_text(first, mission.parts[0]))
	var lines := []
	for key in ["installed", "installed_role", "next_step", "step_progress", "step_done"]:
		lines.append(manager.registry.say(key, {"part": "p", "slot": "s", "role": "r", "done": 1, "total": 2}))
	check("every 'it went in' message starts with Yes!", lines.all(func(l) -> bool: return l.begins_with("Yes! ")), str(lines))
	var misses := []
	for key in ["wrong_part", "working_part", "needs_tool", "too_early"]:
		misses.append(manager.registry.say(key, {"part": "p", "first": "f", "hint": "HINT"}))
	check("every miss says what happened, then the slot's hint", misses.all(func(l) -> bool: return l.ends_with(". HINT") and not l.begins_with("HINT")),
		str(misses))


## What a slot puts on the monitor: lines, "off" or a picture that's there. A
## wrong name would be a dark screen, or a crash as the part goes in.
func _test_registry_checks_slot_screens() -> void:
	var bad := func(screen) -> PackedStringArray:
		var registry = ModuleRegistry.new()
		registry.read({"modules": [{"id": "t", "title": "T", "missions": [{
			"id": "m", "title": "M", "scene": "res://scenes/workbench.tscn", "intro": ["a"], "success": ["b"],
			"scoring": {"full": 100, "per_mistake": 10}, "parts": {"Ram": {"type": "ram", "name": "RAM"}},
			"slots": {"Slot": {"accepts": "ram", "name": "slot", "hint": "h", "screen": screen}}}]}]})
		return registry.errors
	for good in [["No boot device found"], "off", "res://scenes/build_computer/photo.png"]:
		check("a slot's screen can be %s" % [good], bad.call(good).is_empty(), str(bad.call(good)))
	for wrong in ["on", "res://scenes/build_computer/foto.png", "res://scenes/workbench.tscn", [], [3], true]:
		var errors: PackedStringArray = bad.call(wrong)
		check("a slot's screen of %s is caught" % [wrong], errors.size() == 1 and 'slot "Slot" screen must be' in errors[0], str(errors))


## A slot can say something else for one kind of part: which end goes where.
func _test_registry_checks_hints_by_part() -> void:
	var bad := func(hints) -> PackedStringArray:
		var registry = ModuleRegistry.new()
		registry.read({"modules": [{"id": "t", "title": "T", "missions": [{
			"id": "m", "title": "M", "scene": "res://scenes/workbench.tscn", "intro": ["a"], "success": ["b"],
			"scoring": {"full": 100, "per_mistake": 10}, "parts": {"Ram": {"type": "ram", "name": "RAM"}, "Cpu": {"type": "cpu", "name": "CPU"}},
			"slots": {"Slot": {"accepts": "ram", "name": "slot", "hint": "h", "hints": hints}}}]}]})
		return registry.errors
	check("a hint for one kind of part loads", bad.call({"cpu": "The CPU goes in the socket."}).is_empty(), str(bad.call({"cpu": "x"})))
	for wrong in [{"gpu": "x"}, {"cpu": ""}, {"cpu": 3}, "cpu", {"ram": "x"}]:
		var errors: PackedStringArray = bad.call(wrong)
		check("hints of %s are caught" % [wrong], errors.size() == 1 and 'slot "Slot" hints must' in errors[0], str(errors))


## Small things the critics read while playing.
func _test_text_means_what_it_says() -> void:
	var registry = ModuleRegistry.load_from()
	var silent := []
	var names := []
	for id in registry.missions:
		var slots: Dictionary = registry.mission(id).slots
		for path in slots:
			if slots[path].has("tool") and slots[path].get("role", "") == "":
				silent.append("%s %s" % [id, path])
			# The panel says "the <name>", so a name can't start with "Mac mini A's".
			if RegEx.create_from_string("^[A-Z].* [A-Z0-9]'s ").search(slots[path].name):
				names.append(slots[path].name)
	check("every step done with a tool says what it did, not just \"That's done\"", silent.is_empty(), str(silent))
	check("no slot's name reads \"the Mac mini A's Job slot\"", names.is_empty(), str(names))
	var online: String = registry.mission("setup_pc.go_online").success[0]
	check("a PC cabled to a router with nothing in its WAN port isn't called online", not "You're online" in online and "WAN" in online, online)
	check("a PC that's off and unplugged has nothing on its monitor", not registry.mission("build_computer.cooler_paste").has("monitor"))
	var tags: Array = ["setup_pc.go_online", "build_network.connect_two", "build_network.redundancy", "cloud_parallel.rebuild_route"].map(
		func(id) -> String: return registry.mission(id).difficulty)
	check("the same work has the same difficulty: one cable, and a second path", tags == ["Beginner", "Beginner", "Intermediate", "Intermediate"], str(tags))


func _test_registry_checks_probes() -> void:
	var bad := func(probe) -> PackedStringArray:
		var registry = ModuleRegistry.new()
		registry.read({"modules": [{"id": "t", "title": "T", "missions": [{
			"id": "m", "title": "M", "scene": "res://scenes/workbench.tscn", "intro": ["a"], "success": ["b"],
			"scoring": {"full": 100, "per_mistake": 10}, "parts": {"Ram": {"type": "ram", "name": "RAM"}},
			"slots": {"Slot": {"accepts": "ram", "name": "slot", "hint": "h", "probe": probe}}}]}]})
		return registry.errors
	check("a probe with a reading and its meaning loads", bad.call({"reads": "1.2 V", "means": "fine"}).is_empty())
	var errors: PackedStringArray = bad.call({"reads": "1.2 V"})
	check("a probe without what it means is caught", errors.size() == 1 and "probe must be {reads, means}" in errors[0], str(errors))


func _test_diagnose_failure() -> void:
	var mission := await _fresh(DiagnoseFailure)
	check("only the two problems are goals; the working CPU and PSU aren't",
		mission.goals.size() == 2 and mission.zones.size() == 4)
	check("the checklist lists the symptoms, problem 2 waiting on problem 1",
		"four things" not in mission.panel.text() and "beeps and shows no picture" in mission.panel.text(), mission.panel.text())
	await _place(mission, "Cpu", _on(mission, "CpuCheck"))
	check("a spare dropped on a working part is a mistake that explains why it's fine",
		manager.mistakes == 1 and "Not that one. The CPU is fine" in mission.panel.text() and not mission.get_node("Cpu").is_installed, mission.panel.text())
	await _place(mission, "Ssd", _on(mission, "DriveProblem"))
	check("fixing problem 2 before problem 1 is blocked", manager.mistakes == 2, mission.panel.text())
	var old_ram: Node3D = mission.get_node("RamProblem/Replaced")
	await _place(mission, "Ram", _on(mission, "RamProblem"))
	check("the new RAM fixes problem 1, hides the old stick, and reveals problem 2",
		mission.get_node("Ram").is_installed and not old_ram.visible and "No boot device found" in mission.panel.text(), mission.panel.text())
	await _place(mission, "Ssd", _on(mission, "DriveProblem"))
	check("the new SSD fixes problem 2 and finishes the mission",
		manager.state == manager.State.SUCCESS and not mission.get_node("DriveProblem/Replaced").visible and manager.score == 80, str(manager.score))


## The missions' slots are placed by hand, so a new board model can leave them
## behind (it did: the CPU landed beside its socket). Every part has to end up
## on the board model's own snap_* empty, facing the way the socket does.
func _test_board_slots_match_the_board_model() -> void:
	# [scene, zone, part, socket]
	for row in [
		[Workbench, "Motherboard/RamSlot", "RamStick", "snap_ram_1"],
		[IdentifyComponents, "Motherboard/CpuSocket", "Cpu", "snap_cpu"],
		[IdentifyComponents, "Motherboard/RamSlot", "Ram", "snap_ram_1"],
		[IdentifyComponents, "Motherboard/M2Slot", "Ssd", "snap_m2_1"],
		[DiagnoseFailure, "RamProblem", "Ram", "snap_ram_1"],
		[DiagnoseFailure, "DriveProblem", "Ssd", "snap_m2_1"],
		[DiagnoseFailure, "CpuCheck", "Cpu", "snap_cpu"],
		[AddCapacity, "GpuSlot", "Gpu", "snap_pcie_x16_1"],
	]:
		var scene := await _fresh(row[0])
		await _settle()
		var part: Node3D = scene.get_node(row[2])
		var model: Node3D = part.find_child("OcsModel", true, false)
		var snap: Node3D = scene.get_node(row[1]).get_node("SnapPoint")
		var seated := snap.global_transform * part.global_transform.affine_inverse() * model.global_transform
		var off := _off_socket(scene, seated, row[3])
		check("%s: a part dropped in %s sits in the board's socket" % [scene.name, row[1]], off == "", off)
	# Parts that are already on the board: [scene, node, socket]
	for row in [
		[DiagnoseFailure, "RamProblem/Replaced", "snap_ram_1"], [DiagnoseFailure, "DriveProblem/Replaced", "snap_m2_1"],
		[DiagnoseFailure, "CpuCheck/Chip", "snap_cpu"], [ExecuteTask, "Board/CpuChip", "snap_cpu"],
		[ExecuteTask, "Board/RamStick", "snap_ram_1"], [ExecuteTask, "Board/SsdCard", "snap_m2_1"],
		[AddCapacity, "Board/CpuChip", "snap_cpu"], [AddCapacity, "Board/RamStick", "snap_ram_1"],
		[CoolerPaste, "Motherboard/Cpu", "snap_cpu"],
		[AssembleSystem, "Motherboard/Cpu", "snap_cpu"], [AssembleSystem, "Motherboard/Ram", "snap_ram_1"],
	]:
		var scene := await _fresh(row[0])
		await _settle()
		var model: Node3D = scene.get_node(row[1]).find_child("OcsModel", true, false)
		var off := _off_socket(scene, model.global_transform, row[2])
		check("%s: %s sits in the board's socket" % [scene.name, row[1]], off == "", off)
	# Places above a socket: [scene, node, socket]
	for row in [
		[ExecuteTask, "MemoryStage", "snap_ram_1"], [ExecuteTask, "CpuStage", "snap_cpu"],
		[CoolerPaste, "CoolerScrews", "snap_cpu"], [CoolerPaste, "WipePaste", "snap_cpu"],
		[CoolerPaste, "NewPaste", "snap_cpu"], [CoolerPaste, "CoolerBack/SnapPoint", "snap_cpu"],
		[CoolerPaste, "CoolerFasten", "snap_cpu"], [CoolerPaste, "Cooler", "snap_cpu"],
		[CoolerPaste, "FanHeader/SnapPoint", "snap_cpu_fan"],
	]:
		var scene := await _fresh(row[0])
		await _settle()
		var gap: Vector3 = scene.get_node(row[1]).global_position - _socket(scene, row[2]).origin
		gap.y = 0.0
		check("%s: %s is over the board's %s" % [scene.name, row[1], row[2]], gap.length() < 0.003,
			"%.0f mm away" % (gap.length() * 1000.0))


func _socket(scene: Node3D, socket: String) -> Transform3D:
	return (scene.find_child(socket, true, false) as Node3D).global_transform


## "" when a model stands in the socket (2 mm, 2 degrees), else how far off.
func _off_socket(scene: Node3D, model: Transform3D, socket: String) -> String:
	var want := _socket(scene, socket)
	var gap := model.origin.distance_to(want.origin)
	var turn := rad_to_deg(model.basis.get_rotation_quaternion().angle_to(want.basis.get_rotation_quaternion()))
	return "" if gap < 0.002 and turn < 2.0 else "%.0f mm and %.0f degrees off" % [gap * 1000.0, turn]


## The laptop's window can be any shape. Narrower than 16:9 (half a screen, an
## old projector) it must still show every part and slot the usual one shows.
func _test_a_narrow_window_shows_the_whole_desk() -> void:
	var usual := root.size
	var off := []
	var seen := {}
	for id in manager.registry.missions:
		var path: String = manager.registry.mission(id).scene
		if seen.has(path):
			continue
		seen[path] = true
		var mission: Node3D = load(path).instantiate()
		root.add_child(mission)
		await process_frame
		await process_frame
		var camera: Camera3D = mission.get_node("Room").camera
		var things := mission.find_children("*", "Node3D", true, false).filter(func(n: Node3D) -> bool:
			return (n is GrabbablePart or n.is_in_group("snap_zones")) and n.is_visible_in_tree() and _in_window(camera, n.global_position))
		if not is_equal_approx(camera.fov, 60.0):
			off.append("%s: %s degrees at 16:9" % [id, camera.fov])
		for size in [Vector2i(1024, 768), Vector2i(800, 900)]:
			root.size = size
			await process_frame
			await process_frame
			for n in things:
				if not _in_window(camera, n.global_position):
					off.append("%s: %s at %s" % [id, n.name, size])
		root.size = usual
		manager.leave()
		mission.queue_free()
		await process_frame
	check("a narrow window still shows every part and slot", seen.size() > 20 and off.is_empty(), "%d off, %s" % [off.size(), off.slice(0, 4)])


func _in_window(camera: Camera3D, at: Vector3) -> bool:
	return Rect2(Vector2.ZERO, root.get_visible_rect().size).has_point(camera.unproject_position(at))
