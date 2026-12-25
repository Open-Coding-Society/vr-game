extends Node3D
## What the three endings share (Story Mode): finale_irl.gd "Switch it all on",
## finale_cloud.gd "Let it break" and finale_trip.gd "The whole trip".
##
## An ending is not a mission. It never calls TrainingManager.begin(), has no
## score and no clock, and only keeps that it was watched ("seen" in the save).
## It waits until the player does one thing (WAITING), plays by itself (PLAYING),
## and then rests (OVER). It can be left at any time with Back to menu, skipped
## to its end, and played again. The camera never moves.
##
## The words are in data/finales.json. Every number on show is counted: from the
## save, or from the network that's really on the desk.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const MenuScreen3D := preload("res://scripts/ui/menu_screen_3d.gd")
const MenuPointer := preload("res://scripts/input/menu_pointer.gd")
const Passthrough := preload("res://scripts/passthrough.gd")
const Progress := preload("res://scripts/progress/progress.gd")
const StoryMap := preload("res://scripts/menus/story_map.gd")
const StoryPath := preload("res://scripts/ui/story_path.gd")
const NetworkGraph := preload("res://scripts/network/network_graph.gd")
const NetworkDevice := preload("res://scripts/network/network_device.gd")

const DATA := "res://data/finales.json"
const MENU_SCENE := "res://scenes/menus/menu.tscn"
## The game's own ending, and what the save calls it.
const LAST := "finale_trip"

## The panel's title, in pixels.
const TITLE_SIZE := 38

enum State { WAITING, PLAYING, OVER }

## The ending has come to its end, played or skipped.
signal over

## What the save calls it, and its entry in finales.json: "finale_irl".
@export var finale_id := ""

var state := State.WAITING
var data := {}
var words := {}

## The network on the desk, as scripts/network/packet_flow.gd reads it: it needs
## a mission, and takes anything that has these.
var graph := NetworkGraph.new()
var devices: Dictionary = {}
var zone_of: Dictionary = {}
var cables: Array = []
var screens_in_use: Dictionary = {}

var _leaving := false
## Fades that are running, so skipping and leaving can stop them.
var _tweens: Array[Tween] = []
## The room's light as the scene has it: [ambient, sky, sun].
var _daylight: Array = []
var _glow: StandardMaterial3D
var _light := 1.0

@onready var room: Node3D = $Room
@onready var screen: MenuScreen3D = $Panel
@onready var pointer: MenuPointer = $MenuPointer
@onready var manager: Node = get_node("/root/TrainingManager")
@onready var saves: Node = get_node_or_null("/root/SaveService")


func _ready() -> void:
	var all = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	words = all.words
	data = all[finale_id]
	room.back_button.pressed.connect(leave)
	pointer.camera = room.camera
	var side: String = saves.setting("pointer_hand", "right") if saves else "right"
	pointer.hand = room.get_node("XROrigin3D/LeftHand" if side == "left" else "XROrigin3D/RightHand")
	pointer.hand.pose = &"aim"
	pointer.use_vr(room.in_vr)
	_build()
	_wait()


# ---------------------------------------------------------------- each ending's own

## Puts the scene together, once.
func _build() -> void:
	pass


## The scene as it is before the player has done anything. Also what Play again
## goes back to.
func _wait() -> void:
	state = State.WAITING


## Everything as it is at the end, at once, wherever it was.
func _finish() -> void:
	pass


# ---------------------------------------------------------------- how it goes

## The player did the one thing: from here it goes by itself.
func start() -> void:
	if state != State.WAITING or _leaving:
		return
	state = State.PLAYING
	sound(&"finale_pad")


## To the end state, played out or skipped.
func finish() -> void:
	if state == State.OVER or _leaving:
		return
	_stop_fades()
	state = State.OVER
	_finish()
	if saves:
		saves.mark("seen", finale_id)
	over.emit()


func again() -> void:
	if state != State.OVER or _leaving:
		return
	_stop_fades()
	_stop_the_chord()
	_wait()


## Skip: the end state, at once.
func skip() -> void:
	_stop_the_chord()
	finish()


## It's six seconds long, longer than what it was under when that's cut short.
func _stop_the_chord() -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx:
		sfx.stop(&"finale_pad")


## Back to menu, whenever. Nothing is kept of an ending that wasn't finished.
func leave() -> void:
	if _leaving or not is_inside_tree():
		return
	_leaving = true
	_stop_fades()
	if state == State.OVER and finale_id != LAST and trip_is_open():
		manager.return_page = "story"  # where the last ending is
	manager.open_scene(manager.return_scene if manager.return_scene != "" else MENU_SCENE)


## Both chapters are done, so the game's own ending is open.
func trip_is_open() -> bool:
	return saves != null and ["irl", "cloud"].all(func(id: String) -> bool:
		return _map().chapter_complete(id, func(task: String) -> bool: return saves.is_story_done(id, task)))


# ---------------------------------------------------------------- the panel

## A page on the panel: a title, lines under it and buttons at the bottom,
## [[name, text, what it does], ...], the first one the main one if `main`.
func show_page(title: String, lines: Array, buttons := [], main := false) -> void:
	var page := MenuTheme.panel()
	page.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.CLEAR, MenuTheme.CLEAR, MenuTheme.RADIUS, MenuTheme.SPACE_LG))
	page.name = "Page"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	page.add_child(column)
	if title != "":
		var heading := MenuTheme.label(title, TITLE_SIZE)
		heading.name = "Title"
		column.add_child(heading)
	var text := VBoxContainer.new()
	text.name = "Lines"
	text.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for line in lines:
		text.add_child(line if line is Control else MenuTheme.label(line, MenuTheme.SIZE_SMALL + 2, MenuTheme.TEXT if title == "" else MenuTheme.MUTED))
	column.add_child(text)
	if not buttons.is_empty():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
		for b in buttons:
			var button := MenuTheme.primary_button(b[1]) if main and b == buttons[0] else MenuTheme.secondary_button(b[1])
			button.name = b[0]
			button.custom_minimum_size.y = MenuTheme.BUTTON_HEIGHT_SMALL
			button.add_theme_font_size_override("font_size", MenuTheme.SIZE_SMALL)
			button.pressed.connect(b[2])
			row.add_child(button)
		column.add_child(row)
	for old in screen.ui_root.get_children():
		screen.ui_root.remove_child(old)
		old.queue_free()
	screen.ui_root.add_child(page)
	screen.page_changed()
	MenuTheme.page_enter(page)


## Everything the panel says, for the tests.
func panel_text() -> String:
	return "\n".join(screen.ui_root.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))


func find_button(button_name: String) -> Button:
	return screen.ui_root.find_child(button_name, true, false) as Button


func skip_button() -> Array:
	return ["Skip", words.skip, skip]


func again_button() -> Array:
	return ["Again", words.again, again]


## What to do, said for the way this player is playing.
func how(entry: Dictionary) -> String:
	return entry.headset if room.in_vr else entry.laptop


# ---------------------------------------------------------------- the numbers

## This player's own numbers in these chapters: tasks, then stars and days unless
## they are hidden in Settings. [[name, number, both as words], ...], as the
## success panel takes its numbers.
func numbers(chapters: Array) -> Array:
	if saves == null:
		return []
	var tasks := 0
	var stars := [0, 0]
	for id in chapters:
		tasks += _map().progress(id, func(task: String) -> bool: return saves.is_story_done(id, task))[0]
		var total := Progress.star_total(saves.profile, id)
		stars = [stars[0] + total[0], stars[1] + total[1]]
	var out := [_number("tasks", tasks)]
	if saves.setting("rewards", "show") != "hide":
		out.append([words.stars.format({"all": stars[1]}), str(stars[0]), words.stars_line.format({"have": stars[0], "all": stars[1]})])
		var days: int = saves.activity("days").size()
		if days > 0:
			out.append(_number("days", days))
	return out


func _number(what: String, n: int) -> Array:
	var name_of: String = words[what + "_one" if n == 1 else what]
	return [name_of, str(n), "%d %s" % [n, name_of]]


## The same numbers as one line: "5 missions done, 13 of 15 stars, 9 days played".
static func in_words(mine: Array) -> String:
	return ", ".join(mine.map(func(n: Array) -> String: return n[2]))


## "Started Dec 3, 2026": the first day in the save, or "" without one.
func started(chapters: Array) -> String:
	if saves == null:
		return ""
	var first := ""
	for id in chapters:
		for result in saves.profile.story[id].results.values():
			first = _earlier(first, Progress.local_date(str(result.completed_at)))
	for day in saves.activity("days"):
		first = _earlier(first, day)
	return "" if first == "" else words.started.format({"date": "%s, %s" % [StoryPath.short_date(first), first.left(4)]})


static func _earlier(a: String, b: String) -> String:
	return b if a == "" or (b != "" and b < a) else a


static func _map():
	return Progress._story_map()


# ---------------------------------------------------------------- the network

## Reads the scene's devices and cables into the graph, and plugs in the cables
## that start in their ports.
func _build_network() -> void:
	for node in find_children("*", "StaticBody3D", true, false):
		if node.get_script() == NetworkDevice:
			devices[node.device_id] = node
			graph.add_device(node.device_id, node.kind, node.ports().size())
			for zone in node.ports():
				zone_of[node.port_id(zone)] = zone
	for node in find_children("*", "Node3D", true, false):
		if node.has_method("plug_in_start_ports"):
			cables.append(node)
			node.plugged.connect(_on_plugged)
			for end in node.find_children("End*", "RigidBody3D", false, false):
				end.part_type = plug_type
			for path in node.start_ports:
				node.get_node(path).accepts = plug_type
			node.dress_from_types()
			node.plug_in_start_ports()

## What the ends of this ending's cables are.
var plug_type := &"ethernet"


func _on_plugged(_cable, a: Node, b: Node) -> void:
	graph.connect_ports(zone_of.find_key(a), zone_of.find_key(b))


## The ports at both ends of the link between two devices: "up", "off" or "cut".
func show_link(a: String, b: String, how_it_is: String) -> void:
	for link in graph.links:
		var ends := [NetworkGraph.device_of(link.a), NetworkGraph.device_of(link.b)]
		if a in ends and b in ends:
			for port in [link.a, link.b]:
				zone_of[port].get_parent().set_port_state(zone_of[port], how_it_is)


## packet_flow.gd asks for a device's name for its screen.
func _name(id: String) -> String:
	return devices[id].display_name if devices.has(id) else id


# ---------------------------------------------------------------- light and sound

## Playing on the player's own desk: their room's light isn't ours to change.
func on_real_desk() -> bool:
	return get_viewport().transparent_bg


## The virtual room's light, from 0 (dark) to 1 (as in every mission).
func light_the_room(level: float, seconds := 0.0) -> void:
	if on_real_desk():
		return
	if _daylight.is_empty():
		_own_the_light()
	fade(_set_light, _light, level, seconds)


func _own_the_light() -> void:
	# A copy: every mission shares the room's own.
	var world := room.get_node("WorldEnvironment") as WorldEnvironment
	var env: Environment = world.environment.duplicate()
	world.environment = env
	world.set_meta(Passthrough.KEPT_ENVIRONMENT, env)
	_daylight = [env.ambient_light_energy, env.background_energy_multiplier, room.get_node("Sun").light_energy, env.ambient_light_color, env.ambient_light_sky_contribution]
	for panel in room.find_children("room_ceiling_led", "MeshInstance3D", true, false):
		_glow = panel.material_override


func _set_light(level: float) -> void:
	_light = level
	var env: Environment = room.get_node("WorldEnvironment").environment
	env.ambient_light_energy = _daylight[0] * lerpf(DARK, 1.0, level)
	env.ambient_light_color = NIGHT.lerp(_daylight[3], level)
	env.ambient_light_sky_contribution = _daylight[4] * level
	env.background_energy_multiplier = _daylight[1] * lerpf(DARK_SKY, 1.0, level)
	room.get_node("Sun").light_energy = _daylight[2] * lerpf(DARK_SUN, 1.0, level)
	if _glow:
		_glow.albedo_color = room.LED_COLOR.lerp(Color(0.05, 0.06, 0.08), 1.0 - level)

## What's left of the room's light in the dark: enough to see the desk by.
const DARK := 0.42
const DARK_SKY := 0.06
const NIGHT := Color(0.42, 0.5, 0.7)
const DARK_SUN := 0.05


## Runs `what` from one value to another. At once with Reduce motion on.
func fade(what: Callable, from: float, to: float, seconds: float, after := 0.0) -> void:
	if MenuTheme.motion(seconds) <= 0.0 or from == to:
		what.call(to)
		return
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if after > 0.0:
		tween.tween_interval(after)
	tween.tween_method(what, from, to, seconds)
	_tweens.append(tween)


func _stop_fades() -> void:
	for tween in _tweens:
		tween.kill()
	_tweens.clear()


## A soft pool of light on what's around `at`, painted: a real light here would
## be a second one for the Quest.
func add_glow(parent: Node3D, at: Vector3, wide: Vector2, color: Color) -> MeshInstance3D:
	var fall_off := GradientTexture2D.new()
	fall_off.fill = GradientTexture2D.FILL_RADIAL
	fall_off.fill_from = Vector2(0.5, 0.5)
	fall_off.fill_to = Vector2(0.5, 0.0)
	fall_off.use_hdr = true  # no rings
	fall_off.width = 128
	fall_off.height = 128
	fall_off.gradient = Gradient.new()
	fall_off.gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	fall_off.gradient.offsets = [0.0, 0.5, 1.0]
	fall_off.gradient.colors = [Color.WHITE, Color(0.3, 0.3, 0.3), Color.BLACK]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = fall_off
	mat.albedo_color = color
	var pool := MeshInstance3D.new()
	pool.mesh = PlaneMesh.new()
	pool.mesh.size = wide
	pool.material_override = mat
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.position = at
	parent.add_child(pool)
	return pool


## Plays one of the game's sounds, if it's there.
func sound(id: StringName, at = null, pitch := 1.0, db := 0.0) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null:
		return
	sfx.play(id, at, pitch, db)
