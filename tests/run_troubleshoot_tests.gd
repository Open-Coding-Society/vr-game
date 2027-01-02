extends SceneTree
## Checks for Troubleshooting mode: Fix the PC and Fix the network. Run from
## the project folder:
##
##   godot --headless --script res://tests/run_troubleshoot_tests.gd
##
## For every fault: applying it really breaks the setup (the power button or
## a ping fails), the symptom is the right one, and the fix, done with the
## mouse through the camera like a player, ends the round solved and saved.
## A seed always gives the same fault.

const PcScene := preload("res://scenes/troubleshoot/troubleshoot_pc.tscn")
const NetworkScene := preload("res://scenes/troubleshoot/troubleshoot_network.tscn")
const MenuScene := preload("res://scenes/menus/menu.tscn")
const TroubleshootRound := preload("res://scripts/troubleshoot/troubleshoot_round.gd")
const PcRound := preload("res://scripts/troubleshoot/troubleshoot_pc_mission.gd")
const NetworkRound := preload("res://scripts/troubleshoot/troubleshoot_network_mission.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const SnapZone := preload("res://scripts/snap_zone.gd")

## Nodes under the root that stay between tests.
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService", &"OcsAccount"]

## Each PC fault: what the symptom says, what the power button says, what the
## monitor shows then ("" for dark), and the drag that fixes it.
const PC_FAULTS := {
	"loose_ram": {"symptom": "The PC beeps when it starts, and there's no picture.", "test": "beeps three times",
		"screen": "No signal", "fix": ["Shelf/Mid/Ram", "Case/RamSlots"]},
	"dead_psu": {"symptom": "The PC won't turn on.", "test": "Nothing happens", "screen": "No signal",
		"fix": ["Shelf/High/Psu", "Case/PsuBay"]},
	"pc_power": {"symptom": "The PC won't turn on.", "test": "Nothing happens", "screen": "No signal",
		"fix": ["PcPower/EndB", "Wall/Socket"]},
	"monitor_power": {"symptom": "The PC turns on, but the monitor stays dark.", "test": "monitor stays completely dark",
		"screen": "", "fix": ["MonitorPower/EndB", "Wall/Socket"]},
	"hdmi": {"symptom": "The PC turns on, but the monitor says \"No signal\".", "test": "no picture reaches it",
		"screen": "No signal", "fix": ["HdmiCable/EndB", "Monitor/HdmiIn"]},
}

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node
var saves: Node
var _opened: Array = []
## A clock the tests move by hand (milliseconds).
var _now := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	saves = root.get_node("SaveService")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_troubleshoot_save.json"))
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_troubleshoot_save.json"))
	manager = root.get_node("TrainingManager")
	manager.scene_opener = func(path: String) -> void: _opened.append(path)
	for test in _tests():
		manager.use_registry(ModuleRegistry.load_from())
		manager.now_ms = func() -> int: return _now
		manager.auto_advance = false
		manager.return_scene = ""
		manager.play_mode = ""
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func _tests() -> Array:
	return [_test_registry, _test_seed_gives_the_same_fault, _test_every_fault_comes_up,
		_test_no_fault_twice_in_a_row, _test_clock_is_clear_of_the_panel,
		_test_pc_faults, _test_power_supply_on_the_multimeter, _test_multimeter_on_an_empty_bay, _test_wall_plugs_never_share_a_socket, _test_pc_wrong_part_is_a_mistake,
		_test_pc_second_fault_keeps_it_broken, _test_slow_fix_misses_the_bonus,
		_test_network_unplugged_link, _test_network_bad_cable, _test_network_seed_picks_the_cable,
		_test_stuck_hints, _test_result_is_saved, _test_menu_lists_troubleshooting]


func check(label: String, ok: bool, why = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or str(why) == "" else "   [%s]" % str(why)))
	if not ok:
		_failures.append(label)


# --- Helpers -------------------------------------------------------------------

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


## A round with `fault` (and `round_seed`), loaded fresh, with a monitor that
## doesn't wait between boot lines.
func _pc(fault: String, round_seed := 1) -> Node3D:
	_now = 0
	var mission: Node3D = PcScene.instantiate()
	mission.fault_id = fault
	mission.round_seed = round_seed
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	return await _fresh(mission)


func _network(fault: String, round_seed := 1) -> Node3D:
	_now = 0
	var mission: Node3D = NetworkScene.instantiate()
	mission.fault_id = fault
	mission.round_seed = round_seed
	return await _fresh(mission)


## Where a slot shows: that's where the player puts the cursor.
func _over(mission: Node3D, slot_path: String) -> Vector3:
	return mission.get_node(slot_path).snap_transform().origin


## The real input path, as the mouse does it: press on the part through the
## camera, carry it until the cursor is on `to`, let go.
func _drag(mission: Node3D, part_path: String, to: Vector3) -> void:
	var part: GrabbablePart = mission.get_node(part_path)
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	var middle: Vector3 = (part.get_node("CollisionShape3D") as Node3D).global_position
	if grabber.try_grab_at(camera.unproject_position(middle)) != part:
		check("pressing on %s through the camera picks it up" % part_path, false)
		return
	grabber.carry_to(camera.unproject_position(to))
	await _settle()
	grabber.release()
	await _settle()


func _press_power(mission: Node3D) -> void:
	await _drag(mission, "Finger", _over(mission, "Case/PowerButton"))


func _screen_text(mission: Node3D) -> String:
	var screen = mission.get_node("Monitor/MonitorScreen")
	return screen.text() if screen.visible else ""


# --- The registry and the seed -----------------------------------------------

func _test_registry() -> void:
	var r = ModuleRegistry.load_from()
	check("registry: data/modules.json loads cleanly with the troubleshooting rounds", r.errors.is_empty(), r.errors)
	var ids: Array = r.missions_in("troubleshoot").map(func(m) -> String: return m.full_id)
	check("registry: Troubleshooting has its two rounds, in their own list", ids == ["troubleshoot.pc", "troubleshoot.network"], ids)
	var in_free_play: Array = r.missions_in("computer") + r.missions_in("cloud")
	check("registry: they aren't in Free Play's Computer or Cloud lists",
		not in_free_play.any(func(m) -> bool: return m.category == "troubleshoot"))
	for pair in [["troubleshoot.pc", PcRound.FAULTS], ["troubleshoot.network", NetworkRound.FAULTS]]:
		var m: Dictionary = r.mission(pair[0])
		var problems := TroubleshootRound.check(m.get("troubleshoot"), pair[1])
		check("registry: %s has text for every fault it can apply" % pair[0], problems.is_empty(), problems)
		check("registry: %s scores 100 at best (the score plus the speed bonus)" % pair[0],
			m.scoring.full + int(m.troubleshoot.speed_bonus) == 100 and not m.practice)
	var bad := TroubleshootRound.check({"par_s": 90, "speed_bonus": 20, "hint": "x",
		"faults": {"loose_ram": {"name": "a", "symptom": ""}, "made_up": {}}}, PcRound.FAULTS)
	check("a fault with no symptom, a fault the round doesn't know and a missing one are each caught",
		Array(bad).any(func(p) -> bool: return "loose_ram.symptom" in p) and Array(bad).any(func(p) -> bool: return "made_up" in p)
			and Array(bad).any(func(p) -> bool: return 'no "hdmi"' in p), bad)


func _test_seed_gives_the_same_fault() -> void:
	var first := []
	var again := []
	for s in 20:
		first.append(TroubleshootRound.fault_for(s, PcRound.FAULTS))
		again.append(TroubleshootRound.fault_for(s, PcRound.FAULTS))
	check("the same seed always picks the same fault", first == again, first)
	var picked := []
	for s in [5, 5]:
		var mission := await _pc("", s)
		picked.append(mission.trouble.fault)
	check("a round loaded twice with one seed gets the same fault, the one the seed gives",
		picked[0] == picked[1] and picked[0] == TroubleshootRound.fault_for(5, PcRound.FAULTS), picked)


func _test_every_fault_comes_up() -> void:
	var seen := {}
	for s in 200:
		seen[TroubleshootRound.fault_for(s, PcRound.FAULTS)] = true
		seen[TroubleshootRound.fault_for(s, NetworkRound.FAULTS)] = true
	var all: Array = PcRound.FAULTS + NetworkRound.FAULTS
	check("over many seeds every fault in both pools comes up", all.all(func(f) -> bool: return seen.has(f)), seen.keys())


# --- Fix the PC ----------------------------------------------------------------

## Rounds that pick their own seed: the PC's five faults never repeat back to
## back; the network's two may, or the second would be known beforehand.
func _test_no_fault_twice_in_a_row() -> void:
	var repeats := 0
	var last := ""
	for i in 200:
		var now := TroubleshootRound.fault_for(TroubleshootRound._fresh_seed("test.pc", PcRound.FAULTS), PcRound.FAULTS)
		repeats += int(now == last)
		last = now
	check("the PC never has the same fault two rounds in a row (200 rounds)", repeats == 0, repeats)
	var same := 0
	for i in 200:
		var now := TroubleshootRound.fault_for(TroubleshootRound._fresh_seed("test.net", NetworkRound.FAULTS), NetworkRound.FAULTS)
		same += int(now == last)
		last = now
	check("the network's two faults can repeat, so the next one can't be guessed", same > 20 and same < 180, same)


## The clock can be read: beside the panel, clear of its top corner (where a
## mission puts a button), and in the desktop camera's view.
func _test_clock_is_clear_of_the_panel() -> void:
	# Headless Godot's window is a small square; look through the game's own.
	root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	for of in ["pc", "network"]:
		var mission: Node3D = await _pc("hdmi") if of == "pc" else await _network("bad_cable")
		var panel: Node3D = mission.get_node("InfoPanel")
		var clock: Label3D = panel.get_node("RoundClock")
		var box: AABB = clock.transform * clock.get_aabb()
		check("%s: the clock is beside the panel, below its corner" % mission.name,
			box.position.x >= panel.size.x / 2.0 and box.end.y < panel.size.y / 2.0 - 0.06, box)
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		check("%s: the desktop player can see the whole clock" % mission.name,
			range(8).all(func(i) -> bool: return camera.is_position_in_frustum(panel.global_transform * box.get_endpoint(i))))


func _test_pc_faults() -> void:
	for fault in PC_FAULTS:
		var want: Dictionary = PC_FAULTS[fault]
		var mission := await _pc(fault)
		check("%s: the round loads with no problems" % fault, mission.problems.is_empty(), mission.problems)
		check("%s: the PC is broken, by that fault only" % fault, mission.faults_now() == [fault] and not mission.is_fixed(),
			mission.faults_now())
		check("%s: the intro gives the symptom first, not the answer" % fault,
			mission.panel.lines.size() > 0 and mission.panel.lines[0] == "Symptom: " + want.symptom
				and not mission.panel.text().contains(mission.trouble.text("name")), mission.panel.lines)
		await _press_power(mission)
		check("%s: pressing power fails and says what the PC does, not as a mistake" % fault,
			want.test in mission.panel.text() and manager.mistakes == 0 and manager.state == manager.State.ACTIVE
				and not mission.get_node("Finger").is_installed, mission.panel.text())
		check("%s: the monitor shows %s" % [fault, '"%s"' % want.screen if want.screen != "" else "nothing"],
			(want.screen in _screen_text(mission)) if want.screen != "" else _screen_text(mission) == "", _screen_text(mission))
		check("%s: the hint says how to test, not where the fault is" % fault,
			mission.panel.hint == mission.trouble.hint() and not "memory" in mission.panel.hint)
		_now += 30000
		await _drag(mission, want.fix[0], _over(mission, want.fix[1]))
		check("%s: the fix (%s into %s) ends the round solved" % [fault, want.fix[0], want.fix[1]],
			manager.state == manager.State.SUCCESS and mission.is_fixed(), manager.state)
		check("%s: fixed in 0:30, inside par: 80 plus the 20-point speed bonus" % fault,
			manager.score == 100 and manager.duration_s == 30 and manager.mistakes == 0, [manager.score, manager.duration_s])
		await _settle()
		var screen = mission.get_node("Monitor/MonitorScreen")
		check("%s: the PC boots to its desktop" % fault, screen.is_on and screen.visible and not screen.is_booting, screen.text())
		check("%s: the result says what the fault was and the bonus" % fault,
			("The fault: " + mission.trouble.text("name")) in mission.panel.text() and "Fixed within 1:30: +20" in mission.panel.text(),
			mission.panel.text())


func _test_power_supply_on_the_multimeter() -> void:
	var readings := {}
	for fault in ["dead_psu", "pc_power", "hdmi"]:
		var mission := await _pc(fault)
		await _drag(mission, "Multimeter", _over(mission, "Case/PsuBay"))
		readings[fault] = mission.panel.text()
		check("%s: testing the power supply isn't a mistake" % fault, manager.mistakes == 0 and manager.state == manager.State.ACTIVE)
	check("a dead power supply reads 0 V and the meter says it's dead",
		"0.0 V" in readings.dead_psu and "it's dead" in readings.dead_psu, readings.dead_psu)
	check("an unplugged PC reads 0 V too, and points at the cable",
		"0.0 V" in readings.pc_power and "Follow its cable" in readings.pc_power, readings.pc_power)
	check("a working power supply reads 12 V", "12.1 V" in readings.hdmi, readings.hdmi)


## Another board sends every part home. The meter on the empty bay says so,
## not the working supply's 12 V.
func _test_multimeter_on_an_empty_bay() -> void:
	var mission := await _pc("hdmi")
	manager.note_grab()
	var bay: Node3D = mission.get_node("Case/PsuBay")
	bay.remove(bay.installed_part)
	await _drag(mission, "Multimeter", _over(mission, "Case/PsuBay"))
	check("the multimeter on an empty bay reads nothing, and says why", "no power supply" in mission.panel.text()
		and not "12" in mission.panel.text(), mission.panel.text())


## The strip has two sockets: a plug put back takes the empty one, whichever
## of the two came out.
func _test_wall_plugs_never_share_a_socket() -> void:
	for fault in ["pc_power", "monitor_power"]:
		var mission := await _pc(fault)
		await _drag(mission, PC_FAULTS[fault].fix[0], _over(mission, "Wall/Socket"))
		var plugs: Array = mission.get_node("Wall/Socket").installed_parts
		var apart: float = plugs[0].global_position.distance_to(plugs[1].global_position) if plugs.size() == 2 else 0.0
		check("%s: both plugs are in the strip, side by side" % fault, absf(apart - 0.06) < 0.002, apart)


func _test_pc_wrong_part_is_a_mistake() -> void:
	var mission := await _pc("loose_ram")
	await _drag(mission, "Shelf/Starter/Ram", _over(mission, "Case/RamSlots"))
	check("DDR4 memory on a DDR5 board is turned away as a mistake, and the PC stays broken",
		manager.mistakes == 1 and manager.state == manager.State.ACTIVE and mission.faults_now() == ["loose_ram"], manager.mistakes)
	await _drag(mission, "Shelf/High/Ram", _over(mission, "Case/RamSlots"))
	check("any memory that fits fixes it: 80 - 10 + 20 = 90", manager.state == manager.State.SUCCESS and manager.score == 90, manager.score)


func _test_pc_second_fault_keeps_it_broken() -> void:
	var mission := await _pc("hdmi")
	await _drag(mission, "MonitorPower/EndB", Vector3(0.3, 0.95, 0.0))
	check("pulling out the monitor's plug isn't a mistake, but it's a second fault",
		manager.mistakes == 0 and mission.faults_now() == ["monitor_power", "hdmi"], mission.faults_now())
	await _drag(mission, "HdmiCable/EndB", _over(mission, "Monitor/HdmiIn"))
	check("fixing the round's fault alone doesn't end it while the other is still wrong",
		manager.state == manager.State.ACTIVE and mission.faults_now() == ["monitor_power"])
	await _press_power(mission)
	check("and the power button now tells the new one", "monitor stays completely dark" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "MonitorPower/EndB", _over(mission, "Wall/Socket"))
	check("with both fixed the round is solved", manager.state == manager.State.SUCCESS)


func _test_slow_fix_misses_the_bonus() -> void:
	var mission := await _pc("pc_power")
	await _press_power(mission)
	_now += 120000
	mission._process(0.0)
	check("the clock over the panel counts up", mission.trouble.clock.text == "Time 2:00   (par 1:30)", mission.trouble.clock.text)
	await _drag(mission, "PcPower/EndB", _over(mission, "Wall/Socket"))
	check("fixed in 2:00, over par: no speed bonus", manager.state == manager.State.SUCCESS and manager.score == 80 and manager.duration_s == 120,
		[manager.score, manager.duration_s])
	check("the result says how to earn it", "Fix it within 1:30 for 20 more points." in mission.panel.text(), mission.panel.text())
	_now += 60000
	mission._process(0.0)
	check("the clock stops at the time it was fixed in", mission.trouble.clock.text.begins_with("Time 2:00"), mission.trouble.clock.text)


# --- Fix the network -----------------------------------------------------------

## Drops the ping card in PC A's Outbox and returns the panel's text.
func _ping(mission: Node3D) -> String:
	await _drag(mission, "Ping", _over(mission, "PcA/Outbox"))
	return mission.panel.text()


func _test_network_unplugged_link() -> void:
	for cable_seed in _seeds_for_each_cable("unplugged_link"):
		var mission := await _network("unplugged_link", cable_seed)
		var plug: GrabbablePart = mission.pulled_plug
		var cable: Node = mission.faulty_cable
		var label := "unplugged %s/%s" % [cable.name, plug.name]
		check("%s: the round loads with no problems" % label, mission.problems.is_empty(), mission.problems)
		check("%s: the plug is out, so PC A can't reach the server" % label,
			not plug.is_installed and mission.graph.path("pc_a", "server").is_empty())
		check("%s: the symptom comes first in the intro" % label,
			mission.panel.lines[0] == "Symptom: PC A can't reach the server.", mission.panel.lines)
		var reply := await _ping(mission)
		check("%s: a ping times out, isn't a mistake, and the card comes back to ping again" % label,
			"request timed out" in reply and manager.mistakes == 0 and not mission.get_node("Ping").is_installed, reply)
		var flow = mission.get_node("PacketFlow")
		flow.step(1.0)  # each packet waits a moment before it leaves
		flow.step(0.1)
		check("%s: its packets are stuck and PC A says the connection is lost" % label, flow.is_lost("pc_a"))
		var port := cable.get_node(cable.start_ports[0 if plug.name == "EndA" else 1]) as SnapZone
		_now += 20000
		await _plug(mission, plug, port)
		check("%s: plugging it back in ends the round solved, inside par" % label,
			manager.state == manager.State.SUCCESS and manager.score == 100 and not mission.graph.path("pc_a", "server").is_empty(),
			[manager.state, manager.score])


func _test_network_bad_cable() -> void:
	for cable_seed in _seeds_for_each_cable("bad_cable"):
		var mission := await _network("bad_cable", cable_seed)
		var cable: Node = mission.bad_cable
		var label := "bad %s" % cable.name
		check("%s: it's plugged in at both ends, but PC A can't reach the server" % label,
			cable.is_plugged() and mission.graph.path("pc_a", "server").is_empty())
		var lights := [cable.port_a, cable.port_b].map(func(z) -> bool: return z.get_parent().port_light(z).is_lit)
		check("%s: its port lights stay dark" % label, lights == [false, false], lights)
		check("%s: a ping times out" % label, "request timed out" in await _ping(mission))
		# Swap it for the spare: pull the bad cable's end out of the device
		# (PC A or the server, the one port it has), the spare goes there and
		# into a free switch port.
		var device_end: GrabbablePart = cable.get_node("EndA" if cable.name == "CableA" else "EndB")
		var device_port: SnapZone = device_end.installed_zone
		await _drag(mission, str(mission.get_path_to(device_end)), Vector3(0.0, 0.95, 0.32))
		check("%s: pulling it out is no mistake" % label, manager.mistakes == 0 and not device_end.is_installed)
		await _plug(mission, mission.get_node("SpareCable/EndA"), device_port)
		check("%s: half the spare isn't a fix yet" % label, manager.state == manager.State.ACTIVE)
		await _plug(mission, mission.get_node("SpareCable/EndB"), mission.get_node("Switch/Port5"))
		check("%s: the spare cable joins them and the round is solved" % label,
			manager.state == manager.State.SUCCESS and manager.score == 100 and "Broken network cable" in mission.panel.text(),
			mission.panel.text())


func _test_network_seed_picks_the_cable() -> void:
	var picks := []
	for i in 2:
		var mission := await _network("", 11)
		picks.append([mission.trouble.fault, mission.faulty_cable.name, mission.pulled_plug.name if mission.pulled_plug else ""])
	check("one seed gives the same network fault, in the same cable and plug", picks[0] == picks[1], picks)


## A seed whose round puts `fault` in each suspect cable, so both get tested.
func _seeds_for_each_cable(_fault: String) -> Array:
	var by_cable := {}
	for s in 40:
		var r := RandomNumberGenerator.new()
		r.seed = s
		TroubleshootRound.pick(r, NetworkRound.FAULTS)
		var cable: String = NetworkRound.SUSPECTS[r.randi_range(0, NetworkRound.SUSPECTS.size() - 1)]
		if not by_cable.has(cable):
			by_cable[cable] = s
	return by_cable.values()


func _plug(mission: Node3D, plug: GrabbablePart, port: Node3D) -> void:
	await _drag(mission, str(mission.get_path_to(plug)), _over(mission, str(mission.get_path_to(port))))


# --- "I'm stuck" ---------------------------------------------------------------

func _test_stuck_hints() -> void:
	for fault in PcRound.FAULTS + NetworkRound.FAULTS:
		var mission: Node3D = await _pc(fault) if fault in PcRound.FAULTS else await _network(fault)
		var said := [mission.ask_hint(), mission.ask_hint(), mission.ask_hint()]
		check("%s: I'm stuck says how to test, then what the symptom points at, then why" % fault,
			said[0] == "Next: " + mission.trouble.hint() and said[1] == "Where: " + mission.trouble.text("clue") and "What still works" in said[2], said)
		check("%s: and never names the fault or makes it glow" % fault, not said.any(func(t) -> bool: return mission.trouble.text("name") in t)
			and get_nodes_in_group(&"hint_pulses").is_empty() and mission.stuck_step().get("targets", []).is_empty(), said)
	var mission: Node3D = await _network("bad_cable")
	manager.note_grab()
	var other: Node = mission.get_node(NetworkRound.SUSPECTS.filter(func(path) -> bool: return mission.get_node(path) != mission.bad_cable)[0])
	var plug: GrabbablePart = other.get_node_or_null("EndA") if other.get_node_or_null("EndA") else other.get_node("EndB")
	plug.installed_zone.remove(plug)
	mission.ask_hint()
	var where: String = mission.ask_hint()
	check("bad_cable: with another cable pulled out too, the hint isn't that every cable is in", not "Every cable is plugged in" in where and mission.trouble.text("clue", "unplugged_link") in where, where)


# --- Saving and the menu -------------------------------------------------------

func _test_result_is_saved() -> void:
	saves.reset_free_play()
	manager.play_mode = "free_play"
	var mission := await _pc("hdmi")
	await _press_power(mission)
	_now += 42000
	await _drag(mission, "HdmiCable/EndB", _over(mission, "Monitor/HdmiIn"))
	var saved: Dictionary = saves.task_progress("troubleshoot.pc")
	check("a solved round is saved like any mission: its score and time",
		saved.get("best_score") == 100 and saved.get("best_time_s") == 42 and saved.get("completions") == 1, saved)


func _test_menu_lists_troubleshooting() -> void:
	var menu: Node3D = MenuScene.instantiate()
	await _fresh(menu)
	menu.show_page("modes")
	check("the mode picker has a Troubleshoot card", menu.find_button("TroubleshootCard") != null)
	menu.find_button("TroubleshootCard").pressed.emit()
	await process_frame
	check("it opens the Troubleshooting page, with the rail marked", menu.page == "troubleshoot"
		and menu.screen.ui_root.find_child("Nav_troubleshoot", true, false) != null)
	var tiles := ["Task_troubleshoot_pc", "Task_troubleshoot_network"].map(
		func(n) -> bool: return menu.screen.ui_root.find_child(n, true, false) != null)
	check("the page has a tile for each round", tiles == [true, true], tiles)
	var best := menu.screen.ui_root.find_child("BestTime", true, false) as Label
	check("a solved round shows its best time", best != null and best.text == "Best time 0:42", best.text if best else null)
	check("no picture on the page is a placeholder",
		menu.screen.ui_root.find_children("Placeholder_*", "", true, false).is_empty())
	_opened.clear()
	(menu.screen.ui_root.find_child("Task_troubleshoot_network", true, false) as BaseButton).pressed.emit()
	check("a tile starts its round and comes back to this page, scored like Free Play",
		_opened == ["res://scenes/troubleshoot/troubleshoot_network.tscn"] and manager.return_page == "troubleshoot"
			and manager.return_label == "Troubleshooting" and manager.play_mode == "free_play", [_opened, manager.return_page])
	_opened.clear()
	menu.show_page("troubleshoot")
	menu.find_button("SurpriseButton").pressed.emit()
	check("Surprise me starts one of the rounds", _opened.size() == 1 and _opened[0].begins_with("res://scenes/troubleshoot/"), _opened)
	manager.return_scene = ""
	manager.return_page = ""
