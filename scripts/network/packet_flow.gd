extends Node3D
## Packets you can see: a message split into numbered packets that travel
## along the cables, hop by hop, and are put back in order at the far end.
##
## A network mission (scripts/missions/network_mission.gd) has one of these as
## a child named PacketFlow and calls setup() with itself. Each packet takes
## the network's path() and moves from port to port along the cable at
## `speed`, pausing at each switch or router. Each one also waits a small
## random time before it leaves, so they can arrive out of order.
##
## Wires bend, so on the way a packet follows its own cable's wire_point().
##
## If a link on a packet's way goes down (a cable is pulled out, or the
## redundancy check cuts it), the packet goes back to the last device it
## reached and takes another way from there. With no other way it waits in line
## at the port it would leave by, and the sender's screen says "Connection
## lost" until there is one. A stream stops sending while a few are waiting. If
## only the sender has a way, a packet waiting further on is sent again.
##
## Kept cheap for the Quest: packets are plain Node3Ds moved in step(), with
## no physics, and no more than `max_packets` are on the cables at once; the
## rest wait their turn at the sender.

const NetworkGraph := preload("res://scripts/network/network_graph.gd")
const PacketScene := preload("res://scenes/network/packet.tscn")

## One packet reached the device it was sent to. `index` counts from 1.
signal packet_arrived(from_id: String, to_id: String, index: int)
## Every packet of a message arrived, and it was put back together.
signal message_delivered(from_id: String, to_id: String, packets: int, text: String)
## A packet reached a device on its way (a router it passes through, or the
## device it was sent to). The Cloud's "Follow a packet" ticks these off.
signal packet_hopped(from_id: String, to_id: String, index: int, at_id: String)
## A sender's packets have no way through any more ("Connection lost" on its
## screen), and then they have one again. For the sounds; each comes once.
signal path_lost(from_id: String)
signal path_back(from_id: String)

## What a packet looks like: scenes/network/packet.tscn unless a mission sets
## its own (the Cloud's packet token). A "Label" child shows its number.
@export var packet_scene: PackedScene

## How fast a packet moves along a cable (meters per second).
@export var speed := 0.3
## How long a packet stops at a switch or a router (seconds).
@export var pause_s := 0.4
## Packets that have to go another way leave this long after each other
## (seconds), so they don't travel as one.
@export var leave_gap_s := 0.4
## Waiting packets stand in line, this far apart (meters). The Cloud's token is
## about twice the size of the cube.
@export var line_gap := 0.026
@export var token_line_gap := 0.048
## A stream holds back once this many of its sender's packets are stuck.
@export var most_waiting := 5
## Each packet waits up to this long before it leaves (seconds), so packets
## can arrive out of order.
@export var delay_spread := 0.8
## A stream sends one packet this often (seconds).
@export var stream_every_s := 0.7
## The most packets on the cables at once.
@export var max_packets := 20
## How high above a port a packet waits (meters).
@export var lift := 0.03
## How high over the wire's middle a packet's own middle is: it sits on it.
const OVER_THE_WIRE := 0.012
## A packet gets on and off the wire over this much of the way (meters), so it
## doesn't jump from where it waits.
const GET_ON := 0.03

## Set by setup(): the mission whose network the packets use.
var mission: Node = null
## Packets on their way: [{node, from, to, index, count, message, at, path,
## hop, link, cable, length, dist, wait, stuck, port, in_turn}], cable being the one it rides
## (null for a link with none), length how long the way along it is, port where it waits and
## in_turn whether it leaves behind others that were stuck there
var live: Array = []
## Packets waiting at their sender for room on the cables (max_packets).
var queued: Array = []
## Messages being sent: [{from, to, count, text, arrived}]
var messages: Array = []
## Streams: [{from, to, next_index, timer, arrived}]
var streams: Array = []
## Streams that have stopped. The sender's screen still says how many arrived.
var stopped_streams: Array = []
## The most packets ever on the cables at once (tests check the cap).
var peak := 0
## Delays (seconds) to use, in order, before random ones (tests set them).
var next_delays: Array = []
## Packets that have arrived: "from>to" -> how many.
var _arrived: Dictionary = {}
## The port packets last left a device by: "device>to" -> "device:port".
var _way_out: Dictionary = {}

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


## Called by the mission once its network is built.
func setup(owner_mission: Node) -> void:
	mission = owner_mission


## Splits a message from one device to another into `count` packets and
## sends them. The receiver's screen shows them put back in order.
func send(from_id: String, to_id: String, count: int, text: String) -> void:
	var message := {"from": from_id, "to": to_id, "count": count, "text": text, "arrived": []}
	messages.append(message)
	for i in count:
		_queue({"from": from_id, "to": to_id, "index": i + 1, "count": count, "message": message})
	_show_sender(from_id)


## Sends packets from one device to another, one every stream_every_s,
## until stop_streams().
func stream(from_id: String, to_id: String) -> void:
	streams.append({"from": from_id, "to": to_id, "next_index": 1, "timer": 0.0, "arrived": 0})


func stop_streams() -> void:
	stopped_streams.append_array(streams)
	streams.clear()


## Every packet that has arrived from one device to another so far.
func arrived_count(from_id: String, to_id: String) -> int:
	return _arrived.get("%s>%s" % [from_id, to_id], 0)


## True when some packet from `from_id` is stopped by a broken link.
func is_lost(from_id: String) -> bool:
	return live.any(func(p) -> bool: return p.from == from_id and p.stuck)


func _process(delta: float) -> void:
	step(delta)


## Moves everything on by `delta` seconds. _process calls it every frame;
## tests call it themselves with set_process(false).
func step(delta: float) -> void:
	if mission == null:
		return
	for s in streams:
		s.timer -= delta
		var waiting := live.filter(func(p) -> bool: return p.from == s.from and p.stuck).size()
		if s.timer <= 0.0 and live.size() + queued.size() < max_packets and waiting < most_waiting:
			s.timer = stream_every_s
			_queue({"from": s.from, "to": s.to, "index": s.next_index, "count": 0, "message": {}, "stream": s})
			s.next_index += 1
	while not queued.is_empty() and live.size() < max_packets:
		_launch(queued.pop_front())
	var lost_before := {}
	for p in live:
		lost_before[p.from] = lost_before.get(p.from, false) or p.stuck
	for p in live.duplicate():
		_move(p, delta)
	_line_up()
	var senders := {}
	for p in live:
		senders[p.from] = true
	for id in lost_before:
		senders[id] = true
	for id in senders:
		var lost := is_lost(id)
		if lost_before.get(id, false) != lost:
			_show_sender(id)
			if lost:
				path_lost.emit(id)
			else:
				path_back.emit(id)


func _queue(packet: Dictionary) -> void:
	if live.size() < max_packets:
		_launch(packet)
	else:
		queued.append(packet)


func _launch(packet: Dictionary) -> void:
	var node: Node3D = (packet_scene if packet_scene else PacketScene).instantiate()
	add_child(node)
	var tag := node.get_node_or_null("Label") as Label3D
	if tag:
		tag.text = "%d/%d" % [packet.index, packet.count] if packet.count > 0 else str(packet.index)
	packet.node = node
	packet.at = packet.from
	packet.path = []
	packet.hop = 0
	packet.link = {}
	packet.cable = null
	packet.length = 0.0
	packet.dist = 0.0
	packet.stuck = false
	packet.port = ""
	packet.wait = next_delays.pop_front() if not next_delays.is_empty() else _rng.randf_range(0.0, delay_spread)
	packet.in_turn = false
	node.global_position = _device_position(packet.from)
	live.append(packet)
	if live.any(func(p) -> bool: return p != packet and p.at == packet.at and p.in_turn and p.wait > 0.0):
		_leave_in_turn(packet)  # behind the ones that were stuck here
	peak = maxi(peak, live.size())


func _move(p: Dictionary, delta: float) -> void:
	if p.wait > 0.0:
		p.wait -= delta
		return
	var graph: NetworkGraph = mission.graph
	if p.at == p.to:
		_arrive(p)
		return
	if p.path.is_empty():
		p.path = graph.path(p.at, p.to)
		p.hop = 0
		if p.path.is_empty():
			_get_stuck(p)
			return
		if p.stuck:
			_leave_in_turn(p)
			return
	# It stays on the cable it's on, even if another one joins the same two.
	if p.link.is_empty():
		p.link = graph.link_between(p.path[p.hop], p.path[p.hop + 1])
		p.dist = 0.0
		if not p.link.is_empty():
			_way_out["%s>%s" % [p.at, p.to]] = p.link.a
			p.cable = _cable_on(p.link)
			p.length = _length_of(p)
	if p.link.is_empty() or not graph.is_link_up(p.link.a, p.link.b):
		# The cable on this hop is gone: back to the last device, and on from
		# there another way, if there is one.
		p.path = graph.path(p.at, p.to)
		p.hop = 0
		p.link = {}
		p.dist = 0.0
		if p.path.is_empty():
			_get_stuck(p)
		else:
			p.port = _way_out.get("%s>%s" % [p.at, p.to], p.port)
			_leave_in_turn(p)
		return
	var link: Dictionary = p.link
	p.dist += speed * delta
	if p.dist < p.length:
		var here := _on_the_way(p, p.dist)
		if packet_scene and p.length > 0.01:
			# A packet token rides nose first (+X) along the link it's on.
			var dir := (_on_the_way(p, minf(p.dist + 0.01, p.length)) - _on_the_way(p, maxf(p.dist - 0.01, 0.0))).normalized()
			var side := dir.cross(Vector3.UP)
			if side.length() > 0.01:
				p.node.global_basis = Basis(dir, side.normalized().cross(dir), side.normalized())
		p.node.global_position = here
		return
	# Reached the next device.
	p.node.global_position = _port_position(link.b)
	p.hop += 1
	p.at = p.path[p.hop]
	p.port = link.b
	p.in_turn = false
	p.link = {}
	p.dist = 0.0
	packet_hopped.emit(p.from, p.to, p.index, p.at)
	if p.at == p.to:
		_arrive(p)
	elif graph.devices.get(p.at) in NetworkGraph.FORWARDS:
		p.wait = pause_s


## The cable that joins a link's two ports, or null.
func _cable_on(link: Dictionary) -> Node:
	var ends := [mission.zone_of.get(link.a), mission.zone_of.get(link.b)]
	for cable in mission.cables:
		if cable.is_plugged() and ends.has(cable.port_a) and ends.has(cable.port_b):
			return cable
	return null


## How long a packet's way along its cable is. Measured once, when it gets on:
## a plugged cable stays where it is.
func _length_of(p: Dictionary) -> float:
	if p.cable == null:
		return maxf(_port_position(p.link.a).distance_to(_port_position(p.link.b)), 0.001)
	var length := 0.0
	for i in 8:
		length += p.cable.wire_point(i / 8.0).distance_to(p.cable.wire_point((i + 1) / 8.0))
	# A long road out in the Cloud is ridden faster (scripts/story/cloud_road.gd).
	if p.cable.get("pace"):
		length /= p.cable.pace
	return maxf(length, 0.001)


## Where a packet is after `dist` meters of its way: on the wire, and near a
## port on its way between the wire and where packets wait there.
func _on_the_way(p: Dictionary, dist: float) -> Vector3:
	var from := _port_position(p.link.a)
	var to := _port_position(p.link.b)
	var t := clampf(dist / p.length, 0.0, 1.0)
	if not is_instance_valid(p.cable):
		return from.lerp(to, t)
	var backwards: bool = p.cable.port_a != mission.zone_of.get(p.link.a)
	var up := Vector3(0, OVER_THE_WIRE, 0)
	var at: Vector3 = p.cable.wire_point(1.0 - t if backwards else t) + up
	var ease_over := minf(GET_ON, p.length / 2.0)
	if dist < ease_over:
		at += (from - p.cable.wire_point(1.0 if backwards else 0.0) - up) * (1.0 - dist / ease_over)
	elif p.length - dist < ease_over:
		at += (to - p.cable.wire_point(0.0 if backwards else 1.0) - up) * (1.0 - (p.length - dist) / ease_over)
	return at


## A packet with no way on waits where it is, unless its sender has a way: then
## it's sent again from there, as a real network does with a lost packet.
func _get_stuck(p: Dictionary) -> void:
	p.stuck = true
	if p.at != p.from and not mission.graph.path(p.from, p.to).is_empty():
		p.at = p.from
	p.port = _way_out.get("%s>%s" % [p.at, p.to], "" if p.at == p.from else p.port)


## Stands the packets waiting at each port in line, towards the player.
func _line_up() -> void:
	var in_line := {}
	for p in live:
		if p.dist > 0.0 or not (p.stuck or p.wait > 0.0):
			continue
		var spot := _port_position(p.port) if p.port != "" else _device_position(p.at)
		var key := str(spot)
		var place: int = in_line.get(key, 0)
		in_line[key] = place + 1
		p.node.global_position = spot + Vector3(0, 0, place * (token_line_gap if packet_scene else line_gap))


## A packet that has a way on again leaves after the others waiting where it is.
func _leave_in_turn(p: Dictionary) -> void:
	p.stuck = false
	p.in_turn = true
	p.wait = 0.0
	var last := 0.0
	for other in live:
		if other.at == p.at and not other.stuck:
			last = maxf(last, other.wait)
	p.wait = last + leave_gap_s


func _arrive(p: Dictionary) -> void:
	live.erase(p)
	remove_child(p.node)
	p.node.queue_free()
	var key := "%s>%s" % [p.from, p.to]
	_arrived[key] = _arrived.get(key, 0) + 1
	if p.has("stream"):
		p.stream.arrived += 1
	else:
		p.message.arrived.append(p.index)
	packet_arrived.emit(p.from, p.to, p.index)
	if p.has("stream"):
		_show_sender(p.from)
		return
	_show_receiver(p.message)
	if p.message.arrived.size() == p.message.count:
		_show_sender(p.from)
		message_delivered.emit(p.from, p.to, p.message.count, p.message.text)


## The sender's screen: how the sending is going, or "Connection lost".
func _show_sender(id: String) -> void:
	var screen := _screen(id)
	if screen == null:
		return
	var lines := PackedStringArray()
	if is_lost(id):
		lines.append("Connection lost")
		lines.append("Waiting for a way through...")
	else:
		for m in messages:
			if m.from == id:
				lines.append("To %s: %d of %d packets arrived" % [_name(m.to), m.arrived.size(), m.count])
		for s in streams + stopped_streams:
			if s.from == id:
				lines.append("Sending to %s" % _name(s.to))
				lines.append("Packets arrived: %d" % s.arrived)
	screen.show_desktop(_name(id), lines)


## The receiver's screen: the packets as they came, then in order, then the
## message itself once every packet is there.
func _show_receiver(message: Dictionary) -> void:
	var screen := _screen(message.to)
	if screen == null:
		return
	var arrived: Array = message.arrived
	var in_order := PackedStringArray()
	for i in range(1, message.count + 1):
		in_order.append(str(i) if arrived.has(i) else "_")
	var lines := PackedStringArray(["Arrived: " + ", ".join(arrived.map(func(i) -> String: return str(i))),
		"In order: " + ", ".join(in_order)])
	if arrived.size() == message.count:
		lines.append('"%s"' % message.text)
	screen.show_desktop("From " + _name(message.from), lines)


## Where packets wait at a device: just above its first port.
func _device_position(id: String) -> Vector3:
	var device: Node = mission.devices.get(id)
	if device == null:
		return global_position
	var ports: Array = device.ports()
	var base: Vector3 = ports[0].snap_transform().origin if not ports.is_empty() else device.global_position
	return base + Vector3(0, lift, 0)


func _port_position(port: String) -> Vector3:
	var zone: Area3D = mission.zone_of.get(port)
	return zone.snap_transform().origin + Vector3(0, lift, 0) if zone else _device_position(NetworkGraph.device_of(port))


## A device's screen, taken from the mission's own screen updates.
func _screen(id: String) -> Node:
	var device: Node = mission.devices.get(id)
	var screen: Node = device.screen() if device else null
	if screen:
		mission.screens_in_use[id] = true
	return screen


func _name(id: String) -> String:
	return mission._name(id)
