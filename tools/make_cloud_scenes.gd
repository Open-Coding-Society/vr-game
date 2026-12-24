extends SceneTree
## Builds the Cloud's scenes (Phase 7) from code and saves them as .tscn
## files, so every layout is written down in one place and easy to change:
##
##   godot --headless --script res://tools/make_cloud_scenes.gd
##
## It makes the Cloud space (scenes/cloud/cloud_world.tscn), the pieces the
## tasks are built from (towers, data stores, the laptop, links and the
## packet token, in scenes/cloud/) and the five tasks of Cloud Acts 1 and 2.
## The pieces use Aryan's Cloud models (models/cloud/) at CloudStyle.SCALE,
## with their logic on the parent node and the model in a child named "Mesh"
## (VR rule 7). Port positions come from the models' own snap points.
## Run it again after changing a layout below; the scenes it writes are the
## ones in git. The registry entries for the tasks are in data/modules.json.

const CloudStyle := preload("res://scripts/cloud/cloud_style.gd")
const CloudSpace := preload("res://scripts/cloud/cloud_space.gd")
const CloudMission := preload("res://scripts/missions/cloud_mission.gd")
const SnapZone := preload("res://scripts/snap_zone.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const InfoPanel := preload("res://scripts/ui/info_panel.gd")
const NetworkDevice := preload("res://scripts/network/network_device.gd")
const LinkLight := preload("res://scripts/parts/link_light.gd")
const Cable := preload("res://scripts/parts/cable.gd")
const PacketFlow := preload("res://scripts/network/packet_flow.gd")
const JobBoard := preload("res://scripts/network/job_board.gd")
const Room := preload("res://scenes/room_base.tscn")
const TowerModel := preload("res://models/cloud/cloud_server_tower.glb")
const StoreModel := preload("res://models/cloud/cloud_data_store.glb")
const PacketModel := preload("res://models/cloud/cloud_packet.glb")
const BrokenModel := preload("res://models/cloud/cloud_link_broken.glb")

const S := CloudStyle.SCALE
const TOP := 0.9
## Where the laptop camera looks in the Cloud (a little higher and further
## back than the workshop's, so the panel above the network is in view).
const FOCUS := Vector3(0, 0.98, -0.2)
## The instruction panel: behind the network and above it.
const PANEL_AT := Vector3(0, 1.25, -0.5)
const PANEL_TILT_DEG := -20.0
const PANEL_SIZE := Vector2(0.62, 0.34)
## A tower's link ports, from the model's snap points (0.9 m up, 0.33 m
## out), scaled: Port1 right (+X), Port2 left, Port3 front (+Z), Port4 back.
const PORT_H := 0.9 * S
const PORT_OUT := 0.33 * S
## A tower's body, side to side (0.6 m, scaled).
const BODY := 0.6 * S
## Where a link's end goes when it's pulled out of the port it started in: on
## the platform, this far out from the port, so it plainly isn't plugged in.
const LOOSE_OUT := 0.085
const PORTS := {"Port1": Vector3(1, 0, 0), "Port2": Vector3(-1, 0, 0), "Port3": Vector3(0, 0, 1), "Port4": Vector3(0, 0, -1)}

var SCENES := {
	"world": _world,
	"pieces": _pieces,
	"follow_a_packet": _follow_a_packet,
	"addresses_dns": _addresses_dns,
	"routing": _routing,
	"rebuild_route": _rebuild_route,
	"split_job": _split_job,
}


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for scene_name in SCENES:
		if only.is_empty() or scene_name in only:
			var made: Array = SCENES[scene_name].call()
			for scene in (made if made[0] is Array else [made]):
				_save(scene[0], scene[1])
	quit()


# ---------------------------------------------------------------- the space

func _world() -> Array:
	var space := Node3D.new()
	space.set_script(CloudSpace)
	space.name = "CloudSpace"
	return ["res://scenes/cloud/cloud_world.tscn", space]


# ---------------------------------------------------------------- pieces

func _pieces() -> Array:
	return [
		["res://scenes/cloud/tower.tscn", _tower("Tower", TowerModel, 1.83 * S, "router", "Router")],
		["res://scenes/cloud/data_store.tscn", _tower("DataStore", StoreModel, 1.47 * S, "server", "Server")],
		["res://scenes/cloud/laptop.tscn", _laptop()],
		["res://scenes/cloud/link.tscn", _link()],
		["res://scenes/cloud/packet.tscn", _flow_packet()],
	]


## A tower or a data store: a network device with Aryan's model, its name
## and IP address floating above it, and four link ports.
func _tower(node_name: String, model: PackedScene, height: float, kind: String, title: String) -> StaticBody3D:
	var device := StaticBody3D.new()
	device.set_script(NetworkDevice)
	device.name = node_name
	device.kind = kind
	device.display_name = title
	var look := Node3D.new()
	look.name = "Mesh"
	device.add_child(look)
	var m: Node3D = model.instantiate()
	m.name = "Model"
	m.scale = Vector3.ONE * S
	look.add_child(m)
	# As wide as the model's body and no wider: a link's end in a port sticks
	# out of it, so the mouse can take hold of it and pull it out again.
	_shape(device, Vector3(BODY, height, BODY), Vector3(0, height / 2.0, 0))
	var tag := _label(device, "Label", title, Vector3(0, height + 0.055, 0), 44)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var address := _label(device, "Address", "", Vector3(0, height + 0.025, 0), 44)
	address.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	address.modulate = CloudStyle.CYAN
	for port_name in PORTS:
		var out: Vector3 = PORTS[port_name]
		# The drop area is a thin column from the platform up to the port, so a
		# link end carried low (the laptop's mouse carries parts just above
		# the platform) still lands in it. It snaps up to the port itself.
		var port := _zone(device, port_name, out * PORT_OUT + Vector3(0, PORT_H, 0), Vector3(0.035, PORT_H + 0.03, 0.035), out * 0.004)
		port.accepts = &"link"
		port.get_node("CollisionShape3D").position = Vector3(0, (0.03 - PORT_H) / 2.0, 0)
		var light := _box(port, "Light", Vector3(0.012, 0.008, 0.012), Vector3(0, 0.022, 0), CloudStyle.SLATE)
		light.set_script(LinkLight)
	return device


## The player's own computer in the Cloud: a small laptop with one link port
## on its right side. A task can add an Outbox tray in front of it.
func _laptop() -> StaticBody3D:
	var device := StaticBody3D.new()
	device.set_script(NetworkDevice)
	device.name = "Laptop"
	device.kind = "pc"
	device.display_name = "Your laptop"
	var look := Node3D.new()
	look.name = "Mesh"
	device.add_child(look)
	_box(look, "Base", Vector3(0.17, 0.012, 0.12), Vector3(0, 0.006, 0), CloudStyle.NAVY)
	var screen := _box(look, "Screen", Vector3(0.17, 0.11, 0.008), Vector3(0, 0.065, -0.058), CloudStyle.SLATE)
	screen.rotation_degrees = Vector3(-12, 0, 0)
	var glow := _box(screen, "Glow", Vector3(0.15, 0.09, 0.002), Vector3(0, 0, 0.005), CloudStyle.CYAN.darkened(0.55))
	glow.mesh.material.emission_enabled = true
	glow.mesh.material.emission = CloudStyle.CYAN.darkened(0.6)
	_shape(device, Vector3(0.17, 0.12, 0.12), Vector3(0, 0.06, 0))
	var tag := _label(device, "Label", "Your laptop", Vector3(0, 0.17, 0), 44)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var port := _zone(device, "Port1", Vector3(0.093, 0.02, 0), Vector3(0.05, 0.05, 0.05), Vector3(0.004, 0, 0))
	port.accepts = &"link"
	port.get_node("CollisionShape3D").position = Vector3.ZERO
	var light := _box(port, "Light", Vector3(0.012, 0.008, 0.012), Vector3(0, 0.022, 0), CloudStyle.SLATE)
	light.set_script(LinkLight)
	return device


## A link: two glowing collars (its ends, each a GrabbablePart that plugs
## into a port) and a glowing track stretched between them (scripts/parts/
## cable.gd), like the link model's rails and channel.
func _link() -> Node3D:
	var link := Node3D.new()
	link.set_script(Cable)
	link.name = "CloudLink"
	link.wire_lift = 0.0
	link.stiff = true
	for end_name in ["EndA", "EndB"]:
		var end := RigidBody3D.new()
		end.set_script(GrabbablePart)
		end.name = end_name
		end.part_type = &"link"
		end.display_name = "link end"
		link.add_child(end)
		var collar := _cylinder(end, "Mesh", 0.016, 0.024, Vector3.ZERO, Vector3(0, 0, 90), CloudStyle.CYAN)
		collar.mesh.material = _glow(CloudStyle.CYAN)
		_shape(end, Vector3(0.045, 0.045, 0.045), Vector3.ZERO)
		var tag := _label(end, "Name", "", Vector3(0, 0.04, 0), 44)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var wire := MeshInstance3D.new()
	wire.name = "Wire"
	var track := BoxMesh.new()
	track.size = Vector3(0.024, 1.0, 0.01)
	track.material = _glow(CloudStyle.CYAN.darkened(0.15))
	wire.mesh = track
	link.add_child(wire)
	return link


## The packet that rides the links (packet_flow.gd's packet_scene): Aryan's
## packet token, nose first, with its number above it.
func _flow_packet() -> Node3D:
	var packet := Node3D.new()
	packet.name = "CloudPacket"
	var look := Node3D.new()
	look.name = "Mesh"
	packet.add_child(look)
	var m: Node3D = PacketModel.instantiate()
	m.name = "Model"
	m.scale = Vector3.ONE * CloudStyle.PACKET_SCALE
	m.position = Vector3(0, -0.02, 0)
	look.add_child(m)
	var tag := _label(packet, "Label", "1", Vector3(0, 0.05, 0), 50)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size = 0.0003
	return packet


# ---------------------------------------------------------------- the tasks

## Act 1, task 1: send one packet and follow it router by router.
func _follow_a_packet() -> Array:
	var root := _mission("FollowAPacket", "cloud_internet.follow_a_packet")
	var laptop := _place(root, "Laptop", "laptop", "laptop", "Your laptop", Vector3(-0.58, TOP, 0.02))
	_place(root, "RouterA", "tower", "router_a", "Router A", Vector3(-0.3, TOP, 0.05))
	_place(root, "RouterB", "tower", "router_b", "Router B", Vector3(0.0, TOP, -0.11))
	_place(root, "RouterC", "tower", "router_c", "Router C", Vector3(0.3, TOP, 0.05))
	_place(root, "Server", "data_store", "server", "Server", Vector3(0.6, TOP, -0.11))
	_link_between(root, "Link1", "Laptop/Port1", "RouterA/Port2")
	_link_between(root, "Link2", "RouterA/Port1", "RouterB/Port2")
	_link_between(root, "Link3", "RouterB/Port1", "RouterC/Port2")
	_link_between(root, "Link4", "RouterC/Port1", "Server/Port2")
	_outbox(laptop)
	_packet_part(root, "Packet", Vector3(-0.42, TOP, 0.17))
	var flow := _flow(root)
	flow.speed = 0.12
	flow.pause_s = 0.9
	flow.delay_spread = 0.0
	return ["res://scenes/cloud/follow_a_packet.tscn", root]


## Act 1, task 2: look a name up at the DNS server, then send the packet to
## the address it gives.
func _addresses_dns() -> Array:
	var root := _mission("AddressesDns", "cloud_internet.addresses_dns")
	var laptop := _place(root, "Laptop", "laptop", "laptop", "Your laptop", Vector3(-0.55, TOP, 0.06))
	var dns := _place(root, "Dns", "data_store", "dns", "DNS server", Vector3(-0.36, TOP, -0.2))
	_place(root, "RouterA", "tower", "router_a", "Router A", Vector3(-0.16, TOP, 0.05))
	_place(root, "RouterB", "tower", "router_b", "Router B", Vector3(0.12, TOP, -0.07))
	_place(root, "Server1", "data_store", "server_1", "Server", Vector3(0.42, TOP, -0.27))
	_place(root, "Server2", "data_store", "server_2", "Server", Vector3(0.6, TOP, -0.05))
	_place(root, "Server3", "data_store", "server_3", "Server", Vector3(0.38, TOP, 0.15))
	_link_between(root, "Link1", "Laptop/Port1", "RouterA/Port2")
	_link_between(root, "Link2", "RouterA/Port4", "Dns/Port1")
	_link_between(root, "Link3", "RouterA/Port1", "RouterB/Port2")
	_link_between(root, "Link4", "RouterB/Port4", "Server1/Port2")
	_link_between(root, "Link5", "RouterB/Port1", "Server2/Port2")
	_link_between(root, "Link6", "RouterB/Port3", "Server3/Port2")
	_outbox(laptop)
	var lookup := _zone(dns, "Lookup", Vector3(0, 0, 0.11), Vector3(0.12, 0.08, 0.07), Vector3(0, 0.003, 0))
	_box(lookup, "Tray", Vector3(0.1, 0.004, 0.06), Vector3(0, 0.002, 0), CloudStyle.SLATE)
	var tag := _label(lookup, "Tag", "Look up", Vector3(0, 0.013, 0.042), 48)
	tag.rotation_degrees = Vector3(-50, 0, 0)
	_packet_part(root, "Packet", Vector3(-0.3, TOP, 0.21))
	var flow := _flow(root)
	flow.speed = 0.18
	flow.pause_s = 0.5
	return ["res://scenes/cloud/addresses_dns.tscn", root]


## Act 1, task 3: the path is broken; join a spare link through another
## router so the packets get through.
func _routing() -> Array:
	var root := _mission("Routing", "cloud_internet.routing")
	_place(root, "Laptop", "laptop", "laptop", "Your laptop", Vector3(-0.62, TOP, -0.03))
	_place(root, "RouterA", "tower", "router_a", "Router A", Vector3(-0.32, TOP, -0.03))
	_place(root, "RouterB", "tower", "router_b", "Router B", Vector3(-0.02, TOP, -0.09))
	_place(root, "RouterD", "tower", "router_d", "Router D", Vector3(0.312, TOP, -0.21))
	_place(root, "RouterC", "tower", "router_c", "Router C", Vector3(0.3, TOP, 0.15))
	_place(root, "Server", "data_store", "server", "Server", Vector3(0.62, TOP, -0.05))
	_link_between(root, "Link1", "Laptop/Port1", "RouterA/Port2")
	_link_between(root, "Link2", "RouterA/Port1", "RouterB/Port2")
	_link_between(root, "Link3", "RouterD/Port1", "Server/Port4")
	_link_between(root, "Link4", "RouterC/Port1", "Server/Port3")
	_broken_link(root, "BrokenLink", Vector3(-0.02, TOP, -0.09), Vector3(0.312, TOP, -0.21))
	_spare_link(root, "SpareLink", Vector3(-0.2, TOP, 0.21), Vector3(-0.06, TOP, 0.21))
	var flow := _flow(root)
	flow.speed = 0.2
	flow.stream_every_s = 1.2
	return ["res://scenes/cloud/routing.tscn", root]


## Act 2, task 1: add backup links so the route rebuilds itself whichever
## link fails.
func _rebuild_route() -> Array:
	var root := _mission("RebuildRoute", "cloud_parallel.rebuild_route")
	_place(root, "Laptop", "laptop", "laptop", "Your laptop", Vector3(-0.62, TOP, -0.03))
	_place(root, "RouterA", "tower", "router_a", "Router A", Vector3(-0.3, TOP, -0.03))
	_place(root, "RouterB", "tower", "router_b", "Router B", Vector3(0.05, TOP, -0.13))
	_place(root, "RouterC", "tower", "router_c", "Router C", Vector3(0.12, TOP, 0.15))
	_place(root, "Server", "data_store", "server", "Server", Vector3(0.5, TOP, -0.03))
	_link_between(root, "Link1", "Laptop/Port1", "RouterA/Port2")
	_link_between(root, "Link2", "RouterA/Port1", "RouterB/Port2")
	_link_between(root, "Link3", "RouterB/Port1", "Server/Port2")
	_spare_link(root, "SpareA", Vector3(-0.3, TOP, 0.23), Vector3(-0.18, TOP, 0.23))
	_spare_link(root, "SpareB", Vector3(0.36, TOP, 0.23), Vector3(0.48, TOP, 0.23))
	var flow := _flow(root)
	flow.speed = 0.22
	flow.stream_every_s = 1.0
	return ["res://scenes/cloud/rebuild_route.tscn", root]


## Act 2, task 2: hand 12 jobs out to server towers and compare one server's
## time with all of them working at once.
func _split_job() -> Array:
	var root := _mission("SplitJob", "cloud_parallel.split_job")
	root.job_host = "router"
	# The router in the middle, a server on each side of it. Servers don't
	# pass packets on, so each one needs its own link to the router. The jobs
	# pile up on the servers, so each stands where its pile covers neither
	# panel, and where its top is in reach.
	_place(root, "Router", "tower", "router", "Router", Vector3(0.0, TOP, -0.08))
	var servers := [["Server1", "server_1", "Server 1", Vector3(-0.42, TOP, -0.12)],
		["Server2", "server_2", "Server 2", Vector3(0.28, TOP, -0.2)],
		["Server3", "server_3", "Server 3", Vector3(0.34, TOP, 0.06)],
		["Server4", "server_4", "Server 4", Vector3(-0.2, TOP, 0.13)]]
	for s in servers:
		var device := _place(root, s[0], "tower", s[1], s[2], s[3])
		device.kind = "server"
		# Its name goes to its foot: the jobs pile up where it would float.
		root.set_editable_instance(device, true)
		(device.get_node("Label") as Node3D).position = Vector3(0, 0.02, 0.075)
		# Jobs stack on the tower's top; the drop area reaches down to the
		# platform, so a job carried low over the tower still lands.
		var top := 1.83 * S
		var job := _zone(device, "Job", Vector3(0, top, 0), Vector3(0.1, top + 0.16, 0.1), Vector3(0.014, 0.015, 0))
		job.get_node("CollisionShape3D").position = Vector3(0, (0.16 - top) / 2.0, 0)
		job.get_node("SnapPoint").rotation_degrees = Vector3(0, 0, 90)
		job.stack_spacing = 0.034
	_link_between(root, "Link1", "Router/Port2", "Server1/Port1")
	_link_between(root, "Link2", "Router/Port4", "Server2/Port2")
	_link_between(root, "Link3", "Router/Port1", "Server3/Port2")
	_spare_link(root, "SpareLink", Vector3(-0.5, TOP, 0.24), Vector3(-0.38, TOP, 0.24))
	var jobs := Node3D.new()
	jobs.name = "Jobs"
	root.add_child(jobs)
	for i in 12:
		var at := Vector3(-0.02 + (i % 6) * 0.05, TOP, 0.18 + (i / 6) * 0.06)
		var job_block := _part(jobs, "Job%d" % (i + 1), at, Vector3(0.03, 0.03, 0.03), Vector3(0, 0.015, 0))
		_box(job_block.get_node("Mesh"), "Block", Vector3(0.028, 0.028, 0.028), Vector3(0, 0.014, 0), CloudStyle.AMBER)
		var n := _label(job_block, "Number", str(i + 1), Vector3(0, 0.021, 0.0215), 44)
		n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		n.pixel_size = 0.0003
	var board := Node3D.new()
	board.set_script(JobBoard)
	board.name = "JobBoard"
	# The two bars lie at the front, with nothing between them and the player.
	board.position = Vector3(0.45, TOP, 0.17)
	board.bar_m_per_s = 0.018
	root.add_child(board)
	var time_panel := Node3D.new()
	time_panel.set_script(InfoPanel)
	time_panel.name = "TimeBar"
	time_panel.position = Vector3(0.25, 0.2, -0.49)
	time_panel.rotation_degrees = Vector3(-15, 0, 0)
	time_panel.size = Vector2(0.36, 0.17)
	time_panel.body_size = 34
	board.add_child(time_panel)
	for bar in [["SequentialBar", 0.0, CloudStyle.SLATE, "One server"], ["ParallelBar", 0.04, CloudStyle.CYAN, "Split"]]:
		var b := Node3D.new()
		b.name = bar[0]
		b.position = Vector3(0, 0.006, bar[1])
		board.add_child(b)
		var mesh := _box(b, "Mesh", Vector3(1, 0.006, 0.025), Vector3(0.5, 0, 0), bar[2])
		mesh.mesh.material = _glow(bar[2])
		var l := _label(board, "SeqLabel" if bar[0] == "SequentialBar" else "ParLabel", bar[3], Vector3(-0.005, 0.013, bar[1]), 44)
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.pixel_size = 0.0005
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_flow(root)
	return ["res://scenes/cloud/split_job.tscn", root]


# ---------------------------------------------------------------- task helpers

## A Cloud task's root: the mission script, the room (for the grabber,
## camera, XR rig and Back button), the Cloud space around it and the
## instruction panel above the platform.
func _mission(node_name: String, mission_id: String) -> Node3D:
	var root := Node3D.new()
	root.set_script(CloudMission)
	root.name = node_name
	root.mission_id = mission_id
	var room := Room.instantiate()
	room.name = "Room"
	room.focus = FOCUS
	root.add_child(room)
	var space: Node3D = ResourceLoader.load("res://scenes/cloud/cloud_world.tscn", "", ResourceLoader.CACHE_MODE_REPLACE).instantiate()
	space.name = "CloudSpace"
	root.add_child(space)
	var panel := Node3D.new()
	panel.set_script(InfoPanel)
	panel.name = "InfoPanel"
	panel.position = PANEL_AT
	panel.rotation_degrees = Vector3(PANEL_TILT_DEG, 0, 0)
	panel.size = PANEL_SIZE
	root.add_child(panel)
	return root


## Puts one of the saved pieces (tower, data_store, laptop) in a task.
func _place(root: Node3D, node_name: String, piece: String, device_id: String, title: String, at: Vector3) -> StaticBody3D:
	var scene: PackedScene = ResourceLoader.load("res://scenes/cloud/%s.tscn" % piece, "", ResourceLoader.CACHE_MODE_REPLACE)
	var device: StaticBody3D = scene.instantiate()
	device.name = node_name
	device.device_id = device_id
	device.display_name = title
	device.position = at
	root.add_child(device)
	return device


## A link already in place between two ports ("Device/PortN").
func _link_between(root: Node3D, node_name: String, port_a: String, port_b: String) -> Node3D:
	var link: Node3D = _link_scene().instantiate()
	link.name = node_name
	var a := root.get_node(port_a) as Node3D
	var b := root.get_node(port_b) as Node3D
	link.end_a_position = _beside(a)
	link.end_b_position = _beside(b)
	var ports: Array[NodePath] = [NodePath("../" + port_a), NodePath("../" + port_b)]
	link.start_ports = ports
	root.add_child(link)
	return link


## The place on the platform in front of a port (see LOOSE_OUT).
func _beside(port: Node3D) -> Vector3:
	var device := port.get_parent() as Node3D
	var out := Vector3(port.position.x, 0, port.position.z)
	var at := device.position + out + out.normalized() * LOOSE_OUT
	return Vector3(at.x, TOP + 0.016, at.z)


## A spare link lying on the platform, its two ends at `a` and `b`.
func _spare_link(root: Node3D, node_name: String, a: Vector3, b: Vector3) -> Node3D:
	var link: Node3D = _link_scene().instantiate()
	link.name = node_name
	link.end_a_position = a + Vector3(0, 0.016, 0)
	link.end_b_position = b + Vector3(0, 0.016, 0)
	root.add_child(link)
	return link


func _link_scene() -> PackedScene:
	return ResourceLoader.load("res://scenes/cloud/link.tscn", "", ResourceLoader.CACHE_MODE_REPLACE)


## Aryan's broken link between two towers standing at `a` and `b` (their
## origins): scenery only, it carries nothing.
func _broken_link(root: Node3D, node_name: String, a: Vector3, b: Vector3) -> Node3D:
	var from := a + (b - a).normalized() * PORT_OUT + Vector3(0, PORT_H, 0)
	var to := b - (b - a).normalized() * PORT_OUT + Vector3(0, PORT_H, 0)
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = from
	var dir := (to - from)
	holder.rotation.y = -atan2(dir.z, dir.x)
	root.add_child(holder)
	var m: Node3D = BrokenModel.instantiate()
	m.name = "Model"
	m.scale = Vector3(dir.length(), S, S)
	holder.add_child(m)
	var sign_label := _label(holder, "Sign", "Broken link", Vector3(dir.length() / 2.0, 0.05, 0), 40)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.modulate = CloudStyle.BROKEN
	return holder


## The Outbox tray in front of the laptop: drop a packet here to send it.
func _outbox(laptop: Node3D) -> Area3D:
	var outbox := _zone(laptop, "Outbox", Vector3(0, 0, 0.11), Vector3(0.12, 0.08, 0.07), Vector3(0, 0.003, 0))
	outbox.accepts = &"packet"
	_box(outbox, "Tray", Vector3(0.1, 0.004, 0.06), Vector3(0, 0.002, 0), CloudStyle.SLATE)
	var tag := _label(outbox, "Tag", "Outbox", Vector3(0, 0.013, 0.042), 48)
	tag.rotation_degrees = Vector3(-50, 0, 0)
	return outbox


## A packet the player picks up: Aryan's token with "To: ..." above it.
func _packet_part(root: Node3D, node_name: String, at: Vector3) -> RigidBody3D:
	var packet := _part(root, node_name, at, Vector3(0.06, 0.05, 0.05), Vector3(0, 0.025, 0))
	var m: Node3D = PacketModel.instantiate()
	m.name = "Model"
	m.scale = Vector3.ONE * CloudStyle.PACKET_SCALE
	packet.get_node("Mesh").add_child(m)
	var tag := _label(packet, "Name", "", Vector3(0, 0.115, 0), 40)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var address := _label(packet, "Address", "", Vector3(0, 0.072, 0), 36)
	address.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	address.modulate = CloudStyle.CYAN
	return packet


## The packets that ride the links, drawn as Aryan's token.
func _flow(root: Node3D) -> Node3D:
	var flow := Node3D.new()
	flow.set_script(PacketFlow)
	flow.name = "PacketFlow"
	flow.packet_scene = ResourceLoader.load("res://scenes/cloud/packet.tscn", "", ResourceLoader.CACHE_MODE_REPLACE)
	flow.lift = 0.012
	root.add_child(flow)
	return flow


# ---------------------------------------------------------------- basic shapes

func _zone(parent: Node3D, node_name: String, at: Vector3, area: Vector3, snap := Vector3(0, 0.002, 0)) -> Area3D:
	var zone := Area3D.new()
	zone.set_script(SnapZone)
	zone.name = node_name
	zone.position = at
	parent.add_child(zone)
	_shape(zone, area, Vector3(0, area.y / 2.0, 0))
	var point := Marker3D.new()
	point.name = "SnapPoint"
	point.position = snap
	zone.add_child(point)
	return zone


func _part(parent: Node3D, node_name: String, at: Vector3, size: Vector3, center: Vector3) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.set_script(GrabbablePart)
	body.name = node_name
	body.position = at
	parent.add_child(body)
	_shape(body, size, center)
	var look := Node3D.new()
	look.name = "Mesh"
	body.add_child(look)
	return body


func _shape(parent: Node3D, size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	parent.add_child(shape)
	return shape


func _material(color: Color, roughness := 0.75) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat


func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


func _box(parent: Node, node_name: String, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var box := BoxMesh.new()
	box.size = size
	box.material = _material(color)
	mesh.mesh = box
	mesh.position = at
	parent.add_child(mesh)
	return mesh


func _cylinder(parent: Node, node_name: String, radius: float, height: float, at: Vector3, rot_deg: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = 16
	cyl.material = _material(color)
	mesh.mesh = cyl
	mesh.position = at
	mesh.rotation_degrees = rot_deg
	parent.add_child(mesh)
	return mesh


func _label(parent: Node, node_name: String, text: String, at: Vector3, font_size := 48) -> Label3D:
	var label := Label3D.new()
	label.name = node_name
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.0004
	label.outline_size = 8
	label.position = at
	parent.add_child(label)
	return label


# ---------------------------------------------------------------- saving

func _save(path: String, root_node: Node) -> void:
	_own(root_node, root_node)
	var packed := PackedScene.new()
	var err := packed.pack(root_node)
	if err == OK:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		err = ResourceSaver.save(packed, path)
	print("%s %s" % ["wrote" if err == OK else "FAILED (%d)" % err, path])
	root_node.free()


## Saves every node the generator added. Nodes that came with an instanced
## piece (a tower's ports) already have an owner and stay with the piece;
## ones added onto it (a laptop's Outbox) don't, so the task scene keeps them.
func _own(node: Node, root_node: Node) -> void:
	for child in node.get_children():
		if child.owner == null:
			child.owner = root_node
		_own(child, root_node)
