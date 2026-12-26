extends SceneTree
## Checks for Phase 3, "Build a Network" (Story IRL Act 4): the network as
## data, the devices, the network missions, packets and the job board. Run
## from the project folder:
##
##   godot --headless --script res://tests/run_network_tests.gd
##
## Exit code 0 means every check passed. Like the other suites, mission tests
## load real scenes, move parts the way a grabber does and step physics.

const NetworkGraphScript := preload("res://scripts/network/network_graph.gd")
const ModuleRegistry := preload("res://scripts/module_registry.gd")
const TrainingManagerScript := preload("res://scripts/training_manager.gd")
const Cable := preload("res://scenes/parts/cable.tscn")
const SnapZone := preload("res://scripts/snap_zone.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const LinkLight := preload("res://scripts/parts/link_light.gd")
const NetworkDevice := preload("res://scripts/network/network_device.gd")
const Cat6Cable := preload("res://scenes/network/cat6_cable.tscn")
const NetworkMission := preload("res://scripts/missions/network_mission.gd")
const GoOnline := preload("res://scenes/setup_pc/go_online.tscn")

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
	return [_test_graph_two_pcs, _test_graph_path_through_a_switch, _test_graph_disconnect,
		_test_graph_one_cable_per_port, _test_graph_pc_does_not_forward, _test_graph_link_down,
		_test_graph_internet_only_through_wan, _test_graph_bridges_line, _test_graph_bridges_ring,
		_test_graph_bridges_star, _test_graph_survives_any_single_cut, _test_graph_cut_results,
		_test_graph_own_cable,
		_test_removable_slot, _test_fixed_slot_keeps_its_part, _test_locked_slot_keeps_its_part,
		_test_cable_plugged_signals, _test_removing_is_not_a_mistake, _test_link_light_goes_out,
		_test_device_ports, _test_device_port_ids, _test_device_port_lights, _test_device_other_slots,
		_test_pc_has_a_screen, _test_cat6_cable,
		_test_goal_connected, _test_goal_reach, _test_goal_delivered, _test_goal_cut_then_restore,
		_test_goal_survives_any_single_cut, _test_registry_checks_between,
		_test_registry_checks_words, _test_goal_jobs_done, _test_registry_checks_goals,
		_test_registry_checks_goal_text,
		_test_registry_optional_slots, _test_optional_slot_is_not_needed, _test_old_mission_finishes_the_old_way,
		_test_goal_mission_ignores_full_slots, _test_cable_start_ports,
		_test_tiles_never_share_a_place, _test_a_full_slot_says_so, _test_a_pulled_plug_lies_in_the_open,
		_test_redundancy_shows_two_cables, _test_a_click_does_not_unplug, _test_build_network_is_in_the_registry, _test_network_scenes_load,
		_test_connect_two, _test_mission_panels_use_the_theme, _test_goal_missions_keep_a_hint,
		_test_first_end_asks_for_the_other,
		_test_connect_two_power_socket_is_a_mistake, _test_unplugging_in_a_mission, _test_switch_any_ports,
		_test_router_starts_cabled,
		_test_router_list_reads_well, _test_router_wan_lan_swapped, _test_router_perfect_run,
		_test_packet_is_cheap, _test_send_packets_scene, _test_packets_follow_the_path, _test_packets_ride_the_wires, _test_packets_reordered,
		_test_packets_pause_at_switch, _test_packet_cap, _test_message_needs_the_outbox, _test_registry_checks_messages,
		_test_interrupt_scene, _test_interrupt_cut_and_restore,
		_test_stuck_packets_wait_in_line, _test_interrupt_other_cable_is_not_the_cut,
		_test_interrupt_list_matches_the_network,
		_test_interrupt_any_way_through_counts,
		_test_interrupt_pc_a_cut_off_too, _test_interrupt_pc_a_cut_off_first,
		_test_interrupt_screen_stays_on_at_the_end,
		_test_message_waits_for_a_cut_link,
		_test_message_says_there_is_no_way, _test_redundancy_scene, _test_redundancy_second_path,
		_test_redundancy_says_between_the_switches,
		_test_redundancy_loop_on_one_switch_fails,
		_test_redundancy_needs_a_path_between_the_switches, _test_redundancy_really_cuts,
		_test_redundancy_packets_take_the_other_way,
		_test_redundancy_unplugging_stops_the_test, _test_redundancy_ring_and_line,
		_test_server_rack_scene, _test_server_rack_ports_wait_for_the_rack, _test_server_rack_perfect_run,
		_test_server_rack_unit_off_the_rack, _test_pi_cluster_scene, _test_pi_cluster_needs_all_four,
		_test_pi_cluster_even_run,
		_test_registry_checks_streams,
		_test_job_board_sums, _test_job_board_even_spread, _test_distribute_scene, _test_unconnected_mini_turns_work_away,
		_test_distribute_even_run, _test_distribute_uneven_run, _test_tiles_can_move, _test_slot_gate,
		_test_cables_have_the_ocs_plugs, _test_server_rack_units_are_the_ocs_models,
		_test_network_ports_are_the_models_own, _test_pulled_plugs_lie_in_the_open,
		_test_marked_cable_is_marked, _test_second_path_can_be_seen, _test_no_cable_crosses_a_tile,
		_test_router_is_a_sane_size, _test_speedup_is_never_more_than_the_machines,
		_test_unplugged_mini_says_its_work_waits, _test_no_wire_goes_through_a_device,
		_test_labels_can_be_read, _test_a_lost_path_is_announced, _test_finished_jobs_are_announced]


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


# --- Step 1: the network as data ---------------------------------------------

## A graph with these devices, e.g. {"pc_a": "pc", "sw": "switch"}.
func _graph(kinds: Dictionary) -> NetworkGraphScript:
	var g := NetworkGraphScript.new()
	for id in kinds:
		g.add_device(id, kinds[id])
	return g


## Three PCs, each cabled to a port of one switch.
func _star() -> NetworkGraphScript:
	var g := _graph({"pc_a": "pc", "pc_b": "pc", "pc_c": "pc", "sw": "switch"})
	g.connect_ports("pc_a:eth0", "sw:port1")
	g.connect_ports("pc_b:eth0", "sw:port2")
	g.connect_ports("pc_c:eth0", "sw:port3")
	return g


func _test_graph_two_pcs() -> void:
	var g := _graph({"pc_a": "pc", "pc_b": "pc"})
	check("graph: two PCs with no cable have no path", g.path("pc_a", "pc_b").is_empty())
	check("graph: a cable between two PCs is accepted", g.connect_ports("pc_a:eth0", "pc_b:eth0"))
	check("graph: then each finds the other", g.path("pc_a", "pc_b") == ["pc_a", "pc_b"], g.path("pc_a", "pc_b"))
	check("graph: a device's path to itself is just itself", g.path("pc_a", "pc_a") == ["pc_a"])
	check("graph: no path to a device that isn't there", g.path("pc_a", "nobody").is_empty())


func _test_graph_path_through_a_switch() -> void:
	var g := _star()
	check("graph: a path runs PC -> switch -> PC", g.path("pc_a", "pc_c") == ["pc_a", "sw", "pc_c"], g.path("pc_a", "pc_c"))
	check("graph: every PC reaches the other two and the switch", g.reachable("pc_b").size() == 3, g.reachable("pc_b"))
	check("graph: all three are connected", g.all_connected(["pc_a", "pc_b", "pc_c"]))


func _test_graph_disconnect() -> void:
	var g := _star()
	g.disconnect_ports("sw:port3", "pc_c:eth0")
	check("graph: no path after the cable is pulled (either end named first)", g.path("pc_a", "pc_c").is_empty())
	check("graph: the others still reach each other", g.path("pc_a", "pc_b").size() == 3)
	check("graph: the freed port can take a cable again", g.connect_ports("pc_c:eth0", "sw:port8"))
	check("graph: and the path is back", g.path("pc_a", "pc_c").size() == 3)


func _test_graph_one_cable_per_port() -> void:
	var g := _star()
	check("graph: a port that has a cable takes no second one", not g.connect_ports("pc_a:eth0", "sw:port4"))
	check("graph: nor does the switch port", not g.connect_ports("sw:port1", "pc_b:eth1"))
	check("graph: a cable can't join a port to itself", not g.connect_ports("sw:port5", "sw:port5"))
	check("graph: the refused cables were not added", g.links.size() == 3, g.links.size())


func _test_graph_pc_does_not_forward() -> void:
	# pc_a - pc_b - pc_c, with pc_b holding two cables.
	var g := _graph({"pc_a": "pc", "pc_b": "pc", "pc_c": "pc"})
	g.connect_ports("pc_a:eth0", "pc_b:eth0")
	g.connect_ports("pc_b:eth1", "pc_c:eth0")
	check("graph: a PC in the middle doesn't pass data on", g.path("pc_a", "pc_c").is_empty(), g.path("pc_a", "pc_c"))
	check("graph: but each end still reaches it", g.path("pc_a", "pc_b").size() == 2 and g.path("pc_c", "pc_b").size() == 2)
	var s := _graph({"pc_a": "pc", "srv": "server", "pc_c": "pc"})
	s.connect_ports("pc_a:eth0", "srv:eth0")
	s.connect_ports("srv:eth1", "pc_c:eth0")
	check("graph: nor does a server", s.path("pc_a", "pc_c").is_empty())


func _test_graph_link_down() -> void:
	var g := _star()
	g.set_link_up("pc_c:eth0", "sw:port3", false)
	check("graph: a link that is down carries nothing", g.path("pc_a", "pc_c").is_empty())
	check("graph: it is still plugged in", g.port_in_use("pc_c:eth0") and not g.is_link_up("sw:port3", "pc_c:eth0"))
	g.set_link_up("sw:port3", "pc_c:eth0", true)
	check("graph: back up, data flows again", g.path("pc_a", "pc_c").size() == 3)


func _test_graph_internet_only_through_wan() -> void:
	var g := _star()
	g.add_device("router", "router")
	g.add_device("internet", "internet")
	g.connect_ports("sw:port8", "router:lan1")
	g.connect_ports("router:lan2", "internet:jack")
	check("graph: the internet isn't reached through a LAN port", g.path("pc_a", "internet").is_empty())
	g.disconnect_ports("router:lan2", "internet:jack")
	g.connect_ports("router:wan", "internet:jack")
	check("graph: through the WAN port it is", g.path("pc_a", "internet") == ["pc_a", "sw", "router", "internet"], g.path("pc_a", "internet"))
	var h := _graph({"pc_a": "pc", "internet": "internet"})
	h.connect_ports("pc_a:eth0", "internet:jack")
	check("graph: a PC plugged straight into the wall jack isn't online", h.path("pc_a", "internet").is_empty())


## pc_a - sw1 - sw2 - pc_b: every cable is a single point of failure.
func _line() -> NetworkGraphScript:
	var g := _graph({"pc_a": "pc", "pc_b": "pc", "sw1": "switch", "sw2": "switch"})
	g.connect_ports("pc_a:eth0", "sw1:port1")
	g.connect_ports("sw1:port2", "sw2:port1")
	g.connect_ports("sw2:port2", "pc_b:eth0")
	return g


## Three switches in a ring, each with a PC.
func _ring() -> NetworkGraphScript:
	var g := _graph({"pc_a": "pc", "pc_b": "pc", "pc_c": "pc", "sw1": "switch", "sw2": "switch", "sw3": "switch"})
	g.connect_ports("sw1:port1", "sw2:port1")
	g.connect_ports("sw2:port2", "sw3:port1")
	g.connect_ports("sw3:port2", "sw1:port2")
	g.connect_ports("pc_a:eth0", "sw1:port3")
	g.connect_ports("pc_b:eth0", "sw2:port3")
	g.connect_ports("pc_c:eth0", "sw3:port3")
	return g


func _test_graph_bridges_line() -> void:
	check("graph: in a line every cable is a bridge", _line().bridges().size() == 3, _line().bridges())


func _test_graph_bridges_ring() -> void:
	var b := _ring().bridges()
	check("graph: in a ring only the PCs' own cables are bridges", b.size() == 3, b)
	check("graph: none of the switch-to-switch cables is", not b.any(func(p) -> bool: return p[0].begins_with("sw") and p[1].begins_with("sw")), b)


func _test_graph_bridges_star() -> void:
	check("graph: in a star every cable is a bridge", _star().bridges().size() == 3)
	var g := _graph({"pc_a": "pc", "pc_b": "pc"})
	check("graph: no cables, no bridges", g.bridges().is_empty())


func _test_graph_survives_any_single_cut() -> void:
	var switches := ["sw1", "sw2", "sw3"]
	check("graph: a ring of switches survives any one cut", _ring().survives_any_single_cut(switches))
	check("graph: a line doesn't", not _line().survives_any_single_cut(["sw1", "sw2", "pc_a"]))
	# Two cables between the same two switches: a second path.
	var g := _line()
	g.connect_ports("sw1:port3", "sw2:port3")
	check("graph: a second cable between two switches is a second path", g.survives_any_single_cut(["sw1", "sw2"]))
	var apart := _graph({"pc_a": "pc", "pc_b": "pc"})
	check("graph: devices that aren't connected at all don't pass", not apart.survives_any_single_cut(["pc_a", "pc_b"]))


func _test_graph_cut_results() -> void:
	var g := _line()
	var r := g.cut_results(["pc_a", "pc_b"])
	check("graph: cut_results has one entry per working link", r.size() == 3, r.size())
	check("graph: in a line each cut fails", r.all(func(x) -> bool: return not x.ok))
	check("graph: cutting leaves every link up afterwards", g.links.all(func(l) -> bool: return l.up))


func _test_graph_own_cable() -> void:
	var g := NetworkGraphScript.new()
	g.add_device("laptop", "pc")
	g.add_device("r1", "router")
	g.add_device("srv", "server", 4)
	g.connect_ports("laptop:port1", "r1:port1")
	g.connect_ports("r1:port2", "srv:port1")
	check("graph: a computer with one port can't have a second path: its cable is its own", g.is_own_cable(g.links[0]))
	check("graph: a server with ports to spare can, so its only cable is tested", not g.is_own_cable(g.links[1])
		and not g.survives_any_single_cut(["laptop", "srv"], true))
	var straight := NetworkGraphScript.new()
	straight.add_device("laptop", "pc")
	straight.add_device("srv", "server", 4)
	straight.connect_ports("laptop:port1", "srv:port1")
	check("graph: a cable straight from one computer to another is tested too: it's the only path", not straight.survives_any_single_cut(["laptop", "srv"], true))


# --- Step 2: removable slots and cables that tell the network ---------------

## A port made in code: a SnapZone at `at` that takes parts of `type`.
func _port(parent: Node3D, port_name: String, type: String, at: Vector3, removable := true) -> SnapZone:
	var zone := Area3D.new()
	zone.set_script(SnapZone)
	zone.name = port_name
	zone.position = at
	zone.accepts = StringName(type)
	zone.display_name = port_name
	zone.removable = removable
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.06, 0.06, 0.06)
	shape.shape = box
	zone.add_child(shape)
	parent.add_child(zone)
	return zone


## A bench with one Ethernet cable and two ports for it.
func _bench(removable := true) -> Array:
	var bench := Node3D.new()
	bench.name = "Bench"
	var cable := Cable.instantiate()
	cable.end_a_position = Vector3(-0.2, 0.0, 0.0)
	cable.end_b_position = Vector3(0.2, 0.0, 0.0)
	bench.add_child(cable)
	await _fresh(bench)
	for end_name in ["EndA", "EndB"]:
		(cable.get_node(end_name) as GrabbablePart).part_type = &"ethernet"
	var p1 := _port(bench, "Port1", "ethernet", Vector3(-0.1, 0.0, -0.3), removable)
	var p2 := _port(bench, "Port2", "ethernet", Vector3(0.1, 0.0, -0.3), removable)
	await _settle()
	return [bench, cable, p1, p2]


## Picks a part up, carries it to `to` and lets go, as a grabber does.
func _carry_and_drop(part: GrabbablePart, to: Vector3) -> void:
	part.grab()
	part.global_position = to
	await _settle()
	part.drop()
	await _settle()


func _test_removable_slot() -> void:
	var made := await _bench()
	var cable: Node3D = made[1]
	var p1: SnapZone = made[2]
	var p2: SnapZone = made[3]
	var a: GrabbablePart = cable.get_node("EndA")
	var removed := []
	p1.removed.connect(func(zone, part) -> void: removed.append([zone, part]))
	await _carry_and_drop(a, p1.global_position)
	check("removable: a plug goes into the port", a.is_installed and p1.is_filled() and a.installed_zone == p1)
	check("removable: and can still be grabbed", a.can_grab())
	check("removable: grabbing it pulls it out", a.grab() and not a.is_installed and not p1.is_filled())
	check("removable: the port says it was emptied", removed.size() == 1 and removed[0][1] == a, removed)
	a.global_position = p2.global_position
	await _settle()
	a.drop()
	await _settle()
	check("removable: the plug can go into another port", a.is_installed and p2.installed_part == a and not p1.is_filled())


func _test_fixed_slot_keeps_its_part() -> void:
	var made := await _bench(false)
	var cable: Node3D = made[1]
	var p1: SnapZone = made[2]
	var a: GrabbablePart = cable.get_node("EndA")
	await _carry_and_drop(a, p1.global_position)
	check("not removable: an installed plug can't be grabbed", a.is_installed and not a.can_grab() and not a.grab())
	check("not removable: the port stays full", p1.installed_part == a)


func _test_locked_slot_keeps_its_part() -> void:
	var made := await _bench()
	var cable: Node3D = made[1]
	var p1: SnapZone = made[2]
	var a: GrabbablePart = cable.get_node("EndA")
	await _carry_and_drop(a, p1.global_position)
	p1.locked = true
	check("removable but locked (the mission is over): it stays in", not a.can_grab())


func _test_cable_plugged_signals() -> void:
	var made := await _bench()
	var cable: Node3D = made[1]
	var p1: SnapZone = made[2]
	var p2: SnapZone = made[3]
	var events := []
	cable.plugged.connect(func(_c, x, y) -> void: events.append(["plugged", x, y]))
	cable.unplugged.connect(func(_c, x, y) -> void: events.append(["unplugged", x, y]))
	var a: GrabbablePart = cable.get_node("EndA")
	var b: GrabbablePart = cable.get_node("EndB")
	await _carry_and_drop(a, p1.global_position)
	check("cable: one end in isn't plugged yet", events.is_empty() and not cable.is_plugged())
	await _carry_and_drop(b, p2.global_position)
	check("cable: both ends in says plugged, with both ports", events.size() == 1 and events[0] == ["plugged", p1, p2], events)
	a.grab()
	check("cable: pulling an end out says unplugged, with the ports it joined", events.size() == 2 and events[1] == ["unplugged", p1, p2], events)
	a.global_position = Vector3(0, 0.5, 0.5)
	await _settle()
	a.drop()
	await _settle()
	check("cable: and it is no longer plugged", not cable.is_plugged() and cable.port_a == null and cable.port_b == p2)


func _test_removing_is_not_a_mistake() -> void:
	var mission := Node3D.new()
	# A real mission scene with a removable slot comes in step 5; here, the
	# rule itself: TrainingManager only counts mistakes it is told about, and
	# a zone pulling a part out emits removed, never rejected or blocked.
	var made := await _bench()
	var cable: Node3D = made[1]
	var p1: SnapZone = made[2]
	var bad := [0]
	p1.rejected.connect(func(_z, _p) -> void: bad[0] += 1)
	p1.blocked.connect(func(_z, _p) -> void: bad[0] += 1)
	var a: GrabbablePart = cable.get_node("EndA")
	await _carry_and_drop(a, p1.global_position)
	a.grab()
	await _carry_and_drop(a, p1.global_position)
	check("removing a plug and putting it back counts no mistake", bad[0] == 0 and a.is_installed)
	mission.free()


func _test_link_light_goes_out() -> void:
	var made := await _bench()
	var bench: Node3D = made[0]
	var cable: Node3D = made[1]
	var p1: SnapZone = made[2]
	var p2: SnapZone = made[3]
	var light := MeshInstance3D.new()
	light.set_script(LinkLight)
	light.zones = [NodePath("../Port1"), NodePath("../Port2")] as Array[NodePath]
	bench.add_child(light)
	await _settle()
	var a: GrabbablePart = cable.get_node("EndA")
	await _carry_and_drop(a, p1.global_position)
	await _carry_and_drop(cable.get_node("EndB"), p2.global_position)
	check("link light: green with both ends in", light.is_lit and light.shown_color() == light.on_color)
	a.grab()
	check("link light: dark again once an end is pulled out", not light.is_lit and light.shown_color() == light.off_color)
	light.set_cut(true)
	check("link light: red when the link is marked cut", light.shown_color() == light.cut_color)
	light.set_cut(false)
	a.drop()


# --- Step 3: the devices ------------------------------------------------------

## Each device scene: its kind and its network ports, in order.
const DEVICES := {
	"res://scenes/network/devices/pc.tscn": ["pc", ["Eth0"]],
	"res://scenes/network/devices/mac_mini.tscn": ["pc", ["Eth0"]],
	"res://scenes/network/devices/switch_gs108.tscn": ["switch", ["Port1", "Port2", "Port3", "Port4", "Port5", "Port6", "Port7", "Port8"]],
	"res://scenes/network/devices/router_glinet.tscn": ["router", ["Wan", "Lan1", "Lan2"]],
	"res://scenes/network/devices/server.tscn": ["server", ["Eth0"]],
	"res://scenes/network/devices/wall_jack.tscn": ["internet", ["Jack"]],
}


## A device scene put on its own under the root.
func _device(path: String, id := "dev") -> Node:
	var device: Node = load(path).instantiate()
	device.device_id = id
	await _fresh(device)
	return device


func _test_device_ports() -> void:
	for path in DEVICES:
		var device := await _device(path)
		var want: Array = DEVICES[path][1]
		var names: Array = device.ports().map(func(z) -> String: return String(z.name))
		var label: String = path.get_file().get_basename()
		check("device %s: the script is on a StaticBody3D root" % label, device is StaticBody3D and device.get_script() == NetworkDevice)
		check("device %s: its kind is %s" % [label, DEVICES[path][0]], device.kind == DEVICES[path][0], device.kind)
		check("device %s: its ports are %s" % [label, ", ".join(want)], names == want, names)
		var ok: bool = device.ports().all(func(z) -> bool:
			return z is SnapZone and z.accepts == &"ethernet" and z.get_node_or_null("SnapPoint") != null \
				and z.get_node_or_null("CollisionShape3D") != null)
		check("device %s: every port is an ethernet SnapZone with a SnapPoint" % label, ok)
		var tag := device.get_node_or_null("Label") as Label3D
		check("device %s: its label shows its name" % label, tag != null and tag.text == device.display_name and tag.text != "")


func _test_device_port_ids() -> void:
	var router := await _device("res://scenes/network/devices/router_glinet.tscn", "router")
	check("device: a port's id is device:port in lower case", router.port_id(router.get_node("Wan")) == "router:wan"
		and router.port_id(router.get_node("Lan2")) == "router:lan2")
	check("device: a port is found by its name, any case", router.port("lan1") == router.get_node("Lan1") and router.port("WAN") == router.get_node("Wan"))
	check("device: a port it doesn't have is null", router.port("eth0") == null)
	check("device: ports have names a player can read", router.get_node("Lan1").display_name == "Router LAN 1 port", router.get_node("Lan1").display_name)
	var sw := await _device("res://scenes/network/devices/switch_gs108.tscn", "switch")
	check("device: switch ports read 'port 3'", sw.get_node("Port3").display_name == "Switch port 3", sw.get_node("Port3").display_name)
	check("device: switch port ids run port1 to port8", sw.port_id(sw.get_node("Port8")) == "switch:port8")


func _test_device_port_lights() -> void:
	var sw := await _device("res://scenes/network/devices/switch_gs108.tscn", "switch")
	var all_lit: bool = sw.ports().all(func(z) -> bool: return sw.port_light(z) != null)
	check("device: every switch port has a link light", all_lit)
	var p3: SnapZone = sw.get_node("Port3")
	var light: MeshInstance3D = sw.port_light(p3)
	check("device: lights start dark", not light.is_lit and light.shown_color() == light.off_color)
	sw.set_port_state(p3, "up")
	check("device: a port that is up is green", light.is_lit and light.shown_color() == light.on_color)
	sw.set_port_state(p3, "cut")
	check("device: a cut link is red", light.shown_color() == light.cut_color)
	sw.set_port_state(p3, "off")
	check("device: a port with no cable is dark again", not light.is_lit and not light.is_cut)
	check("device: the other ports didn't change", not sw.port_light(sw.get_node("Port4")).is_lit)


func _test_device_other_slots() -> void:
	var pc := await _device("res://scenes/network/devices/pc.tscn")
	var power := pc.get_node_or_null("Power") as SnapZone
	check("device: a PC has a power socket that isn't a network port", power != null and power.accepts == &"power" and not pc.ports().has(power))
	var mini := await _device("res://scenes/network/devices/mac_mini.tscn")
	var job := mini.get_node_or_null("Job") as SnapZone
	check("device: a Mac mini has a Job slot for work", job != null and job.accepts == &"job" and not mini.ports().has(job))
	var box := mini.get_node("Box") as MeshInstance3D
	check("device: a Mac mini is 0.2 x 0.2 x 0.036 m", (box.mesh as BoxMesh).size.is_equal_approx(Vector3(0.2, 0.036, 0.2)))
	var sw := await _device("res://scenes/network/devices/switch_gs108.tscn")
	check("device: the GS108 is 0.16 x 0.1 x 0.028 m", ((sw.get_node("Box") as MeshInstance3D).mesh as BoxMesh).size.is_equal_approx(Vector3(0.16, 0.028, 0.1)))


func _test_pc_has_a_screen() -> void:
	var pc := await _device("res://scenes/network/devices/pc.tscn")
	var screen: Node = pc.screen()
	check("device: a PC has a monitor screen", screen != null and screen.has_method("show_desktop"))
	screen.show_desktop("PC B found", PackedStringArray())
	check("device: and it can show text", screen.is_on and screen.title == "PC B found")
	var sw := await _device("res://scenes/network/devices/switch_gs108.tscn")
	check("device: a switch has no screen", sw.screen() == null)


func _test_cat6_cable() -> void:
	var cable: Node3D = Cat6Cable.instantiate()
	await _fresh(cable)
	check("cat6 cable: it is Phase 2's cable, with its two plugs", cable.has_signal("plugged") and cable.get_node("EndA") is GrabbablePart and cable.get_node("EndB") is GrabbablePart)
	var plug := (cable.get_node("EndA/Mesh") as MeshInstance3D).mesh as BoxMesh
	check("cat6 cable: its plugs are small enough for switch ports side by side", plug.size.x < 0.018, plug.size)


# --- Step 4: network missions and their goals --------------------------------

## A network mission on its own (no scene), with this goal and graph, to
## check its goal logic without loading a scene.
func _goal_mission(goal: Dictionary, g: NetworkGraphScript) -> Node:
	var m: Node = NetworkMission.new()
	m.config = {"goal": goal}
	m.graph = g
	return m


func _test_goal_connected() -> void:
	var g := _graph({"pc_a": "pc", "pc_b": "pc"})
	var m := _goal_mission({"connected": ["pc_a", "pc_b"]}, g)
	check("goal connected: not met with no cable", not m.goal_met())
	m.note_plugged("pc_a:eth0", "pc_b:eth0")
	check("goal connected: met once a cable joins them", m.goal_met())
	m.note_unplugged("pc_b:eth0", "pc_a:eth0")
	check("goal connected: not met once it is pulled out", not m.goal_met())
	m.free()


func _test_goal_reach() -> void:
	var g := _star()
	g.add_device("router", "router")
	g.add_device("internet", "internet")
	var m := _goal_mission({"reach": "internet", "from": ["pc_a", "pc_b", "pc_c"]}, g)
	m.note_plugged("sw:port8", "router:lan1")
	check("goal reach: not met without the WAN cable", not m.goal_met())
	m.note_plugged("router:lan2", "internet:jack")
	check("goal reach: not met through a LAN port", not m.goal_met())
	m.note_unplugged("router:lan2", "internet:jack")
	m.note_plugged("router:wan", "internet:jack")
	check("goal reach: met with WAN to the jack", m.goal_met())
	m.note_unplugged("pc_b:eth0", "sw:port2")
	check("goal reach: not met when one PC is cut off", not m.goal_met())
	m.free()


func _test_goal_delivered() -> void:
	var m := _goal_mission({"delivered": {"from": "pc_a", "to": "pc_c", "packets": 4}}, _star())
	check("goal delivered: not met before anything arrives", not m.goal_met())
	m.note_delivered("pc_a", "pc_b", 4)
	check("goal delivered: not met by a message to someone else", not m.goal_met())
	m.note_delivered("pc_a", "pc_c", 2)
	check("goal delivered: not met by a shorter message", not m.goal_met())
	m.note_delivered("pc_a", "pc_c", 4)
	check("goal delivered: met by the whole message", m.goal_met())
	m.free()


func _test_goal_cut_then_restore() -> void:
	var g := _graph({"pc_a": "pc", "switch": "switch", "server": "server"})
	var m := _goal_mission({"cut_then_restore": ["switch:port3", "server:eth0"]}, g)
	m.note_plugged("pc_a:eth0", "switch:port1")
	m.note_plugged("switch:port3", "server:eth0")
	m.note_packet_arrived("pc_a", "server")
	check("goal cut_then_restore: packets alone don't meet it", not m.goal_met())
	m.note_unplugged("pc_a:eth0", "switch:port1")
	check("goal cut_then_restore: pulling another cable isn't the cut", not m.was_cut)
	m.note_plugged("pc_a:eth0", "switch:port1")
	m.note_unplugged("server:eth0", "switch:port3")
	check("goal cut_then_restore: pulling the marked cable is", m.was_cut and not m.restored)
	m.note_packet_arrived("pc_a", "server")
	check("goal cut_then_restore: not met while it's out", not m.goal_met())
	m.note_plugged("switch:port5", "server:eth0")
	check("goal cut_then_restore: back in (another port is fine) is restored", m.restored)
	check("goal cut_then_restore: not met until packets get through again", not m.goal_met())
	m.note_packet_arrived("pc_a", "server")
	check("goal cut_then_restore: met once they do", m.goal_met())
	m.free()


func _test_goal_survives_any_single_cut() -> void:
	var ids := ["pc_a", "pc_b", "pc_c", "pc_d"]
	var g := _graph({"pc_a": "pc", "pc_b": "pc", "pc_c": "pc", "pc_d": "pc", "sw1": "switch", "sw2": "switch"})
	g.connect_ports("pc_a:eth0", "sw1:port1")
	g.connect_ports("pc_b:eth0", "sw1:port2")
	g.connect_ports("pc_c:eth0", "sw2:port1")
	g.connect_ports("pc_d:eth0", "sw2:port2")
	var m := _goal_mission({"survives_any_single_cut": ids}, g)
	check("goal redundancy: not met while the switches aren't joined", not m.goal_met())
	m.note_plugged("sw1:port8", "sw2:port8")
	check("goal redundancy: one cable between the switches is a single point of failure", not m.goal_met())
	m.note_plugged("sw1:port7", "sw2:port7")
	check("goal redundancy: a second cable between them meets it", m.goal_met())
	check("goal redundancy: a PC's only cable isn't counted as a cut to survive", g.is_own_cable(g.links[0]) and not g.is_own_cable(g.links[4]))
	m.free()


func _test_registry_checks_between() -> void:
	var r = _registry_with({"goal": {"survives_any_single_cut": ["a", "b"], "between": ["sw1"]}})
	check("registry: between needs two or more devices", r.errors.size() == 1 and r.errors[0].contains("between"), r.errors)


func _test_registry_checks_words() -> void:
	var r = _registry_with({"goal": {"connected": ["a", "b"]}, "words": {"cabel": "link"}})
	check("registry: a word the game doesn't use is an error", r.errors.size() == 1 and r.errors[0].contains("words"), r.errors)


func _test_goal_jobs_done() -> void:
	var m := _goal_mission({"jobs_done": 12, "min_machines": 3}, _star())
	m.job_counts = {"mini_a": 6, "mini_b": 6}
	check("goal jobs: 12 jobs on 2 machines isn't enough machines", not m.goal_met())
	m.job_counts = {"mini_a": 4, "mini_b": 4, "mini_c": 3}
	check("goal jobs: 11 jobs isn't all of them", not m.goal_met())
	m.job_counts = {"mini_a": 4, "mini_b": 4, "mini_c": 4, "mini_d": 0}
	check("goal jobs: 12 jobs on 3 machines meets it", m.goal_met())
	m.free()


func _test_registry_checks_goals() -> void:
	var bad := {
		"no kind": {"what": 1},
		"two kinds": {"connected": ["a", "b"], "reach": "internet", "from": ["a"]},
		"one device": {"connected": ["a"]},
		"reach without from": {"reach": "internet"},
		"no packet count": {"delivered": {"from": "a", "to": "b"}},
		"a device, not a port": {"cut_then_restore": ["switch", "server:eth0"]},
		"jobs as text": {"jobs_done": "twelve"},
	}
	for label in bad:
		var r = _registry_with({"goal": bad[label]})
		check("registry: a goal with %s is an error" % label, r.errors.size() == 1 and r.errors[0].contains(".goal"), r.errors)
	for goal in [{"connected": ["a", "b"]}, {"reach": "internet", "from": ["a"]},
			{"delivered": {"from": "a", "to": "b", "packets": 4}}, {"cut_then_restore": ["s:port3", "srv:eth0"]},
			{"survives_any_single_cut": ["a", "b"]}, {"jobs_done": 12, "min_machines": 3}]:
		var r = _registry_with({"goal": goal})
		check("registry: goal %s reads cleanly" % goal.keys()[0], r.errors.is_empty(), r.errors)


func _test_registry_checks_goal_text() -> void:
	var r = _registry_with({"goal": {"connected": ["a", "b"]}, "goal_hint": ""})
	check("registry: an empty goal_hint is an error", r.errors.size() == 1 and r.errors[0].contains("goal_hint"), r.errors)


## A registry with one small mission, plus `extra` fields on the mission.
func _registry_with(extra: Dictionary, slots := {}) -> Object:
	var m := {"id": "m", "title": "T", "scene": "res://scenes/setup_pc/go_online.tscn", "intro": ["a"], "success": ["b"],
		"scoring": {"full": 100, "per_mistake": 10},
		"parts": {"C/EndA": {"type": "ethernet", "name": "plug"}},
		"slots": slots if not slots.is_empty() else {"P1": {"accepts": "ethernet", "name": "port", "hint": "h"}}}
	m.merge(extra, true)
	var r = ModuleRegistry.new()
	r.read({"modules": [{"id": "net", "title": "Net", "missions": [m]}]})
	return r


func _test_registry_optional_slots() -> void:
	var slots := {}
	for i in 8:
		slots["Switch/Port%d" % (i + 1)] = {"accepts": "ethernet", "name": "port", "hint": "h", "optional": true}
	var r = _registry_with({}, slots)
	check("registry: 8 optional ports with 1 plug is fine (they needn't all be filled)", r.errors.is_empty(), r.errors)
	slots["Switch/Port1"].optional = "yes"
	r = _registry_with({}, slots)
	check("registry: optional must be true or false", r.errors.size() == 1 and r.errors[0].contains("optional"), r.errors)


## Loads Connect to the network (Phase 2) with this registry change to its
## slots, and returns the mission.
func _go_online_with(slot_changes: Dictionary) -> Node3D:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	for module in data.modules:
		for m in module.missions:
			if m.id == "go_online":
				for path in slot_changes:
					m.slots[path].merge(slot_changes[path], true)
	var r = ModuleRegistry.new()
	r.read(data)
	manager.use_registry(r)
	return await _fresh(GoOnline.instantiate())


func _test_optional_slot_is_not_needed() -> void:
	var mission := await _go_online_with({"Router/Lan1": {"optional": true}})
	check("mission: an optional slot isn't on the list of slots to fill", mission.goals.size() == 1 and mission.zones.size() == 3, mission.goals.size())
	mission.get_node("Room/MouseGrabber").part_grabbed.emit(null)
	var plug: GrabbablePart = mission.get_node("EthernetCable/EndA")
	await _carry_and_drop(plug, mission.get_node("Tower/Ethernet/CollisionShape3D").global_position)
	check("mission: so it finishes once the other slot is filled", manager.state == manager.State.SUCCESS, manager.state)


func _test_old_mission_finishes_the_old_way() -> void:
	var mission := await _go_online_with({})
	check("old mission: no goal, both slots to fill", not mission.config.has("goal") and mission.goals.size() == 2)
	mission.get_node("Room/MouseGrabber").part_grabbed.emit(null)
	await _carry_and_drop(mission.get_node("EthernetCable/EndA"), mission.get_node("Tower/Ethernet/CollisionShape3D").global_position)
	check("old mission: one slot filled isn't done", manager.state == manager.State.ACTIVE)
	await _carry_and_drop(mission.get_node("EthernetCable/EndB"), mission.get_node("Router/Lan1/CollisionShape3D").global_position)
	check("old mission: both filled finishes it", manager.state == manager.State.SUCCESS)


func _test_goal_mission_ignores_full_slots() -> void:
	# The same mission with a goal: its slots being full no longer ends it.
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	for module in data.modules:
		for m in module.missions:
			if m.id == "go_online":
				m.goal = {"connected": ["pc_a", "pc_b"]}
	var r = ModuleRegistry.new()
	r.read(data)
	manager.use_registry(r)
	var mission: Node3D = await _fresh(GoOnline.instantiate())
	mission.get_node("Room/MouseGrabber").part_grabbed.emit(null)
	await _carry_and_drop(mission.get_node("EthernetCable/EndA"), mission.get_node("Tower/Ethernet/CollisionShape3D").global_position)
	await _carry_and_drop(mission.get_node("EthernetCable/EndB"), mission.get_node("Router/Lan1/CollisionShape3D").global_position)
	check("goal mission: full slots don't finish a mission with a goal", manager.state == manager.State.ACTIVE, manager.state)


func _test_cable_start_ports() -> void:
	var bench := Node3D.new()
	bench.name = "Bench"
	var cable := Cable.instantiate()
	cable.end_a_position = Vector3(-0.2, 0.0, 0.0)
	cable.end_b_position = Vector3(0.2, 0.0, 0.0)
	cable.start_ports = [NodePath("../Port1"), NodePath("../Port2")] as Array[NodePath]
	bench.add_child(cable)
	await _fresh(bench)
	for end_name in ["EndA", "EndB"]:
		(cable.get_node(end_name) as GrabbablePart).part_type = &"ethernet"
	var p1 := _port(bench, "Port1", "ethernet", Vector3(-0.1, 0.0, -0.3))
	var p2 := _port(bench, "Port2", "ethernet", Vector3(0.1, 0.0, -0.3))
	var events := []
	cable.plugged.connect(func(_c, x, y) -> void: events.append([x, y]))
	await _settle()
	cable.plug_in_start_ports()
	check("start ports: a cable can start plugged in", cable.is_plugged() and p1.installed_part == cable.get_node("EndA") and p2.installed_part == cable.get_node("EndB"))
	check("start ports: and says so, like a player plugging it", events == [[p1, p2]], events)
	var a: GrabbablePart = cable.get_node("EndA")
	a.grab()
	a.global_position = Vector3(-0.3, 0.0, 0.2)
	a.drop()
	check("start ports: pulled out and let go, a plug goes to where it started on the table", not a.is_installed and a.global_position.is_equal_approx(Vector3(-0.2, 0, 0)), a.global_position)


## Moving tiles about never puts one inside another, and a row has no gap.
func _test_tiles_never_share_a_place() -> void:
	var mission := await _mission(DISTRIBUTE)
	var row: SnapZone = mission.get_node("MiniA/Job")
	var spots := func() -> Array: return row.installed_parts.map(func(p) -> float: return snappedf((row.snap_transform().affine_inverse() * p.global_position).x / row.stack_spacing, 0.01))
	for n in [1, 2, 3]:
		await _plug(mission, "Tiles/Tile%d" % n, "MiniA/Job")
	await _drag(mission, "Tiles/Tile1", Vector3(-0.05, 0.9, 0.24))
	check("a tile taken off the front: the others move up", spots.call() == [0.0, 1.0], spots.call())
	await _plug(mission, "Tiles/Tile1", "MiniA/Job")
	check("put back, it has a place of its own", spots.call() == [0.0, 1.0, 2.0], spots.call())
	await _plug(mission, "Tiles/Tile2", "MiniB/Job")
	await _plug(mission, "Tiles/Tile4", "MiniA/Job")
	check("so does the next one after a tile has moved to another machine", spots.call() == [0.0, 1.0, 2.0], spots.call())
	var order: Array = row.installed_parts.duplicate()
	var front: GrabbablePart = order[0]
	front.grab()
	front.cancel_grab()
	check("a click on a tile leaves the row as it was", row.installed_parts == order and spots.call() == [0.0, 1.0, 2.0], spots.call())


## A slot with no room left says so, and trying it isn't a mistake.
func _test_a_full_slot_says_so() -> void:
	var mission := await _mission(DISTRIBUTE)
	for n in [1, 2, 3, 4, 5]:
		await _plug(mission, "Tiles/Tile%d" % n, "MiniA/Job")
	check("a fifth tile on a machine that takes four goes home, and the panel says why",
		mission.get_node("MiniA/Job").installed_parts.size() == 4 and not mission.get_node("Tiles/Tile5").is_installed
			and "No room left: the %s takes 4." % mission.get_node("MiniA/Job").display_name in mission.panel.text(), mission.panel.text())
	await _drag(mission, "CableD/EndB", _over(mission, "Switch/Port1"))
	check("a plug on a port in use is told the same", not mission.get_node("CableD/EndB").is_installed and "takes 1." in mission.panel.text(), mission.panel.text())
	check("and neither is a mistake", manager.mistakes == 0, manager.mistakes)


## A plug that started in its port, pulled out and let go over nothing, lies
## somewhere the player can see it's out and can pick it up again: not in front
## of its port as if it were still in, and not behind a device.
func _test_a_pulled_plug_lies_in_the_open() -> void:
	for full_id in ["build_network.router", "build_network.send_packets", "build_network.interrupt", "build_network.redundancy",
			"build_network.distribute", "build_network.pi_cluster", "cloud_internet.follow_a_packet", "cloud_internet.addresses_dns",
			"cloud_internet.routing", "cloud_parallel.rebuild_route", "cloud_parallel.split_job"]:
		var mission := await _mission(manager.registry.mission(full_id).scene)
		var grabber = mission.get_node("Room/MouseGrabber")
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		manager.note_grab()
		var bad := []
		for part: GrabbablePart in mission.parts:
			if not part.is_installed or not part.can_grab():
				continue
			part.grab()
			part.global_position = Vector3(0.0, 1.6, 0.2)
			part.drop()
			await _settle(2)
			var where := str(mission.get_path_to(part))
			if part.is_installed:
				bad.append(where + " is in a port")
				continue
			for zone in mission.zones:
				if zone.accepts == part.part_type and zone.snap_transform().origin.distance_to(part.global_position) < 0.05:
					bad.append("%s looks plugged into %s" % [where, mission.get_path_to(zone)])
			for other in mission.parts:
				if other != part and other.global_position.distance_to(part.global_position) < 0.015:
					bad.append("%s lies in %s" % [where, mission.get_path_to(other)])
			if grabber.part_at(camera.unproject_position((part.get_node("CollisionShape3D") as Node3D).global_position)) != part:
				bad.append(where + " can't be picked up")
		check("%s: every pulled plug lies loose, in the open" % full_id, bad.is_empty(), "; ".join(bad))


## Clicking a plug isn't pulling it out: in Interrupt a connection the cable has
## to be dragged out, and it takes no click for cut and restored.
func _test_a_click_does_not_unplug() -> void:
	var mission := await _mission("res://scenes/network/interrupt.tscn")
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	var plug: GrabbablePart = mission.get_node("MarkedCable/EndA")
	var port: SnapZone = plug.installed_zone
	var came_out := [0]
	mission.get_node("MarkedCable").unplugged.connect(func(_c, _a, _b) -> void: came_out[0] += 1)
	var at := camera.unproject_position((plug.get_node("CollisionShape3D") as Node3D).global_position)
	grabber.try_grab_at(at)
	grabber.carry_to(at + Vector2(0.1, 0.1))
	grabber.release()
	check("interrupt: a click on the marked cable leaves it in",
		came_out[0] == 0 and plug.installed_zone == port and not plug.is_held and not mission.was_cut, [came_out[0], mission.was_cut])
	await _drag(mission, "MarkedCable/EndA", Vector3(0.1, 0.9, 0.25))
	check("interrupt: dragged away, it's out", came_out[0] == 1 and not plug.is_installed and mission.was_cut and not mission.restored)


func _test_redundancy_shows_two_cables() -> void:
	var mission := await _mission("res://scenes/network/redundancy.tscn")
	mission.cut_step_s = 0.0
	await _plug(mission, "Spare/EndA", "Sw1/Port7")
	await _plug(mission, "Spare/EndB", "Sw2/Port6")
	var gap: float = mission.get_node("Spare").wire_point(0.5).distance_to(mission.get_node("Link").wire_point(0.5))
	check("the second path is a second line, not hidden on the first", mission.get_node("Spare").is_plugged() and gap >= 0.02, gap)


# --- Step 5: missions 1-3 -----------------------------------------------------

const MISSIONS_1_3 := {
	"build_network.connect_two": "res://scenes/network/connect_two.tscn",
	"build_network.switch": "res://scenes/network/switch.tscn",
	"build_network.router": "res://scenes/network/router.tscn",
}


## Loads a network mission scene and returns it.
func _mission(path: String) -> Node3D:
	return await _fresh(load(path).instantiate())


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
	if grabber.try_grab_at(camera.unproject_position(middle)) != part:
		check("pressing on %s through the camera picks it up" % part_path, false)
		return
	grabber.carry_to(camera.unproject_position(to))
	await _settle()
	grabber.release()
	await _settle()


## Drags a plug into a slot.
func _plug(mission: Node3D, part_path: String, slot_path: String) -> void:
	await _drag(mission, part_path, _over(mission, slot_path))


func _test_build_network_is_in_the_registry() -> void:
	var r = ModuleRegistry.load_from()
	check("registry: data/modules.json still loads cleanly", r.errors.is_empty(), r.errors)
	var module: Dictionary = {}
	for m in r.modules:
		if m.id == "build_network":
			module = m
	check("registry: there is a Build a Network module in Computer", module.get("title") == "Build a Network" and module.get("category") == "computer", module)
	for id in MISSIONS_1_3:
		var m: Dictionary = r.mission(id)
		check("registry: %s has its scene, a goal and the usual scoring" % id, m.get("scene") == MISSIONS_1_3[id]
			and m.has("goal") and m.scoring.full == 100 and m.scoring.per_mistake == 10 and m.difficulty == "Beginner", m.get("scene"))


func _test_network_scenes_load() -> void:
	for id in MISSIONS_1_3:
		var mission := await _mission(MISSIONS_1_3[id])
		check("%s: the scene loads with no problems" % id, mission.problems.is_empty(), mission.problems)
		check("%s: every port is an optional slot" % id, mission.goals.is_empty() and mission.zones.size() > 0)
		check("%s: it starts in Intro, not finished" % id, manager.state == manager.State.INTRO and not mission.finished)


## Every mission with a goal: once the intro is gone, a hint still says how.
func _test_goal_missions_keep_a_hint() -> void:
	var none := []
	var too_tall := []
	for id in manager.registry.missions:
		var m: Dictionary = manager.registry.mission(id)
		if not m.has("goal"):
			continue
		var mission := await _mission(m.scene)
		mission.get_node("Room/MouseGrabber").part_grabbed.emit(null)
		if not mission.panel.hint_showing() or mission.panel.hint == "":
			none.append(id)
		await process_frame
		if mission.panel.overflows():
			too_tall.append(id)
	check("goal missions: after the first grab the panel still has a hint, in all of them", none.is_empty(), none)
	check("goal missions: and it fits on the panel", too_tall.is_empty(), too_tall)


func _test_connect_two() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.connect_two"])
	var screen: Node = mission.devices.pc_a.screen()
	check("connect two: PC A's screen starts not connected", screen.is_on and "not connected" in "\n".join(screen.lines), screen.lines)
	await _plug(mission, "Cable/EndA", "PcA/Eth0")
	check("connect two: one end in doesn't finish it", manager.state == manager.State.ACTIVE and mission.graph.links.is_empty())
	await _plug(mission, "Cable/EndB", "PcB/Eth0")
	check("connect two: both ends in joins the PCs", mission.graph.path("pc_a", "pc_b") == ["pc_a", "pc_b"])
	check("connect two: and finishes the mission", manager.state == manager.State.SUCCESS and manager.score == 100, manager.state)
	var light_a: MeshInstance3D = mission.devices.pc_a.port_light(mission.get_node("PcA/Eth0"))
	var light_b: MeshInstance3D = mission.devices.pc_b.port_light(mission.get_node("PcB/Eth0"))
	check("connect two: both link lights are green", light_a.is_lit and light_b.is_lit and light_a.shown_color() == light_a.on_color)
	check("connect two: PC A's screen says PC B found", screen.lines.has("PC B found"), screen.lines)


func _test_first_end_asks_for_the_other() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.connect_two"])
	await _plug(mission, "Cable/EndA", "PcA/Eth0")
	check("connect two: after one end, the panel asks for the other", "Now plug in the other end" in mission.panel.text(), mission.panel.text())


func _test_connect_two_power_socket_is_a_mistake() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.connect_two"])
	await _plug(mission, "Cable/EndA", "PcA/Power")
	check("connect two: Ethernet into the power socket is turned away", not mission.get_node("Cable/EndA").is_installed)
	check("connect two: and is a mistake", manager.mistakes == 1, manager.mistakes)
	check("connect two: the panel says where it goes", "\n".join(mission.panel.lines).contains("LAN port"), mission.panel.lines)


func _test_unplugging_in_a_mission() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.switch"])
	await _plug(mission, "CableA/EndA", "PcA/Eth0")
	await _plug(mission, "CableA/EndB", "Switch/Port4")
	var light: MeshInstance3D = mission.devices.switch.port_light(mission.get_node("Switch/Port4"))
	check("unplug: the switch port is lit once PC A is cabled to it", light.is_lit and mission.graph.links.size() == 1)
	await _drag(mission, "CableA/EndB", Vector3(0.3, 0.9, 0.3))
	check("unplug: pulling the plug out takes the link away", mission.graph.links.is_empty() and not mission.get_node("CableA/EndB").is_installed)
	check("unplug: the port's light goes dark", not light.is_lit)
	check("unplug: and it isn't a mistake", manager.mistakes == 0, manager.mistakes)
	check("unplug: PC A's screen is not connected again", "not connected" in "\n".join(mission.devices.pc_a.screen().lines))


func _test_switch_any_ports() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.switch"])
	var plan := [["CableA", "PcA/Eth0", "Switch/Port2"], ["CableB", "PcB/Eth0", "Switch/Port5"], ["CableC", "PcC/Eth0", "Switch/Port8"]]
	for i in plan.size():
		await _plug(mission, plan[i][0] + "/EndA", plan[i][1])
		await _plug(mission, plan[i][0] + "/EndB", plan[i][2])
		if i == 1:
			check("switch: two PCs on the switch isn't all three", manager.state == manager.State.ACTIVE and mission.graph.path("pc_a", "pc_b").size() == 3)
	check("switch: any three ports join all three PCs", mission.graph.all_connected(["pc_a", "pc_b", "pc_c"]))
	check("switch: and that finishes it", manager.state == manager.State.SUCCESS and manager.score == 100, manager.state)
	check("switch: PC B finds the other two", mission.devices.pc_b.screen().lines.has("PC A, PC C found"), mission.devices.pc_b.screen().lines)
	check("switch: the panel ticks the goal", "\n".join(mission.panel.lines).contains("Mission complete") or mission.panel.title == "Mission complete!", mission.panel.title)


func _test_router_starts_cabled() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.router"])
	check("router: the PCs start cabled to the switch", mission.graph.links.size() == 3 and mission.graph.all_connected(["pc_a", "pc_b", "pc_c"]))
	check("router: their switch ports start lit", mission.devices.switch.port_light(mission.get_node("Switch/Port1")).is_lit)
	check("router: but nobody reaches the internet", mission.graph.path("pc_a", "internet").is_empty())
	check("router: and starting cabled is no mistake and doesn't start the clock", manager.mistakes == 0 and manager.state == manager.State.INTRO)


func _test_router_list_reads_well() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.router"])
	mission._show_checklist("")
	check("router: the steps say the internet", "PC A reaches the internet" in mission.panel.text(), mission.panel.text())


func _test_router_wan_lan_swapped() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.router"])
	await _plug(mission, "InternetCable/EndA", "Router/Lan1")
	check("router: the internet cable into a LAN port is turned away", not mission.get_node("InternetCable/EndA").is_installed and manager.mistakes == 1, manager.mistakes)
	check("router: with LAN's hint", "\n".join(mission.panel.lines).contains("LAN is your side"), mission.panel.lines)
	await _plug(mission, "Uplink/EndA", "Router/Wan")
	check("router: the switch's cable into WAN is turned away too", not mission.get_node("Uplink/EndA").is_installed and manager.mistakes == 2, manager.mistakes)
	check("router: with WAN's hint", "\n".join(mission.panel.lines).contains("WAN goes out to the internet"), mission.panel.lines)
	await _plug(mission, "InternetCable/EndA", "Switch/Port6")
	check("router: and the internet cable into the switch", manager.mistakes == 3, manager.mistakes)


func _test_router_perfect_run() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.router"])
	await _plug(mission, "Uplink/EndA", "Switch/Port8")
	await _plug(mission, "Uplink/EndB", "Router/Lan1")
	check("router: switch to LAN isn't online yet", manager.state == manager.State.ACTIVE)
	await _plug(mission, "InternetCable/EndA", "Jack/Jack")
	await _plug(mission, "InternetCable/EndB", "Router/Wan")
	check("router: every PC reaches the internet", ["pc_a", "pc_b", "pc_c"].all(func(id) -> bool: return mission.graph.path(id, "internet").size() == 4))
	check("router: and the mission is done, with no mistakes", manager.state == manager.State.SUCCESS and manager.score == 100, manager.score)
	check("router: the PCs' screens say they're online", mission.devices.pc_c.screen().lines.has("Internet: online"), mission.devices.pc_c.screen().lines)


# --- Step 6: packets you can see ----------------------------------------------

const SEND_PACKETS := "res://scenes/network/send_packets.tscn"


## Loads Send data and watch the packets, with its packets stepped by hand.
func _packets_mission() -> Node3D:
	var mission := await _mission(SEND_PACKETS)
	mission.flow.set_process(false)
	return mission


## Steps the packets until `done` is true or `seconds` of game time pass.
func _run_flow(flow: Node, done: Callable, seconds := 30.0, dt := 0.05) -> void:
	var t := 0.0
	while t < seconds and not done.call():
		flow.step(dt)
		t += dt


func _test_packet_is_cheap() -> void:
	var packet: Node = load("res://scenes/network/packet.tscn").instantiate()
	check("packet: a plain Node3D with no physics", packet.get_class() == "Node3D" and packet.find_children("*", "PhysicsBody3D", true, false).is_empty())
	var looks := packet.find_children("*", "MeshInstance3D", true, false)
	check("packet: the same envelope as in the Cloud missions, one small mesh", looks.size() == 1
		and packet.get_node("Mesh/Model").scene_file_path == "res://models/cloud/cloud_packet.glb"
		and (looks[0].mesh.get_aabb().size * packet.get_node("Mesh/Model").scale).length() < 0.05, looks)
	packet.free()


func _test_send_packets_scene() -> void:
	var mission := await _packets_mission()
	check("send packets: the scene loads with no problems", mission.problems.is_empty(), mission.problems)
	check("send packets: it has packets", mission.flow != null and mission.flow.mission == mission)
	check("send packets: the PCs start cabled to the switch", mission.graph.all_connected(["pc_a", "pc_b", "pc_c"]))
	check("send packets: the registry says the message goes to PC C in 4 packets", mission.config.parts.Message.to == "pc_c" and mission.config.parts.Message.packets == 4)
	await _drag(mission, "Message", _over(mission, "PcA/Outbox"))
	check("send packets: dropping the card in PC A's Outbox sends 4 packets", mission.flow.live.size() == 4, mission.flow.live.size())
	check("send packets: PC A's screen says they are on their way", mission.devices.pc_a.screen().lines.has("To PC C: 0 of 4 packets arrived"), mission.devices.pc_a.screen().lines)
	await _run_flow(mission.flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("send packets: once all 4 arrive the mission is done", manager.state == manager.State.SUCCESS and manager.score == 100, manager.state)
	var screen: Node = mission.devices.pc_c.screen()
	check("send packets: PC C's screen shows them in order", screen.lines.has("In order: 1, 2, 3, 4"), screen.lines)
	check("send packets: and then the message", screen.lines.has('"Hello from PC A!"') and screen.title == "From PC A", screen.lines)
	check("send packets: no packets are left on the cables", mission.flow.live.is_empty() and mission.flow.get_child_count() == 0)


func _test_packets_follow_the_path() -> void:
	var mission := await _packets_mission()
	var flow: Node = mission.flow
	flow.pause_s = 0.0
	flow.delay_spread = 0.0
	flow.send("pc_a", "pc_c", 1, "hi")
	var p: Dictionary = flow.live[0]
	var stops := ["pc_a"]
	var on_cable := true
	for i in 400:
		if flow.live.is_empty():
			break
		flow.step(0.02)
		if flow.live.is_empty():
			break
		if stops.back() != p.at:
			stops.append(p.at)
		if p.at == "pc_a" and p.dist > 0.04 and p.length - p.dist > 0.04:
			# On the first cable, the packet sits on its wire.
			on_cable = on_cable and _off_the_wire(mission, p) < 0.013
	stops.append("pc_c")
	check("packets: a packet goes hop by hop along path()", stops == mission.graph.path("pc_a", "pc_c"), stops)
	check("packets: it moves along the cable's line", on_cable)
	check("packets: and arrives", flow.arrived_count("pc_a", "pc_c") == 1)


## How far a packet is from the wire of the cable it's on (meters).
func _off_the_wire(mission: Node3D, p: Dictionary) -> float:
	for cable in mission.cables:
		if not cable.is_plugged() or not [mission.zone_of[p.link.a], mission.zone_of[p.link.b]].has(cable.port_a) \
				or not [mission.zone_of[p.link.a], mission.zone_of[p.link.b]].has(cable.port_b):
			continue
		var nearest := INF
		for i in 200:
			nearest = minf(nearest, p.node.global_position.distance_to(
				Geometry3D.get_closest_point_to_segment(p.node.global_position, cable.wire_point(i / 200.0), cable.wire_point((i + 1) / 200.0))))
		return nearest
	return INF


## Wires bend, and packets go along the bend, both ways round a cable, without
## a jump where they get on and off.
func _test_packets_ride_the_wires() -> void:
	for scene in [SEND_PACKETS, INTERRUPT, REDUNDANCY, "res://scenes/cloud/follow_a_packet.tscn", "res://scenes/cloud/rebuild_route.tscn"]:
		var mission := await _mission(scene)
		var flow: Node = mission.flow
		flow.set_process(false)
		flow.stop_streams()
		flow.delay_spread = 0.0
		flow.pause_s = 0.0
		var senders: Array = {SEND_PACKETS: ["pc_a", "pc_c"], INTERRUPT: ["pc_a", "server"], REDUNDANCY: ["pc_a", "pc_c"]}.get(scene, ["laptop", "server"])
		mission.finished = true  # no test of the cuts while we measure
		if scene == REDUNDANCY:  # by the spare cable, which bows the most
			manager.note_grab()
			await _plug(mission, "Spare/EndA", "Sw1/Port7")
			await _plug(mission, "Spare/EndB", "Sw2/Port6")
			mission.graph.set_link_up("sw1:port8", "sw2:port1", false)
		for i in 3000:  # the ones already on their way
			if flow.live.is_empty() and flow.queued.is_empty():
				break
			flow.step(0.05)
		var off := 0.0
		var jump := 0.0
		var rode := {}
		for way in [senders, [senders[1], senders[0]]]:
			var arrived: int = flow.arrived_count(way[0], way[1])
			flow.send(way[0], way[1], 1, "hi")
			var before: Vector3 = flow.live[0].node.global_position
			var was_on := ""
			for i in 3000:
				flow.step(0.01)
				if flow.live.is_empty():
					break
				var p: Dictionary = flow.live[0]
				# Inside a device it does go from one port to another at once.
				var on: String = p.link.a if not p.link.is_empty() else was_on
				if on == was_on or (was_on == "" and mission.devices[p.from].ports().size() == 1):
					jump = maxf(jump, before.distance_to(p.node.global_position))
				before = p.node.global_position
				was_on = on
				if not p.link.is_empty() and p.dist > 0.04 and p.length - p.dist > 0.04:
					rode[p.link.a + ">" + p.link.b] = true
					off = maxf(off, _off_the_wire(mission, p))
			check("%s: a packet gets from %s to %s" % [mission.name, way[0], way[1]], flow.live.is_empty() and flow.arrived_count(way[0], way[1]) == arrived + 1)
		check("%s: packets ride on the wires, bend and all" % mission.name, off < 0.013 and rode.size() >= 4, "%.0f mm off, %s" % [off * 1000.0, rode.keys()])
		check("%s: and never jump" % mission.name, jump < flow.speed * 0.01 * 3.0, "%.0f mm in one step" % (jump * 1000.0))


func _test_packets_reordered() -> void:
	var mission := await _packets_mission()
	var flow: Node = mission.flow
	flow.next_delays = [0.6, 0.0, 0.4, 0.2]
	var order := []
	flow.packet_arrived.connect(func(_f, _t, i) -> void: order.append(i))
	await _drag(mission, "Message", _over(mission, "PcA/Outbox"))
	await _run_flow(flow, func() -> bool: return order.size() == 4)
	check("packets: with different start delays they arrive out of order", order == [2, 4, 3, 1], order)
	check("packets: PC C puts them back in order", mission.devices.pc_c.screen().lines.has("In order: 1, 2, 3, 4"))
	check("packets: and lists them as they came", mission.devices.pc_c.screen().lines.has("Arrived: 2, 4, 3, 1"), mission.devices.pc_c.screen().lines)
	var halfway := await _packets_mission()
	halfway.flow.next_delays = [0.0, 0.0, 0.0, 10.0]
	await _drag(halfway, "Message", _over(halfway, "PcA/Outbox"))
	await _run_flow(halfway.flow, func() -> bool: return halfway.flow.arrived_count("pc_a", "pc_c") == 3)
	check("packets: with one still missing, its place is a gap", halfway.devices.pc_c.screen().lines.has("In order: 1, 2, 3, _"), halfway.devices.pc_c.screen().lines)
	check("packets: and the mission isn't done yet", manager.state == manager.State.ACTIVE)


func _test_packets_pause_at_switch() -> void:
	var mission := await _packets_mission()
	var flow: Node = mission.flow
	flow.delay_spread = 0.0
	flow.send("pc_a", "pc_c", 1, "hi")
	var p: Dictionary = flow.live[0]
	await _run_flow(flow, func() -> bool: return p.at == "switch", 30.0, 0.01)
	check("packets: a packet waits a moment at the switch", p.at == "switch" and p.wait > 0.0, p.wait)


func _test_packet_cap() -> void:
	var mission := await _packets_mission()
	var flow: Node = mission.flow
	flow.send("pc_a", "pc_c", 20, "one")
	flow.send("pc_b", "pc_c", 15, "two")
	check("packet cap: no more than 20 on the cables at once", flow.live.size() == 20 and flow.queued.size() == 15)
	var most := [0]
	await _run_flow(flow, func() -> bool:
		most[0] = maxi(most[0], flow.get_child_count())
		return flow.arrived_count("pc_b", "pc_c") == 15, 120.0)
	check("packet cap: the rest wait their turn, and everything arrives", flow.arrived_count("pc_a", "pc_c") == 20 and flow.arrived_count("pc_b", "pc_c") == 15)
	check("packet cap: never more than 20 packet meshes", flow.peak <= 20 and most[0] <= 20, [flow.peak, most[0]])


func _test_message_needs_the_outbox() -> void:
	var mission := await _packets_mission()
	await _drag(mission, "Message", _over(mission, "PcB/Eth0"))
	check("message: a card dropped on a LAN port is turned away", not mission.get_node("Message").is_installed and manager.mistakes == 1)
	check("message: and nothing is sent", mission.flow.live.is_empty())


func _test_registry_checks_messages() -> void:
	var r = _registry_with({"parts": {"C/EndA": {"type": "ethernet", "name": "plug"}, "Card": {"type": "message", "name": "card", "packets": 4}}})
	check("registry: a message card needs who it goes to", r.errors.size() == 1 and r.errors[0].contains('"to"'), r.errors)
	r = _registry_with({"parts": {"C/EndA": {"type": "ethernet", "name": "plug"}, "Card": {"type": "message", "name": "card", "to": "pc_c", "packets": 50}}})
	check("registry: a message card has 1 to 20 packets", r.errors.size() == 1 and r.errors[0].contains("packets"), r.errors)


# --- Step 7: interrupt a connection, add redundancy ---------------------------

const INTERRUPT := "res://scenes/network/interrupt.tscn"
const REDUNDANCY := "res://scenes/network/redundancy.tscn"


func _interrupt_mission() -> Node3D:
	var mission := await _mission(INTERRUPT)
	mission.flow.set_process(false)
	mission.flow.next_delays = []
	mission.flow.delay_spread = 0.0
	return mission


func _test_interrupt_scene() -> void:
	var mission := await _interrupt_mission()
	check("interrupt: the scene loads with no problems", mission.problems.is_empty(), mission.problems)
	check("interrupt: everything starts cabled", mission.graph.path("pc_a", "server") == ["pc_a", "switch", "server"])
	check("interrupt: packets are flowing from PC A to the server", mission.flow.streams.size() == 1)
	await _run_flow(mission.flow, func() -> bool: return mission.flow.arrived_count("pc_a", "server") >= 2)
	check("interrupt: and arriving", mission.flow.arrived_count("pc_a", "server") >= 2)
	check("interrupt: PC A's screen counts them", "\n".join(mission.devices.pc_a.screen().lines).contains("Packets arrived"), mission.devices.pc_a.screen().lines)


func _test_interrupt_cut_and_restore() -> void:
	var mission := await _interrupt_mission()
	var flow: Node = mission.flow
	await _run_flow(flow, func() -> bool: return flow.arrived_count("pc_a", "server") >= 1)
	await _drag(mission, "MarkedCable/EndB", Vector3(0.3, 0.9, 0.3))
	check("interrupt: the marked cable is out", mission.was_cut and mission.graph.path("pc_a", "server").is_empty())
	var light: MeshInstance3D = mission.devices.switch.port_light(mission.get_node("Switch/Port3"))
	check("interrupt: its link light turns red", light.shown_color() == light.cut_color)
	var before: int = flow.arrived_count("pc_a", "server")
	await _run_flow(flow, func() -> bool: return false, 6.0)
	check("interrupt: no packets get through while it's out", flow.arrived_count("pc_a", "server") == before, [before, flow.arrived_count("pc_a", "server")])
	check("interrupt: they wait at the switch", flow.live.any(func(p) -> bool: return p.at == "switch" and p.stuck))
	check("interrupt: PC A's screen says Connection lost", mission.devices.pc_a.screen().lines.has("Connection lost"), mission.devices.pc_a.screen().lines)
	check("interrupt: and no more than 20 packets pile up", flow.live.size() + flow.queued.size() <= 20)
	check("interrupt: not done while it's out", manager.state == manager.State.ACTIVE)
	await _plug(mission, "MarkedCable/EndB", "Server/Eth0")
	check("interrupt: plugged back in, the link is restored and green", mission.restored and light.is_lit and light.shown_color() == light.on_color)
	await _run_flow(flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("interrupt: the packets resume, and that finishes it", flow.arrived_count("pc_a", "server") > before and manager.state == manager.State.SUCCESS)
	check("interrupt: pulling a cable out wasn't a mistake", manager.score == 100, manager.score)
	check("interrupt: the flow stops when the mission is done", flow.streams.is_empty())


## What the sounds listen to: the path going and coming back, once each.
func _test_a_lost_path_is_announced() -> void:
	var mission := await _interrupt_mission()
	var flow: Node = mission.flow
	var heard := []
	for what in ["path_lost", "path_back"]:
		if flow.has_signal(what):
			flow.connect(what, func(from_id: String) -> void: heard.append([what, from_id]))
	await _run_flow(flow, func() -> bool: return flow.arrived_count("pc_a", "server") >= 1)
	check("interrupt: nothing is announced while packets get through", heard.is_empty(), heard)
	await _drag(mission, "MarkedCable/EndB", Vector3(0.3, 0.9, 0.3))
	await _run_flow(flow, func() -> bool: return false, 8.0)
	check("interrupt: with the cable out, PC A's lost path is announced once", heard == [["path_lost", "pc_a"]], heard)
	await _plug(mission, "MarkedCable/EndB", "Server/Eth0")
	await _run_flow(flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("interrupt: back in, so is the way back", heard == [["path_lost", "pc_a"], ["path_back", "pc_a"]], heard)


func _test_stuck_packets_wait_in_line() -> void:
	var mission := await _interrupt_mission()
	var flow: Node = mission.flow
	await _run_flow(flow, func() -> bool: return flow.arrived_count("pc_a", "server") >= 1)
	await _drag(mission, "MarkedCable/EndB", Vector3(0.3, 0.9, 0.3))
	await _run_flow(flow, func() -> bool: return false, 8.0)
	var stuck: Array = flow.live.filter(func(p) -> bool: return p.stuck)
	var closest := 1.0
	for i in stuck.size():
		for j in range(i + 1, stuck.size()):
			closest = minf(closest, stuck[i].node.global_position.distance_to(stuck[j].node.global_position))
	check("interrupt: stuck packets wait in a line, not as one cube", stuck.size() >= 3 and closest > 0.018, [stuck.size(), closest])
	check("interrupt: PC A stops sending once a few are stuck", flow.live.size() + flow.queued.size() <= 8, flow.live.size() + flow.queued.size())
	var at_switch: Array = stuck.filter(func(p) -> bool: return p.at == "switch")
	var port3: Vector3 = mission.zone_of["switch:port3"].snap_transform().origin
	check("interrupt: at the switch they wait at the port the cable came out of", not at_switch.is_empty()
		and at_switch.all(func(p) -> bool: return absf(p.node.global_position.x - port3.x) < 0.005), at_switch.map(func(p) -> Vector3: return p.node.global_position - port3))
	await _plug(mission, "MarkedCable/EndB", "Server/Eth0")
	var together := 0
	for i in 200:
		flow.step(0.05)
		var riding: Array = flow.live.filter(func(p) -> bool: return p.dist > 0.0)
		for a in riding:
			for b in riding:
				if a.index < b.index and a.node.global_position.distance_to(b.node.global_position) < 0.018:
					together += 1
	check("interrupt: plugged back in, they leave one after another", together == 0, together)


func _test_interrupt_other_cable_is_not_the_cut() -> void:
	var mission := await _interrupt_mission()
	await _drag(mission, "CableB/EndB", Vector3(0.0, 0.9, 0.3))
	check("interrupt: pulling PC B's cable isn't the marked one", not mission.was_cut)
	var light: MeshInstance3D = mission.devices.switch.port_light(mission.get_node("Switch/Port2"))
	check("interrupt: its light just goes dark, not red", not light.is_lit and not light.is_cut)


func _test_interrupt_list_matches_the_network() -> void:
	var mission := await _interrupt_mission()
	var flow: Node = mission.flow
	await _run_flow(flow, func() -> bool: return flow.arrived_count("pc_a", "server") >= 1)
	await _drag(mission, "MarkedCable/EndB", Vector3(0.3, 0.9, 0.3))
	await _plug(mission, "MarkedCable/EndB", "Server/Eth0")
	check("interrupt: plugged back in, that step is ticked", "[x] Plug it back in" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "MarkedCable/EndB", Vector3(0.3, 0.9, 0.3))
	var light: MeshInstance3D = mission.devices.switch.port_light(mission.get_node("Switch/Port3"))
	check("interrupt: pulled out again before a packet lands, it isn't ticked any more", "[  ] Plug it back in" in mission.panel.text(), mission.panel.text())
	check("interrupt: and the port is red again", light.is_cut)
	await _plug(mission, "MarkedCable/EndB", "Server/Eth0")
	await _run_flow(flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("interrupt: back in again, it finishes", manager.state == manager.State.SUCCESS and manager.score == 100, manager.state)


func _test_interrupt_any_way_through_counts() -> void:
	var mission := await _interrupt_mission()
	var flow: Node = mission.flow
	await _run_flow(flow, func() -> bool: return flow.arrived_count("pc_a", "server") >= 1)
	await _drag(mission, "MarkedCable/EndB", Vector3(0.3, 0.9, 0.3))
	await _run_flow(flow, func() -> bool: return false, 3.0)
	await _plug(mission, "CableA/EndB", "Server/Eth0")
	check("interrupt: PC A cabled straight to the server is a way through", mission.graph.path("pc_a", "server") == ["pc_a", "server"])
	await _run_flow(flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("interrupt: so the packets that arrive that way finish it", manager.state == manager.State.SUCCESS, mission.panel.lines)


## The packets already at the switch get through when the marked cable is back,
## but PC A is still cut off, so nothing flows again yet.
func _test_interrupt_pc_a_cut_off_too() -> void:
	var mission := await _interrupt_mission()
	var flow: Node = mission.flow
	await _run_flow(flow, func() -> bool: return flow.arrived_count("pc_a", "server") >= 1)
	await _drag(mission, "MarkedCable/EndB", Vector3(0.3, 0.9, 0.3))
	await _run_flow(flow, func() -> bool: return flow.live.any(func(p) -> bool: return p.at == "switch" and p.stuck))
	await _drag(mission, "CableA/EndA", Vector3(-0.3, 0.9, 0.35))
	await _plug(mission, "MarkedCable/EndB", "Server/Eth0")
	var arrived: int = flow.arrived_count("pc_a", "server")
	await _run_flow(flow, func() -> bool: return false, 6.0)
	check("interrupt: with PC A cut off too, the packets left over don't finish it", flow.arrived_count("pc_a", "server") > arrived
		and manager.state == manager.State.ACTIVE, [arrived, flow.arrived_count("pc_a", "server"), manager.state])
	await _plug(mission, "CableA/EndA", "PcA/Eth0")
	await _run_flow(flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("interrupt: PC A plugged in again finishes it", manager.state == manager.State.SUCCESS, mission.panel.lines)


func _test_interrupt_pc_a_cut_off_first() -> void:
	var mission := await _interrupt_mission()
	var flow: Node = mission.flow
	await _run_flow(flow, func() -> bool: return flow.arrived_count("pc_a", "server") >= 1)
	await _drag(mission, "CableA/EndA", Vector3(-0.3, 0.9, 0.35))
	await _run_flow(flow, func() -> bool: return flow.live.is_empty(), 8.0)
	await _drag(mission, "MarkedCable/EndB", Vector3(0.3, 0.9, 0.3))
	await _plug(mission, "MarkedCable/EndB", "Server/Eth0")
	await _run_flow(flow, func() -> bool: return false, 6.0)
	check("interrupt: with PC A's cable still out, the panel says there's no way through and what to do", manager.state == manager.State.ACTIVE
		and "There's no way through from PC A to the server. Plug the loose cable back in." in mission.panel.text(), mission.panel.text())


func _test_interrupt_screen_stays_on_at_the_end() -> void:
	var mission := await _interrupt_mission()
	await _run_flow(mission.flow, func() -> bool: return mission.flow.arrived_count("pc_a", "server") >= 1)
	await _drag(mission, "MarkedCable/EndB", Vector3(0.3, 0.9, 0.3))
	await _plug(mission, "MarkedCable/EndB", "Server/Eth0")
	await _run_flow(mission.flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	var lines: PackedStringArray = mission.devices.pc_a.screen().lines
	check("interrupt: when the packets get through, PC A's screen still counts them", manager.state == manager.State.SUCCESS
		and "\n".join(lines).contains("Packets arrived: "), lines)


func _test_message_waits_for_a_cut_link() -> void:
	var mission := await _packets_mission()
	var flow: Node = mission.flow
	flow.delay_spread = 0.0
	await _drag(mission, "CableC/EndA", Vector3(0.2, 0.9, 0.3))
	await _drag(mission, "Message", _over(mission, "PcA/Outbox"))
	await _run_flow(flow, func() -> bool: return false, 8.0)
	check("packets: with PC C unplugged, a message waits (no packet arrives)", flow.arrived_count("pc_a", "pc_c") == 0 and flow.is_lost("pc_a"))
	await _plug(mission, "CableC/EndA", "PcC/Eth0")
	await _run_flow(flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("packets: plugged back in, it carries on and arrives", flow.arrived_count("pc_a", "pc_c") == 4 and manager.state == manager.State.SUCCESS)


func _test_message_says_there_is_no_way() -> void:
	var mission := await _packets_mission()
	await _drag(mission, "CableC/EndA", Vector3(0.2, 0.9, 0.3))
	await _drag(mission, "Message", _over(mission, "PcA/Outbox"))
	await _run_flow(mission.flow, func() -> bool: return false, 8.0)
	check("packets: with PC C unplugged, the panel says there's no way through", "no way through" in mission.panel.text()
		and "Plug the loose cable back in" in mission.panel.text(), mission.panel.text())


func _redundancy_mission() -> Node3D:
	var mission := await _mission(REDUNDANCY)
	mission.cut_step_s = 0.0
	return mission


func _test_redundancy_scene() -> void:
	var mission := await _redundancy_mission()
	check("redundancy: the scene loads with no problems", mission.problems.is_empty(), mission.problems)
	check("redundancy: all four PCs start connected", mission.graph.all_connected(["pc_a", "pc_b", "pc_c", "pc_d"]))
	check("redundancy: through one switch-to-switch cable", mission.graph.bridges().has(["sw1:port8", "sw2:port1"]))


func _test_redundancy_second_path() -> void:
	var mission := await _redundancy_mission()
	await _plug(mission, "Spare/EndA", "Sw1/Port7")
	check("redundancy: one end in tests nothing yet", manager.state == manager.State.ACTIVE and mission.cut_report.is_empty())
	await _plug(mission, "Spare/EndB", "Sw2/Port6")
	check("redundancy: a second cable between the switches passes the test", manager.state == manager.State.SUCCESS, mission.cut_report)
	check("redundancy: the test cut both switch-to-switch cables", mission.cut_report.size() == 2, mission.cut_report)
	check("redundancy: and says every PC stayed connected", Array(mission.cut_report).all(func(l) -> bool: return l.ends_with("still connected")), mission.cut_report)
	check("redundancy: it names the cables", mission.cut_report[0].contains("Switch 1 port 8") and mission.cut_report[0].contains("Switch 2 port 1"), mission.cut_report)


func _test_redundancy_says_between_the_switches() -> void:
	var mission := await _redundancy_mission()
	mission._show_checklist("")
	check("redundancy: the step is about the cables between the switches (a PC's own cable has no backup)",
		"any one cable between the switches" in mission.panel.text(), mission.panel.text())


func _test_redundancy_loop_on_one_switch_fails() -> void:
	var mission := await _redundancy_mission()
	var results := []
	mission.cuts_tested.connect(func(ok) -> void: results.append(ok))
	await _plug(mission, "Spare/EndA", "Sw1/Port5")
	await _plug(mission, "Spare/EndB", "Sw1/Port6")
	check("redundancy: a cable from a switch back to itself isn't a second path", results == [false] and manager.state == manager.State.ACTIVE, results)
	check("redundancy: the test shows which cut splits the network", "\n".join(mission.cut_report).contains("PC C and PC D cut off"), mission.cut_report)
	check("redundancy: and the panel says so", "\n".join(mission.panel.lines).contains("Add a second path"), mission.panel.lines)
	await _drag(mission, "Spare/EndB", Vector3(0.0, 0.9, 0.3))
	await _plug(mission, "Spare/EndB", "Sw2/Port3")
	check("redundancy: moved to the other switch, it passes", manager.state == manager.State.SUCCESS and results.back() == true, results)


func _test_redundancy_needs_a_path_between_the_switches() -> void:
	var mission := await _redundancy_mission()
	await _plug(mission, "CableC/EndB", "Sw1/Port3")
	await _plug(mission, "CableD/EndB", "Sw1/Port4")
	check("redundancy: every PC on Switch 1 isn't a second path between the switches", mission.graph.all_connected(["pc_a", "pc_b", "pc_c", "pc_d"])
		and manager.state == manager.State.ACTIVE, [manager.state, mission.cut_report])
	if manager.state != manager.State.ACTIVE:
		return
	check("redundancy: and the test says which switch is cut off", "\n".join(mission.cut_report).contains("Switch 2 cut off"), mission.cut_report)
	await _drag(mission, "Link/EndA", Vector3(0.0, 0.9, 0.3))
	check("redundancy: nor is it with the switches not joined at all", manager.state == manager.State.ACTIVE)
	await _plug(mission, "Link/EndA", "Sw1/Port8")
	await _plug(mission, "Spare/EndA", "Sw1/Port7")
	await _plug(mission, "Spare/EndB", "Sw2/Port7")
	check("redundancy: with two cables between the switches it passes, whichever switch the PCs are on", manager.state == manager.State.SUCCESS,
		mission.cut_report)


func _test_redundancy_really_cuts() -> void:
	var mission := await _redundancy_mission()
	mission.cut_step_s = 0.3
	var done := []
	mission.cuts_tested.connect(func(ok) -> void: done.append(ok))
	await _plug(mission, "Spare/EndA", "Sw1/Port7")
	await _plug(mission, "Spare/EndB", "Sw2/Port7")
	var first: MeshInstance3D = mission.devices.sw1.port_light(mission.get_node("Sw1/Port8"))
	check("redundancy: while testing, the cable being cut shows red", mission.testing_cuts and first.shown_color() == first.cut_color)
	check("redundancy: and the mission isn't done mid-test", manager.state == manager.State.ACTIVE)
	while done.is_empty():
		await process_frame
	check("redundancy: after the test every link is green again", first.is_lit and not first.is_cut)
	check("redundancy: and every cable is still up", mission.graph.links.all(func(l) -> bool: return l.up))
	check("redundancy: then it's done", manager.state == manager.State.SUCCESS)


## Watches a redundancy test until it ends: the packets that rode a link shown
## as cut, and the ports of every link packets rode while something was cut.
func _watch_cuts(mission: Node3D) -> Dictionary:
	var seen := {"on_a_cut": [], "rode": {}, "cuts": {}}
	var over := [false]
	mission.cuts_tested.connect(func(_ok) -> void: over[0] = true)
	var until := Time.get_ticks_msec() + 30000
	while not over[0] and Time.get_ticks_msec() < until:
		var red := []
		for port in mission.zone_of:
			if mission.devices[port.get_slice(":", 0)].port_light(mission.zone_of[port]).is_cut:
				red.append(port)
				seen.cuts[port] = true
		for p in (mission.flow.live if mission.flow else []):
			if p.link.is_empty() or p.dist == 0.0:
				continue
			if red.has(p.link.a):
				seen.on_a_cut.append([p.index, p.link.a])
			elif not red.is_empty():
				seen.rode[p.link.a] = red
		await process_frame
	return seen


func _test_redundancy_packets_take_the_other_way() -> void:
	var mission := await _mission(REDUNDANCY)
	check("redundancy: packets run from PC A to PC C, so a cut can be seen to matter", mission.flow != null and mission.flow.streams.size() == 1)
	if mission.flow:
		await _run_flow(mission.flow, func() -> bool: return mission.flow.arrived_count("pc_a", "pc_c") >= 1)
	await _plug(mission, "Spare/EndA", "Sw1/Port7")
	await _plug(mission, "Spare/EndB", "Sw2/Port7")
	var seen := await _watch_cuts(mission)
	check("redundancy: no packet rides a cable shown as cut", seen.on_a_cut.is_empty(), seen.on_a_cut.slice(0, 3))
	check("redundancy: while the first cable is cut, packets take the spare one", seen.rode.has("sw1:port7") and seen.rode["sw1:port7"].has("sw1:port8"), seen.rode)
	check("redundancy: and with the spare cut they take the first", seen.rode.get("sw1:port8", []).has("sw1:port7"), seen.rode)
	check("redundancy: then it's done, with every cable up", manager.state == manager.State.SUCCESS and mission.graph.links.all(func(l) -> bool: return l.up))


func _test_redundancy_unplugging_stops_the_test() -> void:
	var mission := await _redundancy_mission()
	mission.cut_step_s = 0.5
	var results := []
	mission.cuts_tested.connect(func(ok) -> void: results.append(ok))
	await _plug(mission, "Spare/EndA", "Sw1/Port7")
	await _plug(mission, "Spare/EndB", "Sw2/Port7")
	check("redundancy: the test is running", mission.testing_cuts)
	await _drag(mission, "CableA/EndB", Vector3(0.0, 0.9, 0.3))
	await create_timer(1.6).timeout
	check("redundancy: PC A unplugged stops the test, and its results go", not mission.testing_cuts and mission.cut_report.is_empty() and results.is_empty(),
		[mission.cut_report, results])
	check("redundancy: the panel says PC A is unplugged, not that there's no second path", "Unplugged: PC A" in mission.panel.text()
		and not "Add a second path" in mission.panel.text(), mission.panel.text())
	check("redundancy: and every cable still in is up and green", mission.graph.links.all(func(l) -> bool: return l.up)
		and mission.devices.sw1.port_light(mission.get_node("Sw1/Port8")).is_lit)
	await _plug(mission, "CableA/EndB", "Sw1/Port1")
	var until := Time.get_ticks_msec() + 10000
	while results.is_empty() and Time.get_ticks_msec() < until:
		await process_frame
	check("redundancy: plugged back in, it's tested again and passes", results == [true] and manager.state == manager.State.SUCCESS, results)


func _test_redundancy_ring_and_line() -> void:
	var ring := _ring()
	check("redundancy check: a ring of switches passes", ring.survives_any_single_cut(["pc_a", "pc_b", "pc_c"], true))
	check("redundancy check: a line fails", not _line().survives_any_single_cut(["pc_a", "pc_b"], true))
	var r := _line().cut_results(["pc_a", "pc_b"], true)
	check("redundancy check: in a line only the switch-to-switch cable is tested (PCs' own are skipped)", r.size() == 1 and r[0].cut_off == ["pc_b"], r)


func _test_registry_checks_streams() -> void:
	var r = _registry_with({"stream": {"from": "pc_a"}})
	check("registry: a stream needs from and to", r.errors.size() == 1 and r.errors[0].contains(".stream"), r.errors)


# --- Step 8: split a workload across machines -------------------------------

const DISTRIBUTE := "res://scenes/network/distribute.tscn"
const JobBoardScript := preload("res://scripts/network/job_board.gd")


func _test_job_board_sums() -> void:
	var board: Node = JobBoardScript.new()
	check("job board: 12 tiles on one machine take 12 s", board.sequential_s(12) == 12.0)
	check("job board: split 3-3-3-3 they take 3.5 s (3 s of work, 0.5 s to send it)", is_equal_approx(board.parallel_s([3, 3, 3, 3]), 3.5), board.parallel_s([3, 3, 3, 3]))
	check("job board: the busiest machine sets the time", is_equal_approx(board.parallel_s([4, 4, 4, 0]), 4.5) and is_equal_approx(board.parallel_s([6, 2, 2, 2]), 6.5))
	check("job board: nothing handed out is no time yet", board.parallel_s([0, 0]) == 0.0 and board.speedup(12, [0, 0]) == 0.0)
	check("job board: speedup 12 / 3.5 = 3.4", is_equal_approx(snappedf(board.speedup(12, [3, 3, 3, 3]), 0.1), 3.4))
	check("job board: the time bar's line, as in the plan", board.summary(12, [3, 3, 3, 3]) == "Sequential: 12 s → Parallel: 3.5 s · Speedup 3.4×", board.summary(12, [3, 3, 3, 3]))
	check("job board: before any work, just the sequential time", board.summary(12, []) == "Sequential: 12 s")
	board.free()


func _test_job_board_even_spread() -> void:
	check("even spread: 3-3-3-3 is even", JobBoardScript.is_even([3, 3, 3, 3]))
	check("even spread: within one of each other is even", JobBoardScript.is_even([4, 3, 3, 3]) and JobBoardScript.is_even([2, 3, 2, 3]))
	check("even spread: 4-4-4-0 isn't (one machine idle)", not JobBoardScript.is_even([4, 4, 4, 0]))
	check("even spread: 4-4-2-2 isn't", not JobBoardScript.is_even([4, 4, 2, 2]))
	check("even spread: machines used counts those with work", JobBoardScript.machines_used([4, 4, 4, 0]) == 3)


func _distribute() -> Node3D:
	return await _mission(DISTRIBUTE)


## Hands tile `n` to a machine through the mouse.
func _tile(mission: Node3D, n: int, mini: String) -> void:
	await _drag(mission, "Tiles/Tile%d" % n, _over(mission, mini + "/Job"))


func _test_distribute_scene() -> void:
	var mission := await _distribute()
	check("distribute: the scene loads with no problems", mission.problems.is_empty(), mission.problems)
	check("distribute: four Mac minis with Job slots", mission.job_zones.size() == 4 and mission.job_zones.values().all(func(z) -> bool: return z.capacity == 4))
	check("distribute: three are on the network, Mac mini D isn't", mission._on_network("mini_a") and mission._on_network("mini_c") and not mission._on_network("mini_d"))
	check("distribute: scoring is 90, plus 10 for an even spread", mission.config.scoring.full == 90 and mission.config.scoring.balanced_bonus == 10)
	check("distribute: the time bar starts at the sequential time", mission.job_board.get_node("TimeBar").lines[0] == "Sequential: 12 s", mission.job_board.get_node("TimeBar").lines)


func _test_unconnected_mini_turns_work_away() -> void:
	var mission := await _distribute()
	await _tile(mission, 1, "MiniD")
	check("distribute: a mini that isn't on the network turns a tile away", not mission.get_node("Tiles/Tile1").is_installed)
	check("distribute: with the hint", "\n".join(mission.panel.lines).contains("Mac mini D isn't on the network"), mission.panel.lines)
	check("distribute: that isn't a mistake", manager.mistakes == 0, manager.mistakes)
	await _plug(mission, "CableD/EndB", "Switch/Port4")
	check("distribute: cabled to the switch, it's on the network", mission._on_network("mini_d"))
	await _tile(mission, 1, "MiniD")
	check("distribute: and takes work", mission.get_node("Tiles/Tile1").is_installed and mission.job_counts.mini_d == 1, mission.job_counts)


func _test_distribute_even_run() -> void:
	var mission := await _distribute()
	await _plug(mission, "CableD/EndB", "Switch/Port5")
	var minis := ["MiniA", "MiniB", "MiniC", "MiniD"]
	for n in range(1, 13):
		await _tile(mission, n, minis[(n - 1) % 4])
		if n == 11:
			check("distribute: 11 tiles isn't the whole job", manager.state == manager.State.ACTIVE)
	check("distribute: 12 tiles on 4 machines finishes it", manager.state == manager.State.SUCCESS, mission.job_counts)
	check("distribute: an even spread earns the bonus: 90 + 10", manager.score == 100, manager.score)
	check("distribute: the time bar shows the speedup", mission.job_board.get_node("TimeBar").lines[0] == "Sequential: 12 s → Parallel: 3.5 s · Speedup 3.4×", mission.job_board.get_node("TimeBar").lines)
	var bar: Node3D = mission.job_board.get_node("ParallelBar")
	check("distribute: the parallel bar is shorter than the sequential one", bar.visible and bar.scale.x < mission.job_board.get_node("SequentialBar").scale.x)
	check("distribute: the results card has the times and the bonus", "\n".join(mission.panel.lines).contains("Speedup 3.4×") and "\n".join(mission.panel.lines).contains("+10"), mission.panel.lines)


## What the "parallel, by ear" sound listens to: how the work was shared.
func _test_finished_jobs_are_announced() -> void:
	for t in [[["MiniA", "MiniB", "MiniC", "MiniD"], [3, 3, 3, 3]], [["MiniA", "MiniB", "MiniC"], [4, 4, 4]]]:
		var mission := await _distribute()
		var heard := []
		if mission.has_signal("jobs_finished"):
			mission.connect("jobs_finished", func(counts: Array) -> void: heard.append([counts, mission.panel.title]))
		if t[0].size() == 4:
			await _plug(mission, "CableD/EndB", "Switch/Port5")
		for n in range(1, 13):
			await _tile(mission, n, t[0][(n - 1) % t[0].size()])
			if n == 11:
				check("distribute: 11 of 12 jobs announce nothing", heard.is_empty(), heard)
		check("distribute: the last job announces %s, with the success panel up" % [t[1]],
			heard == [[t[1], "Mission complete!"]], heard)


## The speedup the time bar claims (0 when it claims none).
func _claimed_speedup(mission: Node3D) -> float:
	var said := RegEx.create_from_string("Speedup ([0-9.]+)").search(mission.job_board.get_node("TimeBar").lines[0])
	return float(said.get_string(1)) if said else 0.0


func _test_speedup_is_never_more_than_the_machines() -> void:
	var mission := await _distribute()
	var wrong := []
	var spread := ["MiniA", "MiniA", "MiniB", "MiniB", "MiniC", "MiniC"]
	for i in spread.size():
		await _tile(mission, i + 1, spread[i])
		var used: int = JobBoardScript.machines_used(mission.job_counts.values())
		if _claimed_speedup(mission) > used:
			wrong.append("%d tiles on %d: %.1f" % [i + 1, used, _claimed_speedup(mission)])
	check("distribute: the time bar never claims a speedup over the number of machines working", wrong.is_empty(), wrong)
	check("distribute: and says how many tiles are handed out", mission.job_board.get_node("TimeBar").lines[1].contains("6 of 12"),
		mission.job_board.get_node("TimeBar").lines)


func _test_distribute_uneven_run() -> void:
	var mission := await _distribute()
	var minis := ["MiniA", "MiniB", "MiniC"]
	for n in range(1, 13):
		await _tile(mission, n, minis[(n - 1) % 3])
	check("distribute: 4-4-4 on three machines finishes it (at least 3)", manager.state == manager.State.SUCCESS, mission.job_counts)
	check("distribute: but one idle machine means no bonus: 90", manager.score == 90, manager.score)
	check("distribute: the time is 4.5 s", mission.job_board.get_node("TimeBar").lines[0].contains("Parallel: 4.5 s"), mission.job_board.get_node("TimeBar").lines)


func _test_tiles_can_move() -> void:
	var mission := await _distribute()
	await _tile(mission, 1, "MiniA")
	await _drag(mission, "Tiles/Tile1", _over(mission, "MiniB/Job"))
	check("distribute: a tile can be moved to another machine", mission.job_counts.mini_a == 0 and mission.job_counts.mini_b == 1, mission.job_counts)
	check("distribute: moving work isn't a mistake", manager.mistakes == 0)
	await _drag(mission, "Tiles/Tile2", _over(mission, "MiniA/Eth0"))
	check("distribute: a tile on a LAN port is a mistake", manager.mistakes == 1 and not mission.get_node("Tiles/Tile2").is_installed)


func _test_unplugged_mini_says_its_work_waits() -> void:
	var mission := await _distribute()
	await _tile(mission, 1, "MiniB")
	await _tile(mission, 2, "MiniB")
	check("distribute: a tile going in says what the machine does with it", "Mac mini B works on its tiles" in mission.panel.text(), mission.panel.text())
	await _drag(mission, "CableB/EndB", Vector3(0.12, 0.9, 0.38))  # clear of the switch's ports
	check("distribute: the pulled plug is out", not mission.get_node("CableB/EndB").is_installed)
	check("distribute: unplug a mini with work and the panel says its tiles are waiting", "Mac mini B is off the network" in mission.panel.text()
		and "waiting (2)" in mission.panel.text(), mission.panel.text())
	check("distribute: the time bar counts the same tiles as the checklist", mission.job_board.get_node("TimeBar").lines[1].contains("0 of 12"),
		mission.job_board.get_node("TimeBar").lines)


func _test_slot_gate() -> void:
	var made := await _bench()
	var cable: Node3D = made[1]
	var p1: SnapZone = made[2]
	var reason := ["Not now."]
	p1.gate = func(_part) -> String: return reason[0]
	var refused := []
	p1.refused.connect(func(_z, part) -> void: refused.append(part))
	var a: GrabbablePart = cable.get_node("EndA")
	await _carry_and_drop(a, p1.global_position)
	check("gate: a slot's gate can turn a part away", not a.is_installed and refused == [a] and p1.last_problem == "Not now.")
	reason[0] = ""
	await _carry_and_drop(a, p1.global_position)
	check("gate: and let it in once it says yes", a.is_installed)


# ---- Phase 5, step 9: Act 4 extras ----

const SERVER_RACK := "res://scenes/network/server_rack.tscn"
const PI_CLUSTER := "res://scenes/network/pi_cluster.tscn"


## Slides the three servers and the switch into the rack's four bays.
func _rack_all(mission: Node3D) -> void:
	for pair in [["Server1", "Rack/Bay1"], ["Server2", "Rack/Bay2"], ["Server3", "Rack/Bay3"], ["SwitchUnit", "Rack/Bay4"]]:
		await _drag(mission, pair[0], _over(mission, pair[1]))


func _test_server_rack_scene() -> void:
	var mission := await _mission(SERVER_RACK)
	check("server rack: the scene loads with no problems", mission.problems.is_empty(), mission.problems)
	check("server rack: three servers and a switch, each with its network device inside",
		mission.devices.keys() == ["server_1", "server_2", "server_3", "switch"], mission.devices.keys())
	check("server rack: the switch carries four ports", mission.devices.switch.ports().size() == 4)
	mission.get_node("Room/MouseGrabber").part_grabbed.emit(mission.get_node("Server1"))
	var lines: PackedStringArray = mission.panel.lines
	check("server rack: the checklist lists the four bays before the goal",
		lines.size() >= 5 and lines[0] == "[  ] rack bay 1" and lines[4].contains("can reach each other"), lines)
	var r = ModuleRegistry.load_from()
	check("server rack: it's build_network.server_rack, a connected goal", r.mission("build_network.server_rack").goal == {"connected": ["server_1", "server_2", "server_3"]})


func _test_server_rack_ports_wait_for_the_rack() -> void:
	var mission := await _mission(SERVER_RACK)
	await _drag(mission, "Server1", _over(mission, "Rack/Bay1"))
	await _drag(mission, "CableA/EndA", _over(mission, "Server1/Device/Eth0"))
	check("server rack: cables wait until every machine is in the rack: a mistake, and the plug goes back",
		manager.mistakes == 1 and not mission.get_node("CableA/EndA").is_installed, manager.mistakes)
	check("server rack: the panel says what comes first", "Not yet. First finish: rack bay 2" in mission.panel.text(), mission.panel.text())


func _test_server_rack_perfect_run() -> void:
	var mission := await _mission(SERVER_RACK)
	await _rack_all(mission)
	var server: GrabbablePart = mission.get_node("Server2")
	check("server rack: each machine stands in its bay", server.is_installed and server.installed_zone == mission.get_node("Rack/Bay2"))
	check("server rack: the checklist ticks the bays", "[x] rack bay 4" in mission.panel.text(), mission.panel.text())
	check("server rack: its ports went into the rack with it",
		mission.get_node("Server2/Device/Eth0").global_position.distance_to(mission.get_node("Rack/Bay2").global_position + Vector3(-0.0588, 0.185, 0)) < 0.01,
		mission.get_node("Server2/Device/Eth0").global_position)
	await _plug(mission, "CableA/EndA", "Server1/Device/Eth0")
	await _plug(mission, "CableA/EndB", "SwitchUnit/Device/Port1")
	await _plug(mission, "CableB/EndA", "Server2/Device/Eth0")
	await _plug(mission, "CableB/EndB", "SwitchUnit/Device/Port2")
	check("server rack: two servers cabled isn't the goal yet", manager.state == manager.State.ACTIVE, manager.state)
	await _plug(mission, "CableC/EndA", "Server3/Device/Eth0")
	await _plug(mission, "CableC/EndB", "SwitchUnit/Device/Port4")
	check("server rack: with all three cabled to the switch, the mission is complete at full score",
		manager.state == manager.State.SUCCESS and manager.mistakes == 0 and manager.score == 100, "%s %s" % [manager.state, manager.score])
	check("server rack: the ports' lights are on", mission.get_node("Server3/Device/Eth0/Light").is_lit)


func _test_server_rack_unit_off_the_rack() -> void:
	var mission := await _mission(SERVER_RACK)
	var server: GrabbablePart = mission.get_node("Server1")
	await _drag(mission, "Server1", Vector3(0.15, 0.9, 0.3))
	check("server rack: a machine let go away from the rack just goes back, and its own port never judges it",
		manager.mistakes == 0 and not server.is_installed and server.global_position.is_equal_approx(server.home_transform.origin), manager.mistakes)


func _test_pi_cluster_scene() -> void:
	var mission := await _mission(PI_CLUSTER)
	check("pi cluster: the scene loads with no problems", mission.problems.is_empty(), mission.problems)
	check("pi cluster: four Raspberry Pis with Job slots", mission.job_zones.keys() == ["pi_a", "pi_b", "pi_c", "pi_d"]
		and mission.job_zones.values().all(func(z) -> bool: return z.capacity == 4), mission.job_zones.keys())
	check("pi cluster: none is on the switch yet", ["pi_a", "pi_b", "pi_c", "pi_d"].all(func(id) -> bool: return not mission._on_network(id)))
	check("pi cluster: each cable starts in its Pi", ["A", "B", "C", "D"].all(func(c) -> bool: return mission.get_node("Cable%s/EndA" % c).is_installed))
	await _tile(mission, 1, "PiA")
	check("pi cluster: a Pi that isn't on the network turns work away", not mission.get_node("Tiles/Tile1").is_installed
		and "Pi A isn't on the network" in mission.panel.text(), mission.panel.text())


func _test_pi_cluster_needs_all_four() -> void:
	var mission := await _mission(PI_CLUSTER)
	for pair in [["CableA/EndB", "Switch/Port1"], ["CableB/EndB", "Switch/Port2"], ["CableC/EndB", "Switch/Port3"]]:
		await _plug(mission, pair[0], pair[1])
	var pis := ["PiA", "PiB", "PiC"]
	for n in range(1, 13):
		await _tile(mission, n, pis[(n - 1) % 3])
	check("pi cluster: 12 tiles on three Pis isn't enough: the cluster is all four", manager.state == manager.State.ACTIVE, mission.job_counts)


func _test_pi_cluster_even_run() -> void:
	var mission := await _mission(PI_CLUSTER)
	for pair in [["CableA/EndB", "Switch/Port1"], ["CableB/EndB", "Switch/Port2"], ["CableC/EndB", "Switch/Port3"], ["CableD/EndB", "Switch/Port4"]]:
		await _plug(mission, pair[0], pair[1])
	var pis := ["PiA", "PiB", "PiC", "PiD"]
	for n in range(1, 13):
		await _tile(mission, n, pis[(n - 1) % 4])
	check("pi cluster: 3 tiles on each of the four Pis finishes it, with the even-spread bonus: 100",
		manager.state == manager.State.SUCCESS and manager.score == 100, "%s %s" % [manager.state, manager.score])



# --- Phase 6, step 9: the in-mission panels in the menus' look ----------------

const MenuThemeScript := preload("res://scripts/ui/menu_theme.gd")


func _test_mission_panels_use_the_theme() -> void:
	var mission := await _mission(MISSIONS_1_3["build_network.connect_two"])
	var panel: Node = mission.panel
	var style: StyleBoxFlat = panel._style
	check("mission panel: the menus' glass, with the thin light rim", style.bg_color == MenuThemeScript.glass_color()
		and style.border_color == MenuThemeScript.RIM, [style.bg_color, style.border_color])
	check("mission panel: the theme's text color", panel._title_label.get_theme_color("font_color") == MenuThemeScript.TEXT
		and panel._body_label.get_theme_color("font_color") == MenuThemeScript.TEXT)
	var plate := mission.get_node("Room").find_child("Plate", true, false) as MeshInstance3D
	var label := mission.get_node("Room").find_child("Label", true, false) as Label3D
	check("back button: a card from the theme, with its text color", plate != null and (plate.mesh as BoxMesh).material.albedo_color == MenuThemeScript.CARD
		and label != null and label.modulate == MenuThemeScript.TEXT)
	MenuThemeScript.set_solid(true, self)
	check("mission panel: Reduce transparency makes it solid", style.bg_color == MenuThemeScript.PANEL and style.bg_color.a == 1.0)
	MenuThemeScript.set_solid(false, self)
	var screen: Node = mission.devices.pc_a.screen()
	check("a PC's monitor keeps its own desktop blue, not the glass", screen._style.bg_color == screen.DESKTOP_COLOR, screen._style.bg_color)
	await _plug(mission, "Cable/EndA", "PcA/Eth0")
	await _plug(mission, "Cable/EndB", "PcB/Eth0")
	check("success screen: the done tone, green title and rim", panel.tone == panel.TONE_DONE
		and panel._title_label.get_theme_color("font_color") == MenuThemeScript.DONE and style.border_color == MenuThemeScript.DONE, panel.title)


# --- Phase 12: the OCS models on the cables and rack units --------------------

## A cable end's OCS plug ("Plug"), or null.
func _plug_of(end: Node) -> Node3D:
	return end.get_node_or_null("Plug") as Node3D


func _test_cables_have_the_ocs_plugs() -> void:
	var cases := [
		["res://scenes/network/connect_two.tscn", "Cable/EndA", "cable_ethernet_end_a"],
		["res://scenes/network/router.tscn", "InternetCable/EndB", "cable_ethernet_end_a"],
		["res://scenes/setup_pc/connect_peripherals.tscn", "HdmiCable/EndA", "cable_hdmi_end_a"],
		["res://scenes/setup_pc/connect_peripherals.tscn", "KeyboardCable/EndB", "cable_usb_device_end_a"],
		["res://scenes/setup_pc/power_on.tscn", "TowerPower/EndA", "cable_power_end_b"],
		["res://scenes/setup_pc/power_on.tscn", "MonitorPower/EndB", "cable_power_end_a"],
	]
	var wrong := []
	for c in cases:
		var mission := await _mission(c[0])
		var end: Node3D = mission.get_node_or_null(c[1])
		var plug := _plug_of(end) if end else null
		if plug == null or plug.get_meta("model_piece", "") != c[2] or end.get_node("Mesh").visible:
			wrong.append("%s %s" % [c[0].get_file(), c[1]])
	check("every kind of mission cable end has its OCS plug (Ethernet, HDMI, USB, both power ends), the box hidden", wrong.is_empty(), wrong)
	var mission := await _mission("res://scenes/network/connect_two.tscn")
	var plug := _plug_of(mission.get_node("Cable/EndA"))
	var meshes := plug.find_children("*", "MeshInstance3D", true, false) + ([plug] if plug is MeshInstance3D else [])
	var box := AABB()
	for i in meshes.size():
		var b: AABB = (meshes[i] as MeshInstance3D).get_aabb()
		b = mission.get_node("Cable/EndA").global_transform.affine_inverse() * meshes[i].global_transform * b
		box = b if i == 0 else box.merge(b)
	check("the plug's face is at the end's origin: its tip goes into the port below it, and its body rises the way the wire leaves",
		box.position.y < 0.0 and box.position.y > -0.02 and box.end.y > 0.02, box)
	await _plug(mission, "Cable/EndA", "PcA/Eth0")
	await _plug(mission, "Cable/EndB", "PcB/Eth0")
	check("cables with the new plugs still connect", mission.graph.reachable("pc_a").has("pc_b"))


func _test_server_rack_units_are_the_ocs_models() -> void:
	var mission := await _mission("res://scenes/network/server_rack.tscn")
	var missing := []
	for n in ["Server1", "Server2", "Server3", "SwitchUnit"]:
		var model := mission.get_node(n).get_node_or_null("Mesh/OcsModel")
		if model == null:
			missing.append(n)
	check("the rack's servers and its switch are the OCS server and switch models", missing.is_empty(), missing)


# --- the ports, lights and labels are where the models have them --------------

const PortChecks := preload("res://tests/port_checks.gd")
const NETWORK_SCENES := ["connect_two", "switch", "router", "send_packets", "interrupt", "redundancy", "distribute", "pi_cluster", "server_rack"]


func _network_scene(scene_name: String) -> Node3D:
	return await _mission("res://scenes/network/%s.tscn" % scene_name)


func _test_network_ports_are_the_models_own() -> void:
	for scene_name in NETWORK_SCENES:
		var mission := await _network_scene(scene_name)
		var eye: Vector3 = mission.get_node("Room/Camera3D").global_position
		for row in [
			["every port is the model's own port", PortChecks.ports_off_their_models(mission)],
			["the link lights sit on their models", PortChecks.lights_off_their_models(mission)],
			["no label is behind something or over a panel", PortChecks.labels_out_of_sight(mission, eye)],
			["the player can see every port", PortChecks.ports_out_of_sight(mission, eye)],
			["the drop areas of different ports don't overlap", PortChecks.drop_areas_overlap(mission)],
		]:
			check("%s: %s" % [scene_name, row[0]], row[1].is_empty(), "; ".join(row[1]))


## The words on the desk can be read from the laptop: none is a smear of a few
## pixels, and none prints over another, also with a cable pulled out.
func _test_labels_can_be_read() -> void:
	root.size = Vector2i(1280, 720)
	for scene_name in NETWORK_SCENES:
		var mission := await _network_scene(scene_name)
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		var small := PortChecks.labels_too_small(mission, camera, 7.0)
		check("%s: every word is 7 pixels high or more" % scene_name, small.is_empty(), "; ".join(small))
		if scene_name == "interrupt":
			await _carry_and_drop(mission.get_node("MarkedCable/EndB"), Vector3(0.3, 0.95, 0.35))
		var piled := PortChecks.labels_on_each_other(mission, camera)
		check("%s: no word lies on another" % scene_name, piled.is_empty(), "; ".join(piled))


## A plug pulled out and let go of lies where the mouse can take it again.
func _test_pulled_plugs_lie_in_the_open() -> void:
	for scene_name in ["router", "send_packets", "interrupt", "redundancy", "distribute", "pi_cluster"]:
		var mission := await _network_scene(scene_name)
		var grabber = mission.get_node("Room/MouseGrabber")
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		var lost := []
		for part in mission.parts:
			if not part.is_installed:
				continue
			var zone: Node = part.installed_zone
			await _carry_and_drop(part, Vector3(0.0, 1.3, 0.45))
			var middle: Vector3 = part.get_node("CollisionShape3D").global_position
			if grabber.part_at(camera.unproject_position(middle)) != part:
				lost.append(str(mission.get_path_to(part)))
			part.global_transform = zone.snap_transform()
			zone.judge(part)
			await _settle()
		check("%s: a plug pulled out and let go of can be picked up again" % scene_name, lost.is_empty(), lost)


func _test_marked_cable_is_marked() -> void:
	var mission := await _interrupt_mission()
	var color := func(cable: String) -> Color:
		return (mission.get_node(cable + "/Wire") as MeshInstance3D).get_active_material(0).albedo_color
	check("interrupt: the marked cable's wire has a colour of its own", color.call("MarkedCable") != color.call("CableA"), color.call("MarkedCable"))
	check("interrupt: its label is on the cable's plug, so it goes where the plug goes",
		mission.get_node("MarkedCable/EndB").find_children("*", "Label3D", true, false).any(func(l) -> bool: return l.text == "Marked cable"))


func _test_second_path_can_be_seen() -> void:
	var mission := await _redundancy_mission()
	mission.cut_step_s = 5.0
	await _carry_and_drop(mission.get_node("Spare/EndA"), _over(mission, "Sw1/Port7"))
	await _carry_and_drop(mission.get_node("Spare/EndB"), _over(mission, "Sw2/Port6"))
	var link: Array = mission.get_node("Link").wire_ends()
	var spare: Array = mission.get_node("Spare").wire_ends()
	var middle: Vector3 = (spare[0] + spare[1]) / 2.0
	var apart := middle.distance_to(Geometry3D.get_closest_point_to_segment(middle, link[0], link[1]))
	check("redundancy: the two cables between the switches lie apart, so you can see both", apart >= 0.02, "%.0f mm" % (apart * 1000.0))


func _test_no_cable_crosses_a_tile() -> void:
	for row in [["distribute", "Mini"], ["pi_cluster", "Pi"]]:
		var mission := await _network_scene(row[0])
		manager.note_grab()
		var n := 0
		for cable in ["CableA", "CableB", "CableC", "CableD"]:
			n += 1
			var end: GrabbablePart = mission.get_node(cable + "/EndB")
			if not end.is_installed:
				await _carry_and_drop(end, _over(mission, "Switch/Port%d" % [1, 2, 3, 6][n - 1]))
		for i in range(1, 13):
			await _carry_and_drop(mission.get_node("Tiles/Tile%d" % i), _over(mission, "%s%s/Job" % [row[1], "ABCD"[(i - 1) % 4]]))
		var crossed := []
		for cable in ["CableA", "CableB", "CableC", "CableD"]:
			var ends: Array = mission.get_node(cable).wire_ends()
			for i in range(1, 13):
				var mesh: MeshInstance3D = mission.get_node("Tiles/Tile%d/Mesh" % i)
				if (mesh.global_transform * mesh.get_aabb()).grow(0.003).intersects_segment(ends[0], ends[1]):
					crossed.append("%s through tile %d" % [cable, i])
		check("%s: with every tile handed out, no cable runs through one" % row[0],
			manager.state == manager.State.SUCCESS and crossed.is_empty(), [manager.state, crossed])


func _test_router_is_a_sane_size() -> void:
	var router := await _device("res://scenes/network/devices/router_glinet.tscn", "router")
	var body := router.find_child("net_router_body", true, false) as MeshInstance3D
	var wide: float = (body.global_transform * body.get_aabb()).size.x
	check("device: the router is at least as wide as the switch beside it (its model was 35 mm)", wide >= 0.15, wide)


## The cables as each mission ends with them, besides the ones that start plugged in.
const LAST_CABLES := {
	"connect_two": [["Cable/EndA", "PcA/Eth0"], ["Cable/EndB", "PcB/Eth0"]],
	"switch": [["CableA/EndA", "PcA/Eth0"], ["CableA/EndB", "Switch/Port1"], ["CableB/EndA", "PcB/Eth0"], ["CableB/EndB", "Switch/Port2"],
		["CableC/EndA", "PcC/Eth0"], ["CableC/EndB", "Switch/Port3"]],
	"router": [["Uplink/EndA", "Switch/Port8"], ["Uplink/EndB", "Router/Lan1"], ["InternetCable/EndA", "Jack/Jack"], ["InternetCable/EndB", "Router/Wan"]],
	"send_packets": [], "interrupt": [],
	"redundancy": [["Spare/EndA", "Sw1/Port7"], ["Spare/EndB", "Sw2/Port7"]],
	"distribute": [["CableD/EndB", "Switch/Port6"]],
	"pi_cluster": [["CableA/EndB", "Switch/Port1"], ["CableB/EndB", "Switch/Port2"], ["CableC/EndB", "Switch/Port3"], ["CableD/EndB", "Switch/Port6"]],
	"server_rack": [["Server1", "Rack/Bay1"], ["Server2", "Rack/Bay2"], ["Server3", "Rack/Bay3"], ["SwitchUnit", "Rack/Bay4"],
		["CableA/EndA", "Server1/Device/Eth0"], ["CableA/EndB", "SwitchUnit/Device/Port1"], ["CableB/EndA", "Server2/Device/Eth0"],
		["CableB/EndB", "SwitchUnit/Device/Port2"], ["CableC/EndA", "Server3/Device/Eth0"], ["CableC/EndB", "SwitchUnit/Device/Port3"]],
}


## A wire went into a switch's lid by number 6 and came out of port 3, in the
## levels that teach which port a cable is in.
func _test_no_wire_goes_through_a_device() -> void:
	for scene_name in LAST_CABLES:
		var mission := await _network_scene(scene_name)
		manager.note_grab()
		for pair in LAST_CABLES[scene_name]:
			await _carry_and_drop(mission.get_node(pair[0]), _over(mission, pair[1]))
		var out: Array = LAST_CABLES[scene_name].filter(func(pair) -> bool: return not mission.get_node(pair[0]).is_installed)
		await create_timer(0.6).timeout
		var through := PortChecks.wires_through_things(mission)
		check("%s: no wire goes through anything" % scene_name, through.is_empty() and out.is_empty(), "%s %s" % ["; ".join(through), out])
