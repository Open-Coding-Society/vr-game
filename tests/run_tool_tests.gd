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
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService", &"PlayerSession", &"Sfx"]

const Vibration := preload("res://scripts/input/vibration.gd")
const PressButton := preload("res://scripts/input/press_button.gd")
const HintButton := preload("res://scripts/ui/hint_button.gd")
const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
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
		# `-- <words>` runs only the tests whose names have one of them.
		var only := Array(OS.get_cmdline_user_args())
		if not only.is_empty() and not only.any(func(w) -> bool: return w in test.get_method()):
			continue
		manager.use_registry(ModuleRegistry.load_from())
		manager.now_ms = Time.get_ticks_msec
		manager.auto_advance = false
		await test.call()
	_errors.add_to(_failures)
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
		_test_cooler_has_one_fan_plug] + _headset_tests()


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
## camera, carry it until the cursor is on `to`, let go.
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
	grabber.carry_to(camera.unproject_position(to))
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
	var mat: MeshInstance3D = rack.get_node("Tray")
	var top := mat.position.y + mat.mesh.get_aabb().end.y
	var on_mat := names.all(func(n) -> bool: return absf(rack.get_node(n).position.y - top) < 0.0015)
	check("every tool lies on the mat", on_mat)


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
	check("the PC is off, so its monitor is dark; the panel says it got to 95 °C", not screen.is_on and "95 °C" in mission.panel.text(), screen.text())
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


# ---- The headset path, with a stand-in headset (tests/headset_rig.gd) ----

const HeadsetRig := preload("res://tests/headset_rig.gd")
const Workbench := preload("res://scenes/workbench.tscn")
const PowerOn := preload("res://scenes/setup_pc/power_on.tscn")
const Unbox := preload("res://scenes/setup_pc/unbox.tscn")
const OpenWorld := preload("res://scenes/open_world/open_world.tscn")
const WorldPower := preload("res://scripts/open_world/world_power.gd")
const DeskAnchor := preload("res://scripts/desk_anchor.gd")

var rig: HeadsetRig


func _headset_tests() -> Array:
	return [_test_vr_only_the_button_that_grabbed_lets_go, _test_vr_hand_to_hand, _test_vr_letting_go_near_a_wrist_is_free,
		_test_vr_big_parts_by_their_edges, _test_vr_every_part_can_be_taken, _test_vr_not_through_a_closed_panel,
		_test_vr_parts_on_a_board_dont_block_it, _test_vr_trigger_grabs_or_leaves_not_both,
		_test_vr_hand_presses_the_power_button, _test_vr_a_hand_on_the_hint_plate_asks_for_a_hint,
		_test_vr_nothing_else_takes_a_press_on_the_hint_plate, _test_vr_player_is_told_the_controls,
		_test_vr_back_button_in_every_mission, _test_vr_hands_feel_it,
		_test_vr_physics_keeps_up_with_the_headset, _test_vr_player_is_put_at_the_desk,
		_test_vr_a_missed_challenge_feels_wrong, _test_vr_power_supply_comes_out_by_its_name,
		_test_vr_real_desk_stays_on_the_desk, _test_vr_open_world_trigger_does_one_thing, _test_vr_open_world_by_the_shell,
		_test_vr_a_moved_board_keeps_its_parts,
		_test_clock_stops_while_paused, _test_vr_headset_off_stops_the_clock, _test_open_world_saves_on_the_way_out,
		_test_headset_picture_settings]


## Puts the stand-in headset on, then loads the scene, as a Quest would.
func _in_headset(scene: PackedScene) -> Node3D:
	if rig == null:
		rig = HeadsetRig.new(self)
		rig.start()
	var made := await _mission(scene)
	current_scene = made
	if not made.get_node("Room").in_vr:
		check("%s opens in the headset" % made.name, false)
	return made


func _headset_off() -> void:
	# The scene goes first, while its headset is still there.
	await _fresh(Node3D.new())
	if rig:
		rig.stop()
	rig = null


## Presses (or lets go of) a controller's button and lets the game see it.
func _press(hand: XRControllerTracker, action := "grip_click") -> void:
	rig.press(hand, action)
	await _settle()


func _let_go(hand: XRControllerTracker, action := "grip_click") -> void:
	rig.let_go(hand, action)
	await _settle()


## Moves a controller to a point, held level and pointing forward.
func _reach(hand: XRControllerTracker, to: Vector3) -> void:
	rig.put(hand, rig.aimed(to))
	await _settle()


## A part's collision box: [its place, half its size].
func _box_of(part: Node3D) -> Array:
	var shape: CollisionShape3D = part.get_node("CollisionShape3D")
	return [shape.global_transform, (shape.shape as BoxShape3D).size * 0.5]


func _test_vr_only_the_button_that_grabbed_lets_go() -> void:
	var mission := await _in_headset(Workbench)
	var hands = mission.get_node("Room").grabber
	var ram: GrabbablePart = mission.get_node("RamStick")
	await _reach(rig.right, ram.global_position + Vector3(0, 0.03, 0))
	await _press(rig.right)
	check("squeezing the grip near the RAM picks it up", hands.held == ram)
	await _reach(rig.right, Vector3(0.2, 1.1, 0.1))
	await _press(rig.right, "trigger_click")
	await _let_go(rig.right, "trigger_click")
	check("tapping the trigger while the grip holds it doesn't drop it", hands.held == ram and ram.is_held)
	await _let_go(rig.right)
	check("letting go of the grip does", hands.held == null and not ram.is_held)
	await _reach(rig.right, ram.global_position)
	await _press(rig.right, "trigger_click")
	await _press(rig.right)
	await _let_go(rig.right)
	check("and the other way round: held by the trigger, the grip doesn't drop it", hands.held == ram)
	await _let_go(rig.right, "trigger_click")
	check("the trigger does", hands.held == null)
	await _headset_off()


func _test_vr_hand_to_hand() -> void:
	var mission := await _in_headset(Workbench)
	var hands = mission.get_node("Room").grabber
	var ram: GrabbablePart = mission.get_node("RamStick")
	var grabs := [0]
	hands.part_grabbed.connect(func(_part) -> void: grabs[0] += 1)
	await _reach(rig.right, ram.global_position)
	await _press(rig.right)
	await _reach(rig.right, Vector3(0.0, 1.1, 0.1))
	await _reach(rig.left, Vector3(-0.5, 1.1, 0.1))
	await _press(rig.left)
	check("a squeeze far from the part leaves it in the right hand", hands.hand_holding() == hands.right_hand)
	await _let_go(rig.left)
	await _reach(rig.left, Vector3(-0.02, 1.1, 0.1))
	await _press(rig.left)
	await _let_go(rig.right)
	check("the left hand takes it from the right", hands.held == ram and hands.hand_holding() == hands.left_hand)
	await _reach(rig.left, Vector3(-0.3, 1.2, 0.1))
	check("and carries it", ram.global_position.distance_to(Vector3(-0.3, 1.2, 0.1)) < 0.06, ram.global_position)
	check("it was one grab, with no mistake", grabs[0] == 1 and manager.mistakes == 0, [grabs[0], manager.mistakes])
	await _let_go(rig.left)
	check("letting go with the left hand drops it", hands.held == null)
	await _headset_off()


func _test_vr_letting_go_near_a_wrist_is_free() -> void:
	var mission := await _in_headset(SwapSsd)
	var screwdriver: GrabbablePart = mission.get_node("ToolRack/Screwdriver")
	var strap: GrabbablePart = mission.get_node("ToolRack/WristStrap")
	var wrist = mission.get_node("Wrist")
	await _reach(rig.right, Vector3(0.45, 1.2, 0.5))
	await _reach(rig.left, screwdriver.grab_position())
	await _press(rig.left)
	await _reach(rig.left, Vector3(-0.3, 1.25, 0.35))
	await _settle(3)
	await _let_go(rig.left)
	check("setting a tool down with the strap's hand isn't a mistake", manager.mistakes == 0, manager.mistakes)
	await _reach(rig.left, Vector3(-0.3, 1.25, 0.35))
	await _reach(rig.right, screwdriver.grab_position())
	await _press(rig.right)
	await _reach(rig.right, wrist.wrist_point(mission.get_node("Room/XROrigin3D/LeftHand")) + Vector3(0.03, 0, 0))
	await _settle(3)
	await _let_go(rig.right)
	check("nor is setting it down beside the other wrist", manager.mistakes == 0, manager.mistakes)
	await _reach(rig.right, strap.grab_position())
	await _press(rig.right)
	await _reach(rig.right, wrist.wrist_point(mission.get_node("Room/XROrigin3D/LeftHand")))
	await _settle(3)
	await _let_go(rig.right)
	check("the strap still goes on that wrist", mission.is_strap_on() and wrist.worn_on != null and manager.mistakes == 0)
	await _reach(rig.right, Vector3(0.45, 1.2, 0.5))
	await _reach(rig.left, screwdriver.grab_position())
	await _press(rig.left)
	await _reach(rig.left, Vector3(-0.3, 1.25, 0.35))
	await _settle(3)
	await _let_go(rig.left)
	check("with the strap on, that hand can put tools down too", manager.mistakes == 0, manager.mistakes)
	await _reach(rig.left, screwdriver.grab_position())
	await _press(rig.left)
	await _reach(rig.left, mission.get_node("Case/PanelScrews").snap_transform().origin)
	await _settle(3)
	await _let_go(rig.left)
	check("and use them: a screw comes out", mission.get_node("Case/PanelScrews").installed_parts.size() == 1 and manager.mistakes == 0)
	await _headset_off()


## The parts too big for "near its middle", and which part a hand on each
## side of them picks up.
func _test_vr_big_parts_by_their_edges() -> void:
	for spec in [[SwapSsd, ["SidePanel"]], [Unbox, ["Tower", "Monitor", "Keyboard"]],
			[load("res://scenes/network/server_rack.tscn"), ["Server1"]],
			[load("res://scenes/build_pc/build_your_own.tscn"), ["Boards/Starter", "Boards/Mid", "Boards/High"]]]:
		var mission := await _in_headset(spec[0])
		var hands = mission.get_node("Room").grabber
		for path in spec[1]:
			var part: GrabbablePart = mission.get_node(path)
			var at: Transform3D = _box_of(part)[0]
			var half: Vector3 = _box_of(part)[1]
			var wrong := []
			# Just outside each edge, and on top near the front (the boards on
			# the stand overlap: that's the part of each that shows).
			for side in [["left", Vector3(-half.x - 0.005, 0, 0)], ["right", Vector3(half.x + 0.005, 0, 0)],
					["front", Vector3(0, 0, half.z + 0.005)], ["top", Vector3(0, half.y + 0.005, half.z - 0.02)]]:
				await _reach(rig.right, at * side[1])
				await _press(rig.right)
				if hands.held != part:
					wrong.append("%s: %s" % [side[0], hands.held.name if hands.held else "nothing"])
				hands.cancel()
				await _let_go(rig.right)
			check("a hand on any edge of %s picks it up" % part.display_name, wrong.is_empty(), wrong)
	await _headset_off()


## Every part a mission starts with can be picked up by some side of it.
func _test_vr_every_part_can_be_taken() -> void:
	var stuck := []
	var count := 0
	var scenes := {}
	for id in manager.registry.missions:
		scenes[manager.registry.mission(id).scene] = true
	for path in scenes:
		var mission := await _in_headset(load(path))
		var hands = mission.get_node("Room").grabber
		for part in mission.find_children("*", "RigidBody3D", true, false):
			if not part is GrabbablePart or not part.can_grab():
				continue
			# The old SSD is shut in its case until the panel is off (checked in
			# _test_vr_not_through_a_closed_panel).
			if part.name == "OldSsd":
				continue
			count += 1
			var at: Transform3D = _box_of(part)[0]
			var half: Vector3 = _box_of(part)[1]
			var spots := [Vector3(0, half.y + 0.01, 0), Vector3(0, 0, half.z + 0.01), Vector3(-half.x - 0.01, 0, 0), Vector3(half.x + 0.01, 0, 0)]
			if not spots.any(func(s) -> bool: return hands.part_near(at * s) == part):
				stuck.append("%s %s" % [path.get_file(), mission.get_path_to(part)])
	check("every part in every mission can be taken by a hand touching it (%d)" % count, stuck.is_empty() and count > 200, stuck)
	await _headset_off()


func _test_vr_not_through_a_closed_panel() -> void:
	var mission := await _in_headset(SwapSsd)
	var hands = mission.get_node("Room").grabber
	var panel: GrabbablePart = mission.get_node("SidePanel")
	var old: GrabbablePart = mission.get_node("OldSsd")
	var got := {}
	var above := Vector3(old.global_position.x, _box_of(panel)[0].origin.y, old.global_position.z)
	for up in [0.0, 0.01, 0.03, 0.06]:
		got[hands.part_near(above + Vector3(0, up, 0))] = true
	check("a hand on the closed panel over the old SSD gets the panel", got.keys() == [panel], got.keys())
	# The panel screwed on: it can't be taken, and nor can what it covers.
	panel.is_installed = true
	var through := []
	for up in [0.0, 0.004, 0.01, 0.03, 0.06]:
		if hands.part_near(above + Vector3(0, up, 0)) == old:
			through.append(up)
	check("and never the SSD through it, even with the panel fixed on", through.is_empty(), through)
	panel.is_installed = false
	panel.global_position = Vector3(-0.33, 0.9, -0.12)
	await _settle()
	check("with the panel off, the hand gets the old SSD", hands.part_near(old.global_position + Vector3(0, 0.03, 0)) == old)
	await _headset_off()


## A board with a CPU in it is taken by touching either one.
func _test_vr_parts_on_a_board_dont_block_it() -> void:
	var world := await _in_headset(OpenWorld)
	world.clear_desk()
	await _settle()
	var hands = world.room.grabber
	var board: GrabbablePart = world.place("board_mid", Transform3D(Basis(), Vector3(0, 0.9, 0)))
	var cpu: GrabbablePart = world.place("cpu_mid", Transform3D(Basis(), Vector3(0.3, 0.9, 0.2)))
	await _settle()
	var socket = board.find_children("cpu_*", "Area3D", true, false)[0]
	world.try_install(cpu, socket)
	await _settle()
	# As under a cooler.
	socket.locked = true
	check("the CPU is in the board, held there", cpu.is_installed and not cpu.can_grab())
	var over: Vector3 = _box_of(cpu)[0].origin + Vector3(0, 0.03, 0)
	check("a hand over it lifts the board", hands.part_near(over) == board, hands.part_near(over))
	await _headset_off()


func _test_vr_trigger_grabs_or_leaves_not_both() -> void:
	var mission := await _in_headset(PowerOn)
	var hands = mission.get_node("Room").grabber
	var back = mission.get_node("Room/BackButton")
	var plug: GrabbablePart = mission.get_node("MonitorPower/EndB")
	var left := [0]
	back.pressed.connect(func() -> void: left[0] += 1)
	await _reach(rig.right, plug.grab_position() + Vector3(0.02, 0.03, 0.04))
	await _press(rig.right, "trigger_click")
	check("the trigger beside the wall plug picks the plug up", hands.held == plug, hands.held)
	check("and doesn't also leave the level", left[0] == 0 and manager.state == manager.State.ACTIVE, [left[0], manager.state])
	await _let_go(rig.right, "trigger_click")
	await _headset_off()


## Unbox the PC, where people start, says how to hold a part with a controller.
func _test_vr_player_is_told_the_controls() -> void:
	var mission := await _in_headset(Unbox)
	var said: String = mission.panel.text()
	check("in the headset it's the grip, and B or Y to leave", "grip" in said and "B or Y" in said and not "Esc" in said, said)
	await _headset_off()


## In the headset a hand presses the power button: by touching it once the PC is
## ready, or with the trigger, which says what's missing when it isn't.
## Spots all over the "I'm stuck" plate, and with the hand up to 4 cm in front.
func _on_the_plate(mission: Node3D, along: int, up: int, deep: int) -> Array:
	var out := []
	for x in along:
		for y in up:
			for z in deep:
				out.append(mission.hint_button.global_transform * Vector3((x / (along - 1.0) - 0.5) * HintButton.SIZE.x,
					(y / (up - 1.0) - 0.5) * HintButton.SIZE.y, 0.04 * z / (deep - 1.0)))
	return out


## The PC's power button is close to the "I'm stuck" plate in one mission, and
## where it's under the panel parts lie near it: a trigger pulled anywhere on the
## plate is a hint, not a press too early or a part picked up.
func _test_vr_a_hand_on_the_hint_plate_asks_for_a_hint() -> void:
	var saves := root.get_node("SaveService")
	for id in manager.registry.missions:
		if manager.registry.mission(id).get("stuck_button", "") == "under":
			var mission := await _in_headset(load(manager.registry.mission(id).scene))
			await _pull_the_trigger_on_the_plate(mission, id)
			await _headset_off()
	for how in ["standing", "seated", "on a real desk"]:
		if how == "on a real desk":
			saves.set_setting(DeskAnchor.SETTING, DeskAnchor.to_setting(Vector3(1.0, 0.74, -0.7), Vector3(1.0, 0.74, 0.7)))
		else:
			saves.set_setting("comfort", how)
		var mission := await _in_headset(PowerOn)
		if how == "on a real desk":
			mission.get_node("Room").apply_desk_anchor(true)
		await _settle()
		await _pull_the_trigger_on_the_plate(mission, how)
		saves.set_setting(DeskAnchor.SETTING, null)
		saves.set_setting("comfort", "standing")
		await _headset_off()


func _pull_the_trigger_on_the_plate(mission: Node3D, how: String) -> void:
	var spots := _on_the_plate(mission, 5, 3, 2)
	for at in spots:
		rig.put(rig.right, rig.aimed(at, -mission.hint_button.global_basis.z))
		await physics_frame
		rig.press(rig.right, "trigger_click")
		await physics_frame
		rig.let_go(rig.right, "trigger_click")
	check("%s: a trigger on the I'm stuck plate, wherever on it, is a hint and never a mistake" % how,
		manager.hints == spots.size() and manager.mistakes == 0, "%d of %d are hints, %d mistakes" % [manager.hints, spots.size(), manager.mistakes])


## The same clash in any mission: with another button, or with Back to menu, which
## would lose the run.
func _test_vr_nothing_else_takes_a_press_on_the_hint_plate() -> void:
	var clashes := []
	var count := 0
	for id in manager.registry.missions:
		var mission := await _mission(load(manager.registry.mission(id).scene))
		count += 1
		var back: Vector3 = mission.get_node("Room").back_button.global_position
		for at in _on_the_plate(mission, 9, 5, 3):
			for button in get_nodes_in_group(PressButton.GROUP):
				if at.distance_to(button.place()) <= PressButton.TRIGGER_REACH:
					clashes.append("%s: a power button" % id)
			if at.distance_to(back) <= HintButton.POKE_REACH:
				clashes.append("%s: Back to menu" % id)
	check("in all %d missions no other button is in reach of a hand on the I'm stuck plate" % count, clashes.is_empty() and count == 30,
		"%d spots, e.g. %s" % [clashes.size(), clashes.slice(0, 3)])


func _test_vr_hand_presses_the_power_button() -> void:
	var mission := await _in_headset(PowerOn)
	XRServer.primary_interface = rig.xr  # vibration goes out on it
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	var button := mission.get_node("Tower/PowerButton")
	var at: Vector3 = button.snap_transform().origin
	var away := at + Vector3(0, 0.3, 0.1)
	await _reach(rig.right, away)
	await _reach(rig.right, at)
	check("a hand that only brushes the button too early costs nothing", mission.manager.mistakes == 0, mission.panel.text())
	await _press(rig.right, "trigger_click")
	await _let_go(rig.right, "trigger_click")
	check("pulling the trigger on it says what comes first", mission.manager.mistakes == 1 and "First finish: power socket on the tower" in mission.panel.text(), mission.panel.text())
	await _reach(rig.right, away)
	for pair in [["TowerPower/EndA", "Tower/PowerIn"], ["MonitorPower/EndA", "Monitor/PowerIn"], ["TowerPower/EndB", "Wall/Socket"], ["MonitorPower/EndB", "Wall/Socket"]]:
		var part = mission.get_node(pair[0])
		part.grab()
		part.global_position = mission.get_node(pair[1]).snap_transform().origin
		await _settle()
		part.drop()
		await _settle()
	check("with every cable in, the PC waits for its button", mission.manager.state == mission.manager.State.ACTIVE, mission.panel.text())
	rig.xr.pulses.clear()
	await _reach(rig.right, at)
	check("the hand feels the press", rig.xr.pulses.any(func(p) -> bool: return p[0] == &"right_hand"), str(rig.xr.pulses))
	check("touching it starts the PC", mission.manager.state == mission.manager.State.SUCCESS and mission.manager.mistakes == 1, mission.panel.text())
	await _headset_off()


## The plate can still be pressed by touching it, in every mission.
func _test_vr_back_button_in_every_mission() -> void:
	var dead := []
	var scenes := {}
	for id in manager.registry.missions:
		scenes[manager.registry.mission(id).scene] = true
	for path in scenes:
		var mission := await _in_headset(load(path))
		var back = mission.get_node("Room/BackButton")
		var pressed := [0]
		back.pressed.connect(func() -> void: pressed[0] += 1)
		# On the face of the plate, at its middle or its far ends.
		for x in [0.0, -0.06, 0.06]:
			if pressed[0] == 0:
				await _reach(rig.right, back.global_transform * Vector3(x, 0.02, 0.02))
				await _press(rig.right, "trigger_click")
				await _let_go(rig.right, "trigger_click")
		if pressed[0] == 0:
			dead.append(path.get_file())
	check("touching Back to menu and pulling the trigger still leaves, in every mission", dead.is_empty(), dead)
	await _headset_off()


func _test_vr_hands_feel_it() -> void:
	var mission := await _in_headset(Workbench)
	XRServer.primary_interface = rig.xr
	var hands = mission.get_node("Room").grabber
	var ram: GrabbablePart = mission.get_node("RamStick")
	var strengths := func() -> Array: return rig.xr.pulses.map(func(p) -> float: return p[1])
	await _reach(rig.right, ram.global_position)
	await _press(rig.right)
	check("picking a part up gives one light buzz in that hand", rig.xr.pulses.size() == 1 and rig.xr.pulses[0][0] == &"right_hand", rig.xr.pulses)
	var light: float = rig.xr.pulses[0][1] if not rig.xr.pulses.is_empty() else 0.0
	rig.xr.pulses.clear()
	await _reach(rig.right, Vector3(0.45, 1.3, 0.3))
	await _let_go(rig.right)
	check("letting go over nothing is quiet", rig.xr.pulses.is_empty(), rig.xr.pulses)
	await _reach(rig.right, ram.global_position)
	await _press(rig.right)
	rig.xr.pulses.clear()
	var offset: Vector3 = ram.global_position - hands.hand_holding().global_position
	await _reach(rig.right, _over(mission, "Motherboard/RamSlot") - offset)
	check("coming over a slot gives one tick, fainter than the grab", rig.xr.pulses.size() == 1 and strengths.call()[0] < light, rig.xr.pulses)
	rig.xr.pulses.clear()
	await _reach(rig.right, _over(mission, "Motherboard/RamSlot") - offset + Vector3(0.002, 0, 0))
	check("and no more while it stays there", rig.xr.pulses.is_empty(), rig.xr.pulses)
	await _let_go(rig.right)
	check("a part going in gives one firmer buzz", ram.is_installed and rig.xr.pulses.size() == 1 and strengths.call()[0] > light, rig.xr.pulses)
	mission = await _in_headset(SwapSsd)
	hands = mission.get_node("Room").grabber
	var screwdriver: GrabbablePart = mission.get_node("ToolRack/Screwdriver")
	await _reach(rig.right, screwdriver.grab_position())
	await _press(rig.right)
	# A tick over the right slot only would give the answer away.
	var ticks := []
	for slot in ["Case/PanelScrews", "OldTray"]:
		await _reach(rig.right, Vector3(0.45, 1.3, 0.3))
		rig.xr.pulses.clear()
		await _reach(rig.right, _over(mission, slot))
		ticks.append(rig.xr.pulses.map(func(p) -> Array: return p.slice(1, 3)))
	check("the tick is the same over a slot that wants it and one that doesn't", ticks[0].size() >= 1 and ticks[0][0] == ticks[1][0], ticks)
	rig.xr.pulses.clear()
	await _let_go(rig.right)
	await create_timer(0.25).timeout
	check("a wrong drop gives two", manager.mistakes == 1 and rig.xr.pulses.size() == 2, [manager.mistakes, rig.xr.pulses])
	check("one after the other, not at once", rig.xr.pulses.size() == 2 and rig.xr.pulses[1][3] - rig.xr.pulses[0][3] >= Vibration.TWICE_S * 1000.0 - 1.0 and Vibration.TWICE_S >= 0.06, rig.xr.pulses)
	var saves := root.get_node("SaveService")
	await _reach(rig.right, mission.get_node("NewSsd").global_position)
	rig.xr.pulses.clear()
	await _press(rig.right)
	await create_timer(0.25).timeout
	check("so does touching a drive before the strap is on", hands.held == null and rig.xr.pulses.size() == 2, rig.xr.pulses)
	await _let_go(rig.right)
	rig.xr.pulses.clear()
	saves.set_setting("vibration", "off")
	await _press(rig.right)
	await create_timer(0.25).timeout
	check("with Vibration off there's nothing to feel", rig.xr.pulses.is_empty() and manager.mistakes == 3, [rig.xr.pulses, manager.mistakes])
	saves.set_setting("vibration", "on")
	await _headset_off()


## In the case the power supply is behind the shroud. Its name is on the shroud,
## and that's where a hand finds it.
func _test_vr_power_supply_comes_out_by_its_name() -> void:
	for tier in ["Starter", "Mid", "High"]:
		var mission := await _in_headset(load("res://scenes/build_pc/build_your_own.tscn"))
		manager.note_grab()
		var bay: SnapZone = mission.get_node("Case/PsuBay")
		var psu: GrabbablePart = mission.get_node("Shelf/%s/Psu" % tier)
		bay.judge(psu)
		await _settle()
		await _reach(rig.right, bay.get_node("Label").global_position)
		await _press(rig.right)
		var held = mission.get_node("Room").grabber.held
		check("%s: a hand on the name Power supply takes it out, and the mark is back" % psu.display_name, held == psu and not psu.is_installed
			and bay.get_node("Mesh").visible, held)
		await _reach(rig.right, Vector3(0.45, 1.3, 0.3))
		await _let_go(rig.right)
	await _headset_off()


## The power button takes the press, and then the build misses the challenge: a
## mistake, so the hand must feel one.
func _test_vr_a_missed_challenge_feels_wrong() -> void:
	var mission := await _in_headset(load("res://scenes/build_pc/challenge_gaming_800.tscn"))
	XRServer.primary_interface = rig.xr
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	manager.note_grab()
	for slot in ["Case/BoardTray", "Case/CpuSocket", "Case/RamSlots", "Case/StorageBay", "Case/GpuSlot", "Case/PsuBay"]:
		var zone: SnapZone = mission.get_node(slot)
		for p in mission.parts:
			if p.part_type == zone.accepts and p.spec.get("tier", "") == "starter" and not p.is_installed:
				p.dropped.emit(p)
				zone.judge(p)
				break
	await _settle()
	var hands = mission.get_node("Room").grabber
	var finger: GrabbablePart = mission.get_node("Finger")
	await _reach(rig.right, finger.grab_position())
	await _press(rig.right)
	var off: Vector3 = finger.global_position - (hands.hand_holding().global_position if hands.held else Vector3.ZERO)
	rig.xr.pulses.clear()
	await _reach(rig.right, mission.get_node("Case/PowerButton").snap_transform().origin - off)
	# The tick over the button isn't what this is about.
	rig.xr.pulses.clear()
	await _let_go(rig.right)
	await create_timer(Vibration.TWICE_S + 0.1).timeout  # the second buzz comes after the first
	var strengths: Array = rig.xr.pulses.map(func(p) -> float: return p[1])
	check("a build that misses its challenge buzzes twice, as a mistake does", manager.mistakes == 1 and strengths == [Vibration.MISTAKE[0], Vibration.MISTAKE[0]], [manager.mistakes, strengths])


func _test_vr_physics_keeps_up_with_the_headset() -> void:
	var mission := await _in_headset(Workbench)
	check("in the headset the game steps as often as it draws: 72 a second", Engine.physics_ticks_per_second == 72, Engine.physics_ticks_per_second)
	rig.xr.refresh_rate = 90.0
	rig.xr.refresh_rate_changed.emit(90.0)
	check("and follows the headset if it changes", Engine.physics_ticks_per_second == 90, Engine.physics_ticks_per_second)
	rig.xr.refresh_rate = 0.0
	rig.xr.session_begun.emit()
	check("a headset that doesn't say is taken as 72", Engine.physics_ticks_per_second == 72, Engine.physics_ticks_per_second)
	check("the headset picture is sharpest in the middle (foveation)", root.vrs_mode == Viewport.VRS_XR)
	mission.queue_free()
	await _headset_off()


## Someone off to the side of their play area, turned away: the game comes to
## them, once as a scene loads and again when they recentre.
func _test_vr_player_is_put_at_the_desk() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting("comfort", "standing")
	rig = HeadsetRig.new(self)
	rig.start()
	rig.put_head(Vector3(0.9, 1.6, 0.7), 90.0)
	var mission := await _in_headset(Workbench)
	var camera: Node3D = mission.get_node("Room/XROrigin3D/XRCamera3D")
	rig.put_head(Vector3(0.9, 1.6, 0.7), 90.0)
	var focus: Vector3 = mission.get_node("Room").focus
	check("the desk is straight ahead of the player", absf(rig.turn_to(focus)) < 5.0, rig.turn_to(focus))
	check("from the standing spot, at their own height", camera.global_position.distance_to(Vector3(0, 1.6, 0.55)) < 0.01, camera.global_position)
	rig.put_head(Vector3(0.6, 1.5, 0.7), 60.0)
	await _settle()
	var origin_before: Transform3D = rig.origin().transform
	await _settle(10)
	check("after that the player moves themselves: the game never moves them", rig.origin().transform == origin_before
		and camera.global_position.distance_to(Vector3(0, 1.6, 0.55)) > 0.2)
	rig.xr.pose_recentered.emit()
	check("until they recentre: at once, in one step", absf(rig.turn_to(focus)) < 5.0
		and Vector2(camera.global_position.x, camera.global_position.z).distance_to(Vector2(0, 0.55)) < 0.01, camera.global_position)
	check("the floor stays the floor", is_equal_approx(rig.origin().position.y, 0.0))
	# Looking down at the desk still says which way they face.
	rig.head.set_pose(&"default", Transform3D(Basis(Vector3.UP, 1.0) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.3, 1.5, 0.2)),
		Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	await _settle()
	rig.xr.pose_recentered.emit()
	check("even looking straight down", absf(angle_difference(rig.origin().rotation.y, -1.0)) < 0.05, rig.origin().rotation.y)
	await _headset_off()


## On a lined-up real desk the desk says where the player is, not the head.
func _test_vr_real_desk_stays_on_the_desk() -> void:
	var saves := root.get_node("SaveService")
	var l := Vector3(1.0, 0.74, -0.7)
	var r := Vector3(1.0, 0.74, 0.7)
	saves.set_setting(DeskAnchor.SETTING, DeskAnchor.to_setting(l, r))
	var mission := await _in_headset(Workbench)
	var room = mission.get_node("Room")
	room.apply_desk_anchor(true)
	rig.put_head(Vector3(0.7, 1.6, 0.2), -70.0)
	await _settle()
	rig.xr.pose_recentered.emit()
	await _settle()
	check("recentring leaves the game's desk on the real one", rig.origin().transform.is_equal_approx(DeskAnchor.origin_for(l, r)))
	check("and the saved corners as they were", saves.setting(DeskAnchor.SETTING) == DeskAnchor.to_setting(l, r))
	saves.set_setting(DeskAnchor.SETTING, null)
	await _headset_off()


func _test_vr_open_world_trigger_does_one_thing() -> void:
	var world := await _in_headset(OpenWorld)
	world.clear_desk()
	await _settle()
	var hands = world.room.grabber
	var part: GrabbablePart = world.place("cpu_mid", Transform3D(Basis(), Vector3(0, 0.9, 0.1)))
	await _reach(rig.left, Vector3(-0.7, 1.0, 0.6))
	var also := []
	var missed := []
	for x in [-0.45, -0.2, 0.0, 0.2, 0.45]:
		for z in [-0.15, 0.05, 0.25]:
			part.move_home(Transform3D(Basis(), Vector3(x, 0.9, z)))
			rig.put(rig.right, rig.aimed(Vector3(x, 0.94, z + 0.04), Vector3(-x * 0.5, 0, -1)))
			await _settle(2)
			await _press(rig.right, "trigger_click")
			# The front corner is over the tool rack: a tool there will do.
			if hands.held == null:
				missed.append([x, z])
			await _let_go(rig.right, "trigger_click")
	check("a trigger pull on a part picks it up", missed.is_empty(), missed)
	# With a tile of the spawn panel right behind the part.
	var tiles: Array = world.screen.ui_root.find_children("Spawn_*", "Button", true, false).slice(0, 4)
	for tile: Button in tiles:
		var on: Vector3 = world.screen.control_to_world(tile)
		var hand: Vector3 = on + world.screen.global_basis.z * 0.4
		rig.put(rig.right, rig.aimed(hand, on - hand))
		part.move_home(Transform3D(Basis(), hand))
		await _settle(2)
		var had: int = world.items().size()
		await _press(rig.right, "trigger_click")
		var took: bool = hands.held == part
		await _let_go(rig.right, "trigger_click")
		if world.items().size() != had or not took:
			also.append([tile.name, took, world.items().size() - had])
			if world.items().size() > had:
				world.undo()
			await _settle()
	check("and never presses the panel behind it too", tiles.size() == 4 and also.is_empty(), also)
	part.move_home(Transform3D(Basis(), Vector3(0, 0.9, 0.1)))
	await _settle()
	# Away from every part, the trigger is the panel's.
	var button: Button = world.screen.ui_root.find_children("Spawn_*", "Button", true, false)[0]
	var spot: Vector3 = world.screen.control_to_world(button)
	var from: Vector3 = spot + world.screen.global_basis.z * 0.5
	rig.put(rig.right, rig.aimed(from, spot - from))
	await _settle()
	var before: int = world.items().size()
	await _press(rig.right, "trigger_click")
	await _let_go(rig.right, "trigger_click")
	check("away from the parts it presses the panel", world.items().size() == before + 1 and hands.held == null, world.items().size() - before)
	# Holding by the grip, the same hand can still press a panel.
	await _reach(rig.right, part.global_position)
	await _press(rig.right)
	rig.put(rig.right, rig.aimed(from, spot - from))
	await _settle()
	var held = hands.held
	before = world.items().size()
	await _press(rig.right, "trigger_click")
	await _let_go(rig.right, "trigger_click")
	check("with a part in the grip, the trigger presses the panel and keeps the part", held != null and hands.held == held
		and world.items().size() == before + 1, [held, hands.held, world.items().size() - before])
	await _headset_off()


## Open World's items by the outside of their boxes: top, left, right, front.
## The case is hollow, so the parts in it can be reached: it's taken by its lid.
## A board carried by hand, a little every frame, takes what's in it along.
func _test_vr_a_moved_board_keeps_its_parts() -> void:
	var world := await _in_headset(OpenWorld)
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(-0.1, 0.9, 0.0)))
	var inside := []
	for row in [["cpu_mid", "cpu_1"], ["ram_mid", "ram_1"], ["gpu_mid", "gpu_1"]]:
		var part = world.place(row[0], Transform3D(Basis(), Vector3(0.3, 0.9, 0.2)))
		await _settle()
		for zone in WorldPower.ports(board):
			if String(zone.name) == row[1] and world.try_install(part, zone):
				inside.append(part)
	await _settle()
	var hands = world.get_node("Room").grabber
	var hold: Vector3 = board.grab_position()
	await _reach(rig.right, hold)
	await _press(rig.right)
	check("the hand holds the board, with parts in it", hands.held == board and inside.size() == 3, "%s, %d parts" % [hands.held, inside.size()])
	var worst := 0.0
	for i in 60:
		rig.put(rig.right, rig.aimed(hold + Vector3(0.006, 0.003, 0.002) * (i + 1)))
		await process_frame
		for part in inside:
			worst = maxf(worst, part.global_position.distance_to(part.installed_zone.snap_transform().origin))
	await _let_go(rig.right)
	for part in inside:
		worst = maxf(worst, part.global_position.distance_to(part.installed_zone.snap_transform().origin))
	check("a board carried by hand keeps its parts in their slots", worst < 0.001, "%.0f mm out" % (worst * 1000.0))
	await _headset_off()


func _test_vr_open_world_by_the_shell() -> void:
	var world := await _in_headset(OpenWorld)
	var hands = world.room.grabber
	var stuck := []
	for id in world.item_ids():
		world.clear_desk()
		await _settle(2)
		var part = world.place(id, Transform3D(Basis(), Vector3(0, 0.9, 0)))
		if not part is GrabbablePart:
			continue
		# Standing on the desk, as it does in the game: placed by its origin,
		# the wall jack is inside the table.
		world._put(part, Vector3(0, 0.9, 0))
		await _settle(2)
		var box: AABB
		for shape in part.find_children("*", "CollisionShape3D", false, false):
			var size: Vector3 = shape.shape.size
			var piece := AABB(shape.global_position - size * 0.5, size)
			box = piece if box.size == Vector3.ZERO else box.merge(piece)
		var c := box.get_center()
		if id == "case":
			c.y = box.end.y - 0.01
		for side in {"top": Vector3(c.x, box.end.y, c.z), "left": Vector3(box.position.x, c.y, c.z), "right": Vector3(box.end.x, c.y, c.z),
				"front": Vector3(c.x, c.y, box.end.z)}.values():
			if hands.part_near(side + (side - c).normalized() * 0.01) != part:
				stuck.append("%s %s" % [id, side - c])
	check("every Open World item can be taken by its top, sides or front", stuck.is_empty(), stuck)
	await _headset_off()


## A break isn't playing time: the clock stops while the app is paused.
func _test_clock_stops_while_paused() -> void:
	var now := [1000]
	manager.now_ms = func() -> int: return now[0]
	manager.begin("build_computer.install_ram")
	manager.note_grab()
	now[0] += 10000
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	now[0] += 600000
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	now[0] += 20000
	manager.complete()
	check("30 s of play around a ten minute pause counts 30 s", manager.duration_s == 30, manager.duration_s)
	manager.leave()
	manager.begin("build_computer.install_ram")
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	now[0] += 5000
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	manager.note_grab()
	now[0] += 7000
	manager.complete()
	check("a pause before the first grab takes nothing off", manager.duration_s == 7, manager.duration_s)
	manager.leave()


func _test_vr_headset_off_stops_the_clock() -> void:
	await _in_headset(Workbench)
	var now := [1000]
	manager.now_ms = func() -> int: return now[0]
	manager.note_grab()
	now[0] += 10000
	rig.xr.user_presence_changed.emit(false)
	rig.xr.session_visible.emit()
	now[0] += 300000
	rig.xr.session_focussed.emit()
	now[0] += 60000
	rig.xr.user_presence_changed.emit(true)
	now[0] += 5000
	manager.complete()
	check("with the headset off, the clock waits until it's back on", manager.duration_s == 15, manager.duration_s)
	await _headset_off()


## Open World keeps the desk however the game ends or stops.
func _test_open_world_saves_on_the_way_out() -> void:
	var saves := root.get_node("SaveService")
	for out in [["closing the window", func() -> void: root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)],
			["going to another window", func() -> void: root.get_node("PlayerSession").notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)],
			["pausing the app", func() -> void: root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)],
			["opening the Quest's menu", func() -> void: rig.xr.session_visible.emit()],
			["taking the headset off", func() -> void: rig.xr.user_presence_changed.emit(false)]]:
		saves.save_world_layout([])
		var world := await _in_headset(OpenWorld)
		world.spawn("cpu_mid")
		await _settle()
		out[1].call()
		if out[0] == "going to another window":
			await process_frame  # the mouse puts its part back first; the others save at once
		check("%s saves the Open World desk" % out[0], saves.load_world_layout().size() == 1, saves.load_world_layout().size())
		root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	saves.save_world_layout([])
	await _headset_off()


func _test_headset_picture_settings() -> void:
	check("edges are smoothed", int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")) >= Viewport.MSAA_2X)
	check("the headset draws its edges with less detail", int(ProjectSettings.get_setting("xr/openxr/foveation_level")) > 0
		and ProjectSettings.get_setting("xr/openxr/foveation_dynamic"))
	check("places are measured from the play area (Stage), which the saved desk corners need",
		int(ProjectSettings.get_setting("xr/openxr/reference_space")) == 1)
	var preset := ConfigFile.new()
	preset.load("res://export_presets.cfg")
	var left_out := str(preset.get_value("preset.0", "exclude_filter", ""))
	check("tests, tools and model thumbnails stay out of the Quest app",
		["tests/*", "tools/*", "*_thumbnail.png"].all(func(f) -> bool: return f in left_out), left_out)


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
