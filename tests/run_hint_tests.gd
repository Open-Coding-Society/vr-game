extends SceneTree
## Checks for the "I'm stuck" button (scripts/missions/stuck_hints.gd, the
## missions' stuck_step(), scripts/ui/hint_button.gd and hint_pulse.gd).
## Run from the project folder:
##
##   godot --headless --script res://tests/run_hint_tests.gd
##
## Exit code 0 means every check passed. Like the other suites, the mission
## tests load real scenes and move parts with the real mouse grabber.

const ModuleRegistry := preload("res://scripts/module_registry.gd")
const TrainingManagerScript := preload("res://scripts/training_manager.gd")
const StuckHints := preload("res://scripts/missions/stuck_hints.gd")
const HintPulse := preload("res://scripts/ui/hint_pulse.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const CloudSync := preload("res://scripts/save/cloud_sync.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

## Nodes under the root that stay between tests.
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService"]

## One mission of each kind: slots, a tool step, Build your own PC, every
## network goal and every Cloud goal.
const KINDS := {
	"slots": "build_computer.identify_components",
	"carry data": "build_computer.execute_task",
	"tool steps": "build_computer.cooler_paste",
	"build your own PC": "build_computer.build_your_own",
	"cables": "setup_pc.connect_peripherals",
	"network: connected": "build_network.connect_two",
	"network: reach": "build_network.router",
	"network: delivered": "build_network.send_packets",
	"network: cut then restore": "build_network.interrupt",
	"network: redundancy": "build_network.redundancy",
	"network: jobs": "build_network.distribute",
	"network: rack bays": "build_network.server_rack",
	"cloud: follow a packet": "cloud_internet.follow_a_packet",
	"cloud: DNS": "cloud_internet.addresses_dns",
	"cloud: reroute": "cloud_internet.routing",
	"cloud: second path": "cloud_parallel.rebuild_route",
}

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var manager: Node
var saves: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	saves = root.get_node_or_null("SaveService")
	if saves:
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_hint_save.json"))
		saves.profile = saves.new_profile()
	manager = root.get_node_or_null("TrainingManager")
	if manager == null:
		manager = TrainingManagerScript.new()
		manager.name = "TrainingManager"
		root.add_child(manager)
	manager.scene_opener = func(_path: String) -> void: pass
	var reporter := root.get_node_or_null("ScoreReporter")
	if reporter:
		# No server here: a report fails at once instead of waiting on the network.
		root.get_node("OcsAccount").api.transport = func(_m, _u, _h, _b) -> Dictionary: return {"code": 0, "headers": PackedStringArray(), "body": null}
		reporter.retry_wait_s = 0.0
	for test in _tests():
		manager.use_registry(ModuleRegistry.load_from())
		manager.now_ms = Time.get_ticks_msec
		manager.auto_advance = false
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func _tests() -> Array:
	return [_test_fill_leaves_no_gaps, _test_every_kind_has_a_first_hint, _test_every_mission_has_a_first_hint,
		_test_hints_escalate, _test_hint_follows_the_step, _test_network_hint_follows_the_cable,
		_test_tool_step_uses_its_own_words, _test_build_your_own_names_a_part_that_fits,
		_test_following_every_build_hint_scores_full, _test_hint_before_a_power_button_that_fails,
		_test_hint_on_a_build_that_misses_its_challenge, _test_hints_get_every_build_to_its_challenge,
		_test_hint_follows_a_swapped_board, _test_interrupt_hint_sees_the_other_cable, _test_packet_hint_sees_a_missing_link,
		_test_second_path_hint_names_the_step, _test_second_path_hint_finishes_a_cable_first, _test_a_plug_in_the_wrong_place_is_moved,
		_test_hint_sees_a_cable_with_both_ends_in_one_place, _test_dns_hint_joins_the_server_first, _test_reroute_hint_names_the_missions_router,
		_test_hint_moves_a_job_to_an_idle_machine, _test_a_plug_that_cant_help_from_there_is_moved, _test_no_link_between_two_servers, _test_a_right_plug_stays_while_its_port_is_taken,
		_test_a_cable_that_came_out_goes_back_first,
		_test_a_challenge_hint_keeps_up_with_the_price, _test_the_panel_stops_asking_for_a_link_thats_in,
		_test_hints_end_every_network_from_a_tangle, _test_registry_checks_stuck_links,
		_test_every_hint_on_the_way_reads_well, _test_the_controls_say_hints_are_free,
		_test_a_trigger_that_grabs_is_no_hint,
		_test_second_hint_glows, _test_slot_glow_sits_on_the_slot, _test_glow_without_motion, _test_button_beside_the_panel,
		_test_button_clear_of_back_to_menu, _test_button_in_view_and_clear_of_everything, _test_nothing_stands_before_the_button_or_behind_it, _test_button_by_mouse_and_key, _test_button_by_pointing, _test_no_hint_after_the_end,
		_test_hint_count_saves, _test_merge_keeps_hint_count, _test_registry_checks_stuck]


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


func _mission(id: String) -> Node3D:
	return await _fresh(load(manager.registry.mission(id).scene).instantiate())


## The real input path, as the mouse does it: press on the part through the
## camera, carry it above the table to over the slot, let go.
func _drag(mission: Node3D, part_path: String, slot_path: String) -> void:
	var part: GrabbablePart = mission.get_node(part_path)
	var to: Vector3 = (mission.get_node(slot_path).get_node("CollisionShape3D") as Node3D).global_position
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


## True when a hint reads as a sentence: something after its label, and no
## {blank} left unfilled.
static func _reads(text: String) -> bool:
	return text.length() > 12 and not "{" in text and not "}" in text and not "  " in text


func _test_fill_leaves_no_gaps() -> void:
	var full := StuckHints.fill("Put the {part} {side} in {slot}.", {"part": "RAM stick", "side": "on your left", "slot": "the RAM slot"})
	check("a template is filled with its words", full == "Put the RAM stick on your left in the RAM slot.", full)
	var gap := StuckHints.fill("Put the {part} {side} in {slot}{more}.", {"part": "CPU", "slot": "the CPU socket"})
	check("a blank with no word is left out, with its space", gap == "Put the CPU in the CPU socket.", gap)
	check("a place keeps its own possessive", StuckHints.the("PC A's Outbox") == "PC A's Outbox" and StuckHints.the("RAM slot") == "the RAM slot")
	var unknown := StuckHints.hint({"key": "no_such_step", "line": "PC A reaches the Internet"}, 1)
	check("an unknown step falls back to the checklist line", unknown == "Next: PC A reaches the Internet.", unknown)
	var bare := StuckHints.hint({}, 1)
	check("even an empty step gets a sentence", _reads(bare), bare)
	check("an empty step's why is the generic one", StuckHints.hint({}, 3) == "Why: " + StuckHints.data().why.generic)


func _test_every_kind_has_a_first_hint() -> void:
	for kind in KINDS:
		var mission := await _mission(KINDS[kind])
		var hints := [mission.ask_hint(), mission.ask_hint(), mission.ask_hint()]
		check("%s (%s): three hints for the first step" % [kind, KINDS[kind]],
			hints.all(func(h) -> bool: return _reads(h)) and hints[0].begins_with("Next: ")
			and hints[1].begins_with("Where: ") and hints[2].begins_with("Why: "), hints)


func _test_every_mission_has_a_first_hint() -> void:
	var empty := []
	for module in manager.registry.modules:
		for id in module.mission_ids:
			var mission := await _mission(id)
			var first: String = mission.ask_hint()
			var why: String = mission.ask_hint() + mission.ask_hint()
			if not _reads(first) or not "Why: " in why:
				empty.append("%s: %s / %s" % [id, first, why])
	check("every mission in the registry has hints for its first step", empty.is_empty(), empty)


func _test_hints_escalate() -> void:
	var mission := await _mission("build_computer.identify_components")
	var first: String = mission.ask_hint()
	check("first press: what to do, in plain words", first == "Next: Put the CPU in the CPU socket.", first)
	check("it shows in the panel's hint box, under the current step", mission.panel.hint == first and mission.panel.hint_showing()
		and mission.panel.hint_follows_step() == 0, mission.panel.hint)
	var second: String = mission.ask_hint()
	check("second press: where, naming the part and the slot", second.begins_with("Where: ") and "CPU socket" in second
		and "the CPU on your left" in second, second)
	var third: String = mission.ask_hint()
	check("third press: why, the CSP idea", third == "Why: " + StuckHints.data().why.cpu, third)
	check("each press is more specific than the last", first != second and second != third)
	check("a fourth press keeps the why", mission.ask_hint() == third)
	check("asking for hints isn't a mistake", manager.mistakes == 0 and manager.score == 100)
	check("every press is counted", manager.hints == 4, manager.hints)


func _test_hint_follows_the_step() -> void:
	var mission := await _mission("build_computer.identify_components")
	mission.ask_hint()
	mission.ask_hint()
	await _drag(mission, "Cpu", "Motherboard/CpuSocket")
	check("the CPU is in", mission.get_node("Motherboard/CpuSocket").is_filled())
	check("the glow goes with the step", root.get_tree().get_nodes_in_group(HintPulse.GROUP).is_empty())
	check("once the step is done, its hint goes and the next step's own hint shows",
		mission.panel.hint == mission.get_node("Motherboard/RamSlot").hint and mission.stuck.level == 0, mission.panel.hint)
	var next: String = mission.ask_hint()
	check("the next press starts again at 1, for the new step", next == "Next: Put the RAM stick in the RAM slot.", next)
	check("and the hint box is under the new current step", mission.panel.hint_follows_step() == 1, mission.panel.hint_follows_step())


func _test_network_hint_follows_the_cable() -> void:
	var mission := await _mission("build_network.connect_two")
	var where: String = mission.stuck_step().key
	check("connect two: with no cable in, the hint is to plug a cable into a PC", where == "plug_port", where)
	await _drag(mission, "Cable/EndA", "PcA/Eth0")
	mission.ask_hint()
	var other: String = mission.ask_hint()
	check("connect two: with one end in, it's the other end, into PC B",
		other == "Where: One end is in the PC A LAN port. Plug the other end into the PC B LAN port.", other)


func _test_tool_step_uses_its_own_words() -> void:
	var mission := await _mission("build_computer.swap_ssd")
	var first: String = mission.ask_hint()
	check("swap SSD: a step named like a step uses the registry's stuck text", first == "Next: Put on the anti-static wrist strap.", first)
	var where: String = mission.ask_hint()
	check("swap SSD: and names the tool", "anti-static wrist strap" in where, where)


func _test_build_your_own_names_a_part_that_fits() -> void:
	var mission := await _mission("build_computer.build_your_own")
	# Carried the way a grabber does (the stand hides most of the board from the camera).
	var board: GrabbablePart = mission.get_node("Boards/Starter")
	board.grab()
	board.global_position = (mission.get_node("Case/BoardTray/CollisionShape3D") as Node3D).global_position
	await _settle()
	board.drop()
	await _settle()
	if not mission.get_node("Case/BoardTray").is_filled():
		check("build your own: the starter board goes on the tray", false)
		return
	var step: Dictionary = mission.stuck_step()
	var part: Node = step.targets[0]
	check("build your own: the CPU it points to fits the board", step.key == "fits"
		and mission.get_node("Case/CpuSocket").compat_problem(part) == "", [step.key, part.name])
	mission.ask_hint()
	var where: String = mission.ask_hint()
	check("build your own: and it says why some don't, with the compatibility rule's own words",
		"socket" in where and "doesn't match the motherboard" in where, where)


## Drops a part on a slot the way a grabber does (the camera can't see every
## slot in the case).
func _put(part: GrabbablePart, zone: Node3D) -> void:
	part.grab()
	part.global_position = (zone.get_node("CollisionShape3D") as Node3D).global_position
	await _settle()
	part.drop()
	await _settle()


func _pull(part: GrabbablePart) -> void:
	part.installed_zone.remove(part)
	part.return_home()
	await _settle()


## Doing just what each hint says, from an empty case: every build ends with
## no mistake and its bonus (the challenge met, or a balanced build).
func _test_following_every_build_hint_scores_full() -> void:
	for id in ["build_computer.build_your_own", "build_challenges.gaming_800", "build_challenges.editing_1500", "build_challenges.cheapest"]:
		var mission := await _mission(id)
		manager.note_grab()
		var slowest := 0
		for i in 12:
			if manager.state != manager.State.ACTIVE:
				break
			var from := Time.get_ticks_usec()
			var step: Dictionary = mission.stuck_step()
			slowest = maxi(slowest, Time.get_ticks_usec() - from)
			if step.targets.size() < 2:
				break
			await _put(step.targets[0], step.targets[1])
		check("%s: following the hints builds it with no mistake and the bonus" % id,
			manager.state == manager.State.SUCCESS and manager.mistakes == 0 and manager.score == 100,
			[manager.state, manager.mistakes, manager.score, mission.panel.text()])
		print("      slowest hint: %.1f ms" % (slowest / 1000.0))


## Every part in, but the supply can't run the card: the hint is the swap, not
## the power button (which would cost points).
func _test_hint_before_a_power_button_that_fails() -> void:
	var mission := await _mission("build_computer.build_your_own")
	manager.note_grab()
	for pair in [["Boards/Mid", "BoardTray"], ["Shelf/Mid/Cpu", "CpuSocket"], ["Shelf/Mid/Ram", "RamSlots"],
			["Shelf/Mid/Storage", "StorageBay"], ["Shelf/High/Gpu", "GpuSlot"], ["Shelf/Mid/Psu", "PsuBay"]]:
		await _put(mission.get_node(pair[0]), mission.get_node("Case/" + pair[1]))
	var first: String = mission.ask_hint()
	var where: String = mission.ask_hint()
	check("a build that won't start: the hint says why, not to press the button", "Don't press the power button yet" in first
		and mission.get_node("Case/PowerButton").is_unlocked(), first)
	var step: Dictionary = mission.stuck_step()
	check("and names a part to swap", step.key == "power_swap" and "takes the place of the" in where and step.targets[0].display_name in where, where)
	await _put(step.targets[0], step.targets[1])
	step = mission.stuck_step()
	check("after the swap it's the power button", step.targets.size() == 2 and step.targets[1] == mission.get_node("Case/PowerButton"), step.key)
	await _put(step.targets[0], step.targets[1])
	check("and the PC starts with no mistake", manager.state == manager.State.SUCCESS and manager.mistakes == 0, manager.mistakes)


const CHALLENGES := ["build_challenges.gaming_800", "build_challenges.editing_1500", "build_challenges.cheapest"]


## Every part that a build hint's words allow, for a player who picks any of them:
## the hint names a part, or says what the new one should be better at.
func _parts_it_means(mission: Node3D, step: Dictionary) -> Array:
	if not str(step.key).begins_with("swap_"):
		return [step.targets[0]]
	var old: GrabbablePart = step.targets[0]
	var zone: Node3D = old.installed_zone
	return mission.parts.filter(func(p) -> bool:
		if p.part_type != old.part_type or p == old or zone.compat_problem(p) != "":
			return false
		if step.values.has("socket") and p.spec.socket != step.values.socket:
			return false
		match step.key:
			"swap_faster":
				var score := "cpu_score" if p.part_type == &"cpu" else "gpu_score"
				return p.spec[score] > old.spec[score] and p.spec.price <= step.values.most
			"swap_board":
				return p.spec.socket != old.spec.socket
		return p.spec.price < old.spec.price)


## All parts in and it starts, but it's too dear or too slow: pressing the power
## button would cost points, so the hint says what misses and what kind of swap
## helps, and following it ends the challenge with nothing lost.
func _test_hint_on_a_build_that_misses_its_challenge() -> void:
	var high := {"Boards/High": "BoardTray", "Shelf/High/Cpu": "CpuSocket", "Shelf/High/Ram": "RamSlots",
		"Shelf/High/Storage": "StorageBay", "Shelf/High/Gpu": "GpuSlot", "Shelf/High/Psu": "PsuBay"}
	var starter := {}
	for path in high:
		starter[path.replace("High", "Starter")] = high[path]
	for row in [[CHALLENGES[0], high, "over budget"], [CHALLENGES[0], starter, "56 fps"], [CHALLENGES[0], {"Boards/High": "BoardTray"}, ""],
			[CHALLENGES[1], high, "over budget"], [CHALLENGES[1], starter, "Video export"], [CHALLENGES[2], high, "over budget"]]:
		var mission := await _mission(row[0])
		var name := "%s with %s" % [row[0].get_slice(".", 1), row[1].keys().map(func(p) -> String: return p.replace("Shelf/", ""))]
		manager.note_grab()
		for path in row[1]:
			await _put(mission.get_node(path), mission.get_node("Case/" + row[1][path]))
		if row[2] != "":
			var says := []
			var cut_off := []
			for i in 3:
				says.append(mission.ask_hint())
				await _settle()
				if mission.panel.overflows() or mission.panel.cut > 0:
					cut_off.append(i + 1)
			check("%s: the first hint says what misses, not to press the button" % name, "Don't press the power button yet" in says[0]
				and row[2] in says[0], says[0])
			check("%s: the second what kind of swap helps, without naming the part" % name, says[1].begins_with("Where: Swap the ")
				and not mission.parts.any(func(p) -> bool: return not p.is_installed and p.display_name in says[1]), says[1])
			check("%s: and they read well and fit the panel" % name, says.all(_reads) and cut_off.is_empty(), [cut_off, says])
		var steps := 0
		while manager.state == manager.State.ACTIVE and manager.mistakes == 0 and steps < 25:
			steps += 1
			var step: Dictionary = mission.stuck_step()
			var parts := _parts_it_means(mission, step)
			if parts.is_empty():
				break
			var zone: Node3D = step.targets[0].installed_zone if str(step.key).begins_with("swap_") else step.targets[1]
			await _put(parts[0], zone)
		check("%s: following the hints meets the challenge with no points lost" % name,
			manager.state == manager.State.SUCCESS and manager.mistakes == 0 and manager.score == 100,
			[steps, manager.state, manager.mistakes, manager.score, mission.stuck_step().get("key")])


## From every set of parts that can be in the case, whichever of the parts it
## allows the player picks, a hint never sends them to a power button that would
## turn them away, and never round in a circle.
func _test_hints_get_every_build_to_its_challenge() -> void:
	for id in CHALLENGES:
		var mission := await _mission(id)
		manager.note_grab()
		var seen := {}
		var wrong := []
		var from := Time.get_ticks_msec()
		var slots: Array = mission.goals.filter(func(z) -> bool: return z.compat != &"power")
		var starts := [{}]
		for zone in slots:
			var more := []
			for start in starts:
				for part in mission.parts.filter(func(p) -> bool: return p.part_type == zone.accepts):
					var with: Dictionary = start.merged({zone: part})
					_set_in(mission, start)
					if zone.is_unlocked() and zone.compat_problem(part) == "":
						more.append(with)
			starts += more
		for start in starts:
			_walk_from(mission, start, seen, [], wrong)
		check("%s: from any of %d sets of parts, the hints reach a build that meets it" % [id, starts.size()],
			starts.size() > 1000 and wrong.is_empty(), "%d wrong, e.g. %s" % [wrong.size(), wrong.slice(0, 3)])
		print("      %d builds, %d ms" % [seen.size(), Time.get_ticks_msec() - from])
		_set_in(mission, {})


## Puts just these parts in their slots (slot -> part), without carrying them.
func _set_in(mission: Node3D, build: Dictionary) -> void:
	for part in mission.parts:
		part.is_installed = false
		part.installed_zone = null
	for zone in mission.goals:
		zone.installed_parts.assign([build[zone]] if build.has(zone) else [])
		zone.installed_part = build.get(zone)
		if build.has(zone):
			build[zone].is_installed = true
			build[zone].installed_zone = zone


func _walk_from(mission: Node3D, build: Dictionary, seen: Dictionary, way: Array, wrong: Array) -> void:
	var said := str(build.values().map(func(p) -> String: return p.spec.name))
	var key := str(mission.goals.map(func(z) -> int: return build[z].get_instance_id() if build.has(z) else 0))
	if key in way:
		wrong.append("round in a circle: " + said)
	if seen.has(key):
		return
	seen[key] = true
	_set_in(mission, build)
	var step: Dictionary = mission.stuck_step()
	if step.targets.size() == 2 and step.targets[1].compat == &"power":
		if not mission._meets_goal(mission.build_specs()) or step.targets[1].compat_problem(step.targets[0]) != "":
			wrong.append("sent to the power button: " + said)
		return
	var parts := _parts_it_means(mission, step)
	if parts.is_empty():
		wrong.append("%s means no part: %s" % [step.key, said])
	var zone: Node3D = step.targets[0].installed_zone if str(step.key).begins_with("swap_") else step.targets[1]
	if parts.any(func(p) -> bool: return zone.compat_problem(p) != ""):
		wrong.append("%s means a part that doesn't fit: %s" % [step.key, said])
	for part in parts:
		var next := {}
		for other in build:
			# Another board sends the parts on it home.
			if zone.accepts != &"motherboard" or not other.prerequisites.has(zone):
				next[other] = build[other]
		next[zone] = part
		_walk_from(mission, next, seen, way + [key], wrong)


## Another board in the tray: a hint for the old board's CPU goes away.
func _test_hint_follows_a_swapped_board() -> void:
	var mission := await _mission("build_computer.build_your_own")
	manager.note_grab()
	await _put(mission.get_node("Boards/Mid"), mission.get_node("Case/BoardTray"))
	mission.ask_hint()
	var old: String = mission.ask_hint()
	await _put(mission.get_node("Boards/Starter"), mission.get_node("Case/BoardTray"))
	check("swapping the board takes the old CPU hint off the panel", mission.stuck.level == 0 and not mission.panel.hint == old, mission.panel.hint)
	mission.ask_hint()
	var now: String = mission.ask_hint()
	check("and the next Where names a CPU that fits the new one", now.begins_with("Where: ") and now != old
		and mission.get_node("Case/CpuSocket").compat_problem(mission.stuck_step().targets[0]) == "", now)


## Interrupt, with PC A's own cable pulled by mistake too: once the marked one
## is back, the hint is PC A's cable, not to wait for packets.
func _test_interrupt_hint_sees_the_other_cable() -> void:
	var mission := await _mission("build_network.interrupt")
	manager.note_grab()
	var other: GrabbablePart = mission.get_node("CableA/EndA")
	var home: Node3D = other.installed_zone
	await _pull(other)
	var marked: GrabbablePart = mission.get_node("MarkedCable/EndA")
	var port: Node3D = marked.installed_zone
	await _pull(marked)
	await _put(marked, port)
	var hint: String = mission.ask_hint()
	check("interrupt: PC A's own cable is out, so the hint is to finish it", mission.restored and "PC A" in hint + mission.ask_hint()
		and not "Watch the packets" in hint, hint)
	await _put(other, home)
	check("and once it's in, the hint is to watch the packets", mission.stuck_step().key == "wait_flow" or manager.state == manager.State.SUCCESS,
		mission.stuck_step().key)


func _test_packet_hint_sees_a_missing_link() -> void:
	var mission := await _mission("cloud_internet.follow_a_packet")
	manager.note_grab()
	check("follow a packet: with every link in, the hint is to send it", mission.stuck_step().key == "follow", mission.stuck_step().key)
	var broken := false
	for cable in mission.cables:
		var end: GrabbablePart = cable.get_node("EndA")
		if not end.is_installed or not end.installed_zone.removable:
			continue
		await _pull(end)
		if mission.graph.path("laptop", "server").is_empty():
			broken = true
			break
	var key: String = mission.stuck_step().key
	check("with a link out, the hint is the link, not the packet", broken and key in ["plug_other_end", "plug_free", "plug_port", "check_cable"], [broken, key])


## Puts a plug in a port, pulling it out of the one it's in first, all at once.
func _plug(end: GrabbablePart, port: Node3D) -> void:
	if end.is_installed:
		end.installed_zone.remove(end)
	port.judge(end)


## A network mission whose packets and cut test take no time.
func _network(id: String) -> Node3D:
	var mission := await _mission(id)
	mission.cut_step_s = 0.0
	if mission.flow:
		mission.flow.set_process(false)
	manager.note_grab()
	return mission


func _say_all(mission: Node3D) -> Array:
	return [mission.ask_hint(), mission.ask_hint(), mission.ask_hint()]


## Every port a hint makes glow has room, and every plug it names is loose.
func _is_free(target: Node) -> bool:
	if target.has_method("is_filled"):
		return not target.is_filled() and not target.working
	return target is GrabbablePart and not target.is_installed


## The second path goes from Switch 1 to Switch 2 (Router A to Router C, then to
## the server): the Where says so and only what has room glows.
func _test_second_path_hint_names_the_step() -> void:
	for row in [["build_network.redundancy", [["Switch 1", "Switch 2"]]],
			["cloud_parallel.rebuild_route", [["Router A", "Router C"], ["Router C", "Server"]]]]:
		var mission := await _network(row[0])
		for pair in row[1]:
			var says := _say_all(mission)
			var step: Dictionary = mission.stuck_step()
			check("%s: Where names %s and %s" % [row[0], pair[0], pair[1]], says[1].containsn(pair[0]) and says[1].containsn(pair[1]), says)
			check("%s: and says which link is the weak one" % row[0], "breaks, it cuts off" in says[1], says[1])
			var ends: Array = step.targets.filter(func(t) -> bool: return not t.has_method("is_filled") and t is GrabbablePart)
			var ports: Array = step.targets.filter(func(t) -> bool: return t.has_method("is_filled"))
			check("%s: a loose plug and two ports with room glow" % row[0], ends.size() == 1 and ports.size() == 2
				and step.targets.size() == 3 and step.targets.all(_is_free), step.targets)
			if ports.size() != 2 or ends.is_empty():
				break
			_plug(ends[0], ports[0])
			step = mission.stuck_step()
			check("%s: with one end in, the hint is that cable's other end" % row[0], step.key == "plug_other_end"
				and step.targets == [mission._loose_end(ends[0].get_parent()), ports[1]], [step.key, step.targets, ports[1]])
			_plug(step.targets[0], step.targets[1])
		check("%s: doing just that ends the mission with no mistake" % row[0], manager.state == manager.State.SUCCESS and manager.mistakes == 0, manager.state)


func _test_second_path_hint_finishes_a_cable_first() -> void:
	var mission := await _network("build_network.redundancy")
	_plug(mission.get_node("Spare/EndB"), mission.get_node("Sw2/Port5"))
	var step: Dictionary = mission.stuck_step()
	var says := _say_all(mission)
	check("redundancy: with one end in Switch 2, the hint is to finish that cable, in Switch 1", step.key == "plug_other_end"
		and "Switch 2" in says[0] and "Switch 1" in says[1], says)
	check("and the loose end glows, with a port that has room", step.targets[0] == mission.get_node("Spare/EndA")
		and _is_free(step.targets.back()) and step.targets.back().get_parent() == mission.get_node("Sw1"), step.targets)


## A spare link in a router the second path doesn't go through can't help from
## there: the hint moves it.
func _test_a_plug_in_the_wrong_place_is_moved() -> void:
	var mission := await _network("cloud_parallel.rebuild_route")
	_plug(mission.get_node("SpareA/EndA"), mission.get_node("RouterB/Port3"))
	_plug(mission.get_node("SpareA/EndB"), mission.get_node("RouterA/Port3"))
	_plug(mission.get_node("SpareB/EndA"), mission.get_node("RouterC/Port1"))
	_plug(mission.get_node("SpareB/EndB"), mission.get_node("Server/Port1"))
	var says := _say_all(mission)
	var step: Dictionary = mission.stuck_step()
	check("rebuild a route: a spare link from Router A to Router B has one end moved to Router C",
		says[1].contains("Router B port 3") and says[1].contains("Router C") and step.targets[0] == mission.get_node("SpareA/EndA"), says)
	if step.targets.size() == 2:
		_plug(step.targets[0], step.targets[1])
	check("and then it's done", manager.state == manager.State.SUCCESS and manager.mistakes == 0, manager.state)


func _test_hint_sees_a_cable_with_both_ends_in_one_place() -> void:
	for row in [["build_network.switch", [["CableA/EndA", "Switch/Port1"], ["CableA/EndB", "Switch/Port2"], ["CableB/EndA", "PcB/Eth0"],
			["CableB/EndB", "Switch/Port3"], ["CableC/EndA", "PcC/Eth0"], ["CableC/EndB", "Switch/Port4"]], "switch", "PC A LAN port"],
			["build_network.router", [["Uplink/EndA", "Router/Lan1"], ["Uplink/EndB", "Router/Lan2"]], "router", "Switch port"]]:
		var mission := await _network(row[0])
		for pair in row[1]:
			_plug(mission.get_node(pair[0]), mission.get_node(pair[1]))
		var says := _say_all(mission)
		var step: Dictionary = mission.stuck_step()
		check("%s: a cable with both ends in the %s: the hint says so" % [row[0], row[2]], "Both ends" in says[0] and row[2] in says[0], says[0])
		check("%s: and where to move one end" % row[0], row[3] in says[1] and step.targets.size() == 2 and _is_free(step.targets[1])
			and step.targets[0].get_parent().name in ["CableA", "Uplink"], says[1])


## The DNS server is cut off, so its tray would turn the packet away: its link first.
func _test_dns_hint_joins_the_server_first() -> void:
	var mission := await _network("cloud_internet.addresses_dns")
	var end: GrabbablePart = mission.get_node("Link2/EndB")
	var port: Node3D = end.installed_zone
	port.remove(end)
	var says := _say_all(mission)
	var step: Dictionary = mission.stuck_step()
	check("DNS: with the server's link out, the hint is the link, not the tray", not "tray" in says[1]
		and step.targets == [end, port], says)
	if step.targets[0] == end:
		_plug(end, step.targets[1])
	check("DNS: and once it's in, the tray", mission.stuck_step().key == "lookup", mission.stuck_step().key)
	# The address of the server the packet is for is what the player looks up.
	for outs in [["Link1/EndA"], ["Link5/EndA"], ["Link5/EndB"], ["Link5/EndA", "Link5/EndB"], ["Link5/EndB", "Link2/EndA"], ["Link5/EndA", "Link1/EndB"],
			["Link1/EndA", "Link1/EndB", "Link5/EndA"], ["Link1/EndA", "Link1/EndB", "Link5/EndB"], ["Link2/EndA", "Link2/EndB", "Link5/EndA"],
			["Link2/EndA", "Link2/EndB", "Link5/EndB"], ["Link1/EndA", "Link2/EndB", "Link5/EndA", "Link5/EndB"]]:
		mission = await _network("cloud_internet.addresses_dns")
		for path in outs:
			mission.get_node(path).installed_zone.remove(mission.get_node(path))
		var given := []
		var steps := []
		while mission.looked_up.is_empty() and steps.size() < 9:
			given += _say_all(mission).filter(func(text) -> bool: return "10.0.0.2" in text)
			_do_step(mission, steps)
		check("DNS: with %s out, no hint gives the address away before it's looked up" % " and ".join(outs), given.is_empty()
			and not mission.looked_up.is_empty(), given)
	# With the spare cables all in that server, only a hint that names it can help.
	mission = await _network("cloud_internet.addresses_dns")
	var links := {"Link1": ["Laptop/Port1", ""], "Link2": ["Server1/Port3", "Server3/Port1"], "Link3": ["RouterA/Port1", "RouterB/Port2"],
		"Link4": ["", "Server2/Port3"], "Link5": ["", "Server2/Port2"], "Link6": ["RouterB/Port3", "Server2/Port1"]}
	for name in links:
		for plug in [mission.get_node(name + "/EndA"), mission.get_node(name + "/EndB")]:
			if plug.is_installed:
				plug.installed_zone.remove(plug)
	for name in links:
		for i in 2:
			if links[name][i] != "":
				_plug(mission.get_node(name + ["/EndA", "/EndB"][i]), mission.get_node(links[name][i]))
	var done := []
	var problem := ""
	while problem == "" and manager.state == manager.State.ACTIVE and done.size() < 40:
		problem = _do_step(mission, done)
	check("DNS: with every spare cable in the server to look up, the hints still end it", problem == "" and manager.state == manager.State.SUCCESS, [problem, done.slice(-3)])


func _test_reroute_hint_names_the_missions_router() -> void:
	var mission := await _network("cloud_internet.routing")
	var says := _say_all(mission)
	check("routing: Where says Router A to Router C, like the mission does", "Router A" in says[1] and "Router C" in says[1], says[1])
	var end: GrabbablePart = mission.get_node("Link4/EndA")
	var port: Node3D = end.installed_zone
	port.remove(end)
	says = _say_all(mission)
	check("routing: with Router C's own link out, the hint is to plug it back in", "Router C" in says[1]
		and mission.stuck_step().targets == [end, port], says[1])


## One end of the spare is in a device where the other end can't help: a server
## (it passes nothing on), or a router the mission's way round doesn't use. The
## hint takes that plug out, not on to somewhere the next hint calls useless.
func _test_a_plug_that_cant_help_from_there_is_moved() -> void:
	for row in [["cloud_parallel.split_job", "SpareLink/EndA", "Server1/Port3"], ["cloud_parallel.split_job", "SpareLink/EndA", "Server3/Port3"],
			["cloud_parallel.rebuild_route", "SpareA/EndA", "RouterB/Port3"], ["cloud_internet.routing", "SpareLink/EndA", "RouterB/Port3"]]:
		var mission := await _network(row[0])
		var end: GrabbablePart = mission.get_node(row[1])
		_plug(end, mission.get_node(row[2]))
		var says := _say_all(mission)
		var step: Dictionary = mission.stuck_step()
		check("%s: with a spare end in %s, the hint moves that plug" % [row[0], row[2]], step.key == "move_end"
			and step.targets[0] == end and mission.get_node(row[2]).display_name in says[1], says)
		if step.targets[0] != end:
			continue
		_plug(end, step.targets[1])
		step = mission.stuck_step()
		check("%s: and then its other end finishes the link" % row[0], step.key == "plug_other_end" and step.targets[0] == mission._loose_end(end.get_parent()), step.key)
		_plug(step.targets[0], step.targets[1])
		check("%s: a link the mission has" % row[0], mission._sort_cables().wrong.is_empty(), step.targets)


## A server passes nothing on, so a link from one to another helps nobody. With
## cables looped in the router its ports are full, and the hint undoes a loop.
func _test_no_link_between_two_servers() -> void:
	for row in [["cloud_parallel.split_job", [0]], ["cloud_parallel.split_job", [1]], ["cloud_parallel.split_job", [2]],
			["build_network.server_rack", [0, 1]]]:
		var mission := await _network(row[0])
		_fill_the_bays(mission)
		var middle: String = mission.graph.devices.keys().filter(mission._is_hub)[0]
		for i in row[1]:
			for end in [mission.cables[i].get_node("EndA"), mission.cables[i].get_node("EndB")]:
				if end.is_installed and mission._device_at(end.installed_zone) == middle:
					continue
				if end.is_installed:
					end.installed_zone.remove(end)
				_plug(end, mission._free_port(end.part_type, [middle], false))
		var useless := []
		var steps := []
		while manager.state == manager.State.ACTIVE and steps.size() < 40:
			var ports: Array = mission.stuck_step().targets.filter(func(t) -> bool: return mission.port_of.has(t))
			if ports.size() == 2 and ports.all(func(zone) -> bool: return mission._device_at(zone) != middle):
				useless.append(_say_all(mission))
			if _do_step(mission, steps) != "":
				break
		check("%s: with cable %s looped, no hint links two servers, and the hints end it" % [row[0], row[1]], useless.is_empty()
			and manager.state == manager.State.SUCCESS, [useless.slice(0, 1), steps.slice(-3)])


## Two Pis are cabled to each other, so the cables from the switch have no port to
## go to: the hint frees one, and doesn't send a plug from port to port.
func _test_a_right_plug_stays_while_its_port_is_taken() -> void:
	var mission := await _network("build_network.pi_cluster")
	_plug(mission.get_node("CableD/EndB"), mission.get_node("Switch/Port1"))
	mission.get_node("CableB/EndA").installed_zone.remove(mission.get_node("CableB/EndA"))
	_plug(mission.get_node("CableB/EndA"), mission.get_node("Switch/Port8"))
	mission.get_node("CableC/EndA").installed_zone.remove(mission.get_node("CableC/EndA"))
	_plug(mission.get_node("CableC/EndB"), mission.get_node("Switch/Port2"))
	_plug(mission.get_node("CableD/EndB"), mission.get_node("PiC/Eth0"))
	_plug(mission.get_node("CableA/EndB"), mission.get_node("PiB/Eth0"))
	var steps := []
	var problem := ""
	while problem == "" and manager.state == manager.State.ACTIVE and steps.size() < 25:
		problem = _do_step(mission, steps)
	check("Pi cluster: with two Pis cabled to each other, the hints still end it", manager.state == manager.State.SUCCESS
		and manager.mistakes == 0 and problem == "", [problem, steps.slice(0, 5)])


## A cable that came out goes back where it was before a new one is added.
func _test_a_cable_that_came_out_goes_back_first() -> void:
	var mission := await _network("build_network.router")
	var end: GrabbablePart = mission.get_node("CableA/EndA")
	var port: Node3D = end.installed_zone
	port.remove(end)
	_plug(mission.get_node("Uplink/EndA"), mission.get_node("Router/Lan1"))
	check("router: PC A's own cable goes back into PC A, not on to the router", mission.stuck_step().targets == [end, port], mission.stuck_step().targets)


## Another part goes in while the hint is up, and the swap it asks for stays the
## same: the money it names doesn't.
func _test_a_challenge_hint_keeps_up_with_the_price() -> void:
	var mission := await _mission("build_challenges.cheapest")
	manager.note_grab()
	for pair in [["Boards/Starter", "BoardTray"], ["Shelf/Starter/Cpu", "CpuSocket"], ["Shelf/Starter/Ram", "RamSlots"],
			["Shelf/Starter/Storage", "StorageBay"], ["Shelf/Starter/Gpu", "GpuSlot"], ["Shelf/High/Psu", "PsuBay"]]:
		await _put(mission.get_node(pair[0]), mission.get_node("Case/" + pair[1]))
	var before: String = mission.ask_hint()
	check("cheapest: the hint says what the build costs", "Spent $605 of $450" in before, before)
	await _put(mission.get_node("Shelf/Mid/Gpu"), mission.get_node("Case/GpuSlot"))
	check("cheapest: with a dearer card in, the old price is off the panel", not "$605" in mission.panel.hint, mission.panel.hint)
	var now: String = mission.ask_hint()
	check("cheapest: and the next hint has the new one", "Spent $855 of $450" in now, now)


## The panel's own hint asks for the machine that has no link: once they all have
## one it's about sharing the work.
func _test_the_panel_stops_asking_for_a_link_thats_in() -> void:
	for row in [["cloud_parallel.split_job", "Link Server 4", "Share the blocks evenly between all the servers."],
			["build_network.distribute", "Cable Mac mini D", "Share the tiles evenly between all the machines."],
			["build_network.pi_cluster", "Cable every Pi", "Share the tiles evenly between all the Pis."]]:
		var mission := await _network(row[0])
		mission._show_checklist("")
		check("%s: at first the panel asks for the link" % row[0], mission.panel.hint.begins_with(row[1]), mission.panel.hint)
		for i in 10:
			var step: Dictionary = mission.stuck_step()
			if step.key == "job":
				break
			_plug(step.targets[0], step.targets[1])
		check("%s: with every machine linked it asks to share the work" % row[0], mission.panel.hint == row[2], mission.panel.hint)


## All 12 jobs are placed but one Pi has none, so the goal isn't met: the hint
## moves one.
func _test_hint_moves_a_job_to_an_idle_machine() -> void:
	var mission := await _network("build_network.pi_cluster")
	for id in ["A", "B", "C", "D"]:
		_plug(mission.get_node("Cable%s/EndB" % id), mission.get_node("Switch/Port%d" % (id.unicode_at(0) - 64)))
	for i in 12:
		_plug(mission.get_node("Tiles/Tile%d" % (i + 1)), mission.get_node("Pi%s/Job" % ["A", "B", "C"][i / 4]))
	var says := _say_all(mission)
	var step: Dictionary = mission.stuck_step()
	check("Pi cluster: with every job on three Pis, the hint gives one to the fourth", "Pi D" in says[1]
		and step.targets.size() == 2 and step.targets[1] == mission.get_node("PiD/Job"), says)
	if step.targets.size() == 2:
		_plug(step.targets[0], step.targets[1])
	check("Pi cluster: and that ends the mission", manager.state == manager.State.SUCCESS and manager.mistakes == 0, manager.state)


## How many tangles each network gets here, and which (tools can ask for others).
var tangles := 6
var tangle_seed := 194195


## Plugs in anywhere they fit, some hanging loose, and jobs handed out any way:
## the hints alone end the mission from there, with no points lost, and only ever
## name what can be done.
func _test_hints_end_every_network_from_a_tangle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = tangle_seed
	for id in manager.registry.missions:
		if not manager.registry.mission(id).has("goal") or manager.registry.mission(id).has("troubleshoot"):
			continue  # a troubleshooting round's hints never say which cable it is
		var wrong := []
		var most := 0
		for i in tangles:
			var mission := await _network(id)
			_fill_the_bays(mission)
			_tangle(mission, rng)
			var how := str(mission.cables.map(func(c) -> String: return "%s: %s - %s" % [c.name,
				mission.get_path_to(c.port_a) if c.port_a else "loose", mission.get_path_to(c.port_b) if c.port_b else "loose"]))
			var steps := []
			var problem := ""
			while problem == "" and manager.state == manager.State.ACTIVE and steps.size() < 60:
				problem = _do_step(mission, steps)
			if manager.state != manager.State.SUCCESS or manager.mistakes > 0 or problem != "":
				wrong.append("%s | %s | state %d, mistakes %d | %s" % [problem, how, manager.state, manager.mistakes, steps.slice(-6)])
			most = maxi(most, steps.size())
		check("%s: from %d tangles, following the hints ends it with nothing lost" % [id, tangles], wrong.is_empty(),
			"%d wrong, e.g. %s" % [wrong.size(), wrong.slice(0, 2)])
		print("      at most %d steps" % most)


## A rack has to be full before anything can be plugged in.
func _fill_the_bays(mission: Node3D) -> void:
	for zone in mission.goals:
		if zone.accepts == &"rack_unit":
			zone.judge(StuckHints.parts_for(mission, zone)[0])


func _tangle(mission: Node3D, rng: RandomNumberGenerator) -> void:
	for cable in mission.cables:
		for end_name in ["EndA", "EndB"]:
			var end: GrabbablePart = cable.get_node_or_null(end_name)
			if end == null or rng.randf() < 0.3:
				continue
			if end.is_installed:
				end.installed_zone.remove(end)
			var ports: Array = mission.port_of.keys().filter(func(z) -> bool: return z.accepts == end.part_type and not z.is_filled() and not z.working)
			if rng.randf() < 0.75 and not ports.is_empty():
				_plug(end, ports[rng.randi() % ports.size()])
	for part in mission.parts:
		if part.part_type == &"job" and rng.randf() < 0.7:
			var machines: Array = mission.job_zones.values().slice(0, rng.randi_range(1, mission.job_zones.size()))
			_plug(part, machines[rng.randi() % machines.size()])


## Does what a hint says, as a player who reads it to the letter. Returns what was
## wrong with it ("" when nothing was).
func _do_step(mission: Node3D, steps: Array) -> String:
	var step: Dictionary = mission.stuck_step()
	steps.append("%s %s" % [step.key, step.get("targets", []).map(func(t) -> String: return str(mission.get_path_to(t)))])
	for level in 3:
		if not _reads(StuckHints.hint(step, level + 1)):
			return "doesn't read well: " + StuckHints.hint(step, level + 1)
	match step.key:
		"wait_delivery", "wait_flow", "wait_reroute", "watch_hops":
			for i in 80:
				mission.flow.step(0.25)
			return ""
		"cut":
			var port: Node3D = step.targets[0]
			port.remove(port.installed_part)
			return ""
		"generic", "check_cable", "testing":
			return "nothing to do in it: " + StuckHints.hint(step, 2)
	var part := step.targets[0] as GrabbablePart
	var to: Node3D = step.targets[1] if step.targets.size() > 1 else null
	if part == null or to == null or not to.has_method("is_filled") or to.is_filled() or to.working or to.accepts != part.part_type or not to.is_unlocked():
		return "can't be done: " + StuckHints.hint(step, 2)
	_plug(part, to)
	return "" if to.installed_parts.has(part) or to.pass_through or manager.state != manager.State.ACTIVE else "turned away: " + to.last_problem


func _test_registry_checks_stuck_links() -> void:
	var text := FileAccess.get_file_as_string("res://data/modules.json")
	var bad = ModuleRegistry.new()
	bad.read(JSON.parse_string(text.replace('"stuck_links": [["sw1", "sw2"]]', '"stuck_links": [["sw1"]]')
		.replace('"stuck_button": "under"', '"stuck_button": "over"')))
	check("registry: a place for the button that isn't there is caught", Array(bad.errors).any(func(e) -> bool: return "stuck_button" in e), bad.errors)
	check("registry: stuck_links that aren't pairs are caught", Array(bad.errors).any(func(e) -> bool: return "stuck_links" in e), bad.errors)


## What no hint should say: names without their "the", a capital in the middle of
## a sentence, "1 more packets".
const ODD := ["(the|a) Your ", "[a-z,] Your ", "[a-z] (Server|Router|Switch|Internet)( (?!port|wall)[a-z]|[.,'])", "\\b1 more packets", "the server \\d",
	"the rack bay", "the (Switch|Router|Server)[A-Z \\d]* port \\d", "in DNS server's", "finger in the",
	"(on|in|into|off) (?!the|your)[a-z]+ (tray|slot|spot|socket|port|button|strip)( on|[.,])"]


## Every hint of all 30 missions, from the first step to the last, done as it says.
func _test_every_hint_on_the_way_reads_well() -> void:
	var odd := []
	var unfinished := []
	var press := []
	var said := 0
	var searches := 0
	for id in manager.registry.missions:
		var mission := await _mission(id)
		manager.note_grab()
		if mission.get("cut_step_s") != null:
			mission.cut_step_s = 0.0
			if mission.flow:
				mission.flow.set_process(false)
		var steps := []
		var problem := ""
		while problem == "" and manager.state == manager.State.ACTIVE and steps.size() < 40:
			var says := _say_all(mission)
			said += says.size()
			for text in says:
				for pattern in ODD:
					if RegEx.create_from_string(pattern).search(text):
						odd.append("%s: %s" % [id, text])
				if mission.manager.registry.words_for(mission.config).cable != "cable" and "cable" in text:
					odd.append("%s says cable: %s" % [id, text])
			if manager.registry.mission(id).has("troubleshoot"):
				searches += 1
				break  # its hints say how to look, never what to do: that's the answer
			if mission.stuck_step().get("targets", []).any(func(t) -> bool: return t.get("accepts") == &"finger"):
				press.append(says[0])
			problem = _do_step(mission, steps)
		if not manager.registry.mission(id).has("troubleshoot") and (manager.state != manager.State.SUCCESS or manager.mistakes > 0):
			unfinished.append("%s: %s %s" % [id, problem, steps])
	check("following the hints from the start ends all 30 missions with no mistake (and the 2 troubleshooting rounds only say how to look)",
		unfinished.is_empty() and searches == 2 and manager.registry.missions.size() == 32, [unfinished, searches])
	check("all %d hints on the way read well" % said, odd.is_empty() and said > 300, "%d odd: %s" % [odd.size(), odd])
	check("the power buttons' hints say it can be clicked or touched", press.size() == 5
		and press.all(func(h) -> bool: return "Press the power button" in h and "click" in h and "touch" in h), press)


func _test_the_controls_say_hints_are_free() -> void:
	for key in ["controls_laptop", "controls_headset"]:
		var line: String = manager.registry.say(key)
		check("%s says how to ask for a hint, and that it's free" % key, "I'm stuck" in line and "free" in line
			and ("press H or click I'm stuck" if key == "controls_laptop" else "press A or X, or point at I'm stuck and pull the trigger") in line, line)


## In the headset one trigger pull does one thing: if it picked a part up, it
## didn't also press the button.
func _test_a_trigger_that_grabs_is_no_hint() -> void:
	var mission := await _mission("build_computer.identify_components")
	var button: Node3D = mission.hint_button
	var hand := XRController3D.new()
	mission.add_child(hand)
	hand.global_position = button.global_position
	await _settle()
	var grabber: Node = preload("res://scripts/input/vr_grabber.gd").new()
	mission.add_child(grabber)
	button.grabber = grabber
	grabber.held = mission.parts[0]
	grabber._holding_hand = hand
	grabber._holding_action = "trigger_click"
	button._on_hand_pressed("trigger_click", hand)
	check("a trigger that holds a part isn't a hint too", mission.stuck.level == 0, mission.stuck.level)
	grabber.held = null
	grabber._holding_hand = null
	button._on_hand_pressed("trigger_click", hand)
	check("an empty hand's trigger at the button is", mission.stuck.level == 1, mission.stuck.level)


func _test_second_hint_glows() -> void:
	var mission := await _mission("build_computer.identify_components")
	mission.ask_hint()
	check("the first hint doesn't glow", root.get_tree().get_nodes_in_group(HintPulse.GROUP).is_empty())
	mission.ask_hint()
	await process_frame
	var glows := root.get_tree().get_nodes_in_group(HintPulse.GROUP)
	check("the second hint makes the part and the slot glow", glows.size() == 2, glows.size())
	var cpu: Node3D = mission.get_node("Cpu")
	check("one glow is round the CPU", glows.any(func(g) -> bool: return g.global_position.distance_to(
		(cpu.get_node("CollisionShape3D") as Node3D).global_position) < 0.02))
	mission.ask_hint()
	await process_frame
	check("pressing again doesn't stack glows", root.get_tree().get_nodes_in_group(HintPulse.GROUP).filter(
		func(g) -> bool: return not g.is_queued_for_deletion()).size() == 2)
	await create_timer(HintPulse.SECONDS + 0.3).timeout
	check("the glows go by themselves", root.get_tree().get_nodes_in_group(HintPulse.GROUP).is_empty())


## How far a slot's SnapPoint is outside the slot's glow (0 when it's in):
## the glow should stand on the SnapPoint, where the part will sit, not on
## the slot's taller catch area. Also how far the glow's middle is from it.
func _slot_glow_gap(mission: Node3D, zone: Node3D, part: Node3D) -> Vector2:
	var glows: Array = HintPulse.show_on([part, zone] if part else [zone], mission)
	var glow: MeshInstance3D = glows.back()
	_last_glow_sizes = [glow.mesh.size, glows[0].mesh.size if part else Vector3.ZERO]
	var point: Vector3 = zone.snap_transform().origin
	var local := glow.global_transform.affine_inverse() * point
	var half: Vector3 = glow.mesh.size / 2.0
	var outside := Vector3(maxf(0, absf(local.x) - half.x), maxf(0, absf(local.y) - half.y), maxf(0, absf(local.z) - half.z))
	return Vector2(outside.length(), glow.global_position.distance_to(point))


## The last slot glow's size and its part's glow's size, from _slot_glow_gap.
var _last_glow_sizes := []


func _test_slot_glow_sits_on_the_slot() -> void:
	var off := []
	var wrong_size := []
	for id in ["build_computer.identify_components", "build_computer.assemble_system", "build_computer.add_capacity",
			"build_computer.diagnose_failure", "build_computer.swap_ssd", "setup_pc.connect_peripherals",
			"setup_pc.power_on", "build_network.connect_two", "build_network.server_rack", "cloud_internet.addresses_dns"]:
		var mission := await _mission(id)
		var zones: Array = mission.goals.duplicate()
		for zone in mission.zones:
			if not zone.working and not zones.has(zone) and zones.size() < 12:
				zones.append(zone)  # the network ports, which are optional slots
		for zone in zones:
			var fits: Array = StuckHints.parts_for(mission, zone)
			var gap := _slot_glow_gap(mission, zone, fits[0] if not fits.is_empty() else null)
			# On the SnapPoint, and centred on it unless the part is big (a PSU, a rack server).
			if gap.x > 0.01 or gap.y > 0.1:
				off.append("%s %s: %.3f m outside, middle %.3f m away" % [id, mission.get_path_to(zone), gap.x, gap.y])
			var is_tool: bool = not fits.is_empty() and fits[0].get("tool_type") != null
			if not fits.is_empty() and not is_tool and not _last_glow_sizes[0].is_equal_approx(_last_glow_sizes[1]):
				wrong_size.append("%s %s: %s, part %s" % [id, mission.get_path_to(zone), _last_glow_sizes[0], _last_glow_sizes[1]])
	check("every slot's glow stands on its SnapPoint, where the part goes", off.is_empty(), off)
	check("and is the size of the part that goes there, not the slot's catch area", wrong_size.is_empty(), wrong_size)
	var mission := await _mission("build_computer.identify_components")
	var socket: Node3D = mission.get_node("Motherboard/CpuSocket")
	var glows: Array = HintPulse.show_on([mission.get_node("Cpu"), socket], mission)
	var size: Vector3 = glows[1].mesh.size
	check("the CPU socket's glow is CPU sized and low, not the 12 cm tall catch box", size.y < 0.04 and size.x < 0.07, size)
	check("and it's on the socket", glows[1].global_position.distance_to(socket.snap_transform().origin) < 0.02,
		glows[1].global_position - socket.snap_transform().origin)


func _test_glow_without_motion() -> void:
	var mission := await _mission("build_computer.install_ram")
	MenuTheme.reduce_motion = true
	mission.ask_hint()
	mission.ask_hint()
	await create_timer(0.4).timeout
	var glows := root.get_tree().get_nodes_in_group(HintPulse.GROUP)
	var steady: bool = not glows.is_empty() and glows.all(func(g) -> bool: return is_equal_approx(g.material_override.albedo_color.a, HintPulse.COLOR.a))
	MenuTheme.reduce_motion = false
	check("with Reduce motion the glow is steady, not breathing", steady)


func _test_button_beside_the_panel() -> void:
	for id in ["build_computer.identify_components", "build_network.router", "cloud_internet.routing"]:
		var mission := await _mission(id)
		var button: Node3D = mission.hint_button
		var local: Vector3 = mission.panel.to_local(button.global_position)
		check("%s: the I'm stuck button is just right of the panel, facing the same way" % id,
			button and button.get_parent() == mission.panel and local.x > mission.panel.size.x / 2.0
			and local.x < mission.panel.size.x / 2.0 + 0.15 and absf(local.z) < 0.01, local)
		check("%s: and says so" % id, (button.get_node("Label") as Label3D).text == "I'm stuck")


func _test_button_clear_of_back_to_menu() -> void:
	var mission := await _mission("build_computer.diagnose_failure")
	var local: Vector3 = mission.panel.to_local(mission.hint_button.global_position)
	check("diagnose a failure: with Back to menu on the panel's right, I'm stuck goes on its left",
		local.x < -mission.panel.size.x / 2.0, local)


## A thing's outline on the laptop's screen (pixels), from its box in the room.
func _on_screen(camera: Camera3D, at: Transform3D, box: AABB) -> Rect2:
	var out := Rect2(camera.unproject_position(at * box.position), Vector2.ZERO)
	for i in 8:
		out = out.expand(camera.unproject_position(at * box.get_endpoint(i)))
	return out


## In every mission: the whole plate is in the window, nothing is in front of it
## and no name is written over it. The clock on the wall can be read past it,
## standing at the desk or sitting.
func _test_button_in_view_and_clear_of_everything() -> void:
	var hidden := []
	var over_clock := []
	var window := root.size
	root.size = Vector2i(1280, 720)
	for id in manager.registry.missions:
		var mission := await _mission(id)
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		var button: Node3D = mission.hint_button
		var box := AABB(-Vector3(button.SIZE.x, button.SIZE.y, 0.0) / 2.0, Vector3(button.SIZE.x, button.SIZE.y, 0.0))
		var plate := _on_screen(camera, button.global_transform, box)
		if not Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(plate):
			hidden.append("%s: out of the window %s" % [id, plate])
		for x in [-0.48, -0.25, 0.0, 0.25, 0.48]:
			for y in [-0.45, 0.0, 0.45]:
				if not button.is_under(camera.unproject_position(button.global_transform * Vector3(x * button.SIZE.x, y * button.SIZE.y, 0.0))):
					hidden.append("%s: something is in front" % id)
		for name_tag in mission.find_children("*", "Label3D", true, false):
			if not name_tag.is_visible_in_tree() or name_tag.text == "" or button.is_ancestor_of(name_tag):
				continue
			var at: Transform3D = name_tag.global_transform
			if name_tag.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
				at.basis = camera.global_basis.scaled(at.basis.get_scale())
			if not camera.is_position_behind(at.origin) and _on_screen(camera, at, name_tag.get_aabb()).intersects(plate):
				hidden.append("%s: the words %s" % [id, name_tag.text])
		var extras := mission.get_node_or_null("Room/LabExtras")  # none in the Cloud
		var clock: Node3D = extras.clock if extras else null
		if clock and clock.is_visible_in_tree():
			for eyes in [1.6, 1.4]:
				camera.global_position.y = eyes
				for face in clock.find_children("*", "MeshInstance3D", true, false):
					if _on_screen(camera, face.global_transform, face.get_aabb()).intersects(_on_screen(camera, button.global_transform, box)):
						over_clock.append("%s from %.1f m" % [id, eyes])
						break
	root.size = window
	check("the I'm stuck plate is in view and clear in every mission", hidden.is_empty(), hidden)
	check("and the clock can be read past it, standing and sitting", over_clock.is_empty(), over_clock)


## The corners of a thing's box as seen from the camera, as an outline (pixels).
func _outline(camera: Camera3D, at: Transform3D, box: AABB) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 8:
		if camera.is_position_behind(at * box.get_endpoint(i)):
			return PackedVector2Array()
		out.append(camera.unproject_position(at * box.get_endpoint(i)))
	return Geometry2D.convex_hull(out)


static func _area(outline: PackedVector2Array) -> float:
	var out := 0.0
	for i in outline.size():
		out += outline[i].cross(outline[(i + 1) % outline.size()])
	return absf(out) / 2.0


## Many models have no body of their own, so this goes by what is drawn: no
## monitor or job board hides the plate, or is hidden by it, from a standing or a
## sitting player's eyes. (Not the wires: a wire's box is mostly air.)
func _test_nothing_stands_before_the_button_or_behind_it() -> void:
	var covered := []
	var window := root.size
	root.size = Vector2i(1280, 720)
	for id in manager.registry.missions:
		var mission := await _mission(id)
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		var button: Node3D = mission.hint_button
		var things: Array = mission.find_children("*", "MeshInstance3D", true, false).filter(func(mesh) -> bool:
			return (mesh.is_visible_in_tree() and mesh.mesh != null and not mission.panel.is_ancestor_of(mesh)
				and not mission.get_node("Room").is_ancestor_of(mesh) and not get_nodes_in_group(&"cables").any(func(c) -> bool: return c.is_ancestor_of(mesh))))
		for eyes in [1.6, 1.4]:
			camera.global_position.y = eyes
			var plate := _outline(camera, button.global_transform, AABB(-Vector3(button.SIZE.x, button.SIZE.y, 0.0) / 2.0, Vector3(button.SIZE.x, button.SIZE.y, 0.0)))
			for mesh in things:
				var shared := 0.0
				for piece in Geometry2D.intersect_polygons(plate, _outline(camera, mesh.global_transform, mesh.get_aabb())):
					shared += _area(piece)
				if shared > 0.3 * _area(plate):
					covered.append("%s from %.1f m: %s" % [id, eyes, str(mission.get_path_to(mesh)).get_slice("/", 0)])
					break
	root.size = window
	check("nothing stands in front of the I'm stuck plate or is hidden by it, standing or sitting", covered.is_empty(), covered)


func _test_button_by_mouse_and_key() -> void:
	var mission := await _mission("build_computer.identify_components")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	var at := camera.unproject_position(mission.hint_button.global_position)
	check("laptop: the mouse is over the button", mission.hint_button.is_under(at))
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at
	root.push_input(click)
	await process_frame
	check("laptop: clicking it gives the first hint", mission.stuck.level == 1 and mission.panel.hint.begins_with("Next: "), mission.panel.hint)
	check("laptop: and the click picks nothing up", mission.get_node("Room/MouseGrabber").held == null)
	var key := InputEventKey.new()
	key.keycode = KEY_H
	key.pressed = true
	root.push_input(key)
	await process_frame
	check("laptop: H gives the next hint", mission.stuck.level == 2, mission.stuck.level)


func _test_button_by_pointing() -> void:
	var mission := await _mission("build_computer.identify_components")
	var button: Node3D = mission.hint_button
	var eye: Vector3 = mission.get_node("Room/Camera3D").global_position
	check("headset: a ray pointed at the plate hits it", button.aimed_at_from(eye, button.global_position - eye))
	check("headset: a ray pointed past it doesn't", not button.aimed_at_from(eye, button.global_position + Vector3(0.3, 0, 0) - eye))
	button._on_hand_pressed("ax_button", null)
	check("headset: A or X gives a hint", mission.stuck.level == 1, mission.stuck.level)


func _test_no_hint_after_the_end() -> void:
	var mission := await _mission("build_computer.install_ram")
	check("the button is there from the start", mission.find_child("HintButton", true, false) != null)
	mission.ask_hint()
	mission.ask_hint()
	await _drag(mission, "RamStick", "Motherboard/RamSlot")
	check("install RAM: finished", manager.state == manager.State.SUCCESS)
	manager.module_completed.emit("build_computer", 100, 5)
	check("at the end the button goes: it has nothing left to say", mission.find_child("HintButton", true, false) == null)
	check("and so does the glow", root.get_tree().get_nodes_in_group(HintPulse.GROUP).is_empty())
	var hints: int = manager.hints
	check("after the end there's no hint and nothing is counted", mission.ask_hint() == "" and manager.hints == hints)


func _test_hint_count_saves() -> void:
	if saves == null:
		check("the SaveService autoload is loaded", false)
		return
	saves.profile = saves.new_profile()
	var mission := await _mission("build_computer.install_ram")
	mission.ask_hint()
	mission.ask_hint()
	await _drag(mission, "RamStick", "Motherboard/RamSlot")
	var saved: Dictionary = saves.task_progress("build_computer.install_ram")
	check("two hints are saved with the result", saved.get("hints") == 2, saved)
	mission = await _mission("build_computer.install_ram")
	check("a new mission starts at no hints", manager.hints == 0, manager.hints)
	mission.ask_hint()
	await _drag(mission, "RamStick", "Motherboard/RamSlot")
	saved = saves.task_progress("build_computer.install_ram")
	check("hints add up over plays, like attempts", saved.get("hints") == 3, saved)
	var file := FileAccess.open("user://test_ocsvr_hint_save.json", FileAccess.READ)
	var on_disk = JSON.parse_string(file.get_as_text()) if file else {}
	check("and they're in the save file", typeof(on_disk) == TYPE_DICTIONARY
		and int(on_disk.free_play["build_computer.install_ram"].hints) == 3, on_disk)


func _test_merge_keeps_hint_count() -> void:
	var entry := {"best_score": 90, "last_score": 90, "attempts": 2, "completions": 1, "best_time_s": 60, "completed_at": "2026-12-10T10:00:00Z", "hints": 1}
	var other := entry.duplicate()
	other.hints = 4
	other.completed_at = "2026-12-11T10:00:00Z"
	var merged := CloudSync.merge({"free_play": {"a": entry}, "story": {}}, {"free_play": {"a": other}, "story": {}})
	check("two devices' saves merge with the bigger hint count", merged.free_play.a.get("hints") == 4, merged.free_play.a)


func _test_registry_checks_stuck() -> void:
	var r = ModuleRegistry.load_from()
	check("registry: data/modules.json still loads cleanly with stuck texts", r.errors.is_empty(), r.errors)
	var text := FileAccess.get_file_as_string("res://data/modules.json").replace(
		'"stuck": "Put on the anti-static wrist strap."', '"stuck": 5')
	var bad = ModuleRegistry.new()
	bad.read(JSON.parse_string(text))
	check("registry: a stuck that isn't text is caught", Array(bad.errors).any(func(e) -> bool: return "stuck must be text" in e), bad.errors)
