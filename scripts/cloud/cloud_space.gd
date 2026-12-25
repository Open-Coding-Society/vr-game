extends Node3D
## The Cloud space: where the player is "teleported into the cloud" (design
## plan §3b). Every Cloud task scene instances scenes/cloud/cloud_world.tscn
## next to room_base.tscn, the room without its workshop: the grabber, the
## camera, the XR rig, the invisible table and the Back button. This node puts
## the Cloud around the player.
##
## The look: a calm night-blue space with a faint grid far below, a few
## full-size server towers standing around in the distance, and a floating
## platform at desk height where the task's network sits, in reach seated,
## standing and on the laptop. Comfort first (VR rules): nothing flashes and
## nothing moves on its own; the light is soft and even.
##
## Cheap for the Quest: plain unshaded or flat materials, no fog, no shadows
## from the scenery, one directional light, and the towers are Aryan's
## low-poly models (about 2,100 triangles each).

const CloudStyle := preload("res://scripts/cloud/cloud_style.gd")
const Tower := preload("res://models/cloud/cloud_server_tower.glb")
const DataStore := preload("res://models/cloud/cloud_data_store.glb")
const LabExtras := preload("res://scripts/room/lab_extras.gd")

## Scenes every Cloud task uses, kept from the first one on: their glowing and
## see-through materials take a fifth of a second to make ready again.
const SHARED := ["res://scenes/cloud/tower.tscn", "res://scenes/cloud/link.tscn", "res://scenes/cloud/laptop.tscn"]
static var _kept := []

## The platform's top is the desk's height (scripts/room.gd TABLE_TOP).
const PLATFORM_TOP := 0.9
## How big the platform is (meters, x by z), and where its middle is.
const PLATFORM_SIZE := Vector2(1.5, 0.95)
const PLATFORM_CENTER := Vector3(0, 0, -0.02)
const PLATFORM_THICK := 0.06
## How far below the player the grid floor is (meters), and its size.
const FLOOR_Y := -2.5
const FLOOR_SIZE := 80.0
## The scenery towers: how far out they stand (meters) and at which angles
## (degrees, 0 = straight ahead), kept out of the way of the panel and Back.
const SCENERY_RADIUS := 7.0
const SCENERY_ANGLES := [-70.0, -42.0, -18.0, 16.0, 40.0, 66.0, 110.0, 150.0, 210.0, 250.0]
## The skyline lights up as the player learns how the internet works: this many
## towers for each finished Cloud task, one of each two in front of the player.
const TOWERS_A_TASK := 2
const LIGHTING_ORDER := [4, 7, 1, 8, 3, 6, 2, 9, 5, 0]

## The room node to dress (set before _ready, or found as a sibling "Room").
@export var room_path: NodePath = NodePath("../Room")

## How many of the skyline's towers are lit; -1 when Room extras is on Hide.
var towers_lit := -1
var _paints := {}


func _ready() -> void:
	if _kept.is_empty():
		_kept = SHARED.map(func(path: String) -> PackedScene: return load(path))
	var room := get_node_or_null(room_path) as Node3D
	_build_environment(room)
	_build_floor()
	_build_platform()
	_build_scenery()
	_light_what_is_earned()


## The Cloud's sky and light: a deep blue gradient sky, soft ambient light
## from it, and one gentle sun from above and behind the player.
func _build_environment(room: Node3D) -> void:
	var world := room.get_node_or_null("WorldEnvironment") as WorldEnvironment if room else null
	if world == null:
		world = WorldEnvironment.new()
		world.name = "CloudEnvironment"
		add_child(world)
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = CloudStyle.SKY_TOP
	sky_material.sky_horizon_color = CloudStyle.SKY_HORIZON
	sky_material.ground_bottom_color = CloudStyle.SKY_BOTTOM
	sky_material.ground_horizon_color = CloudStyle.SKY_HORIZON
	sky_material.sun_angle_max = 0.0
	sky_material.sky_curve = 0.12
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = CloudStyle.AMBIENT_ENERGY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	var sun := room.get_node_or_null("Sun") as DirectionalLight3D if room else null
	if sun:
		sun.light_color = CloudStyle.SUN
		sun.light_energy = CloudStyle.SUN_ENERGY
		sun.shadow_enabled = false


## A wide floor far below with a faint grid, so the space has a ground and a
## sense of scale without anything moving.
func _build_floor() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(FLOOR_SIZE, FLOOR_SIZE)
	var shader := Shader.new()
	shader.code = GRID_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("base_color", CloudStyle.FLOOR)
	mat.set_shader_parameter("line_color", CloudStyle.GRID_LINE)
	mat.set_shader_parameter("cell", CloudStyle.GRID_CELL)
	mat.set_shader_parameter("fade_distance", FLOOR_SIZE * 0.45)
	plane.material = mat
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "GridFloor"
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(0, FLOOR_Y, 0)
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)


## The floating platform the task's network sits on: a navy slab with a soft
## cyan edge, and the same edge glowing faintly underneath.
func _build_platform() -> void:
	var platform := Node3D.new()
	platform.name = "Platform"
	platform.position = Vector3(PLATFORM_CENTER.x, PLATFORM_TOP, PLATFORM_CENTER.z)
	add_child(platform)
	_box(platform, "Slab", Vector3(PLATFORM_SIZE.x, PLATFORM_THICK, PLATFORM_SIZE.y),
		Vector3(0, -PLATFORM_THICK / 2.0 - 0.001, 0), _flat(CloudStyle.PLATFORM))
	var edge := _glow(CloudStyle.EDGE)
	var w := PLATFORM_SIZE.x
	var d := PLATFORM_SIZE.y
	var t := CloudStyle.EDGE_WIDTH
	_box(platform, "EdgeFront", Vector3(w, t, t), Vector3(0, -t / 2.0, d / 2.0), edge)
	_box(platform, "EdgeBack", Vector3(w, t, t), Vector3(0, -t / 2.0, -d / 2.0), edge)
	_box(platform, "EdgeLeft", Vector3(t, t, d), Vector3(-w / 2.0, -t / 2.0, 0), edge)
	_box(platform, "EdgeRight", Vector3(t, t, d), Vector3(w / 2.0, -t / 2.0, 0), edge)
	_box(platform, "Underglow", Vector3(w * 0.8, 0.004, d * 0.8), Vector3(0, -PLATFORM_THICK - 0.003, 0),
		_glow(CloudStyle.UNDERGLOW))


## Full-size towers and data stores standing around in the distance: the
## Cloud's skyline. Scenery only; nothing here can be grabbed.
func _build_scenery() -> void:
	var scenery := Node3D.new()
	scenery.name = "Scenery"
	add_child(scenery)
	for i in SCENERY_ANGLES.size():
		var angle := deg_to_rad(SCENERY_ANGLES[i])
		var radius := SCENERY_RADIUS + (i % 3) * 1.6
		var model: Node3D = (Tower if i % 3 != 1 else DataStore).instantiate()
		model.name = "Scenery%d" % (i + 1)
		model.position = Vector3(sin(angle) * radius, FLOOR_Y, -cos(angle) * radius)
		model.rotation.y = -angle + PI
		model.scale = Vector3.ONE * CloudStyle.SCENERY_SCALE
		scenery.add_child(model)
		for mesh in model.find_children("*", "GeometryInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Lights this many of the skyline's towers, in LIGHTING_ORDER; the others stand
## dark. It only swaps a material, so it costs nothing and adds no light.
func light_towers(count: int) -> void:
	towers_lit = clampi(count, 0, LIGHTING_ORDER.size())
	for i in LIGHTING_ORDER.size():
		for mesh in _tower_meshes(LIGHTING_ORDER[i]):
			mesh.material_override = _tower_paint(mesh.mesh.surface_get_material(0), i < towers_lit)


func _tower_meshes(i: int) -> Array:
	return get_node("Scenery").get_child(i).find_children("*", "MeshInstance3D", true, false)


## Two towers for each Cloud task finished in Story Mode or in Free Play. With
## Room extras on Hide the skyline is as it always was, every tower the same.
func _light_what_is_earned() -> void:
	var saves := get_node_or_null("/root/SaveService")
	if saves and LabExtras.wanted(saves):
		light_towers(cloud_tasks_done(saves.profile) * TOWERS_A_TASK)


static func cloud_tasks_done(profile: Dictionary) -> int:
	return LabExtras.Progress._story_map().tasks_of("cloud").filter(
		func(task: Dictionary) -> bool: return task.mission != "" and LabExtras.is_done(profile, task.id)).size()


## A model's material as a dark tower or as a lit one, which glows a little so it
## stands out on its shaded side too. One of each, shared by its towers.
func _tower_paint(own: BaseMaterial3D, lit: bool) -> BaseMaterial3D:
	var key := [own, lit]
	if not _paints.has(key):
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
		_paints[key] = paint
	return _paints[key]


static func _box(parent: Node, node_name: String, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	mesh.mesh = box
	mesh.position = at
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh


static func _flat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	return mat


## A soft glowing strip: unshaded, so it reads the same from every side.
static func _glow(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


## The floor's grid: thin lines every `cell` meters that fade out with
## distance, so the far floor doesn't shimmer in the headset.
const GRID_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 base_color : source_color;
uniform vec4 line_color : source_color;
uniform float cell = 2.0;
uniform float fade_distance = 30.0;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 g = abs(fract(world_pos.xz / cell - 0.5) - 0.5) / fwidth(world_pos.xz / cell);
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	float fade = 1.0 - smoothstep(fade_distance * 0.3, fade_distance, length(world_pos.xz));
	ALBEDO = mix(base_color.rgb, line_color.rgb, line * line_color.a * fade);
}
"""
