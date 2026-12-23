extends SceneTree
## Checks for Phase 5's tools: the tool system (scripts/tools/tool.gd and a
## SnapZone's `required_tool`), the tool rack, the wrist strap, and the
## missions that use them. Run from the project folder:
##
##   godot --headless --script res://tests/run_tool_tests.gd
##
## Exit code 0 means every check passed. Like the other suites, the tests load
## real scenes, move parts the way a grabber does and step physics, so the
## SnapZones see the overlaps exactly as in the game.

const ToolRack := preload("res://scenes/tools/tool_rack.tscn")
const SwapSsd := preload("res://scenes/build_computer/swap_ssd.tscn")
const CoolerPaste := preload("res://scenes/build_computer/cooler_paste.tscn")
const Tool := preload("res://scripts/tools/tool.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const SnapZone := preload("res://scripts/snap_zone.gd")
const WristZone := preload("res://scripts/tools/wrist_zone.gd")
const VRGrabber := preload("res://scripts/input/vr_grabber.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")
const TrainingManagerScript := preload("res://scripts/training_manager.gd")

## Nodes under the root that stay between tests.
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService"]

var _failures: Array[String] = []
var manager: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saves := root.get_node_or_null("SaveService")
	if saves:
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_save.json"))
	manager = root.get_node_or_null("TrainingManager")
	if manager == null:
		manager = TrainingManagerScript.new()
		manager.name = "TrainingManager"
		root.add_child(manager)
	manager.scene_opener = func(_path: String) -> void: pass
	for test in _tests():
		manager.use_registry(ModuleRegistry.load_from())
		manager.now_ms = Time.get_ticks_msec
		manager.auto_advance = false
		await test.call()
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func _tests() -> Array:
	return [_test_tool_describes_itself, _test_tool_step_takes_its_tool, _test_tool_step_counts_uses,
		_test_bare_hands_on_a_tool_step, _test_dropped_tool_floats_home, _test_registry_tool_steps,
		_test_registry_needs_strap,
		_test_rack_has_one_of_each, _test_rack_tools_go_home, _test_strap_is_worn, _test_strap_on_your_wrist_in_vr,
		_test_swap_ssd_loads, _test_swap_ssd_perfect_run, _test_swap_ssd_strap_first,
		_test_swap_ssd_order_and_bare_hands,
		_test_cooler_loads, _test_cooler_perfect_run, _test_cooler_order,
		_test_meter_reads_on_its_own_screen, _test_strap_can_be_seen_on_the_pad, _test_wrist_only_judges_the_strap,
		_test_swap_ssd_is_the_ocs_case, _test_swap_ssd_tool_stays_in_sight, _test_swap_ssd_on_what_you_see,
		_test_cooler_has_one_fan_plug]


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


## The middle of a slot's drop area: where a carried part has to be for the
## slot to see it.
func _over(mission: Node3D, slot_path: String) -> Vector3:
	return (mission.get_node(slot_path).get_node("CollisionShape3D") as Node3D).global_position


## The real input path, as the mouse does it: press on the part through the
## camera, carry it above the table to over `to`, let go.
func _drag(mission: Node3D, part_path: String, to: Vector3) -> void:
	var part: GrabbablePart = mission.get_node(part_path)
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	var middle: Vector3 = (part.get_node("CollisionShape3D") as Node3D).global_position
	var got = grabber.try_grab_at(camera.unproject_position(middle))
	if got != part:
		check("pressing on %s through the camera picks it up" % part_path, false, got.name if got else "nothing")
		if got:
			grabber.cancel()
		return
	grabber.carry_to(camera.unproject_position(Vector3(to.x, grabber.carry_height, to.z)))
	await _settle()
	grabber.release()
	await _settle()


## Drags each [part, slot] pair in turn.
func _drag_all(mission: Node3D, pairs: Array) -> void:
	for pair in pairs:
		await _drag(mission, pair[0], _over(mission, pair[1]))


## True when pressing on a part through the laptop camera would pick up
## something else in front of it.
func _hidden(mission: Node3D, part_path: String) -> bool:
	var part: GrabbablePart = mission.get_node(part_path)
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	return grabber.part_at(camera.unproject_position((part.get_node("CollisionShape3D") as Node3D).global_position)) != part


## Loads a mission scene with its tools set to go back to the rack at once.
func _mission(scene: PackedScene) -> Node3D:
	var mission: Node3D = scene.instantiate()
	for node in mission.find_children("*", "RigidBody3D", true, false):
		if node.get("tool_type") != null:
			node.return_delay_s = 0.0
			node.return_time_s = 0.0
	return await _fresh(mission)


## A zone made in code at `at`: a tool step for `tool` with `uses` uses, or an
## ordinary slot for parts of `accepts`.
func _zone(parent: Node3D, zone_name: String, at: Vector3, accepts: String, tool := "", uses := 1) -> SnapZone:
	var zone := Area3D.new()
	zone.set_script(SnapZone)
	zone.name = zone_name
	zone.position = at
	zone.accepts = StringName(tool if tool != "" else accepts)
	zone.required_tool = StringName(tool)
	zone.capacity = uses
	zone.display_name = zone_name
	zone.hint = "Use the %s for that." % tool if tool != "" else ""
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.08, 0.08, 0.08)
	shape.shape = box
	zone.add_child(shape)
	if uses > 1:
		var fasteners := Node3D.new()
		fasteners.name = "Fasteners"
		for i in uses:
			var screw := Node3D.new()
			screw.name = "Screw%d" % (i + 1)
			fasteners.add_child(screw)
		zone.add_child(fasteners)
	parent.add_child(zone)
	return zone


## A loose part made in code: a GrabbablePart of `type` at `at`.
func _part(parent: Node3D, part_name: String, type: String, at: Vector3, script = GrabbablePart) -> GrabbablePart:
	var part := RigidBody3D.new()
	part.set_script(script)
	part.name = part_name
	part.position = at
	if script == Tool:
		part.tool_type = type
		part.return_delay_s = 0.0
		part.return_time_s = 0.0
	else:
		part.part_type = StringName(type)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.04, 0.04, 0.04)
	shape.shape = box
	part.add_child(shape)
	parent.add_child(part)
	return part


## A bench with a screwdriver, a RAM stick and a 4-screw tool step.
func _bench() -> Dictionary:
	var bench := Node3D.new()
	bench.name = "Bench"
	var screwdriver := _part(bench, "Screwdriver", "screwdriver", Vector3(-0.3, 0, 0), Tool)
	var paste := _part(bench, "ThermalPaste", "thermal_paste", Vector3(-0.2, 0, 0), Tool)
	var ram := _part(bench, "Ram", "ram", Vector3(0.3, 0, 0))
	var screws := _zone(bench, "Screws", Vector3(0, 0, 0), "", "screwdriver", 4)
	await _fresh(bench)
	return {"bench": bench, "screwdriver": screwdriver, "paste": paste, "ram": ram, "screws": screws}


# ---- Step 2: the tool system ----

func _test_tool_describes_itself() -> void:
	var b := await _bench()
	var screwdriver: GrabbablePart = b.screwdriver
	check("a tool's part type is its tool type", screwdriver.part_type == &"screwdriver", screwdriver.part_type)
	check("and it names itself", screwdriver.display_name == "screwdriver", screwdriver.display_name)
	check("every tool type has a name the player reads",
		["screwdriver", "wrist_strap", "thermal_paste", "multimeter", "cloth"].all(func(t) -> bool: return Tool.TYPES.has(t)),
		Tool.TYPES.keys())


func _test_tool_step_takes_its_tool() -> void:
	var b := await _bench()
	var screws: SnapZone = b.screws
	var used := []
	screws.snapped.connect(func(_z, part) -> void: used.append(part.name))
	await _carry_and_drop(b.screwdriver, screws.global_position)
	check("the screwdriver on a screwdriver step is one use of it", used == [&"Screwdriver"] and screws.installed_parts.size() == 1, used)
	check("the tool isn't installed: it's free and back home",
		not b.screwdriver.is_installed and b.screwdriver.global_position.is_equal_approx(b.screwdriver.home_transform.origin),
		b.screwdriver.global_position)
	var screw_1: Node3D = screws.get_node("Fasteners/Screw1")
	var screw_2: Node3D = screws.get_node("Fasteners/Screw2")
	check("one screw comes out per use", not screw_1.visible and screw_2.visible)


func _test_tool_step_counts_uses() -> void:
	var b := await _bench()
	var screws: SnapZone = b.screws
	for i in 3:
		await _carry_and_drop(b.screwdriver, screws.global_position)
	check("three of four screws out: the step isn't done", not screws.is_filled(), screws.installed_parts.size())
	await _carry_and_drop(b.screwdriver, screws.global_position)
	check("the fourth finishes it", screws.is_filled())
	check("every screw is gone", screws.get_node("Fasteners").get_children().all(func(n) -> bool: return not n.visible))
	var before := screws.installed_parts.size()
	await _carry_and_drop(b.screwdriver, screws.global_position)
	check("a done step takes no more uses", screws.installed_parts.size() == before, screws.installed_parts.size())
	screws.eject_all()
	check("undoing the step puts the screws back", screws.get_node("Fasteners").get_children().all(func(n) -> bool: return n.visible))


func _test_bare_hands_on_a_tool_step() -> void:
	var b := await _bench()
	var screws: SnapZone = b.screws
	var turned_away := []
	screws.rejected.connect(func(_z, part) -> void: turned_away.append(part.name))
	await _carry_and_drop(b.ram, screws.global_position)
	check("a part (bare hands) on a tool step is turned away", turned_away == [&"Ram"] and screws.installed_parts.is_empty(), turned_away)
	await _carry_and_drop(b.paste, screws.global_position)
	check("so is the wrong tool", turned_away == [&"Ram", &"ThermalPaste"] and screws.installed_parts.is_empty(), turned_away)
	check("both go back where they were", b.ram.global_position.is_equal_approx(b.ram.home_transform.origin)
		and b.paste.global_position.is_equal_approx(b.paste.home_transform.origin))
	check("the step's hint says which tool it needs", screws.hint == "Use the screwdriver for that.", screws.hint)


func _test_dropped_tool_floats_home() -> void:
	var b := await _bench()
	var screwdriver = b.screwdriver
	screwdriver.return_delay_s = 0.1
	screwdriver.return_time_s = 0.1
	await _carry_and_drop(screwdriver, Vector3(0, 0.5, 0.5))
	check("a dropped tool waits a moment before it goes back", not screwdriver.is_home(), screwdriver.global_position)
	await create_timer(0.35).timeout
	check("then it floats back to its place", screwdriver.is_home(), screwdriver.global_position)
	await _carry_and_drop(screwdriver, Vector3(0, 0.5, 0.5))
	screwdriver.grab()
	await create_timer(0.35).timeout
	check("picked up again on the way, it stays in the hand", not screwdriver.is_home() and screwdriver.is_held)
	screwdriver.drop()


## A registry with one mission, for the registry checks: `mutate` changes it.
func _registry_with(mutate: Callable) -> PackedStringArray:
	var m := {
		"id": "tool_test", "title": "Tool test", "scene": "res://scenes/workbench.tscn",
		"intro": ["a"], "success": ["b"], "scoring": {"full": 100, "per_mistake": 10},
		"parts": {"Ram": {"type": "ram", "name": "RAM stick", "sensitive": true}},
		"slots": {
			"Screws": {"tool": "screwdriver", "name": "screws", "hint": "Use the screwdriver for that.", "capacity": 4},
			"Slot": {"accepts": "ram", "name": "slot", "hint": "h", "requires": ["Screws"]},
			"Wrist": {"accepts": "wrist_strap", "name": "your wrist", "hint": "h"},
		},
		"needs_strap": true,
	}
	mutate.call(m)
	var registry = ModuleRegistry.new()
	registry.read({"modules": [{"id": "test", "title": "Test", "missions": [m]}]})
	return registry.errors


func _test_registry_tool_steps() -> void:
	check("a mission with tool steps and a strap loads cleanly", _registry_with(func(_m) -> void: pass).is_empty(),
		_registry_with(func(_m) -> void: pass))
	var unknown := _registry_with(func(m) -> void: m.slots.Screws.tool = "hammer")
	check("an unknown tool is caught", unknown.size() == 1 and "tool must be one of" in unknown[0], unknown)
	var other := _registry_with(func(m) -> void: m.slots.Screws.accepts = "ram")
	check("a tool step that accepts something else is caught", other.size() == 1 and "can only accept" in other[0], other)
	var flags := _registry_with(func(m) -> void: m.slots.Screws.pass_through = true)
	check("a tool step can't also be pass_through", flags.size() == 1 and "tool step" in flags[0], flags)
	var no_part := _registry_with(func(m) -> void: m.slots["Spare"] = {"accepts": "multimeter", "name": "s", "hint": "h", "optional": true})
	check("a slot can take a tool without the mission listing it as a part", no_part.is_empty(), no_part)


func _test_registry_needs_strap() -> void:
	var no_wrist := _registry_with(func(m) -> void: m.slots.erase("Wrist"))
	check("needs_strap without a wrist slot is caught", no_wrist.size() == 1 and "wrist_strap" in no_wrist[0], no_wrist)
	var none_sensitive := _registry_with(func(m) -> void: m.parts.Ram.erase("sensitive"))
	check("needs_strap with no sensitive part is caught", none_sensitive.size() == 1 and "sensitive" in none_sensitive[0], none_sensitive)
	var bad := _registry_with(func(m) -> void: m.needs_strap = "yes")
	check("needs_strap must be true or false", bad.size() == 1 and "true or false" in bad[0], bad)


# ---- Step 3: the tool rack ----

func _test_rack_has_one_of_each() -> void:
	var rack: Node3D = await _fresh(ToolRack.instantiate())
	var found := {}
	for node in rack.find_children("*", "RigidBody3D", true, false):
		if node.get("tool_type") != null:
			found[node.tool_type] = found.get(node.tool_type, 0) + 1
	check("the rack has one each of the screwdriver, wrist strap, thermal paste and multimeter",
		found == {"screwdriver": 1, "wrist_strap": 1, "thermal_paste": 1, "multimeter": 1}, found)
	var names := ["Screwdriver", "WristStrap", "ThermalPaste", "Multimeter"].filter(func(n) -> bool: return rack.has_node(n))
	check("each tool has a plain name, for Phase 6's models", names.size() == 4, names)
	check("each has a Mesh child for its look", names.all(func(n) -> bool: return rack.get_node(n + "/Mesh").get_child_count() > 0))
	check("the multimeter has a display", rack.get_node("Multimeter/Display") is Label3D)
	var on_tray := names.all(func(n) -> bool: return absf(rack.get_node(n).position.y - 0.012) < 0.001)
	check("every tool sits on the tray", on_tray)


func _test_rack_tools_go_home() -> void:
	var rack: Node3D = await _fresh(ToolRack.instantiate())
	var meter = rack.get_node("Multimeter")
	meter.return_delay_s = 0.0
	meter.return_time_s = 0.05
	await _carry_and_drop(meter, Vector3(0.3, 0.3, 0.3))
	await create_timer(0.2).timeout
	check("a tool dropped off the rack goes back to its place on it", meter.is_home(), meter.global_position)
	meter.show_reading("12.1 V")
	check("the multimeter shows a reading on its display", rack.get_node("Multimeter/Display").text == "12.1 V")


func _test_strap_is_worn() -> void:
	var bench := Node3D.new()
	bench.name = "Bench"
	var rack := ToolRack.instantiate()
	bench.add_child(rack)
	var wrist := _zone(bench, "Wrist", Vector3(0.4, 0, 0.3), "wrist_strap")
	await _fresh(bench)
	var strap = rack.get_node("WristStrap")
	strap.return_delay_s = 0.0
	strap.return_time_s = 0.0
	await _carry_and_drop(strap, wrist.global_position)
	check("the strap dropped on the wrist is worn: it stays there", strap.is_installed and wrist.is_filled()
		and strap.global_position.distance_to(wrist.global_position) < 0.01, strap.global_position)



## In the headset the strap goes on your real wrist: carried in the right
## hand and let go at the left wrist, it's worn there and moves with the arm.
func _test_strap_on_your_wrist_in_vr() -> void:
	var bench := Node3D.new()
	bench.name = "Bench"
	var rack := ToolRack.instantiate()
	bench.add_child(rack)
	var left := XRController3D.new()
	left.name = "LeftHand"
	left.position = Vector3(-0.2, 1.0, 0.3)
	var right := XRController3D.new()
	right.name = "RightHand"
	right.position = Vector3(0.2, 1.0, 0.3)
	bench.add_child(left)
	bench.add_child(right)
	var grabber := Node.new()
	grabber.set_script(VRGrabber)
	grabber.left_hand = left
	grabber.right_hand = right
	bench.add_child(grabber)
	var wrist := _zone(bench, "Wrist", Vector3(0.4, 0, 0.3), "wrist_strap")
	wrist.set_script(WristZone)
	wrist.accepts = &"wrist_strap"
	await _fresh(bench)
	wrist.follow_hands([left, right], grabber)
	var strap = rack.get_node("WristStrap")
	strap.return_delay_s = 0.0
	strap.return_time_s = 0.0
	strap.grab()
	grabber.held = strap
	grabber._holding_hand = right
	grabber._offset = Vector3.ZERO
	await _settle()
	check("holding the strap in the right hand, the place to wear it is the left wrist",
		wrist.wrist_hand() == left and wrist.global_position.distance_to(wrist.wrist_point(left)) < 0.1, wrist.global_position)
	# The right hand carries it over to the left wrist.
	right.global_position = wrist.wrist_point(left)
	await _settle()
	grabber.release()
	await _settle()
	check("let go at the left wrist, the strap is worn there", strap.is_installed and wrist.is_filled()
		and strap.global_position.distance_to(wrist.wrist_point(left)) < 0.01, strap.global_position)
	left.position += Vector3(0.1, 0.2, -0.1)
	await _settle()
	check("it moves with the arm", strap.global_position.distance_to(wrist.wrist_point(left)) < 0.01
		and wrist.worn_on == left, strap.global_position)
	check("the ring showing where it goes is gone once it's on", not wrist.get_node("Guide").visible)
	check("on the laptop the strap still goes on the desk pad", WristZone.new().hands.is_empty())

# ---- Step 4: Act 2, Swap in an SSD ----

## Every step of Swap in an SSD, in order, as [part, slot] drags.
const SWAP_SSD_RUN := [
	["ToolRack/WristStrap", "Wrist"],
	["ToolRack/Screwdriver", "Case/PanelScrews"], ["ToolRack/Screwdriver", "Case/PanelScrews"],
	["ToolRack/Screwdriver", "Case/PanelScrews"], ["ToolRack/Screwdriver", "Case/PanelScrews"],
	["SidePanel", "PanelSpot"],
	["ToolRack/Screwdriver", "Case/DriveScrew"],
	["OldSsd", "OldTray"],
	["NewSsd", "Case/DriveBay"],
	["ToolRack/Screwdriver", "Case/ScrewDown"],
	["SidePanel", "Case/CloseCase"],
]


func _test_swap_ssd_loads() -> void:
	var mission := await _mission(SwapSsd)
	check("Swap in an SSD loads with nothing out of place", mission.problems.is_empty(), "; ".join(mission.problems))
	check("its tools come from the rack without being listed", mission.parts.any(func(p) -> bool: return p.name == "Screwdriver"))
	var entry: Dictionary = manager.registry.mission("build_computer.swap_ssd")
	check("it's in the registry, with the strap rule", not entry.is_empty() and entry.needs_strap)
	check("it has eight steps", mission.goals.size() == 8, mission.goals.size())


func _test_swap_ssd_perfect_run() -> void:
	var mission := await _mission(SwapSsd)
	await _drag_all(mission, SWAP_SSD_RUN.slice(0, 3))
	check("two screws out: the checklist counts them", "side panel screws out (2 of 4)" in mission.panel.text(), mission.panel.text())
	check("and two of the four screws are gone from the panel",
		mission.get_node("Case/PanelScrews/Fasteners").get_children().filter(func(n) -> bool: return n.visible).size() == 2)
	await _drag_all(mission, SWAP_SSD_RUN.slice(3, 6))
	var side_panel: GrabbablePart = mission.get_node("SidePanel")
	check("with the panel off, the old SSD in its bay can be reached", not _hidden(mission, "OldSsd"))
	check("the side panel comes off onto its spot, still free to pick up",
		not side_panel.is_installed and side_panel.global_position.distance_to(mission.get_node("PanelSpot").global_position) < 0.01,
		side_panel.global_position)
	await _drag_all(mission, SWAP_SSD_RUN.slice(6, 9))
	var new_ssd: GrabbablePart = mission.get_node("NewSsd")
	check("the new SSD sits in the drive bay", new_ssd.is_installed and new_ssd.installed_zone == mission.get_node("Case/DriveBay"))
	check("the screwdriver is back on the rack, not in the case", mission.get_node("ToolRack/Screwdriver").is_home())
	await _drag_all(mission, SWAP_SSD_RUN.slice(9))
	check("the drive screw goes back in", mission.get_node("Case/ScrewDown/Fastens/Screw").visible)
	check("with the side panel back on, the mission is complete at full score",
		manager.state == manager.State.SUCCESS and manager.mistakes == 0 and manager.score == 100,
		"%s %s %s" % [manager.state, manager.mistakes, manager.score])
	check("the panel says what storage is for", "Swapped!" in mission.panel.text(), mission.panel.text())


func _test_swap_ssd_strap_first() -> void:
	var mission := await _mission(SwapSsd)
	var new_ssd: GrabbablePart = mission.get_node("NewSsd")
	await _drag(mission, "NewSsd", _over(mission, "Case/DriveBay"))
	check("touching the new SSD without the strap is one mistake", manager.mistakes == 1, manager.mistakes)
	check("and the panel says to put the strap on", "wrist strap first" in mission.panel.text(), mission.panel.text())
	check("the SSD stays where it was: hands off until the strap is on",
		not new_ssd.is_held and new_ssd.global_position.is_equal_approx(new_ssd.home_transform.origin)
			and mission.get_node("Room/MouseGrabber").held == null, new_ssd.global_position)
	await _drag(mission, "SidePanel", _over(mission, "PanelSpot"))
	check("the side panel isn't sensitive, so it needs no strap (it's only early: its screws are still in)",
		manager.mistakes == 2 and "Not yet" in mission.panel.text(), "%d %s" % [manager.mistakes, mission.panel.text()])
	await _drag(mission, "ToolRack/WristStrap", _over(mission, "Wrist"))
	await _drag(mission, "NewSsd", _over(mission, "OldTray"))
	check("with the strap on, a drive can be picked up (here it's only the wrong spot)",
		manager.mistakes == 3 and "doesn't go there" in mission.panel.text(), "%d %s" % [manager.mistakes, mission.panel.text()])


func _test_swap_ssd_order_and_bare_hands() -> void:
	var mission := await _mission(SwapSsd)
	check("the old SSD can't be reached while the side panel is on", _hidden(mission, "OldSsd"))
	await _drag(mission, "ToolRack/WristStrap", _over(mission, "Wrist"))
	await _drag(mission, "NewSsd", mission.get_node("Case/PanelScrews/Fasteners/Screw3").global_position)
	check("a part on the panel's screws (bare hands) is turned away with the tool hint",
		manager.mistakes == 1 and "Use the screwdriver on the four screws" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "ToolRack/ThermalPaste", _over(mission, "Case/PanelScrews"))
	check("so is the wrong tool", manager.mistakes == 2 and mission.get_node("Case/PanelScrews").installed_parts.is_empty(), manager.mistakes)
	await _drag(mission, "ToolRack/Screwdriver", _over(mission, "Case/DriveScrew"))
	check("the screwdriver over the drive counts a panel screw first: the panel is still on",
		mission.get_node("Case/PanelScrews").installed_parts.size() == 1 and mission.get_node("Case/DriveScrew").installed_parts.is_empty())
	await _drag(mission, "SidePanel", _over(mission, "PanelSpot"))
	check("the side panel won't come off before its screws are out", manager.mistakes == 3 and "Not yet" in mission.panel.text(),
		mission.panel.text())


# ---- Step 5: Act 2, Reseat the cooler ----

const COOLER_RUN := [
	["ToolRack/Screwdriver", "CoolerScrews"], ["ToolRack/Screwdriver", "CoolerScrews"],
	["Cooler", "CoolerSpot"],
	["Cloth", "WipePaste"],
	["ToolRack/ThermalPaste", "NewPaste"],
	["Cooler", "CoolerBack"],
	["ToolRack/Screwdriver", "CoolerFasten"], ["ToolRack/Screwdriver", "CoolerFasten"],
	["FanPlug", "FanHeader"],
]


func _cooler() -> Node3D:
	var mission := await _mission(CoolerPaste)
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	return mission


func _test_cooler_loads() -> void:
	var mission := await _cooler()
	check("Reseat the cooler loads with nothing out of place", mission.problems.is_empty(), "; ".join(mission.problems))
	var screen = mission.get_node("Monitor/MonitorScreen")
	check("the monitor starts at 95 °C", screen.is_on and "95 °C" in screen.text(), screen.text())
	check("it has seven steps", mission.goals.size() == 7, mission.goals.size())
	check("the old paste is on the CPU and the new dot isn't yet",
		mission.get_node("WipePaste/Fasteners/OldPaste").visible and not mission.get_node("NewPaste/Fastens/Dot").visible)


func _test_cooler_perfect_run() -> void:
	var mission := await _cooler()
	await _drag_all(mission, COOLER_RUN.slice(0, 3))
	var cooler: GrabbablePart = mission.get_node("Cooler")
	check("two screws out and the cooler comes off onto its spot",
		cooler.global_position.distance_to(mission.get_node("CoolerSpot").global_position) < 0.01, cooler.global_position)
	await _drag_all(mission, COOLER_RUN.slice(3, 5))
	check("the cloth wipes the old paste off, and the paste leaves a dot",
		not mission.get_node("WipePaste/Fasteners/OldPaste").visible and mission.get_node("NewPaste/Fastens/Dot").visible)
	check("the cloth went back to its place on the desk", mission.get_node("Cloth").is_home())
	await _drag_all(mission, COOLER_RUN.slice(5))
	check("the cooler is back on the CPU", cooler.is_installed and cooler.installed_zone == mission.get_node("CoolerBack"))
	await create_timer(0.1).timeout
	check("with the fan plugged in, the mission is complete at full score",
		manager.state == manager.State.SUCCESS and manager.mistakes == 0 and manager.score == 100,
		"%s %s %s" % [manager.state, manager.mistakes, manager.score])
	var screen = mission.get_node("Monitor/MonitorScreen")
	check("the monitor restarts and shows the CPU at 45 °C", "45 °C" in screen.text(), screen.text())
	check("the panel says what thermal paste does", "Thermal paste fills the tiny gaps" in mission.panel.text(), mission.panel.text())


func _test_cooler_order() -> void:
	var mission := await _cooler()
	await _drag(mission, "Cooler", _over(mission, "CoolerSpot"))
	check("the cooler won't come off with its screws in", manager.mistakes == 1 and "Not yet" in mission.panel.text(), mission.panel.text())
	await _drag_all(mission, COOLER_RUN.slice(0, 3))
	await _drag(mission, "ToolRack/ThermalPaste", _over(mission, "NewPaste"))
	check("new paste before the old is wiped off is a mistake", manager.mistakes == 2 and "Not yet" in mission.panel.text(),
		mission.panel.text())
	check("and no dot goes on", not mission.get_node("NewPaste/Fastens/Dot").visible)
	await _drag(mission, "FanPlug", _over(mission, "FanHeader"))
	check("the fan plug waits until the cooler is screwed back down", manager.mistakes == 3 and not mission.get_node("FanPlug").is_installed,
		manager.mistakes)


# ---- Polish: what the player sees while using the tools ----

## Lets go with the cursor on `seen`, a point in the picture, as a player aims:
## the part itself rides nearer to the camera than what the cursor is on.
func _drag_to_sight(mission: Node3D, part_path: String, seen: Vector3) -> void:
	var part: GrabbablePart = mission.get_node(part_path)
	if not await _hold_over(mission, part_path, seen):
		check("pressing on %s through the camera picks it up" % part_path, false)
		return
	mission.get_node("Room/MouseGrabber").release()
	await _settle()
	if part.get("tool_type") != null and not part.is_installed:
		await _settle(2)


## Picks a part up with the mouse and holds it with the cursor on `seen`.
func _hold_over(mission: Node3D, part_path: String, seen: Vector3) -> bool:
	var part: GrabbablePart = mission.get_node(part_path)
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	var middle: Vector3 = (part.get_node("CollisionShape3D") as Node3D).global_position
	if grabber.try_grab_at(camera.unproject_position(middle)) != part:
		return false
	grabber.carry_to(camera.unproject_position(seen))
	await _settle()
	return true


## The visible meshes under a node as one box, in world space.
func _seen_box(node: Node) -> AABB:
	var out := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


## The reading is on the multimeter's own LCD, and fits it (it floated on the
## desk behind the meter).
func _test_meter_reads_on_its_own_screen() -> void:
	var rack: Node3D = await _fresh(ToolRack.instantiate())
	var meter = rack.get_node("Multimeter")
	meter.show_reading("12.1 V")
	var display: Label3D = meter.get_node("Display")
	var glass: MeshInstance3D = meter.find_child("tool_multimeter_lcd", true, false)
	var lcd: AABB = glass.global_transform * glass.get_aabb()
	var at := display.global_position
	check("the reading is on the multimeter's LCD", at.x > lcd.position.x and at.x < lcd.end.x
		and at.z > lcd.position.z and at.z < lcd.end.z, "%s, LCD %s" % [at, lcd])
	check("just above its glass", at.y > lcd.end.y and at.y - lcd.end.y < 0.003, at.y - lcd.end.y)
	var words := display.font_size * display.pixel_size
	var wide: float = ThemeDB.fallback_font.get_string_size(display.text, HORIZONTAL_ALIGNMENT_LEFT, -1, display.font_size).x * display.pixel_size
	check("and the text fits the LCD", wide < lcd.size.x and words < lcd.size.z, [wide, words, lcd.size])
	check("the whole meter stays on the tray", _seen_box(meter).end.x < 0.2, _seen_box(meter))


## The pad's "Your wrist" label was drawn over the strap once it was on.
func _test_strap_can_be_seen_on_the_pad() -> void:
	var mission := await _mission(SwapSsd)
	check("the wrist pad says what it is", mission.get_node("Wrist/Label").visible)
	await _drag(mission, "ToolRack/WristStrap", _over(mission, "Wrist"))
	check("with the strap on, the pad's label is out of its way",
		mission.get_node("Wrist").is_filled() and not mission.get_node("Wrist/Label").visible)


## In the headset the wrist zone follows your free hand, so anything let go
## near that hand would be "on" it. It only has a say about the strap.
func _test_wrist_only_judges_the_strap() -> void:
	var mission := await _mission(SwapSsd)
	var left := Node3D.new()
	left.position = Vector3(-0.2, 1.3, 0.3)
	var right := Node3D.new()
	right.position = Vector3(0.2, 1.3, 0.3)
	mission.add_child(left)
	mission.add_child(right)
	var wrist = mission.get_node("Wrist")
	wrist.follow_hands([left, right], null)
	await _settle()
	manager.note_grab()
	await _carry_and_drop(mission.get_node("ToolRack/Screwdriver"), wrist.wrist_point(left) + Vector3(0.05, 0, 0))
	check("a tool let go by your free wrist isn't a mistake", manager.mistakes == 0, mission.panel.text())
	await _carry_and_drop(mission.get_node("ToolRack/WristStrap"), wrist.wrist_point(left))
	check("the strap still goes on there", wrist.is_filled())


## The PC being opened is the OCS case, lying on its left side, not a box of
## grey sheets. The drive is on the back of its motherboard tray, where real
## cases have it.
func _test_swap_ssd_is_the_ocs_case() -> void:
	var mission := await _mission(SwapSsd)
	check("the case is the OCS model", mission.get_node("Case/Shell").find_child("case_chassis", true, false) != null)
	var shell: AABB = _seen_box(mission.get_node("Case/Shell"))
	check("it lies on the desk", absf(shell.position.y - 0.9) < 0.003, shell)
	var panel_box: AABB = _seen_box(mission.get_node("SidePanel"))
	check("its own side panel is the part that comes off, and closes it",
		mission.get_node("SidePanel").find_child("case_panel_right", true, false).is_visible_in_tree()
		and panel_box.size.x > shell.size.x * 0.9 and panel_box.end.y >= shell.end.y - 0.002, [panel_box, shell])
	var drive: AABB = _seen_box(mission.get_node("OldSsd"))
	check("the old SSD fits under the closed panel", drive.end.y < panel_box.position.y, [drive.end.y, panel_box.position.y])
	for screw in mission.get_node("Case/PanelScrews/Fasteners").get_children():
		var at: Vector3 = screw.global_position
		if at.x < panel_box.position.x or at.x > panel_box.end.x or at.z < panel_box.position.z or at.z > panel_box.end.z \
				or absf(at.y - panel_box.end.y) > 0.006:
			check("%s is on the side panel" % screw.name, false, at)


## The screwdriver was carried under the side panel, out of sight, and
## pressing where it had been picked up the panel.
func _test_swap_ssd_tool_stays_in_sight() -> void:
	var mission := await _mission(SwapSsd)
	var screwdriver: GrabbablePart = mission.get_node("ToolRack/Screwdriver")
	var grabber = mission.get_node("Room/MouseGrabber")
	var top: float = _seen_box(mission.get_node("SidePanel")).end.y
	for spot in ["Screw1", "Screw2", "Screw3", "Screw4"]:
		await _hold_over(mission, "ToolRack/Screwdriver", mission.get_node("Case/PanelScrews/Fasteners/" + spot).global_position)
		check("held over %s, the screwdriver is above the side panel" % spot, screwdriver.global_position.y > top,
			"%.3f, panel %.3f" % [screwdriver.global_position.y, top])
		grabber.cancel()
		await _settle()
	# With the panel off, it's still above the drive it works on.
	await _drag_all(mission, SWAP_SSD_RUN.slice(0, 6))
	var screw: Vector3 = mission.get_node("Case/DriveScrew/Fasteners/Screw").global_position
	await _hold_over(mission, "ToolRack/Screwdriver", screw)
	check("held over the drive's screw, it's above the screw", screwdriver.global_position.y > screw.y,
		"%.3f, screw %.3f" % [screwdriver.global_position.y, screw.y])
	grabber.cancel()


## The whole mission with the cursor on what the player sees: the screws, the
## pads, the drive.
func _test_swap_ssd_on_what_you_see() -> void:
	var mission := await _mission(SwapSsd)
	await _drag_to_sight(mission, "ToolRack/WristStrap", mission.get_node("Wrist/Mesh").global_position)
	for spot in ["Screw1", "Screw2", "Screw3", "Screw4"]:
		await _drag_to_sight(mission, "ToolRack/Screwdriver", mission.get_node("Case/PanelScrews/Fasteners/" + spot).global_position)
	await _drag_to_sight(mission, "SidePanel", mission.get_node("PanelSpot/Mesh").global_position)
	await _drag_to_sight(mission, "ToolRack/Screwdriver", mission.get_node("Case/DriveScrew/Fasteners/Screw").global_position)
	await _drag_to_sight(mission, "OldSsd", mission.get_node("OldTray/Mesh").global_position)
	await _drag_to_sight(mission, "NewSsd", mission.get_node("Case/DriveBay/SnapPoint").global_position)
	await _drag_to_sight(mission, "ToolRack/Screwdriver", mission.get_node("Case/DriveScrew/Fasteners/Screw").global_position)
	await _drag_to_sight(mission, "SidePanel", mission.get_node("Case/CloseCase/SnapPoint").global_position)
	check("aiming at what you see finishes Swap in an SSD with no mistakes",
		manager.state == manager.State.SUCCESS and manager.mistakes == 0, "%s, %d mistakes: %s" % [manager.state, manager.mistakes, mission.panel.text()])


## The cooler showed two fan plugs, and the one you plug in wasn't joined to
## it. There's one now, on a wire that goes where the cooler goes.
func _test_cooler_has_one_fan_plug() -> void:
	var mission := await _cooler()
	var plugs := mission.find_children("cooler_starter_fan_plug", "MeshInstance3D", true, false).filter(func(n) -> bool: return n.is_visible_in_tree())
	check("there's one fan plug, the one you pick up", plugs.size() == 1 and mission.get_node("FanPlug").is_ancestor_of(plugs[0]), plugs)
	var wire = mission.get_node("FanWire")
	var cooler: Node3D = mission.get_node("Cooler")
	var ends: Array = wire.wire_ends()
	check("a wire joins it to the cooler", ends.size() == 2 and ends[0].distance_to(cooler.global_position) < 0.07
		and ends[1].distance_to(mission.get_node("FanPlug").global_position) < 0.03, ends)
	await _drag_all(mission, COOLER_RUN.slice(0, 3))
	check("the wire goes with the cooler", wire.wire_ends()[0].distance_to(cooler.global_position) < 0.07, wire.wire_ends())
	check("taking the PC apart, its screen is off: it has no power", not mission.get_node("Monitor/MonitorScreen").is_on)
