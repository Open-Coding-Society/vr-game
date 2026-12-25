extends "res://scripts/story/finale.gd"
## "Let it break", the end of the Cloud chapter: the network the player made
## safe in Rebuild a route, with its second path in. They send one packet and do
## nothing else. On the way a link breaks, the packet turns and goes the other
## way, and the answer comes back, lighting the skyline as it passes.
##
## Fault tolerance is when nothing happens to the user. So nothing is asked of
## them, and nothing is said until it's over.

const CloudStyle := preload("res://scripts/cloud/cloud_style.gd")
const BrokenModel := preload("res://models/cloud/cloud_link_broken.glb")

const SENDER := "laptop"
const SERVER := "server"
## The link that breaks, between the packet and where it's going, and how far the
## packet is on its way to the first of them when it does (0 to 1).
const BREAKS := ["router_b", "server"]
const BREAKS_AT := 0.5
const TOWERS := 10
## The one packet there is, bigger than in the tasks: all eyes are on it.
const PACKET_SIZE := 1.6
## How long the skyline stands lit before the panel speaks (seconds).
const REST_S := 1.6
## With Reduce motion on, a packet is at one tower and then at the next.
const STEP_S := 1.0

var broken := false
var _broken_link: Node3D
var _rest := -1.0
## The laptop's screen once it has its answer.
var _answered := StandardMaterial3D.new()

@onready var flow: Node3D = $PacketFlow
@onready var cloud: Node3D = $CloudSpace
@onready var packet: RigidBody3D = $Packet
@onready var _laptop_glow: MeshInstance3D = $Laptop/Mesh/Screen/Glow
@onready var outbox: Area3D = $Laptop/Outbox


func _build() -> void:
	plug_type = &"link"
	_build_network()
	_broken_link = _make_broken_link()
	_answered.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_answered.albedo_color = CloudStyle.BODY
	packet.part_type = &"packet"
	outbox.accepts = &"packet"
	outbox.snapped.connect(func(_zone, _part) -> void: start())
	flow.setup(self)
	flow.packet_hopped.connect(_on_hopped)
	flow.message_delivered.connect(_on_delivered)
	if MenuTheme.reduce_motion:
		flow.speed = 1000.0
		flow.pause_s = STEP_S


func _wait() -> void:
	super._wait()
	_clear_the_links()
	_set_broken(false)
	cloud.light_towers(0)
	_rest = -1.0
	_laptop_glow.material_override = null
	if packet.is_installed:
		outbox.installed_parts.clear()
		outbox.installed_part = null
		packet.uninstall()
	packet.visible = true
	packet.collision_layer = 1
	outbox.locked = false
	show_page(data.wait, [how(data.how)])


func start() -> void:
	if state != State.WAITING:
		return
	super.start()
	_put_the_packet_away()
	flow.next_delays = [0.3]
	flow.send(SENDER, SERVER, 1, "")
	show_page(data.playing, [], [skip_button()])


## The packet from the tray is the one on the links now.
func _put_the_packet_away() -> void:
	packet.visible = false
	packet.collision_layer = 0
	outbox.locked = true


func _process(delta: float) -> void:
	step(delta)


## Watches the packet on its way. The packets move in packet_flow.gd.
func step(delta: float) -> void:
	if state != State.PLAYING:
		return
	if _rest >= 0.0:
		_rest -= delta
		if _rest < 0.0:
			finish()
		return
	for p in flow.live:
		p.node.get_node("Mesh").scale = Vector3.ONE * PACKET_SIZE
		if p.from == SENDER and not broken and _is_half_way(p):
			_set_broken(true)
			sound(&"link_down", _broken_link)
		elif p.from == SERVER:
			_light_the_way(p)


func _is_half_way(p: Dictionary) -> bool:
	if p.at == BREAKS[0]:
		return true
	return p.path.size() > p.hop + 1 and p.path[p.hop + 1] == BREAKS[0] and p.dist >= p.length * BREAKS_AT and p.length > 0.0


## The skyline lights up behind the answer: all of it, by the time it's home.
func _light_the_way(p: Dictionary) -> void:
	if p.path.size() < 2:
		return
	var way: float = (p.hop + (p.dist / p.length if p.length > 0.0 else 0.0)) / (p.path.size() - 1)
	_light_up_to(floori(way * TOWERS))


func _light_up_to(count: int) -> void:
	if count > cloud.towers_lit:
		cloud.light_towers(count)
		sound(&"star", null, 1.0 + count * 0.05, -8.0)


func _on_hopped(from: String, _to: String, _index: int, _at: String) -> void:
	for p in flow.live:
		if p.from == from:
			p.node.get_node("Label").visible = false


func _on_delivered(from: String, _to: String, _packets: int, _text: String) -> void:
	if state != State.PLAYING:
		return
	if from == SENDER:
		flow.next_delays = [0.9]
		flow.send(SERVER, SENDER, 1, "")
	else:
		_light_up_to(TOWERS)
		_laptop_glow.material_override = _answered
		_rest = REST_S


func _finish() -> void:
	_clear_the_links()
	_put_the_packet_away()
	_set_broken(true)
	cloud.light_towers(TOWERS)
	_laptop_glow.material_override = _answered
	sound(&"act_done")
	show_page(data.end, [in_words(numbers(["cloud"]))] + ([words.trip_open] if trip_is_open() else []), [again_button()])


# ---------------------------------------------------------------- the link

func _port(a: String, b: String) -> Array:
	for link in graph.links:
		if NetworkGraph.device_of(link.a) in [a, b] and NetworkGraph.device_of(link.b) in [a, b]:
			return [link.a, link.b]
	return []


func _set_broken(on: bool) -> void:
	broken = on
	var ends := _port(BREAKS[0], BREAKS[1])
	graph.set_link_up(ends[0], ends[1], not on)
	for link in graph.links:
		show_link(NetworkGraph.device_of(link.a), NetworkGraph.device_of(link.b), "up")
	if on:
		show_link(BREAKS[0], BREAKS[1], "cut")
	_broken_link.visible = on
	_cable_on(ends).get_node("Wire").layers = 0 if on else 1  # its script says when it's visible


func _cable_on(ends: Array) -> Node3D:
	for cable in cables:
		if cable.port_a in [zone_of[ends[0]], zone_of[ends[1]]] and cable.port_b in [zone_of[ends[0]], zone_of[ends[1]]]:
			return cable
	return null


## The Cloud's own broken link, where the whole one is.
func _make_broken_link() -> Node3D:
	var ends := _port(BREAKS[0], BREAKS[1]).map(func(port: String) -> Vector3: return zone_of[port].snap_transform().origin)
	var along: Vector3 = ends[1] - ends[0]
	var link: Node3D = BrokenModel.instantiate()
	add_child(link)
	link.global_transform = Transform3D(Basis(Vector3.UP, -atan2(along.z, along.x)).scaled_local(
		Vector3(along.length(), CloudStyle.SCALE, CloudStyle.SCALE)), ends[0])
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = CloudStyle.BROKEN
	for mesh in link.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = red
	return link


func _clear_the_links() -> void:
	for p in flow.live:
		p.node.queue_free()
	flow.live.clear()
	flow.queued.clear()
	flow.messages.clear()
