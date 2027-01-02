extends SceneTree
## Plays every mission the way a laptop player does: real mouse events, one
## physics step to a picture as on a real screen, and letting go while the mouse
## still moves. "I'm stuck" says what goes where. Run from the project folder:
##
##   godot --headless --script res://tests/run_drop_tests.gd
##   godot --headless --script res://tests/run_drop_tests.gd -- build_network
##
## Exit code 0 means every check passed. The other suites call the grabber
## themselves, between two physics steps, so they can't see a part that the
## physics moves after the drop.

const ModuleRegistry := preload("res://scripts/module_registry.gd")
const ScriptErrors := preload("res://tests/script_errors.gd")
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService", &"Sfx", &"OcsAccount", &"PlayerSession"]
const WINDOW := Vector2i(1280, 720)
## How far a part may end up from its place (meters).
const CLOSE := 0.001
const MOST_STEPS := 60
## The front of the desk, where no mission has anything.
const EMPTY := Vector3(0.0, 0.9, 0.36)
## How far from the middle of a slot each drop is (pixels): nobody is exact.
const OFF := 5.0
## The longest a mission takes to show what the last cable did (seconds).
const LONGEST_SHOW := 20.0

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node
var _played := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saves := root.get_node("SaveService")
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_drop_save.json"))
	saves.profile = saves.new_profile()
	root.size = WINDOW
	root.content_scale_size = WINDOW
	_one_step_to_a_picture(true)
	var account := root.get_node("OcsAccount")
	check("a test is never signed in as the player on this computer", account.uid == "" and account.account_path != account.ACCOUNT_PATH)
	manager = root.get_node("TrainingManager")
	manager.scene_opener = func(_path: String) -> void: pass
	manager.auto_advance = false
	var registry = ModuleRegistry.load_from()
	manager.use_registry(registry)
	var only := OS.get_cmdline_user_args()
	for module in registry.modules:
		for id in module.mission_ids:
			if not only.is_empty() and not module.id in only:
				continue
			_played += 1
			# In a troubleshooting round "I'm stuck" never says what goes where: that's the answer.
			if not registry.mission(id).has("troubleshoot"):
				await _play(id)
			await _miss(id)
	check("there was something to play", _played > 0, only)
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


func _mission(id: String) -> Node3D:
	for child in root.get_children():
		if not child.name in AUTOLOADS:
			child.queue_free()
	await process_frame
	var mission: Node3D = load(manager.registry.mission(id).scene).instantiate()
	for node in mission.find_children("*", "RigidBody3D", true, false):
		if node.get("tool_type") != null:
			node.return_delay_s = 0.0
			node.return_time_s = 0.0
	root.add_child(mission)
	await _settle(6)
	return mission


## On, every picture gets exactly one physics step, and time runs slowly. Off, as usual.
func _one_step_to_a_picture(on: bool) -> void:
	Engine.physics_ticks_per_second = 4000 if on else 60
	Engine.max_physics_steps_per_frame = 1 if on else 8


func _settle(steps := 4) -> void:
	for i in steps:
		await physics_frame


func _mouse(at: Vector2, kind: String) -> void:
	var event: InputEventMouse
	if kind == "move":
		event = InputEventMouseMotion.new()
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = kind == "down"
	event.button_mask = 0 if kind == "up" else MOUSE_BUTTON_MASK_LEFT
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)


## Presses on `part`, drags it to where `to` is seen and lets go one physics step
## after the last move. False when the press didn't take hold of it.
func _drag(mission: Node3D, part: Node3D, to: Vector3, off := Vector2.ZERO) -> bool:
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	var from := camera.unproject_position((part.get_node("CollisionShape3D") as Node3D).global_position)
	var over := camera.unproject_position(to) + off
	_mouse(from, "down")
	await _settle(2)
	var took: bool = mission.get_node("Room/MouseGrabber").held == part
	for i in 8:
		_mouse(from.lerp(over, (i + 1) / 8.0), "move")
		await physics_frame
	_mouse(over, "up")
	await _settle()
	return took


## How far an installed part is from where it belongs: its slot, or the case's own
## standoffs for a board that has some.
func _off_its_place(mission: Node3D, part: Node3D) -> float:
	var place: Node3D = mission.find_child("snap_" + part.variant, true, false) if part.variant != "" else null
	var zone = part.installed_zone
	var in_line: int = zone.installed_parts.find(part)
	return part.global_position.distance_to(place.global_position if place else zone._place_in_stack(in_line).origin)


## Packets on their way, links being tested: true once the next step is another.
func _something_happens(mission: Node3D) -> bool:
	var before := str(mission.stuck_step())
	var until := Time.get_ticks_msec() + LONGEST_SHOW * 1000.0
	_one_step_to_a_picture(false)
	while Time.get_ticks_msec() < until and manager.state != manager.State.SUCCESS and str(mission.stuck_step()) == before:
		await create_timer(0.1).timeout
	_one_step_to_a_picture(true)
	return manager.state == manager.State.SUCCESS or str(mission.stuck_step()) != before


## Does what "I'm stuck" says until the mission is done.
func _play(id: String) -> void:
	var mission := await _mission(id)
	var wrong := []
	var steps := 0
	while manager.state != manager.State.SUCCESS and steps < MOST_STEPS:
		steps += 1
		var targets: Array = mission.stuck_step().get("targets", [])
		var part = targets.filter(func(t) -> bool: return t is RigidBody3D).front() if not targets.is_empty() else null
		var zone = targets.filter(func(t) -> bool: return t is Area3D).front() if not targets.is_empty() else null
		if part == null and zone != null and zone.installed_part != null:
			# "Unplug this cable": off onto the empty front of the desk.
			if await _drag(mission, zone.installed_part, EMPTY):
				continue
		if part == null and await _something_happens(mission):
			continue
		if part == null or zone == null:
			wrong.append("step %d names no part and slot: %s" % [steps, mission.stuck_step()])
			break
		var mistakes: int = manager.mistakes
		var before := str(mission.stuck_step())
		if not await _drag(mission, part, zone.places_for(part)[0], Vector2(OFF, 0.0).rotated(steps * 2.4)):
			wrong.append("step %d: a press on the %s doesn't take it" % [steps, part.display_name])
			break
		var at: float = _off_its_place(mission, part) if part.is_installed else 0.0
		if part.is_installed and part.installed_zone != zone and not zone.get_parent() == part.installed_zone.get_parent():
			wrong.append("the %s went into the %s, not the %s" % [part.display_name, part.installed_zone.display_name, zone.display_name])
		if part.is_installed and at > CLOSE:
			wrong.append("the %s is %d mm out of the %s" % [part.display_name, at * 1000, part.installed_zone.display_name])
		if manager.mistakes > mistakes:
			wrong.append("the %s on the %s was a mistake: %s" % [part.display_name, zone.display_name, mission.panel.text().right(150)])
		if str(mission.stuck_step()) == before and manager.state != manager.State.SUCCESS:
			wrong.append("the %s didn't go into the %s" % [part.display_name, zone.display_name])
			break
	check("%s can be played to the end, every part in its place (%d drags)" % [id, steps],
		manager.state == manager.State.SUCCESS and wrong.is_empty(), wrong)


## Lets go of each loose part over the empty front edge of the desk: it goes home.
func _miss(id: String) -> void:
	var mission := await _mission(id)
	var away := []
	var loose := 0
	var dropped := 0
	for part in mission.parts:
		if part.is_installed or not part.can_grab() or not part.is_visible_in_tree():
			continue
		loose += 1
		var home: Vector3 = part.global_position
		if not await _drag(mission, part, EMPTY):
			continue
		dropped += 1
		if not part.is_installed and part.global_position.distance_to(home) > CLOSE:
			away.append("%s %d mm" % [part.display_name, part.global_position.distance_to(home) * 1000])
	check("%s: a part let go on nothing goes back to its place (%d of %d)" % [id, dropped, loose], away.is_empty() and (dropped > 0 or loose == 0), away)
