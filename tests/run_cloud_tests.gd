extends SceneTree
## Checks for Phase 7, the Cloud (Story Cloud Acts 1 and 2, and Free Play's
## Cloud tab): the Cloud space, its pieces, the registry's Cloud fields, and
## each of the five tasks played start to finish. Run from the project folder:
##
##   godot --headless --script res://tests/run_cloud_tests.gd
##
## Exit code 0 means every check passed. Like the other suites, the task
## tests load the real scenes, move parts with the mouse grabber through the
## laptop camera and step the packets by hand.

const ModuleRegistry := preload("res://scripts/module_registry.gd")
const TrainingManagerScript := preload("res://scripts/training_manager.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const CloudStyle := preload("res://scripts/cloud/cloud_style.gd")
const StoryMap := preload("res://scripts/menus/story_map.gd")

const FOLLOW := "res://scenes/cloud/follow_a_packet.tscn"
const DNS := "res://scenes/cloud/addresses_dns.tscn"
const ROUTING := "res://scenes/cloud/routing.tscn"
const REBUILD := "res://scenes/cloud/rebuild_route.tscn"
const SPLIT := "res://scenes/cloud/split_job.tscn"
const TASKS := {
	"cloud_internet.follow_a_packet": FOLLOW, "cloud_internet.addresses_dns": DNS,
	"cloud_internet.routing": ROUTING, "cloud_parallel.rebuild_route": REBUILD,
	"cloud_parallel.split_job": SPLIT,
}

## Nodes under the root that stay between tests.
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService", &"Sfx"]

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
		manager.use_registry(ModuleRegistry.load_from())
		manager.now_ms = Time.get_ticks_msec
		manager.auto_advance = false
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func _tests() -> Array:
	return [_test_registry_has_the_cloud,
		_test_lesson_words_are_right, _test_registry_checks_cloud_fields, _test_story_wires_the_tasks,
		_test_scenes_load, _test_cloud_space, _test_the_skyline_lights_up,
		_test_follow_a_packet,
		_test_follow_says_the_packet_is_stuck,
		_test_follow_says_watch,
		_test_hint_goes_when_there_is_nothing_left_to_do, _test_follow_wrong_drop_is_a_mistake,
		_test_dns_send_too_early, _test_dns_perfect_run,
		_test_routing_broken_ports_take_nothing, _test_routing_perfect_run,
		_test_rebuild_one_link_is_not_enough, _test_rebuild_perfect_run, _test_split_job_needs_a_link,
		_test_split_job_even_run, _test_cloud_ports_are_the_models_own, _test_cloud_labels_can_be_read, _test_job_blocks_stand_on_the_server, _test_plugged_links_can_be_pulled_out,
		_test_pulled_link_looks_pulled, _test_split_job_bars_and_piles, _test_trays_are_in_reach,
		_test_dns_needs_a_way_to_the_dns_server, _test_routing_hint_is_true_with_a_link_out,
		_test_dns_says_the_packet_is_stuck, _test_link_text_waits_for_both_ends,
		_test_failed_cut_test_does_not_hide_the_next_step, _test_routing_packets_get_through_one_by_one,
		_test_rebuild_needs_two_ways_to_the_server, _test_rebuild_takes_any_second_path,
		_test_rebuild_packets_go_round_each_cut, _test_rebuild_unplugging_stops_the_test,
		_test_cloud_says_what_the_cloud_has, _test_cloud_names_read_well,
		_test_split_job_one_block_is_no_speedup, _test_split_job_says_its_jobs_wait,
		_test_a_wrong_link_keeps_the_reason, _test_split_job_takes_a_block_on_the_front]


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


# --- Helpers -----------------------------------------------------------------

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


func _mission(path: String) -> Node3D:
	return await _fresh(load(path).instantiate())


## Where a slot's part goes: the place the player sees and aims at.
func _over(mission: Node3D, slot_path: String) -> Vector3:
	return mission.get_node(slot_path).snap_transform().origin


## As the mouse does it: press on the part through the camera, move the
## cursor to `to`, let go.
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


func _plug(mission: Node3D, part_path: String, slot_path: String) -> void:
	await _drag(mission, part_path, _over(mission, slot_path))


## As a hand does it: take the part (out of its port, if it's in one), carry
## it to `to` and let go.
func _hand(mission: Node3D, part_path: String, to: Vector3) -> void:
	var part: GrabbablePart = mission.get_node(part_path)
	part.grab()
	mission.get_node("Room/MouseGrabber").part_grabbed.emit(part)
	part.global_position = to
	await _settle()
	part.drop()
	await _settle()


## Takes a link end out of its port with a hand and keeps hold of it, away
## from every port, while the other hand (the mouse) does something else.
func _hold(mission: Node3D, part_path: String) -> void:
	var part: GrabbablePart = mission.get_node(part_path)
	part.grab()
	mission.get_node("Room/MouseGrabber").part_grabbed.emit(part)
	part.global_position = Vector3(0.0, 1.3, 0.5)
	await _settle()


## By hand, a link end into a port.
func _hand_plug(mission: Node3D, part_path: String, slot_path: String) -> void:
	await _hand(mission, part_path, _over(mission, slot_path))


## Steps the packets by hand until `done` (or `seconds` of game time pass).
func _run_flow(flow: Node, done: Callable, seconds := 40.0, dt := 0.05) -> void:
	var t := 0.0
	while t < seconds and not done.call():
		flow.step(dt)
		t += dt


func _panel_text(mission: Node3D) -> String:
	return "\n".join(mission.panel.lines)


# --- The registry and Story --------------------------------------------------

func _test_registry_has_the_cloud() -> void:
	var r = ModuleRegistry.load_from()
	check("registry: data/modules.json loads cleanly", r.errors.is_empty(), r.errors)
	var cloud: Array = r.modules.filter(func(m) -> bool: return m.category == "cloud")
	check("registry: two Cloud modules, The Internet and Parallel Computing",
		cloud.map(func(m) -> String: return m.title) == ["The Internet", "Parallel Computing"], cloud)
	for id in TASKS:
		var m: Dictionary = r.mission(id)
		check("registry: %s has its scene, a goal and an image" % id, m.get("scene") == TASKS[id] and m.has("goal")
			and m.get("image") == "task_" + id.replace(".", "_").replace("_internet_", "_").replace("_parallel_", "_"), m.get("image"))


func _test_lesson_words_are_right() -> void:
	var r = ModuleRegistry.load_from()
	var said := func(id: String) -> String: return " ".join(r.mission(id).success)
	for id in ["cloud_parallel.split_job", "build_network.distribute", "build_network.pi_cluster"]:
		check("lesson: %s calls work shared by many computers distributed computing" % id, "distributed computing" in said.call(id), said.call(id))
	for id in ["cloud_parallel.rebuild_route", "build_network.redundancy"]:
		check("lesson: %s says what redundancy is and what it gives: fault tolerance" % id, "redundancy" in said.call(id)
			and "fault tolerant" in said.call(id), said.call(id))
	check("lesson: routing's success is true for any way round, so it names no router", not "Router" in said.call("cloud_internet.routing"), said.call("cloud_internet.routing"))
	check("lesson: rebuild's success doesn't promise the laptop's own link", "between the routers and the server" in said.call("cloud_parallel.rebuild_route"),
		said.call("cloud_parallel.rebuild_route"))
	check("lesson: DNS isn't asked every time (computers remember answers)", not "Every time" in said.call("cloud_internet.addresses_dns"))
	check("lesson: follow's success doesn't say how many routers there were", not "each router passed it" in said.call("cloud_internet.follow_a_packet"))
	check("lesson: the cluster isn't said to speed up forever", not "Adding a machine adds speed" in said.call("build_network.pi_cluster"))
	check("lesson: the rack's intro doesn't say you see every front", not "every machine's front" in " ".join(r.mission("build_network.server_rack").intro))


## A registry made from data/modules.json with one Cloud task changed.
func _registry_with(change: Callable) -> Array:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/modules.json"))
	for module in data.modules:
		for m in module.missions:
			if m.id == "addresses_dns":
				change.call(m)
	var r = ModuleRegistry.new()
	r.read(data)
	return r.errors


func _test_registry_checks_cloud_fields() -> void:
	var bad_dns := _registry_with(func(m) -> void: m.dns["ocs.cloud"] = "10.9.9.9")
	check("registry: a DNS answer no device has is caught", bad_dns.any(func(e) -> bool: return e.contains(".dns:")), bad_dns)
	var bad_host := _registry_with(func(m) -> void: m.parts.Packet.host = "nowhere.cloud")
	check("registry: a packet host that DNS doesn't know is caught", bad_host.size() == 1 and "host" in bad_host[0], bad_host)
	var bad_goal := _registry_with(func(m) -> void: m.goal = {"followed": {"from": "laptop"}})
	check("registry: a followed goal needs from and to", bad_goal.size() == 1 and "followed" in bad_goal[0], bad_goal)
	var bad_broken := _registry_with(func(m) -> void: m.broken = [["router_a"]])
	check("registry: broken must be port pairs", bad_broken.size() == 1 and "broken" in bad_broken[0], bad_broken)


func _test_story_wires_the_tasks() -> void:
	var map = StoryMap.load_from(manager.registry)
	check("story: data/story.json loads cleanly", map.errors.is_empty(), map.errors)
	var s: Dictionary = map.states("cloud", func(_id: String) -> bool: return false)
	check("story: Cloud Act 1 starts with Follow a packet", s.get("cloud_internet.follow_a_packet") == StoryMap.NEXT, s)
	check("story: the other four Cloud tasks are playable, locked until then",
		["cloud_internet.addresses_dns", "cloud_internet.routing", "cloud_parallel.rebuild_route", "cloud_parallel.split_job"]
			.all(func(id) -> bool: return s.get(id) == StoryMap.LOCKED), s)
	check("story: Cloud progress counts the five", map.progress("cloud", func(_id: String) -> bool: return false) == [0, 5])


# --- The scenes and the space -------------------------------------------------

func _test_scenes_load() -> void:
	for id in TASKS:
		var mission := await _mission(TASKS[id])
		check("%s: loads with no problems" % id, mission.problems.is_empty(), mission.problems)
		check("%s: it's the mission the manager runs" % id, manager.mission.get("full_id") == id, manager.mission.get("full_id"))


func _test_cloud_space() -> void:
	var mission := await _mission(FOLLOW)
	var room: Node3D = mission.get_node("Room")
	check("space: the workshop's walls, floor and desk aren't there",
		["BackWall", "Floor", "Desk"].all(func(n) -> bool: return not room.has_node(n)))
	check("space: nor is the rest of the room: ceiling, shelves and the rack corner", room.virtual_room().is_empty(), room.virtual_room())
	check("space: the invisible table is, so parts let go of land on it", room.has_node("Table/CollisionShape3D"))
	var space: Node3D = mission.get_node("CloudSpace")
	check("space: it has the grid floor, the platform and towers in the distance",
		space.has_node("GridFloor") and space.has_node("Platform") and space.get_node("Scenery").get_child_count() >= 8)
	var env: Environment = (room.get_node("WorldEnvironment") as WorldEnvironment).environment
	check("space: the sky is the Cloud's", env.sky != null and (env.sky.sky_material as ProceduralSkyMaterial).sky_top_color == CloudStyle.SKY_TOP)
	check("space: the scenery casts no shadows (cheap on the Quest)", not (room.get_node("Sun") as DirectionalLight3D).shadow_enabled)
	var server: Node3D = mission.get_node("Server")
	var tops: Array = [server.get_node("Label").global_position.y]
	check("space: a tower is under 30 cm tall, in reach on the platform", tops[0] < 0.9 + 0.3, tops)


## Two towers for each Cloud task finished, in either mode; Room extras on Hide
## leaves the skyline as it was.
func _test_the_skyline_lights_up() -> void:
	var saves := root.get_node("SaveService")
	saves.reset_story()
	saves.reset_free_play()
	var ids := TASKS.keys()
	for row in [[0, 0], [2, 4], [5, 10]]:
		for id in ids.slice(0, row[0]):
			saves.record_task_result(id, 100, 60, 1, saves.MODE_STORY, "cloud")
		if row[0] == 2:
			saves.record_task_result(ids[0], 90, 60, 1)  # again in Free Play: still one task
		var space: Node3D = (await _mission(FOLLOW)).get_node("CloudSpace")
		var glowing := space.get_node("Scenery").get_children().filter(func(tower: Node) -> bool:
			return tower.find_children("*", "MeshInstance3D", true, false).all(
				func(m: MeshInstance3D) -> bool: return m.material_override != null and m.material_override.emission_enabled))
		check("skyline: %d Cloud tasks light %d of 10 towers" % row, glowing.size() == row[1] and space.towers_lit == row[1], [glowing.size(), space.towers_lit])
	var space: Node3D = root.find_child("CloudSpace", true, false)
	space.light_towers(3)
	check("skyline: an ending can light them one by one", space.towers_lit == 3)
	saves.set_setting("room_extras", "hide")
	space = (await _mission(FOLLOW)).get_node("CloudSpace")
	check("skyline: Room extras on Hide leaves every tower as the artist made it",
		space.get_node("Scenery").find_children("*", "MeshInstance3D", true, false).all(func(m: MeshInstance3D) -> bool: return m.material_override == null))
	saves.set_setting("room_extras", "show")
	saves.reset_story()
	saves.reset_free_play()


# --- Act 1, task 1: Follow a packet --------------------------------------------

func _test_follow_a_packet() -> void:
	var mission := await _mission(FOLLOW)
	var flow: Node = mission.flow
	check("follow: the route is laptop, A, B, C, server", mission.followed_route() == ["laptop", "router_a", "router_b", "router_c", "server"],
		mission.followed_route())
	check("follow: the packet shows who it's for", mission.get_node("Packet/Address").text == "To: Server")
	await _plug(mission, "Packet", "Laptop/Outbox")
	check("follow: dropped in the Outbox, it's sent: the tray is empty again", not mission.get_node("Packet").visible)
	check("follow: and one packet is on its way", flow.live.size() + flow.queued.size() == 1)
	check("follow: the checklist ticks sending it", _panel_text(mission).contains("[x] Send the packet from your laptop"), mission.panel.lines)
	await _run_flow(flow, func() -> bool: return mission.hops_seen.has("router_b"))
	check("follow: the hops are ticked as it gets there", mission.hops_seen.slice(0, 3) == ["laptop", "router_a", "router_b"]
		and not mission.hops_seen.has("server") and manager.state == manager.State.ACTIVE, mission.hops_seen)
	check("follow: the packet on the links is the Cloud's token", flow.live.size() == 1 and flow.live[0].node.has_node("Mesh/Model"))
	await _run_flow(flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("follow: it arrives at the server, and that finishes the task", manager.state == manager.State.SUCCESS and manager.score == 100,
		[manager.state, manager.score])


func _test_follow_says_the_packet_is_stuck() -> void:
	var mission := await _mission(FOLLOW)
	await _hold(mission, "Link2/EndA")
	check("follow: with a link out there's no way to the server", mission.graph.path("laptop", "server").is_empty())
	await _plug(mission, "Packet", "Laptop/Outbox")
	await _run_flow(mission.flow, func() -> bool: return false, 6.0)
	check("follow: a stuck packet doesn't look done: arriving is still to do", _panel_text(mission).contains("[  ] Arrives at"), mission.panel.lines)
	check("follow: and the panel says there's no way through, and what to do", _panel_text(mission).contains("no way through")
		and _panel_text(mission).contains("Plug the loose link back in"), mission.panel.lines)
	await _hand_plug(mission, "Link2/EndA", "RouterA/Port1")
	check("follow: plugged back in, the route is listed again", _panel_text(mission).contains("[  ] Passes Router B")
		and not _panel_text(mission).contains("no way through"), mission.panel.lines)
	await _run_flow(mission.flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("follow: and the packet gets there", manager.state == manager.State.SUCCESS)


func _test_follow_says_watch() -> void:
	var mission := await _mission(FOLLOW)
	await _plug(mission, "Packet", "Laptop/Outbox")
	check("follow: once sent, the panel says to watch where it goes", _panel_text(mission).to_lower().contains("watch where it goes"), mission.panel.lines)


func _test_hint_goes_when_there_is_nothing_left_to_do() -> void:
	var mission := await _mission(FOLLOW)
	mission.get_node("Room/MouseGrabber").part_grabbed.emit(null)
	check("follow: before sending, the hint says where the packet goes", mission.panel.hint_showing(), mission.panel.hint)
	await _plug(mission, "Packet", "Laptop/Outbox")
	check("follow: once it's sent there's only watching left, so no hint", not mission.panel.hint_showing() or mission.panel.hint == "", mission.panel.hint)
	mission = await _mission(ROUTING)
	mission.flow.set_process(false)
	await _hand_plug(mission, "SpareLink/EndA", "RouterA/Port3")
	check("routing: with one end in, the hint is still there", mission.panel.hint != "")
	await _hand_plug(mission, "SpareLink/EndB", "RouterC/Port2")
	check("routing: with the new path made, it goes", mission.panel.hint == "", mission.panel.hint)
	mission = await _mission(REBUILD)
	mission.cut_step_s = 0.0
	await _hand_plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _hand_plug(mission, "SpareA/EndB", "RouterB/Port3")
	check("rebuild: after a failed test the hint stays", mission.panel.hint != "")


func _test_follow_wrong_drop_is_a_mistake() -> void:
	var mission := await _mission(FOLLOW)
	await _drag(mission, "Packet", _over(mission, "RouterA/Port3"))
	check("follow: a packet dropped on a link port is turned away", mission.get_node("Packet").visible
		and not mission.get_node("Packet").is_installed)
	check("follow: that's one mistake", manager.mistakes == 1, manager.mistakes)


# --- Act 1, task 2: IP addresses and DNS ----------------------------------------

func _test_dns_send_too_early() -> void:
	var mission := await _mission(DNS)
	check("dns: each server shows its IP address", mission.get_node("Server2/Address").text == "10.0.0.2"
		and mission.get_node("Server1/Address").text == "10.0.0.1")
	check("dns: the packet says it's for ocs.cloud, a name", mission.get_node("Packet/Address").text == "To: ocs.cloud")
	await _plug(mission, "Packet", "Laptop/Outbox")
	check("dns: sent before the lookup, it's too early", not mission.get_node("Packet").is_installed and manager.mistakes == 1,
		manager.mistakes)
	check("dns: and the panel says to ask DNS first", _panel_text(mission).contains("Look the name up at the DNS server first"), mission.panel.lines)


func _test_dns_perfect_run() -> void:
	var mission := await _mission(DNS)
	var flow: Node = mission.flow
	await _plug(mission, "Packet", "Dns/Lookup")
	var packet: Node = mission.get_node("Packet")
	check("dns: looked up, the packet now carries the address", packet.get_node("Address").text.begins_with("To: 10.0.0.2"),
		packet.get_node("Address").text)
	check("dns: it's still free to pick up (the tray only passes it on)", not packet.is_installed and packet.can_grab())
	check("dns: the panel says what DNS answered", _panel_text(mission).contains("ocs.cloud is at 10.0.0.2"), mission.panel.lines)
	await _plug(mission, "Packet", "Laptop/Outbox")
	check("dns: then sent, it goes to Server 10.0.0.2", flow.live.size() + flow.queued.size() == 1 and mission.destination_of(packet) == "server_2")
	await _run_flow(flow, func() -> bool: return manager.state == manager.State.SUCCESS)
	check("dns: it's delivered, and that finishes the task with no mistakes", manager.state == manager.State.SUCCESS
		and manager.score == 100 and flow.arrived_count("laptop", "server_2") == 1, [manager.state, manager.score])
	check("dns: nothing went to the other servers", flow.arrived_count("laptop", "server_1") == 0 and flow.arrived_count("laptop", "server_3") == 0)


func _test_dns_says_the_packet_is_stuck() -> void:
	var mission := await _mission(DNS)
	var out := ""
	for i in range(1, 7):
		# The link on the way to Server 10.0.0.2, whichever that is.
		var cable: Node = mission.get_node("Link%d" % i)
		if [cable.port_a, cable.port_b].any(func(z) -> bool: return z != null and z.get_parent().name == "Server2"):
			out = "Link%d/EndA" % i
	await _hold(mission, out)
	await _plug(mission, "Packet", "Dns/Lookup")
	await _plug(mission, "Packet", "Laptop/Outbox")
	await _run_flow(mission.flow, func() -> bool: return false, 6.0)
	check("dns: a packet with no way to go says so", manager.state == manager.State.ACTIVE and _panel_text(mission).contains("no way through"), mission.panel.lines)


## The question to a DNS server goes over the network too.
func _test_dns_needs_a_way_to_the_dns_server() -> void:
	var mission := await _mission(DNS)
	await _hand(mission, "Link2/EndA", Vector3(0.0, 1.0, 0.4))
	await _hand_plug(mission, "Packet", "Dns/Lookup")
	check("dns: with its link out, the DNS server gives no answer", mission.looked_up.is_empty() and not _panel_text(mission).contains("is at 10.0.0.2"), mission.panel.lines)
	check("dns: the panel says why, and it's no mistake", _panel_text(mission).contains("no way through from your laptop to the DNS server")
		and manager.mistakes == 0, [mission.panel.lines, manager.mistakes])
	await _hand_plug(mission, "Link2/EndA", "RouterA/Port4")
	await _hand_plug(mission, "Packet", "Dns/Lookup")
	check("dns: with the link back it answers", _panel_text(mission).contains("is at 10.0.0.2"), mission.panel.lines)


# --- Act 1, task 3: Route around a broken path ----------------------------------

func _test_routing_hint_is_true_with_a_link_out() -> void:
	var mission := await _mission(ROUTING)
	mission.flow.set_process(false)
	manager.note_grab()
	check("routing: the hint is the spare link", mission._current_hint().contains("spare link"), mission._current_hint())
	await _hand(mission, "Link4/EndA", Vector3(0.2, 1.0, 0.35))
	await _hand_plug(mission, "SpareLink/EndA", "RouterA/Port3")
	await _hand_plug(mission, "SpareLink/EndB", "RouterC/Port2")
	check("routing: with Router C's own link out, it says to plug that back in", mission.panel.hint == "Plug the loose link back in.", mission.panel.hint)


func _test_routing_broken_ports_take_nothing() -> void:
	var mission := await _mission(ROUTING)
	check("routing: no path to the server at the start", mission.graph.path("laptop", "server").is_empty())
	var light: MeshInstance3D = mission.devices.router_b.port_light(mission.get_node("RouterB/Port1"))
	check("routing: the broken link's ports show red", light.shown_color() == light.cut_color)
	await _plug(mission, "SpareLink/EndA", "RouterB/Port1")
	check("routing: the broken link's port takes no new link", not mission.get_node("SpareLink/EndA").is_installed)
	check("routing: and says to find another way round", _panel_text(mission).contains("Find another way round"), mission.panel.lines)


func _test_link_text_waits_for_both_ends() -> void:
	var mission := await _mission(ROUTING)
	mission.flow.set_process(false)
	await _hand_plug(mission, "SpareLink/EndA", "RouterA/Port3")
	check("links: one end in isn't linked yet: the panel asks for the other", not _panel_text(mission).contains("hop between")
		and _panel_text(mission).contains("Now plug in the other end"), mission.panel.lines)
	await _hand_plug(mission, "SpareLink/EndB", "RouterC/Port2")
	check("links: both ends in, it says which two are linked", _panel_text(mission).contains("Linked! Packets can now hop between Router A and Router C"),
		mission.panel.lines)
	await _hand_plug(mission, "SpareLink/EndB", "RouterA/Port4")
	check("links: a link with both ends in one router joins nothing, and says so", _panel_text(mission).contains("Both ends are in Router A")
		and not _panel_text(mission).contains("Linked!"), mission.panel.lines)


func _test_failed_cut_test_does_not_hide_the_next_step() -> void:
	var mission := await _mission(REBUILD)
	mission.cut_step_s = 0.0
	await _hand_plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _hand_plug(mission, "SpareA/EndB", "RouterC/Port2")
	check("rebuild: after the first spare link the test says one cut still splits it", _panel_text(mission).contains("One cut still splits the network"), mission.panel.lines)
	await _hand_plug(mission, "SpareB/EndA", "RouterC/Port1")
	check("rebuild: plugging the next link's first end asks for its other end, not about the old test", _panel_text(mission).contains("Now plug in the other end"),
		mission.panel.lines)


func _test_routing_perfect_run() -> void:
	var mission := await _mission(ROUTING)
	var flow: Node = mission.flow
	await _run_flow(flow, func() -> bool: return false, 4.0)
	check("routing: while it's broken, nothing gets through", flow.arrived_count("laptop", "server") == 0 and mission.rerouted_arrived == 0)
	await _plug(mission, "SpareLink/EndA", "RouterB/Port3")
	await _plug(mission, "SpareLink/EndB", "RouterC/Port2")
	check("routing: the spare link through Router C makes a path", mission.graph.path("laptop", "server")
		== ["laptop", "router_a", "router_b", "router_c", "server"], mission.graph.path("laptop", "server"))
	await _run_flow(flow, func() -> bool: return manager.state == manager.State.SUCCESS, 60.0)
	check("routing: three packets get through, and that finishes the task", manager.state == manager.State.SUCCESS
		and mission.rerouted_arrived >= 3 and manager.score == 100, [manager.state, mission.rerouted_arrived, manager.score])
	check("routing: the stream stops when it's done", flow.streams.is_empty())


func _test_routing_packets_get_through_one_by_one() -> void:
	var mission := await _mission(ROUTING)
	var flow: Node = mission.flow
	flow.set_process(false)
	await _run_flow(flow, func() -> bool: return false, 20.0)
	await _plug(mission, "SpareLink/EndA", "RouterB/Port3")
	await _plug(mission, "SpareLink/EndB", "RouterC/Port2")
	var most := 0
	flow.next_delays = [0.4, 0.4, 0.0, 0.8, 0.4]  # what the ones sent next would wait: the same as the first in line
	for i in 1200:
		if manager.state == manager.State.SUCCESS:
			break
		var before: int = mission.rerouted_arrived
		flow.step(0.05)
		most = maxi(most, mission.rerouted_arrived - before)
	check("routing: after a long wait the packets still arrive one by one", manager.state == manager.State.SUCCESS and most == 1, [manager.state, most])


# --- Act 2, task 1: Rebuild a route when a link fails ----------------------------

func _test_rebuild_one_link_is_not_enough() -> void:
	var mission := await _mission(REBUILD)
	mission.cut_step_s = 0.0
	check("rebuild: packets reach the server along one path", not mission.graph.path("laptop", "server").is_empty())
	await _plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _plug(mission, "SpareA/EndB", "RouterC/Port2")
	check("rebuild: a link to Router C alone isn't a second path", manager.state == manager.State.ACTIVE)


func _test_rebuild_needs_two_ways_to_the_server() -> void:
	var mission := await _mission(REBUILD)
	mission.cut_step_s = 0.0
	await _hand_plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _hand_plug(mission, "SpareA/EndB", "RouterB/Port3")
	check("rebuild: a second link from Router A to Router B leaves one link to the server: not done", manager.state == manager.State.ACTIVE,
		[manager.state, mission.cut_report])
	mission = await _mission(REBUILD)
	mission.cut_step_s = 0.0
	await _hand_plug(mission, "Link1/EndB", "Server/Port3")
	check("rebuild: nor is the laptop's only link put straight into the server", mission.graph.path("laptop", "server") == ["laptop", "server"]
		and manager.state == manager.State.ACTIVE, manager.state)


func _test_rebuild_takes_any_second_path() -> void:
	var mission := await _mission(REBUILD)
	mission.cut_step_s = 0.0
	await _hand_plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _hand_plug(mission, "SpareA/EndB", "Server/Port3")
	check("rebuild: a link straight from Router A to the server is a second path", manager.state == manager.State.SUCCESS, mission.cut_report)
	mission = await _mission(REBUILD)
	mission.cut_step_s = 0.0
	await _hand_plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _hand_plug(mission, "SpareA/EndB", "RouterB/Port3")
	await _hand_plug(mission, "SpareB/EndA", "RouterB/Port4")
	await _hand_plug(mission, "SpareB/EndB", "Server/Port3")
	check("rebuild: so are two links all the way", manager.state == manager.State.SUCCESS, mission.cut_report)
	mission = await _mission(REBUILD)
	mission.cut_step_s = 0.0
	await _hand_plug(mission, "SpareA/EndA", "RouterC/Port1")
	await _hand_plug(mission, "SpareA/EndB", "Server/Port4")
	await _hand_plug(mission, "SpareB/EndA", "RouterC/Port3")
	await _hand_plug(mission, "SpareB/EndB", "RouterA/Port4")
	check("rebuild: and Router C, joined in any order and any ports", manager.state == manager.State.SUCCESS, mission.cut_report)


func _test_rebuild_perfect_run() -> void:
	var mission := await _mission(REBUILD)
	mission.cut_step_s = 0.0
	await _plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _plug(mission, "SpareA/EndB", "RouterC/Port2")
	await _plug(mission, "SpareB/EndA", "RouterC/Port1")
	await _plug(mission, "SpareB/EndB", "Server/Port3")
	for i in 30:
		if manager.state == manager.State.SUCCESS:
			break
		await process_frame
	check("rebuild: with a second path through Router C, any one link can fail", manager.state == manager.State.SUCCESS
		and manager.score == 100, [manager.state, mission.cut_report])


func _test_rebuild_packets_go_round_each_cut() -> void:
	var mission := await _mission(REBUILD)
	var flow: Node = mission.flow
	await _run_flow(flow, func() -> bool: return flow.arrived_count("laptop", "server") >= 1)
	await _plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _plug(mission, "SpareA/EndB", "RouterC/Port2")
	await _plug(mission, "SpareB/EndA", "RouterC/Port1")
	await _plug(mission, "SpareB/EndB", "Server/Port3")
	var over := [false]
	mission.cuts_tested.connect(func(_ok) -> void: over[0] = true)
	var on_a_cut := []
	var round_c := {}
	var until := Time.get_ticks_msec() + 30000
	while not over[0] and Time.get_ticks_msec() < until:
		var red := []
		for port in mission.zone_of:
			if mission.devices[port.get_slice(":", 0)].port_light(mission.zone_of[port]).is_cut:
				red.append(port)
		for p in flow.live:
			if p.link.is_empty() or p.dist == 0.0:
				continue
			if red.has(p.link.a):
				on_a_cut.append([p.index, p.link.a])
			elif p.link.a.begins_with("router_c") or p.link.b.begins_with("router_c"):
				for port in red:
					round_c[port] = true
		await process_frame
	check("rebuild: no packet rides a link shown as cut", on_a_cut.is_empty(), on_a_cut.slice(0, 3))
	check("rebuild: with Router A to Router B cut, packets go round by Router C", round_c.has("router_a:port1"), round_c.keys())
	check("rebuild: and with Router B to the server cut too", round_c.has("router_b:port1"), round_c.keys())
	check("rebuild: the test over, it's done", manager.state == manager.State.SUCCESS)


func _test_rebuild_unplugging_stops_the_test() -> void:
	var mission := await _mission(REBUILD)
	mission.cut_step_s = 0.5
	await _hand_plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _hand_plug(mission, "SpareA/EndB", "Server/Port3")
	await _hold(mission, "Link1/EndA")
	await create_timer(1.6).timeout
	check("rebuild: the laptop's link pulled out mid-test ends the test", mission.cut_report.is_empty() and not mission.testing_cuts, mission.cut_report)
	check("rebuild: and the panel says the laptop is unplugged", _panel_text(mission).contains("Unplugged: Your laptop")
		and not _panel_text(mission).contains("Add a second path"), mission.panel.lines)


# --- Act 2, task 2: Split a job across servers -----------------------------------

func _test_split_job_needs_a_link() -> void:
	var mission := await _mission(SPLIT)
	check("split: four servers with job trays on top", mission.job_zones.size() == 4)
	check("split: three are linked to the router, Server 4 isn't", mission._on_network("server_1") and mission._on_network("server_3")
		and not mission._on_network("server_4"))
	await _drag(mission, "Jobs/Job1", _over(mission, "Server4/Job"))
	check("split: Server 4 turns work away until it's linked", not mission.get_node("Jobs/Job1").is_installed and manager.mistakes == 0)
	await _plug(mission, "SpareLink/EndA", "Router/Port3")
	await _plug(mission, "SpareLink/EndB", "Server4/Port1")
	await _drag(mission, "Jobs/Job1", _over(mission, "Server4/Job"))
	check("split: linked, it takes work", mission.get_node("Jobs/Job1").is_installed and mission.job_counts.server_4 == 1, mission.job_counts)


func _test_cloud_says_what_the_cloud_has() -> void:
	var mission := await _mission(SPLIT)
	await _drag(mission, "Jobs/Job1", _over(mission, "Server4/Job"))
	check("split: Server 4 says to link it to the router; there's no switch here", _panel_text(mission).contains("the router")
		and not _panel_text(mission).contains("switch"), mission.panel.lines)
	for i in 12:
		await _drag(mission, "Jobs/Job%d" % (i + 1), _over(mission, "Server%d/Job" % (i % 3 + 1)))
	check("split: the bonus tip is about blocks and servers", _panel_text(mission).contains("blocks") and _panel_text(mission).contains("servers")
		and not _panel_text(mission).contains("tiles") and not _panel_text(mission).contains("machines"), mission.panel.lines)
	var board: String = "\n".join(mission.job_board.get_node("TimeBar").lines)
	check("split: so is the time panel", board.contains("Servers: 3") and not board.contains("Machines"), board)
	mission = await _mission(REBUILD)
	mission.cut_step_s = 5.0
	await _plug(mission, "SpareA/EndA", "RouterA/Port3")
	await _hand_plug(mission, "SpareA/EndB", "Server/Port3")
	mission._show_checklist("")
	check("rebuild: the test cuts links, between the routers and the server", _panel_text(mission).contains("any one link between the routers and the server")
		and not _panel_text(mission).contains("cable"), mission.panel.lines)


func _test_cloud_names_read_well() -> void:
	var mission := await _mission(DNS)
	mission._show_checklist("")
	check("dns: the steps are things to do, not places", _panel_text(mission).contains("Look up ocs.cloud at the DNS server")
		and _panel_text(mission).contains("Send the packet from your laptop"), mission.panel.lines)
	check("dns: the goal doesn't give the address away", _panel_text(mission).contains("The packet gets from your laptop to ocs.cloud")
		and not _panel_text(mission).contains("10.0.0.2"), mission.panel.lines)
	await _plug(mission, "Packet", "Dns/Lookup")
	mission._show_checklist("")
	check("dns: looked up, it says which server that is", _panel_text(mission).contains("ocs.cloud (10.0.0.2)"), mission.panel.lines)
	mission = await _mission(ROUTING)
	mission._show_checklist("")
	check("routing: names fit in the sentence", _panel_text(mission).contains("from your laptop to the server"), mission.panel.lines)


func _test_split_job_one_block_is_no_speedup() -> void:
	var mission := await _mission(SPLIT)
	await _drag(mission, "Jobs/Job1", _over(mission, "Server1/Job"))
	var line: String = mission.job_board.get_node("TimeBar").lines[0]
	var said := RegEx.create_from_string("Speedup ([0-9.]+)").search(line)
	check("split: one block on one server is no faster than one server", said == null or float(said.get_string(1)) <= 1.0, line)


func _test_split_job_says_its_jobs_wait() -> void:
	var mission := await _mission(SPLIT)
	for i in 4:
		await _drag(mission, "Jobs/Job%d" % (i + 1), _over(mission, "Server1/Job"))
	var cable: Node = mission.get_node("Link1")
	check("split: Link 1 is Server 1's", [cable.port_a, cable.port_b].any(func(z) -> bool: return z.get_parent().name == "Server1"))
	await _hold(mission, "Link1/EndA")
	check("split: a server that loses its link says its blocks are waiting", _panel_text(mission).contains("Server 1 is off the network")
		and _panel_text(mission).contains("waiting (4)"), mission.panel.lines)


## "Yes! Linked!" is no use when the link went to the wrong place: what is still
## wrong stays on the panel.
func _test_a_wrong_link_keeps_the_reason() -> void:
	var mission := await _mission(DNS)
	var end := _end_at(mission, "Server2")
	await _hold(mission, end)
	await _plug(mission, "Packet", "Dns/Lookup")
	await _plug(mission, "Packet", "Laptop/Outbox")
	await _run_flow(mission.flow, func() -> bool: return false, 6.0)
	await _hand_plug(mission, end, _free_port(mission, "Server3"))
	check("dns: linked to the wrong server, it still says the packet has no way", mission.get_node(end).is_installed
		and _panel_text(mission).contains("no way through") and _panel_text(mission).contains("Check which ports"), mission.panel.lines)
	mission = await _mission(SPLIT)
	for i in 4:
		await _drag(mission, "Jobs/Job%d" % (i + 1), _over(mission, "Server1/Job"))
	end = _end_at(mission, "Server1")
	await _hand_plug(mission, end, _free_port(mission, "Server4"))
	check("split: Server 1's link in Server 4, it still says Server 1's blocks wait", mission.get_node(end).is_installed
		and _panel_text(mission).contains("Server 1 is off the network"), mission.panel.lines)
	await _hand_plug(mission, end, _free_port(mission, "Server1"))
	check("split: back in Server 1, all is well and it says so", _panel_text(mission).contains("Linked!")
		and not _panel_text(mission).contains("off the network"), mission.panel.lines)
	# A link that joins a tower to itself has its own words.
	await _hand_plug(mission, "SpareLink/EndA", _free_port(mission, "Server4"))
	await _hand_plug(mission, "SpareLink/EndB", _free_port(mission, "Server4"))
	check("split: both ends in one server says that first", _panel_text(mission).contains("Both ends are in Server 4"), mission.panel.lines)


## The end of a link that is in this tower.
func _end_at(mission: Node3D, tower: String) -> String:
	for cable in mission.cables:
		for end in ["EndA", "EndB"]:
			var zone: Node = cable.port_a if end == "EndA" else cable.port_b
			if zone and zone.get_parent().name == tower:
				return "%s/%s" % [cable.name, end]
	return ""


func _free_port(mission: Node3D, tower: String) -> String:
	for zone in mission.get_node(tower).ports():
		if not zone.is_filled():
			return str(mission.get_path_to(zone))
	return ""


## A block let go anywhere on a server is for that server: its front is ports
## from top to bottom, and links and ports aren't what the player asked about.
func _test_split_job_takes_a_block_on_the_front() -> void:
	var mission := await _mission(SPLIT)
	var job := 0
	for server in ["Server1", "Server2", "Server3"]:
		for up in [0.04, 0.11, 0.2]:
			job += 1
			await _drag(mission, "Jobs/Job%d" % job, mission.get_node(server).global_position + Vector3(0, up, 0.039))
	check("split: a block let go on the front of a server goes on top of it", mission.job_zones.keys().map(func(id) -> int:
		return mission.job_zones[id].installed_parts.size()) == [3, 3, 3, 0] and manager.mistakes == 0,
		[mission.job_zones.keys().map(func(id) -> int: return mission.job_zones[id].installed_parts.size()), manager.mistakes, mission.panel.lines])
	await _drag(mission, "Jobs/Job10", mission.get_node("Server4").global_position + Vector3(0, 0.11, 0.039))
	check("split: one with no link still says to link it first", not mission.get_node("Jobs/Job10").is_installed and manager.mistakes == 0
		and _panel_text(mission).contains("the router"), mission.panel.lines)


func _test_split_job_even_run() -> void:
	var mission := await _mission(SPLIT)
	for i in 12:
		await _drag(mission, "Jobs/Job%d" % (i + 1), _over(mission, "Server%d/Job" % (i % 3 + 1)))
	check("split: 12 jobs across three servers finishes the task", manager.state == manager.State.SUCCESS, mission.job_counts)
	check("split: with Server 4 left idle, no bonus: 90", manager.score == 90, manager.score)
	var job: Node3D = mission.get_node("Jobs/Job10")
	check("split: the jobs stack up on top of the server", job.global_position.y > mission.get_node("Jobs/Job1").global_position.y + 0.05,
		[job.global_position.y, mission.get_node("Jobs/Job1").global_position.y])
	mission = await _mission(SPLIT)
	await _plug(mission, "SpareLink/EndA", "Router/Port3")
	await _plug(mission, "SpareLink/EndB", "Server4/Port1")
	for i in 12:
		await _drag(mission, "Jobs/Job%d" % (i + 1), _over(mission, "Server%d/Job" % (i % 4 + 1)))
	check("split: linking Server 4 and spreading 3 each earns the bonus: 100", manager.state == manager.State.SUCCESS
		and manager.score == 100, [manager.score, mission.job_counts])


# --- What the player aims at is where they see it -----------------------------

const PortChecks := preload("res://tests/port_checks.gd")


## Carries a part to a slot as a hand does.
func _put(mission: Node3D, part_path: String, slot_path: String) -> void:
	var part: GrabbablePart = mission.get_node(part_path)
	part.grab()
	part.global_position = _over(mission, slot_path)
	await _settle()
	part.drop()
	await _settle()


func _test_cloud_ports_are_the_models_own() -> void:
	for id in TASKS:
		var mission := await _mission(TASKS[id])
		var eye: Vector3 = mission.get_node("Room/Camera3D").global_position
		# The laptop is made of plain shapes, with its port on its side.
		var wrong := PortChecks.ports_off_their_models(mission, ["Laptop/Port1"])
		check("%s: every port is the model's own port" % id, wrong.is_empty(), "; ".join(wrong))
		wrong = PortChecks.lights_off_their_models(mission)
		check("%s: the link lights sit on their models" % id, wrong.is_empty(), "; ".join(wrong))
		wrong = PortChecks.labels_out_of_sight(mission, eye)
		check("%s: no label is behind something or over a panel" % id, wrong.is_empty(), "; ".join(wrong))


func _test_cloud_labels_can_be_read() -> void:
	root.size = Vector2i(1280, 720)
	for id in TASKS:
		var mission := await _mission(TASKS[id])
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		var small := PortChecks.labels_too_small(mission, camera, 7.0)
		check("%s: every word is 7 pixels high or more" % id, small.is_empty(), "; ".join(small))
		var piled := PortChecks.labels_on_each_other(mission, camera)
		check("%s: no word lies on another" % id, piled.is_empty(), "; ".join(piled))


## Job blocks stood in the server's crystal, on their side: their numbers faced
## the wall.
func _test_job_blocks_stand_on_the_server() -> void:
	root.size = Vector2i(1280, 720)
	var mission := await _mission(SPLIT)
	for n in [1, 2, 3]:
		await _put(mission, "Jobs/Job%d" % n, "Server1/Job")
	var top := -INF
	for m: MeshInstance3D in mission.get_node("Server1/Mesh").find_children("*", "MeshInstance3D", true, false):
		top = maxf(top, (m.global_transform * m.get_aabb()).end.y)
	var middle: Vector3 = mission.get_node("Server1").global_position
	var wrong := []
	for n in [1, 2, 3]:
		var block: MeshInstance3D = mission.get_node("Jobs/Job%d/Mesh/Block" % n)
		var box := block.global_transform * block.get_aabb()
		if box.position.y < top - 0.002:
			wrong.append("%d: %.0f mm in the server" % [n, (top - box.position.y) * 1000.0])
		var off := Vector2(box.get_center().x - middle.x, box.get_center().z - middle.z).length()
		if off > 0.003:
			wrong.append("%d: %.0f mm off its middle" % [n, off * 1000.0])
		if mission.get_node("Jobs/Job%d/Number" % n).billboard == BaseMaterial3D.BILLBOARD_DISABLED:
			wrong.append("%d: its number lies on its side" % n)
	check("the job blocks stand on the server, in the middle", wrong.is_empty(), "; ".join(wrong))
	var out := Array(PortChecks.labels_out_of_sight(mission, mission.get_node("Room/Camera3D").global_position)).filter(func(l) -> bool: return "Job" in l)
	check("and the player can read every number", out.is_empty(), "; ".join(out))


## One wrong link must not end the level: whatever port of a tower the player
## can see, the mouse can take the link out of it again.
func _test_plugged_links_can_be_pulled_out() -> void:
	for row in [[ROUTING, "SpareLink/EndA", ["RouterC/Port2", "RouterC/Port3", "RouterB/Port3", "RouterD/Port3", "Server/Port2"]],
			[REBUILD, "SpareA/EndA", ["RouterA/Port3", "RouterC/Port2", "RouterC/Port3", "RouterB/Port3", "Server/Port3"]],
			[SPLIT, "SpareLink/EndA", ["Router/Port3", "Server4/Port1", "Server4/Port3"]]]:
		var stuck := []
		for port in row[2]:
			var mission := await _mission(row[0])
			var end: GrabbablePart = mission.get_node(row[1])
			await _put(mission, row[1], port)
			var camera: Camera3D = mission.get_node("Room/Camera3D")
			var taken = mission.get_node("Room/MouseGrabber").try_grab_at(camera.unproject_position(end.global_position))
			if taken != end:
				stuck.append("%s (got %s)" % [port, taken])
		check("%s: a link plugged into a tower can be pulled out again with the mouse" % row[0].get_file().get_basename(), stuck.is_empty(), stuck)


func _test_pulled_link_looks_pulled() -> void:
	for id in TASKS:
		var mission := await _mission(TASKS[id])
		var ports := []
		for device in mission.devices.values():
			ports.append_array(device.ports())
		var fooled := []
		for part in mission.parts:
			if not part.is_installed:
				continue
			part.grab()
			part.global_position = Vector3(0.0, 1.3, 0.45)
			await _settle()
			part.drop()
			for port in ports:
				if not part.is_installed and part.global_position.distance_to(port.snap_transform().origin) < 0.05:
					fooled.append("%s at %s" % [mission.get_path_to(part), mission.get_path_to(port)])
		check("%s: a link pulled out and let go of doesn't look plugged in" % id, fooled.is_empty(), fooled)


func _test_split_job_bars_and_piles() -> void:
	var mission := await _mission(SPLIT)
	await _put(mission, "SpareLink/EndA", "Router/Port3")
	await _put(mission, "SpareLink/EndB", "Server4/Port1")
	for i in 11:
		await _put(mission, "Jobs/Job%d" % (i + 1), "Server%d/Job" % (i % 4 + 1))
	var eye: Vector3 = mission.get_node("Room/Camera3D").global_position
	var solid := PortChecks._solids(mission).filter(func(row) -> bool: return not mission.job_board.is_ancestor_of(row[0]))
	var hidden := []
	for bar in ["SequentialBar", "ParallelBar"]:
		var mesh: MeshInstance3D = mission.job_board.get_node(bar + "/Mesh")
		for x in [-0.45, 0.0, 0.45]:
			var hit := PortChecks._first_hit(solid, eye, (mesh.global_transform * Vector3(x, 0, 0)).move_toward(eye, 0.01))
			if hit != "":
				hidden.append("%s behind %s" % [bar, hit])
	check("split: nothing stands in front of the two time bars", hidden.is_empty(), hidden)
	var over := []
	for i in 11:
		var at: Vector3 = mission.get_node("Jobs/Job%d" % (i + 1)).global_position
		for panel in [mission.panel, mission.job_board.get_node("TimeBar")]:
			if PortChecks._behind_is_panel(panel, eye, at):
				over.append("Job%d over %s" % [i + 1, panel.name])
	check("split: the piles of jobs cover neither panel", over.is_empty(), over)


## The trays are within a standing arm's reach (0.9 m from the shoulder).
func _test_trays_are_in_reach() -> void:
	var shoulder := Vector3(0.0, 1.35, 0.55)
	var far := []
	for row in [[FOLLOW, "Laptop/Outbox"], [DNS, "Laptop/Outbox"], [DNS, "Dns/Lookup"], [SPLIT, "Server1/Job"],
			[SPLIT, "Server2/Job"], [SPLIT, "Server3/Job"], [SPLIT, "Server4/Job"]]:
		var mission := await _mission(row[0])
		var reach: float = mission.get_node(row[1]).snap_transform().origin.distance_to(shoulder)
		if reach > 0.9:
			far.append("%s %s: %.2f m" % [mission.name, row[1], reach])
	check("the Cloud's trays are all in arm's reach", far.is_empty(), far)
