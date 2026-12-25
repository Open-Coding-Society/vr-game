extends "res://scripts/story/finale.gd"
## "The whole trip", the game's own ending: the lab's back wall is gone and the
## Cloud is there. The player asks for one web page and sees all of it: the
## question to DNS, the request to the server and the answer in four packets,
## over the desk they cabled and through the Cloud they learned.
##
## Nothing has a name until a packet gets there. At the end everything does, and
## the page says how many stops it made: the length of the path in the graph.

const CloudStyle := preload("res://scripts/cloud/cloud_style.gd")
const CloudWorld := preload("res://scenes/cloud/cloud_world.tscn")
const FinaleIrl := preload("res://scripts/story/finale_irl.gd")
const Page := preload("res://scripts/story/finale_page.gd")
const PartLights := preload("res://scripts/parts/part_lights.gd")
const FanSpin := preload("res://scripts/parts/fan_spin.gd")

const PC := "pc"
const DNS := "dns"
const SERVER := "server"
const PACKETS := 4
## When each of the answer's packets leaves (seconds): they come as 2, 1, 4, 3.
const LEAVE_AT := [1.0, 0.0, 3.0, 2.0]
## What stands where the Cloud is now.
const TAKEN_AWAY := ["BackWall", "WallJack", "PartsShelf", "ToolBoard", "RackCorner", "LabExtras"]
## The skyline's towers that the player can see from the desk.
const SKYLINE_AHEAD := 75.0
## A packet far away is drawn bigger, so it can still be followed.
const NEAR_M := 1.0
const GROWS := 0.95
const NUMBER_SIZE := 0.00048
## The ceiling's panels, off for the evening.
const EVENING := Color(0.16, 0.2, 0.28)
## With Reduce motion on, a packet is at one stop and then at the next.
const STEP_S := 0.7
const REST_S := 2.0

var page: Page
var roads: Array = []
## Who has been reached, in order.
var reached: Array[String] = []
var credits_screen: MenuScreen3D = null
## The space behind the desk, or null on a real one.
var cloud: Node3D = null
var _next: Callable
var _left_s := 0.0
var _paints := {}
var _ip := ""

@onready var flow: Node3D = $PacketFlow
@onready var monitor: Node3D = $Monitor/MonitorScreen
@onready var enter_key: Node3D = $Keyboard/Enter


func _build() -> void:
	_open_the_wall()
	for tower in $Towers.get_children():
		for shape in tower.find_children("*", "CollisionShape3D", true, false):
			shape.free()
	_build_network()
	for road in $Roads.get_children():
		road.build()
		roads.append(road)
		cables.append(road)
		graph.connect_ports(zone_of.find_key(road.port_a), zone_of.find_key(road.port_b))
	FinaleIrl.put_pc_together($Pc/Case)
	_tidy_up()
	flow.setup(self)
	flow.packet_hopped.connect(func(_from, _to, _i, at: String) -> void: _reach(at))
	flow.packet_arrived.connect(_on_arrived)
	flow.message_delivered.connect(_on_delivered)
	if MenuTheme.reduce_motion:
		flow.speed = 1000.0
		flow.pause_s = STEP_S
	_ip = str(manager.registry.mission("cloud_internet.addresses_dns").dns[data.page.address])
	page = Page.new()
	enter_key.setup(room)
	enter_key.pressed.connect(start)
	PartLights.on(self)
	FanSpin.start($Pc)


## The back wall and what hung on it make room for the Cloud. On a real desk the
## player's own room stays, and only the towers stand behind the desk.
func _open_the_wall() -> void:
	for thing in TAKEN_AWAY:
		var node := room.get_node_or_null(thing) as Node3D
		if node:
			node.visible = false
	if on_real_desk():
		return
	cloud = CloudWorld.instantiate()
	add_child(cloud)
	cloud.get_node("Platform").queue_free()
	var towers := cloud.get_node("Scenery").get_children()
	for i in towers.size():
		if absf(wrapf(cloud.SCENERY_ANGLES[i], -180.0, 180.0)) > SKYLINE_AHEAD:
			towers[i].visible = false
	for panel in room.find_children("room_ceiling_led", "MeshInstance3D", true, false):
		(panel.material_override as StandardMaterial3D).albedo_color = EVENING

const TOWERS := 10


func _tidy_up() -> void:
	for tag in find_children("*", "Label3D", true, false):
		if tag.get_parent().get_script() != NetworkDevice and not room.is_ancestor_of(tag):
			tag.visible = false
	for rim in find_children("Socket", "MeshInstance3D", true, false):
		rim.visible = false
	$Switch/Numbers.visible = false
	for tower in $Towers.get_children():
		for port in tower.ports():
			port.visible = false
		# A name as easy to read out there as one on the desk.
		var tag: Label3D = tower.get_node("Label")
		tag.pixel_size = NAME_SIZE * tag.global_position.distance_to(room.camera.global_position) / tower.scale.x

const NAME_SIZE := 0.00042


func _wait() -> void:
	super._wait()
	_clear_the_roads()
	close_credits()
	_next = Callable()
	reached.clear()
	for id in devices:
		_set_reached(id, false)
	for road in roads:
		road.light_up(false)
	page.build(_page_text(), stops().map(_name), numbers(["irl", "cloud"]))
	monitor.show_page(page)
	if cloud:
		cloud.light_towers(0)
	_reach(PC)
	enter_key.listening = true
	$Keyboard/Enter/Mark.visible = true
	show_page(data.wait, [how(data.how)])


## The way from the server to the PC, both ends included, as the graph has it.
func stops() -> Array:
	return graph.path(SERVER, PC)


func _page_text() -> Dictionary:
	var out := {}
	for key in data.page:
		out[key] = str(data.page[key]).format({"stops": stops().size()})
	return out


func start() -> void:
	if state != State.WAITING:
		return
	super.start()
	enter_key.listening = false
	$Keyboard/Enter/Mark.visible = false
	sound(&"power_switch", enter_key)
	_tell("ask")
	flow.next_delays = [0.2]
	flow.send(PC, DNS, 1, "")


## A step of the story: on the panel, and in the browser's status line.
func _tell(step_name: String) -> void:
	show_page(data[step_name].format({"ip": _ip, "address": data.page.address, "packets": PACKETS}), [], [skip_button()])
	page.say(str(data.status[step_name]).format({"ip": _ip, "address": data.page.address}))


func _on_delivered(from: String, to: String, _packets: int, _text: String) -> void:
	if state != State.PLAYING:
		return
	match [from, to]:
		[PC, DNS]:
			_after(0.5, func() -> void: flow.send(DNS, PC, 1, ""))
		[DNS, PC]:
			_tell("known")
			_after(1.6, func() -> void: flow.send(PC, SERVER, 1, ""))
		[PC, SERVER]:
			_after(0.7, func() -> void:
				_tell("answer")
				flow.next_delays = LEAVE_AT.duplicate()
				flow.send(SERVER, PC, PACKETS, ""))
		[SERVER, PC]:
			_after(REST_S, finish)


func _on_arrived(from: String, to: String, index: int) -> void:
	if state != State.PLAYING or from != SERVER or to != PC:
		return
	page.arrive(index)
	var here := ", ".join(page.arrived.map(func(i: int) -> String: return str(i)))
	if page.arrived.size() == PACKETS:
		page.say(data.status.all.format({"here": here}))
	elif page.shown() < page.arrived.max():
		page.say(data.status.gap.format({"here": here, "missing": page.shown() + 1}))
	else:
		page.say(data.status.some.format({"here": here}))


func _after(seconds: float, what: Callable) -> void:
	_left_s = seconds
	_next = what


func _process(delta: float) -> void:
	step(delta)


## Moves the story on by `delta` seconds. The packets move in packet_flow.gd.
func step(delta: float) -> void:
	if state != State.PLAYING:
		return
	if _next.is_valid():
		_left_s -= delta
		if _left_s <= 0.0:
			var now := _next
			_next = Callable()
			flow.next_delays = [0.0]
			now.call()
	var eye := get_viewport().get_camera_3d()
	for p in flow.live:
		if p.count == 1:
			p.node.get_node("Label").visible = false
		if eye:
			p.node.scale = Vector3.ONE  # packet_flow.gd turns it, and that's all
			var size := pow(maxf(eye.global_position.distance_to(p.node.global_position) / NEAR_M, 1.0), GROWS)
			p.node.get_node("Mesh").scale = Vector3.ONE * size
			# A label that faces the player doesn't grow with its scale.
			p.node.get_node("Label").pixel_size = NUMBER_SIZE * size
			p.node.get_node("Label").position.y = 0.055 * size


## A packet got here for the first time: now it has a name, and the way to it is
## lit.
func _reach(id: String) -> void:
	if reached.has(id):
		return
	reached.append(id)
	_set_reached(id, true)
	for road in roads:
		if reached.has(road.port_a.get_parent().device_id) and reached.has(road.port_b.get_parent().device_id):
			road.light_up(true)
	for link in graph.links:
		var ends := [NetworkGraph.device_of(link.a), NetworkGraph.device_of(link.b)]
		if reached.has(ends[0]) and reached.has(ends[1]):
			show_link(ends[0], ends[1], "up")


func _set_reached(id: String, on: bool) -> void:
	devices[id].get_node("Label").text = _name(id) if on else ""
	if not on:
		for port in devices[id].ports():
			devices[id].set_port_state(port, "off")
	if devices[id].get_parent() == $Towers:
		for mesh: MeshInstance3D in devices[id].get_node("Mesh").find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = _paint(mesh.mesh.surface_get_material(0), on)


## A tower's own material, dark or glowing a little, as the skyline's.
func _paint(own: BaseMaterial3D, lit: bool) -> BaseMaterial3D:
	if not _paints.has([own, lit]):
		var paint: BaseMaterial3D = own.duplicate()
		if lit:
			paint.emission_enabled = true
			paint.emission = Color.WHITE
			paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			paint.emission_texture = own.albedo_texture
			paint.emission_energy_multiplier = CloudStyle.TOWER_GLOW
		else:
			paint.albedo_color = CloudStyle.TOWER_DARK
			paint.emission_enabled = false
		_paints[[own, lit]] = paint
	return _paints[[own, lit]]


func _finish() -> void:
	_clear_the_roads()
	_next = Callable()
	enter_key.listening = false
	$Keyboard/Enter/Mark.visible = false
	for id in devices:
		_reach(id)
	for i in PACKETS:
		page.arrive(i + 1, true)
	if cloud:
		cloud.light_towers(TOWERS)
	page.say(started(["irl", "cloud"]))
	sound(&"act_done")
	show_page(data.end, [], [["Credits", words.credits, show_credits], again_button()])


func _clear_the_roads() -> void:
	for p in flow.live:
		p.node.queue_free()
	flow.live.clear()
	flow.queued.clear()
	flow.messages.clear()


# ---------------------------------------------------------------- credits

const CREDITS := "res://CREDITS.md"
const CREDITS_SIZE := Vector2(0.66, 0.46)
const CREDITS_PIXELS := 1500
const CC_BY := "## 3D models (CC BY 4.0)"


## The models made by others, as CREDITS.md lists them: [{part, model, author}].
static func credits() -> Array:
	var out := []
	var here := false
	for line in FileAccess.get_file_as_string(CREDITS).split("\n"):
		if line.begins_with("## "):
			here = line.strip_edges() == CC_BY
		elif here and line.begins_with("| ") and not line.begins_with("| Part "):
			var cells := line.trim_prefix("|").replace("\\\"", "\"").split("|")
			out.append({"part": cells[0].strip_edges(), "model": cells[1].strip_edges(), "author": cells[2].strip_edges()})
	return out


## The credits on a big panel of their own, over the towers, until they're closed.
func show_credits() -> void:
	if credits_screen:
		return
	_show_panel(false)
	credits_screen = MenuScreen3D.new()
	credits_screen.name = "CreditsScreen"
	credits_screen.size = CREDITS_SIZE
	credits_screen.pixels_per_meter = CREDITS_PIXELS
	credits_screen.transform = $CreditsSpot.transform
	add_child(credits_screen)
	var frame := MenuTheme.panel()
	frame.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.CLEAR, MenuTheme.CLEAR, MenuTheme.RADIUS, MenuTheme.SPACE_LG))
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	frame.add_child(column)
	column.add_child(MenuTheme.label(data.credits.makers, MenuTheme.SIZE_HEADING - 8))
	var list := MenuTheme.scroll()
	list.name = "CreditsList"
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	rows.add_child(MenuTheme.label(data.credits.others, MenuTheme.SIZE_SMALL, MenuTheme.MUTED))
	for c in credits():
		rows.add_child(MenuTheme.label(data.credits.row.format(c), MenuTheme.SIZE_SMALL))
	rows.add_child(MenuTheme.label(data.credits.license, MenuTheme.SIZE_SMALL, MenuTheme.MUTED))
	list.add_child(rows)
	column.add_child(list)
	var close := MenuTheme.secondary_button(words.close)
	close.name = "Close"
	close.custom_minimum_size.y = MenuTheme.BUTTON_HEIGHT_SMALL
	close.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	close.pressed.connect(close_credits)
	column.add_child(close)
	credits_screen.ui_root.add_child(frame)


func close_credits() -> void:
	if credits_screen:
		credits_screen.queue_free()
		credits_screen = null
		_show_panel(true)


## Hidden, the panel takes no clicks either.
func _show_panel(on: bool) -> void:
	screen.visible = on
	screen.body.collision_layer = 1 if on else 0
