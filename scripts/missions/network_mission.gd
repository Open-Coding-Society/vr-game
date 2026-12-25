extends "res://scripts/missions/mission.gd"
## The script every "Build a Network" mission uses (Story IRL Act 4).
##
## mission.gd finishes a mission when every slot is filled. A network mission
## finishes when the *network* meets the mission's goal instead, e.g. "all
## three PCs reach each other", whichever of the switch's 8 ports the
## cables went into. So the ports are `optional` slots in data/modules.json,
## and the mission's "goal" there says what has to be true.
##
## It keeps one NetworkGraph (scripts/network/network_graph.gd): every device
## in the scene (scripts/network/network_device.gd) is in it, and every cable
## (scripts/parts/cable.gd) adds a link when both its ends are in ports and
## takes it away when one comes out. After each change it lights the ports,
## updates the PCs' screens and checks the goal: one small check per kind
## of goal, below.

const NetworkGraph := preload("res://scripts/network/network_graph.gd")
const NetworkDevice := preload("res://scripts/network/network_device.gd")
const PacketFlow := preload("res://scripts/network/packet_flow.gd")

## The network changed: a cable went in or came out.
signal network_changed
## The redundancy check has cut every link in turn and shown the results.
signal cuts_tested(passed: bool)
## The shared work is done: how many jobs each machine did, in scene order.
## Lets the sounds play the job one by one and then side by side.
signal jobs_finished(counts: Array)

## How long the redundancy check shows each cut (seconds): long enough to see
## a packet turn and take the other way. Tests set 0.
@export var cut_step_s := 1.5

var graph := NetworkGraph.new()
## Device id -> its node.
var devices: Dictionary = {}
## Port SnapZone -> its id in the graph ("pc_a:eth0"), and back.
var port_of: Dictionary = {}
var zone_of: Dictionary = {}
## The cables in the scene.
var cables: Array = []

## Whole messages that have arrived: "from>to" -> how many packets they had.
var delivered: Dictionary = {}
## cut_then_restore: the marked cable was pulled out, packets have a way
## through again right now, and this many arrived since they have.
var was_cut := false
var restored := false
var arrived_since_restore := 0
## jobs_done: device id -> how many jobs are on it (connected machines only).
var job_counts: Dictionary = {}
## The goal was met and the mission is ending.
var finished := false
## Screens something else is writing on (a packet flow), by device id.
var screens_in_use: Dictionary = {}
## The redundancy check: what each cut did, one line per link, and whether
## it is running now.
var cut_report := PackedStringArray()
var testing_cuts := false
## Which run of the check this is, so one that was stopped knows it, and the
## link it is showing as cut ({} between cuts).
var _cut_run := 0
var _cutting := {}
## What the redundancy check last told the player.
var _cut_note := ""
## The scene's packets (scripts/network/packet_flow.gd, a child named
## PacketFlow, or one made here for a mission with a "stream" and no such
## child), or null in a mission without them.
var flow: Node = null
## Distributed work: the job board (scripts/network/job_board.gd, a child
## named JobBoard) and each machine's Job slot by device id.
var job_board: Node = null
var job_zones: Dictionary = {}
## The device a machine must reach to get work (the switch the job comes from).
@export var job_host := "switch"


## The shared text with this mission's own words in it ("words" in its
## registry entry): a link in the Cloud where the desk has a cable.
func say(key: String, values := {}) -> String:
	return super(key, values.merged(manager.registry.words_for(config)))


func _ready() -> void:
	super._ready()
	if config.is_empty():
		return
	_build_network()
	var stream: Dictionary = config.get("stream", {})
	flow = find_child("PacketFlow", true, false)
	if flow == null and not stream.is_empty():
		flow = PacketFlow.new()
		flow.name = "PacketFlow"
		add_child(flow)
	if flow:
		flow.setup(self)
		flow.packet_arrived.connect(func(from_id, to_id, _i) -> void: note_packet_arrived(from_id, to_id))
		flow.message_delivered.connect(func(from_id, to_id, packets, _text) -> void: note_delivered(from_id, to_id, packets))
	job_board = find_child("JobBoard", true, false)
	if job_board:
		job_board.say = say
		job_board.machines_word = _first_up(manager.registry.words_for(config).machines)
	for id in devices:
		var job := devices[id].get_node_or_null("Job") as SnapZone
		if job and zones.has(job):
			job_zones[id] = job
			job.gate = func(_part) -> String: return "" if _on_network(id) else \
				say("off_network", {"name": _name(id), "host": _in_text(job_host)})
	for cable in cables:
		cable.plug_in_start_ports()
	if flow and not stream.is_empty():
		flow.stream(stream.from, stream.to)
	_changed()


## Puts every device and port in the graph and listens to every cable.
func _build_network() -> void:
	for node in find_children("*", "StaticBody3D", true, false):
		if node.get_script() != NetworkDevice:
			continue
		if node.device_id == "" or devices.has(node.device_id):
			_problem('device "%s" needs a device_id of its own' % get_path_to(node))
			continue
		devices[node.device_id] = node
		graph.add_device(node.device_id, node.kind, node.ports().size())
		for zone in node.ports():
			var id: String = node.port_id(zone)
			port_of[zone] = id
			zone_of[id] = zone
	for node in find_children("*", "Node3D", true, false):
		if node.has_signal("plugged") and node.has_method("plug_in_start_ports"):
			cables.append(node)
			node.plugged.connect(_on_cable_plugged)
			node.unplugged.connect(_on_cable_unplugged)
			_label_one_end(node)
	for id in goal_devices():
		if not devices.has(id):
			_problem('the goal names "%s", but no device in the scene has that device_id' % id)


## With many cables on a desk, a label over every plug is a pile of text: a
## cable's name shows over one loose end only (the first, if both are).
func _label_one_end(cable: Node) -> void:
	for end_name in ["EndA", "EndB"]:
		var end := cable.get_node_or_null(end_name)
		if end and end.has_signal("installed"):
			end.installed.connect(func(_part, _zone) -> void: _show_cable_label(cable))
			end.removed.connect(func(_part, _zone) -> void: _show_cable_label(cable))
	_show_cable_label(cable)


func _show_cable_label(cable: Node) -> void:
	var shown := false
	for end_name in ["EndA", "EndB"]:
		var end := cable.get_node_or_null(end_name)
		var tag := cable.get_node_or_null(end_name + "/Name") as Label3D
		if end and tag:
			tag.visible = not shown and not end.is_installed
			shown = shown or tag.visible


## Every device id the goal names.
func goal_devices() -> Array:
	var goal: Dictionary = config.get("goal", {})
	var out := []
	for key in goal:
		var value = goal[key]
		match key:
			"connected", "survives_any_single_cut", "between", "from":
				out.append_array(value)
			"reach":
				out.append(value)
			"delivered":
				out.append_array([value.from, value.to])
			"cut_then_restore":
				out.append_array(value.map(func(p) -> String: return NetworkGraph.device_of(p)))
	return out


## A message card dropped into a device's Outbox (a part whose registry entry
## says who it is "to") is sent as packets.
func _on_snapped(zone: SnapZone, part: GrabbablePart) -> void:
	super(zone, part)
	# "Linked!" is no news while something is still wrong: that stays up. (Both
	# ends in one device has its own words, unless the cut test has had its say.)
	var cable := part.get_parent()
	if cables.has(cable) and cable.is_plugged() and not finished and not testing_cuts and manager.state == manager.State.ACTIVE \
			and _is_something_wrong() and (_cut_note != "" or cable.port_a.get_parent() != cable.port_b.get_parent()):
		_show_checklist("")
	var entry: Dictionary = config.parts.get(str(get_path_to(part)), {})
	var device := zone.get_parent()
	if entry.has("to") and flow and device.get_script() == NetworkDevice and manager.state == manager.State.ACTIVE:
		flow.send(device.device_id, entry.to, int(entry.get("packets", 4)), str(entry.get("text", "")))
		if _stuck_note() != "":
			_show_checklist("")
	if job_zones.values().has(zone):
		_changed()
		if manager.state == manager.State.ACTIVE:
			_show_checklist(_installed_text(zone, part))  # _changed drew the list without it


## A cable joins nothing until both its ends are in, so after the first one
## the panel asks for the other.
func _installed_text(zone: SnapZone, part: GrabbablePart) -> String:
	var cable := part.get_parent()
	if not cables.has(cable) or not port_of.has(zone):
		return super(zone, part)
	if not cable.is_plugged():
		return "%s %s" % [super(zone, part), say("other_end")]
	var a := NetworkGraph.device_of(port_of[cable.port_a])
	var b := NetworkGraph.device_of(port_of[cable.port_b])
	if a == b:
		return say("same_device", {"name": _in_text(a)})
	return _joined_text(zone, part, a, b)


## Both ends of a cable are in, one in device `a` and one in `b`.
func _joined_text(zone: SnapZone, part: GrabbablePart, _a: String, _b: String) -> String:
	return super._installed_text(zone, part)


func _on_removed(zone: SnapZone, part: GrabbablePart) -> void:
	super(zone, part)
	if job_zones.values().has(zone):
		_changed()


func _on_cable_plugged(_cable: Node, zone_a: Area3D, zone_b: Area3D) -> void:
	if port_of.has(zone_a) and port_of.has(zone_b):
		note_plugged(port_of[zone_a], port_of[zone_b])


func _on_cable_unplugged(_cable: Node, zone_a: Area3D, zone_b: Area3D) -> void:
	if port_of.has(zone_a) and port_of.has(zone_b):
		note_unplugged(port_of[zone_a], port_of[zone_b])


## A cable now joins ports a and b ("pc_a:eth0").
func note_plugged(a: String, b: String) -> void:
	if not graph.connect_ports(a, b):
		return
	_check_restored()
	_show_port(a, "up")
	_show_port(b, "up")
	_changed()


## The cable that joined ports a and b came out.
func note_unplugged(a: String, b: String) -> void:
	graph.disconnect_ports(a, b)
	_show_port(a, "off")
	_show_port(b, "off")
	was_cut = was_cut or _is_cut_link(a, b)
	_check_restored()
	_changed()


## Whether the packets have a way through again after the marked cable came
## out, as the network is now: plugged back in and pulled out again before one
## arrives, they don't. Its two ports are red while they have none.
func _check_restored() -> void:
	if not was_cut:
		return
	var joined := _cut_devices_joined()
	if joined != restored:
		restored = joined
		arrived_since_restore = 0
	for port in _cut_ports():
		_show_port(port, "cut" if not restored else ("up" if graph.port_in_use(port) else "off"))


## A whole message of `packets` packets arrived (scripts/network/packet_flow.gd).
func note_delivered(from_id: String, to_id: String, packets: int) -> void:
	var key := "%s>%s" % [from_id, to_id]
	delivered[key] = maxi(delivered.get(key, 0), packets)
	_changed()


## One packet arrived, of a message or a stream.
func note_packet_arrived(_from_id: String, _to_id: String) -> void:
	# One that was on its way already can arrive while its sender is cut off.
	if restored and _stream_has_a_way():
		arrived_since_restore += 1
		_changed()


func _changed() -> void:
	if testing_cuts:
		_stop_cut_test()
	_count_jobs()
	_update_screens()
	network_changed.emit()
	if manager == null:
		return  # not in a scene (a test checking the goals on their own)
	if config.get("goal", {}).has("survives_any_single_cut"):
		_redundancy_changed()
	elif not finished and manager.state == manager.State.ACTIVE:
		if goal_met():
			_finish()
		else:
			_show_checklist("")


func _finish() -> void:
	finished = true
	if flow:
		flow.stop_streams()
	if not job_zones.is_empty() and job_board and job_board.is_even(_all_job_counts()):
		manager.add_bonus(config.scoring.balanced_bonus)
	for z in zones:
		z.locked = true
	manager.complete()
	if not job_counts.is_empty():
		jobs_finished.emit(job_counts.values())


# --- Distributed work ---------------------------------------------------------

## True when a machine can reach the device its work comes from.
func _on_network(id: String) -> bool:
	return not graph.path(id, job_host).is_empty()


## Jobs on each machine that is on the network, for the goal.
func _count_jobs() -> void:
	if job_zones.is_empty():
		return
	job_counts.clear()
	for id in job_zones:
		if _on_network(id):
			job_counts[id] = job_zones[id].installed_parts.size()
	if job_board:
		job_board.show_times(int(config.goal.jobs_done), job_counts.values())


## Jobs on every machine in the scene, on the network or not, in scene order.
func _all_job_counts() -> Array:
	return job_zones.values().map(func(z) -> int: return z.installed_parts.size())


func _result_extras() -> PackedStringArray:
	var out := PackedStringArray()
	if job_board and not job_zones.is_empty():
		out.append(job_board.summary(int(config.goal.jobs_done), job_counts.values()))
		if job_board.is_even(_all_job_counts()):
			out.append(say("bonus", {"why": say("bonus_even"), "points": config.scoring.balanced_bonus}))
		else:
			out.append(say("bonus_missed", {"how": say("bonus_share"), "points": config.scoring.balanced_bonus}))
	return out


# --- The redundancy check -----------------------------------------------------

## Once the devices are all connected, the game tests the network for real:
## it takes each link down in turn (its lights go red and packets have to go
## another way), says what that cut did, and puts it back. If no one cut
## splits them, the mission is done.
func _redundancy_changed() -> void:
	if finished or manager.state != manager.State.ACTIVE:
		return
	var ids := _cut_goal_devices()
	_cut_note = ""
	if graph.all_connected(ids):
		_test_cuts(ids)
	else:
		cut_report.clear()
		_show_checklist("")  # says who is cut off: _standing_note


func _test_cuts(ids: Array) -> void:
	testing_cuts = true
	_cut_run += 1
	var run := _cut_run
	cut_report.clear()
	var passed := true
	for result in graph.cut_results(ids, true):
		_cutting = result
		graph.set_link_up(result.a, result.b, false)
		if flow:
			flow.step(0.0)  # packets leave the link in the same frame it goes red
		_show_port(result.a, "cut")
		_show_port(result.b, "cut")
		# The PCs that lost their way; the switches only when no PC did.
		var lost: Array = result.cut_off.filter(func(id) -> bool: return id in config.goal.survives_any_single_cut)
		var what := say("cut_ok") if result.ok else say("cut_lost", {"names": _names(lost if not lost.is_empty() else result.cut_off)})
		cut_report.append("%s %s: %s" % ["[x]" if result.ok else "[  ]", _link_name(result.a, result.b), what])
		passed = passed and result.ok
		_show_checklist(say("cut_testing"))
		if cut_step_s > 0.0:
			await get_tree().create_timer(cut_step_s).timeout
			if not is_inside_tree() or run != _cut_run:
				return
		_end_cut()
	testing_cuts = false
	passed = passed and _goal_survives_any_single_cut(ids)
	cuts_tested.emit(passed)
	if passed:
		_finish()
	else:
		_cut_note = say("cut_split")
		_show_checklist(_cut_note)


## The network changed while it was being tested: what the test found so far is
## about a network that isn't there any more. _changed starts it again if the
## devices are still connected.
func _stop_cut_test() -> void:
	_cut_run += 1
	testing_cuts = false
	_end_cut()
	cut_report.clear()


## Puts back the link the check is showing as cut.
func _end_cut() -> void:
	if _cutting.is_empty():
		return
	graph.set_link_up(_cutting.a, _cutting.b, true)
	for port in [_cutting.a, _cutting.b]:
		_show_port(port, "up" if graph.port_in_use(port) else "off")
	_cutting = {}


## Why the redundancy check can't start: who isn't connected ("" when all are).
func _apart_note(ids: Array) -> String:
	if graph.all_connected(ids):
		return ""
	var unplugged := ids.filter(func(id) -> bool: return not graph.links.any(
		func(l) -> bool: return id in [NetworkGraph.device_of(l.a), NetworkGraph.device_of(l.b)]))
	if not unplugged.is_empty():
		return say("unplugged", {"names": _first_up(_names(unplugged))})
	var lost := ids.filter(func(id) -> bool: return graph.path(ids[0], id).is_empty())
	return _first_up(say("cut_apart", {"from": _in_text(ids[0]), "names": _names(lost)}))


## What must stay joined in the redundancy check: the goal's devices, and the
## switches it says need a second path between them ("between"). Without
## those, every PC on one switch would pass with no second path at all.
func _cut_goal_devices() -> Array:
	return config.goal.survives_any_single_cut + config.goal.get("between", [])


## "Switch 1 port 8 to Switch 2 port 8".
func _link_name(a: String, b: String) -> String:
	var za: Area3D = zone_of.get(a)
	var zb: Area3D = zone_of.get(b)
	return "%s to %s" % [za.display_name if za else a, zb.display_name if zb else b]


# --- The goals: one small check for each kind --------------------------------

## True when the network meets the mission's goal.
func goal_met() -> bool:
	var goal: Dictionary = config.get("goal", {})
	if goal.has("connected"):
		return _goal_connected(goal.connected)
	if goal.has("reach"):
		return _goal_reach(goal.reach, goal.from)
	if goal.has("delivered"):
		return _goal_delivered(goal.delivered)
	if goal.has("cut_then_restore"):
		return _goal_cut_then_restore()
	if goal.has("survives_any_single_cut"):
		return _goal_survives_any_single_cut(_cut_goal_devices())
	if goal.has("jobs_done"):
		return _goal_jobs_done(goal.jobs_done, goal.get("min_machines", 1))
	return false


## Every one of `ids` reaches every other.
func _goal_connected(ids: Array) -> bool:
	return graph.all_connected(ids)


## Each of `from_ids` has a way to `target`.
func _goal_reach(target: String, from_ids: Array) -> bool:
	return from_ids.all(func(id) -> bool: return not graph.path(id, target).is_empty())


## A whole message of at least `need.packets` packets went from need.from to need.to.
func _goal_delivered(need: Dictionary) -> bool:
	return delivered.get("%s>%s" % [need.from, need.to], 0) >= int(need.packets)


## The marked cable was pulled, the devices were joined again, and packets
## got through after that.
func _goal_cut_then_restore() -> bool:
	return was_cut and restored and arrived_since_restore > 0


## No one cable's cut splits `ids` (a one-port PC's own cable isn't tested:
## see NetworkGraph.survives_any_single_cut).
func _goal_survives_any_single_cut(ids: Array) -> bool:
	return graph.survives_any_single_cut(ids, true)


## At least `count` jobs are done, on at least `min_machines` machines.
func _goal_jobs_done(count: int, min_machines: int) -> bool:
	var total := 0
	var used := 0
	for id in job_counts:
		total += job_counts[id]
		if job_counts[id] > 0:
			used += 1
	return total >= count and used >= min_machines


# --- What the player sees -----------------------------------------------------

## With nothing new to say, the panel says what is wrong right now, if anything.
func _show_checklist(feedback: String, missed := false) -> void:
	super(feedback if feedback != "" else _standing_note(), missed)


## The goal's hint, as long as there is something to do about it: not while the
## packets are on their way or the links are being tested, nor when something
## else has to be put right first (the note says what).
func _current_hint() -> String:
	var note := _standing_note()
	if testing_cuts or restored or not _on_the_way().is_empty() or (note != "" and note != _cut_note):
		return ""
	return super()


## True while _standing_note() is about something to put right.
func _is_something_wrong() -> bool:
	return not _standing_note() in ["", say("packet_sent")]


## What the player should know about the network as it is now ("" when all is
## well). It stays on the panel until it's put right.
func _standing_note() -> String:
	var goal: Dictionary = config.get("goal", {})
	if finished:
		return ""
	if goal.has("survives_any_single_cut"):
		if testing_cuts:
			return say("cut_testing")
		return _cut_note if _cut_note != "" else _apart_note(_cut_goal_devices())
	for id in job_zones:
		var waiting: int = job_zones[id].installed_parts.size()
		if waiting > 0 and not _on_network(id):
			return say("work_waiting", {"name": _name(id), "count": waiting, "host": _in_text(job_host)})
	if _stuck_note() != "":
		return _stuck_note()
	if restored and not _stream_has_a_way():
		return _no_way_note(config.stream)
	return say("packet_sent") if not _on_the_way().is_empty() else ""


## What the player sends from one device to another in this mission, as
## {from, to}, or {} when it isn't about that.
func _trip() -> Dictionary:
	return config.get("goal", {}).get("delivered", {})


## The packets of that trip that haven't arrived yet.
func _on_the_way() -> Array:
	var trip := _trip()
	if flow == null or trip.is_empty():
		return []
	return (flow.live + flow.queued).filter(func(p) -> bool: return p.from == str(trip.from) and p.to == str(trip.to))


## Says so when what the player sends can't get there, and where it is stuck
## if it's sent already ("" when there's a way).
func _stuck_note() -> String:
	var trip := _trip()
	if trip.is_empty():
		return ""
	for p in _on_the_way():
		var at := str(p.get("at", p.from))
		if graph.path(at, p.to).is_empty():
			return say("packet_stuck", {"at": _in_text(at), "to": _destination_text(str(trip.to)), "fix": _fix_note()})
	return _no_way_note(trip) if _on_the_way().is_empty() and graph.path(str(trip.from), str(trip.to)).is_empty() else ""


## Says there's no way through between a trip's two ends, and what to do about it.
func _no_way_note(trip: Dictionary) -> String:
	return say("no_way", {"from": _in_text(str(trip.from)), "to": _destination_text(str(trip.to)), "fix": _fix_note()})


func _fix_note() -> String:
	return say("fix_loose" if cables.any(func(c) -> bool: return not c.is_plugged()) else "fix_ports")


## False while the mission's stream of packets has no way to where it's going.
func _stream_has_a_way() -> bool:
	var stream: Dictionary = config.get("stream", {})
	return stream.is_empty() or not graph.path(str(stream.from), str(stream.to)).is_empty()


## The checklist: what the goal needs, ticked as it comes true.
func _status_lines() -> PackedStringArray:
	var goal: Dictionary = config.get("goal", {})
	var out := PackedStringArray()
	if goal.has("connected"):
		# Slots that must be filled first (a rack's bays) come before the goal.
		out.append_array(super._status_lines())
		out.append(_tick(_goal_connected(goal.connected)) + _first_up(say("goal_connected", {"names": _names(goal.connected)})))
	elif goal.has("reach"):
		for id in goal.from:
			out.append(_tick(_goal_reach(goal.reach, [id])) + _first_up(say("goal_reach", {"name": _in_text(id), "target": _in_text(goal.reach)})))
	elif goal.has("delivered"):
		var d: Dictionary = goal.delivered
		out.append(_tick(_goal_delivered(d)) + say("goal_delivered", {"from": _in_text(d.from), "to": _destination_text(d.to)}))
	elif goal.has("cut_then_restore"):
		out.append(_tick(was_cut) + say("goal_cut"))
		out.append(_tick(restored) + say("goal_restored"))
		out.append(_tick(_goal_cut_then_restore()) + say("goal_flowing"))
	elif goal.has("survives_any_single_cut"):
		var ids: Array = goal.survives_any_single_cut
		out.append(_tick(graph.all_connected(ids)) + _first_up(say("goal_joined", {"names": _names(ids)})))
		out.append(_tick(finished) + say("goal_survives"))
		out.append_array(cut_report)
	elif goal.has("jobs_done"):
		var total := 0
		var used := 0
		for id in job_counts:
			total += job_counts[id]
			used += 1 if job_counts[id] > 0 else 0
		var need_machines: int = goal.get("min_machines", 1)
		out.append(_tick(total >= goal.jobs_done) + say("goal_jobs", {"done": total, "total": int(goal.jobs_done)}))
		out.append(_tick(used >= need_machines) + say("goal_machines", {"need": need_machines, "used": used}))
	return out


## Each PC's screen says what it can reach: "PC B found", "Internet: online".
func _update_screens() -> void:
	for id in devices:
		var device: Node = devices[id]
		var screen: Node = device.screen()
		if screen == null or screens_in_use.has(id):
			continue
		var found := PackedStringArray()
		var online := false
		for other in graph.reachable(id):
			var kind: String = graph.devices[other]
			if kind == "internet":
				online = true
			elif kind in ["pc", "server"]:
				found.append(_name(other))
		var lines := PackedStringArray()
		if found.is_empty() and not online:
			lines.append("Network: not connected")
		elif not found.is_empty():
			lines.append("%s found" % name_list(Array(found)))
		if online:
			lines.append("Internet: online")
		screen.show_desktop(device.display_name, lines)


func _show_port(port: String, state: String) -> void:
	var zone: Area3D = zone_of.get(port)
	if zone:
		devices[NetworkGraph.device_of(port)].set_port_state(zone, state)


## The marked cable's two ports (cut_then_restore), or [].
func _cut_ports() -> Array:
	return config.get("goal", {}).get("cut_then_restore", [])


func _is_cut_link(a: String, b: String) -> bool:
	var marked := _cut_ports()
	return marked.size() == 2 and ((marked[0] == a and marked[1] == b) or (marked[0] == b and marked[1] == a))


## The two devices the marked cable joined have a way to each other (in the
## same ports or in others), or the stream has its own way around them.
func _cut_devices_joined() -> bool:
	var marked := _cut_ports()
	var stream: Dictionary = config.get("stream", {})
	return (marked.size() == 2 and not graph.path(NetworkGraph.device_of(marked[0]), NetworkGraph.device_of(marked[1])).is_empty()) \
		or (not stream.is_empty() and not graph.path(str(stream.from), str(stream.to)).is_empty())


## A device's name for the player ("PC A"), or its id when it has none.
func _name(id: String) -> String:
	var device: Node = devices.get(id)
	return device.display_name if device and device.display_name != "" else id


## A device's name in the middle of a sentence: "PC A" and "Switch 1" as they
## are, "your laptop", and "the server" for one that's the only one.
func _in_text(id: String) -> String:
	var said := _name(id)
	var last := said.get_slice(" ", said.get_slice_count(" ") - 1)
	if last.length() == 1 or last.left(1).is_valid_int():
		return said
	if said.begins_with("Your "):
		return "your " + said.substr(5)
	var first := said.get_slice(" ", 0)
	return "the " + (said if first == first.to_upper() else said.left(1).to_lower() + said.substr(1))


## Where a message is going, as the checklist says it.
func _destination_text(id: String) -> String:
	return _in_text(id)


static func _first_up(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## "PC A and PC B", "PC A, PC B and PC C", "your laptop and the server".
func _names(ids: Array) -> String:
	var names := ids.map(func(id) -> String: return _in_text(id))
	if names.size() <= 1:
		return "".join(names)
	return "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names.back()]


static func _tick(done: bool) -> String:
	return "[x] " if done else "[  ] "
