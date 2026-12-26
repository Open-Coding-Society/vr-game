extends "res://scripts/missions/network_mission.gd"
## The script every Cloud task uses (Story Cloud Acts 1 and 2, and Free
## Play's Cloud tab). The Cloud is the same network as IRL Act 4 seen from
## inside: towers are network devices (scripts/network/network_device.gd),
## links are two-ended cables (scripts/parts/cable.gd) and packets ride them
## (scripts/network/packet_flow.gd). So everything network_mission.gd does
## works here too; this adds what the Cloud tasks need on top, each switched
## on by a field in the task's registry entry (data/modules.json):
##
## - "goal": {"followed": {"from", "to"}}: send a packet and see it through
##   every router on its way. The checklist ticks each hop as the packet
##   reaches it.
## - "goal": {"rerouted": {"from", "to", "packets"}}: packets stream from one
##   device to another and must get through (a broken path is in the way).
## - "addresses": device id -> IP address, shown on each tower. A packet
##   part with a "host" (a name, not an address) must be looked up first:
##   "dns": {name -> IP} and a slot with "lookup": true (the DNS server's
##   Lookup tray). Looked up, the packet shows its address and can be sent;
##   the Outbox slot "requires" the lookup, so sending first is "too early".
## - "broken": [[port, port], ...]: links that are broken at the start. The
##   scene shows the broken piece; this marks its two ports red.
##
## A packet part dropped in an Outbox is sent and disappears from the tray:
## it's the one you then see riding the links.

## The packet that is being followed hop by hop ("followed" goal): the
## devices it has reached so far, in order.
var hops_seen: Array[String] = []
## Packets of the stream that got through ("rerouted" goal).
var rerouted_arrived := 0
## Packet parts that have been looked up at a DNS server: part -> IP.
var looked_up: Dictionary = {}


func _ready() -> void:
	super._ready()
	if config.is_empty():
		return
	_show_addresses()
	# A server's front is ports from top to bottom: a block let go there is for
	# the tray on top.
	for id in job_zones:
		for port in devices[id].ports():
			port.passes_on = job_zones[id]
	for pair in config.get("broken", []):
		for port in pair:
			_show_port(port, "cut")
	for zone in zones:
		if config.slots.get(str(get_path_to(zone)), {}).get("lookup", false):
			zone.gate = _lookup_problem.bind(zone)
	if flow:
		flow.packet_hopped.connect(_on_packet_hopped)
		flow.packet_arrived.connect(_on_cloud_packet_arrived)
	# Each part with a destination shows it on its label.
	for path in config.parts:
		var entry: Dictionary = config.parts[path]
		if entry.has("host") or entry.has("to"):
			_label_packet(get_node_or_null(path), entry)


## Puts each tower's IP address on its Address label.
func _show_addresses() -> void:
	var addresses: Dictionary = config.get("addresses", {})
	for id in addresses:
		var device: Node = devices.get(id)
		if device == null:
			_problem('"addresses" names "%s", but no device in the scene has that device_id' % id)
			continue
		var tag := device.get_node_or_null("Address") as Label3D
		if tag:
			tag.text = str(addresses[id])


## The device that has IP address `ip` ("" when none has).
func device_with_address(ip: String) -> String:
	var addresses: Dictionary = config.get("addresses", {})
	for id in addresses:
		if str(addresses[id]) == ip:
			return id
	return ""


## Where a packet part is going: its "to" device, or, for one addressed by
## name, the device whose address DNS gave it ("" until it's looked up).
func destination_of(part: Node) -> String:
	var entry: Dictionary = config.parts.get(str(get_path_to(part)), {})
	if entry.has("to"):
		return str(entry.to)
	if looked_up.has(part):
		return device_with_address(looked_up[part])
	return ""


func _label_packet(part: Node, entry: Dictionary) -> void:
	if part == null:
		return
	var tag := part.get_node_or_null("Address") as Label3D
	if tag == null:
		return
	if looked_up.has(part):
		tag.text = "To: %s\n(%s)" % [looked_up[part], entry.get("host", "")]
	elif entry.has("host"):
		tag.text = "To: %s" % entry.host
	else:
		tag.text = "To: %s" % _name(str(entry.to))


func _on_snapped(zone: SnapZone, part: GrabbablePart) -> void:
	var path := str(get_path_to(part))
	var entry: Dictionary = config.parts.get(path, {})
	var slot: Dictionary = config.slots.get(str(get_path_to(zone)), {})
	if slot.get("lookup", false) and entry.has("host") and manager.state == manager.State.ACTIVE:
		_look_up(zone, part, entry)
		return
	if entry.has("host") and not entry.has("to") and manager.state == manager.State.ACTIVE:
		# Sending a packet addressed by name: it goes to the address DNS gave.
		super(zone, part)
		var to := destination_of(part)
		var device := zone.get_parent()
		if flow and to != "" and device.get_script() == NetworkDevice:
			flow.send(device.device_id, to, int(entry.get("packets", 1)), str(entry.get("text", "")))
			_sent(part)
		return
	super(zone, part)
	if entry.has("to") and manager.state == manager.State.ACTIVE and zone.get_parent().get_script() == NetworkDevice:
		_sent(part)


func _joined_text(_zone: SnapZone, _part: GrabbablePart, a: String, b: String) -> String:
	return say("installed_role", {"role": say("linked", {"a": _in_text(a), "b": _in_text(b)})})


## The packet went out: the token in the tray is now the one on the links.
func _sent(part: Node) -> void:
	part.visible = false
	var want: Dictionary = config.get("goal", {}).get("followed", {})
	if not want.is_empty() and hops_seen.is_empty():
		hops_seen.append(str(want.from))
	_changed()


func _trip() -> Dictionary:
	return config.get("goal", {}).get("followed", super())


## Why a DNS server can't be asked now ("" when it can): the question goes over
## the network too, so whoever sends the packet needs a way to it.
func _lookup_problem(_packet, zone: SnapZone) -> String:
	var asks := str(_trip().get("from", ""))
	var dns: String = zone.get_parent().device_id
	if asks == "" or not graph.path(asks, dns).is_empty():
		return ""
	return _no_way_note({"from": asks, "to": dns})


## DNS answers: the packet now carries the server's address.
func _look_up(zone: SnapZone, part: GrabbablePart, entry: Dictionary) -> void:
	var dns: Dictionary = config.get("dns", {})
	var host := str(entry.host)
	if not dns.has(host):
		_problem('the packet\'s host "%s" isn\'t in "dns"' % host)
		return
	looked_up[part] = str(dns[host])
	_label_packet(part, entry)
	_changed()
	_show_checklist(say("dns_answer", {"host": host, "ip": dns[host]}))


## A device's name; one that shares it with others (three servers) is told
## apart by its IP address.
func _name(id: String) -> String:
	var said := super(id)
	var address: String = str(config.get("addresses", {}).get(id, ""))
	if address != "" and devices.keys().any(func(other) -> bool: return other != id and devices[other].display_name == said):
		return "%s %s" % [said, address]
	return said


## A packet addressed by name goes to that name. Its IP address is the answer
## the player looks up, so it only shows once they have.
func _destination_text(id: String) -> String:
	var dns: Dictionary = config.get("dns", {})
	for host in dns:
		if device_with_address(str(dns[host])) == id:
			return "%s (%s)" % [host, dns[host]] if looked_up.values().has(str(dns[host])) else host
	return super(id)


func _on_packet_hopped(from_id: String, to_id: String, _index: int, at_id: String) -> void:
	var want: Dictionary = config.get("goal", {}).get("followed", {})
	if want.is_empty() or want.from != from_id or want.to != to_id:
		return
	if hops_seen.is_empty():
		hops_seen.append(from_id)
	if not hops_seen.has(at_id):
		hops_seen.append(at_id)
	_changed()


func _on_cloud_packet_arrived(from_id: String, to_id: String, _index: int) -> void:
	var want: Dictionary = config.get("goal", {}).get("rerouted", {})
	if want.is_empty() or want.from != from_id or want.to != to_id:
		return
	rerouted_arrived += 1
	_changed()


func goal_met() -> bool:
	var goal: Dictionary = config.get("goal", {})
	if goal.has("followed"):
		return hops_seen.has(str(goal.followed.to))
	if goal.has("rerouted"):
		return rerouted_arrived >= int(goal.rerouted.get("packets", 1))
	if goal.has("delivered") and not goals.all(func(z: SnapZone) -> bool: return z.is_filled()):
		return false  # every step (the DNS lookup) first
	return super.goal_met()


## The route a followed packet takes: the devices it has reached, then the
## ones ahead of it as the network is now. With no way through, where it's
## going is still on the list: it isn't done until it gets there.
func followed_route() -> Array[String]:
	var want: Dictionary = config.get("goal", {}).get("followed", {})
	if want.is_empty():
		return []
	var at := str(want.from)
	for p in _on_the_way():
		at = str(p.get("at", at))
	var out := hops_seen.duplicate()
	for id in graph.path(at, str(want.to)) + [at, str(want.to)]:
		if not out.has(id):
			out.append(id)
	return out


func _status_lines() -> PackedStringArray:
	var goal: Dictionary = config.get("goal", {})
	var out := PackedStringArray()
	if goal.has("followed"):
		var want: Dictionary = goal.followed
		out.append(_tick(not hops_seen.is_empty()) + say("goal_send", {"from": _in_text(str(want.from))}))
		for id in followed_route():
			if id == want.from:
				continue
			out.append(_tick(hops_seen.has(id)) + say("goal_arrive" if id == want.to else "goal_pass", {"name": _in_text(id)}))
		return out
	if goal.has("rerouted"):
		var r: Dictionary = goal.rerouted
		out.append(_tick(not graph.path(str(r.from), str(r.to)).is_empty()) + say("goal_path", {"from": _in_text(str(r.from)), "to": _in_text(str(r.to))}))
		var need := int(r.get("packets", 1))
		out.append(_tick(rerouted_arrived >= need) + say("goal_through", {"done": mini(rerouted_arrived, need), "total": need}))
		return out
	if goal.has("delivered") and not goals.is_empty():
		# Steps first (look up the address, then send), then the delivery.
		out.append_array(_step_lines())
	out.append_array(super._status_lines())
	return out


## With a path made, the stream does the rest. The goal's own hint counts on the
## links that were in at the start, so one of those that's out comes first.
func _current_hint() -> String:
	var want: Dictionary = config.get("goal", {}).get("rerouted", {})
	if want.is_empty():
		return super()
	if _stream_has_a_way():
		return ""
	if cables.any(func(c) -> bool: return not c.start_ports.is_empty() and not c.is_plugged()):
		return say("fix_loose")
	return super()


## The steps before a delivery, as things to do rather than the slots' names.
func _step_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for zone in goals:
		var device: String = zone.get_parent().device_id
		if config.slots[str(get_path_to(zone))].get("lookup", false):
			out.append(_tick(zone.is_filled()) + say("goal_lookup", {"host": config.dns.keys()[0], "dns": _in_text(device)}))
		else:
			out.append(_tick(zone.is_filled()) + say("goal_send", {"from": _in_text(device)}))
	return out


## "I'm stuck" (scripts/missions/stuck_hints.gd): the Cloud's own goals'
## steps. Following a packet: send it, then which router it reaches next.
## Rerouting: cable round the broken link, then wait for the packets.
## The rest are the network's (network_mission.gd).
func stuck_step() -> Dictionary:
	var goal: Dictionary = config.get("goal", {})
	if goal.has("followed"):
		var want: Dictionary = goal.followed
		var join := _join_step([want.from], str(want.to))
		if not join.is_empty():
			join.why = "goal.followed"
			return join
		if hops_seen.is_empty():
			var step := _first_slot_step()
			if not step.is_empty():
				step.key = "follow"
				step.values.from = _in_text(str(want.from))
				step.why = "goal.followed"
				return step
		var route := followed_route()
		var at: String = hops_seen.back() if not hops_seen.is_empty() else str(want.from)
		var next: String = route[route.find(at) + 1] if route.find(at) >= 0 and route.find(at) + 1 < route.size() else str(want.to)
		var watch := _goal_step("watch_hops", {"to": _in_text(str(want.to)), "at": _in_text(at), "next": _in_text(next)}, [devices.get(next)])
		watch.why = "goal.followed"
		return watch
	if goal.has("rerouted"):
		var r: Dictionary = goal.rerouted
		var step := _join_step([r.from], str(r.to))
		if step.is_empty():
			var left := maxi(0, int(r.get("packets", 1)) - rerouted_arrived)
			step = _goal_step("wait_reroute", {"from": _in_text(str(r.from)), "to": _in_text(str(r.to)), "left": left,
				"packets": "packet" if left == 1 else "packets"}, [])
		step.why = "goal.rerouted"
		return step
	return super.stuck_step()
