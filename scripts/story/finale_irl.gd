extends "res://scripts/story/finale.gd"
## "Switch it all on", the end of the IRL chapter: everything the player put
## together, dark, and one switch. Each thing then comes on by itself, one beat
## at a time, and the monitor says what the player had to do with it.

const Cable := preload("res://scripts/parts/cable.gd")
const FanSpin := preload("res://scripts/parts/fan_spin.gd")
const PartLights := preload("res://scripts/parts/part_lights.gd")

## The PC the player built, open: [piece, what it's on, that model's snap point].
const PC := [
	["board", "case", "snap_board_atx", "board_mid"],
	["cpu", "board", "snap_cpu", "cpu_mid"],
	["cooler", "cpu", "", "cooler_mid"],
	["ram", "board", "snap_ram_2", "ram_high"],
	["ram_2", "board", "snap_ram_4", "ram_high"],
	["ssd", "board", "snap_m2_1", "storage_mid"],
	["gpu", "board", "snap_pcie_x16_1", "gpu_mid"],
]
const COOLER_ABOVE_CPU := 0.0062
const MODEL := "res://models/ocs/%s/%s.glb"

var beat := -1
var _left_s := 0.0
var _pieces := {}
var _pool: MeshInstance3D
var _jack_pool: MeshInstance3D
var _inside: MeshInstance3D
var _drive_light: MeshInstance3D
var _ring: MeshInstance3D
var _tiles: MultiMeshInstance3D
var _blink_s := 0.0
## The jack's light, once there's something behind it to be curious about.
var blinking := false

@onready var monitor: Node3D = $Monitor/MonitorScreen
@onready var strip: Node3D = $Strip
@onready var switch_spot: Node3D = $Strip/Switch


func _build() -> void:
	_build_network()
	_pieces = put_pc_together($Pc/Case)
	Cable.put_plug($PcPort/Power, "cable_power", "b")
	for outlet in [$Strip/Outlet1, $Strip/Outlet2]:
		Cable.put_plug(outlet, "cable_power", "a")
	_tidy_up()
	switch_spot.setup(room)
	switch_spot.pressed.connect(start)
	_pool = add_glow($Monitor, Vector3(0, 0.0015, 0.16), Vector2(1.3, 0.8), GLOW)
	_jack_pool = add_glow(devices.jack, Vector3(0, 0.002, 0), Vector2(0.3, 0.3), JACK_GLOW)
	# Over the board, facing out of the open side.
	_inside = add_glow(_pieces.board, Vector3(0, 0.03, 0), Vector2(0.42, 0.42), INSIDE_GLOW)
	_drive_light = MeshInstance3D.new()
	_drive_light.mesh = BoxMesh.new()
	_drive_light.mesh.size = Vector3(0.004, 0.003, 0.004)
	_drive_light.material_override = PartLights.lit_material()
	_pieces.ssd.add_child(_drive_light)
	_ring = _make_ring()
	_tiles = _make_tiles()

const GLOW := Color(0.13, 0.24, 0.42)
const INSIDE_GLOW := Color(0.1, 0.13, 0.17)
const JACK_GLOW := Color(0.1, 0.55, 0.2)


## The missions' port names and trays are there to work with. Here there's
## nothing left to do, so only the things themselves show.
func _tidy_up() -> void:
	for tag in find_children("*", "Label3D", true, false):
		if tag.get_parent().get_script() != NetworkDevice and not room.is_ancestor_of(tag):
			tag.visible = false
	for rim in find_children("Socket", "MeshInstance3D", true, false):
		rim.visible = false
	$Switch/Numbers.visible = false


## A thin ring round the switch, the one bright thing in the dark.
func _make_ring() -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	ring.mesh = TorusMesh.new()
	ring.mesh.outer_radius = 0.026
	ring.mesh.inner_radius = 0.023
	ring.mesh.ring_segments = 6
	ring.material_override = _flat(MenuTheme.ACCENT)
	ring.position = Vector3(0, -0.001, 0)
	switch_spot.add_child(ring)
	return ring


## The cluster's one job, in twelve tiles: three on each Pi.
func _make_tiles() -> MultiMeshInstance3D:
	var tiles := MultiMeshInstance3D.new()
	tiles.multimesh = MultiMesh.new()
	tiles.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	tiles.multimesh.mesh = BoxMesh.new()
	tiles.multimesh.mesh.size = Vector3(0.028, 0.006, 0.028)
	tiles.multimesh.instance_count = PIS.size() * TILES_EACH
	for i in PIS.size():
		var tray: Vector3 = devices[PIS[i]].get_node("Job").global_position + Vector3(0, 0.036, 0)
		for n in TILES_EACH:
			tiles.multimesh.set_instance_transform(i * TILES_EACH + n, Transform3D(Basis(), tray + Vector3((n - 1) * 0.036, 0, 0)))
	tiles.material_override = _flat(MenuTheme.DONE)
	tiles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tiles)
	return tiles

const PIS := ["pi_a", "pi_b", "pi_c", "pi_d"]
const TILES_EACH := 3


static func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


## Puts the player's PC together in an open case. Returns its pieces by name.
static func put_pc_together(case: Node3D) -> Dictionary:
	for off in ["case_panel_left", "case_panel_screws"]:
		case.find_child(off, true, false).visible = false
	case.add_to_group(Cable.ROUND)
	var pieces := {"case": case}
	for piece in PC:
		var node: Node3D = load(MODEL % [piece[3], piece[3]]).instantiate()
		var host: Node3D = pieces[piece[1]]
		(host.find_child(piece[2], true, false) if piece[2] != "" else host).add_child(node)
		if piece[0] == "cooler":
			node.position.y = COOLER_ABOVE_CPU
		pieces[piece[0]] = node
	return pieces


func _wait() -> void:
	super._wait()
	beat = -1
	blinking = false
	_light_the_jack(false)
	light_the_room(0.0)
	monitor.turn_off()
	FanSpin.stop($Pc)
	PartLights.off(self)
	_drive_light.visible = false
	_inside.visible = false
	_set_pool(0.0)
	for id in devices:
		_show_name(id, false)
		for port in devices[id].ports():
			devices[id].set_port_state(port, "off")
	_tiles.visible = false
	switch_spot.listening = true
	_ring.visible = true
	show_page(data.wait, [how(data.how)])


func start() -> void:
	if state != State.WAITING:
		return
	super.start()
	_put_the_switch_away()
	sound(&"power_switch", switch_spot)
	show_page(data.playing, [], [skip_button()])
	_next_beat()


## It has been pressed: no more clicks, and no ring.
func _put_the_switch_away() -> void:
	switch_spot.listening = false
	_ring.visible = false


func _process(delta: float) -> void:
	step(delta)


## Moves on by `delta` seconds. The tests call it themselves.
func step(delta: float) -> void:
	if state == State.PLAYING:
		_left_s -= delta
		if _left_s <= 0.0:
			if beat + 1 < data.beats.size():
				_next_beat()
			else:
				finish()
	elif blinking and not MenuTheme.reduce_motion:
		_blink_s = fmod(_blink_s + delta, BLINK_S * 2.0)
		_light_the_jack(_blink_s < BLINK_S)

## How long the jack's light is on, and then off: slow, like breathing.
const BLINK_S := 0.9


func _light_the_jack(on: bool) -> void:
	devices.jack.port("jack").get_node("Light").set_lit(on)
	_jack_pool.visible = on and blinking


func _next_beat() -> void:
	beat += 1
	_left_s = data.beat_s if beat + 1 < data.beats.size() else data.rest_s
	_turn_on(data.beats[beat].id)
	monitor.show_message(lines())


## What the monitor has said so far.
func lines() -> PackedStringArray:
	var pcs := graph.devices.keys().filter(func(id) -> bool: return graph.devices[id] == "pc" and not graph.path(id, "router").is_empty())
	var pis := pcs.filter(func(id: String) -> bool: return id.begins_with("pi_"))
	return PackedStringArray(data.beats.slice(0, beat + 1).map(func(b: Dictionary) -> String:
		return b.line.format({"computers": pcs.size(), "pis": pis.size()})))


## One beat: its things come on, with their own sound.
func _turn_on(id: String) -> void:
	match id:
		"power":
			PartLights.on($Monitor)
			fade(_set_pool, 0.0, 1.0, 0.8)
		"cooling":
			FanSpin.start($Pc)
			_inside.visible = true
			monitor.boot_started.emit(monitor)
		"memory":
			PartLights.on($Pc)
			sound(&"snap_ram", _pieces.ram)
		"drive":
			_drive_light.visible = true
			sound(&"tile", _pieces.ssd)
		"network":
			for device in ["switch", "router"]:
				_show_name(device, true)
			_light_ports("pc")
			for link in [["switch", "router"], ["router", "jack"]]:
				show_link(link[0], link[1], "up")
			_show_name("pc", true)
			sound(&"link_up", devices.switch)
		"cluster":
			for pi in PIS:
				_light_ports(pi)
				_show_name(pi, true)
			_tiles.visible = true
			sound(&"tile", devices.switch)


func _light_ports(id: String) -> void:
	show_link(id, "switch", "up")


func _show_name(id: String, on: bool) -> void:
	devices[id].get_node("Label").visible = on


func _set_pool(level: float) -> void:
	_pool.material_override.albedo_color = Color(GLOW * level, 1.0)
	_pool.visible = level > 0.0 and not on_real_desk()


func _finish() -> void:
	_put_the_switch_away()
	var from := beat
	beat = data.beats.size() - 1
	for i in range(maxi(from, -1) + 1, data.beats.size()):
		_turn_on(data.beats[i].id)
	_set_pool(1.0)
	light_the_room(1.0, 2.5)
	fade(_set_pool, 1.0, 0.0, 2.5)
	_show_what_they_did()
	sound(&"act_done")
	blinking = true
	_blink_s = 0.0
	_light_the_jack(true)
	_show_name("jack", true)
	var been: bool = saves != null and _map().chapter_complete("cloud", func(task: String) -> bool: return saves.is_story_done("cloud", task))
	show_page(data.next_done if been else data.next, [] + ([words.trip_open] if trip_is_open() else []), [again_button()])


## The monitor's last page: what the player did, in their own numbers.
func _show_what_they_did() -> void:
	var mine := numbers(["irl"])
	monitor.show_desktop("", PackedStringArray())
	monitor.show_result(data.end, PackedStringArray([in_words(mine), started(["irl"])]), mine)
