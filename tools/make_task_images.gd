extends SceneTree
## Renders task card pictures (ui/images/task_<name>.png, 460 x 300) from the
## OCS models, in the look of the finished menu art: the parts in a 3/4 view
## on the menus' cream tile, softly lit, with one bronze accent and no text.
## Phase 13 made the three Build Challenges' pictures with it. Needs a real
## window (it renders):
##
##   godot --path . --resolution 1280x720 --script res://tools/make_task_images.gd [-- <image names>]
##
## Each picture is a list of models and where they sit (meters, on a table),
## plus a price tag: the challenges' accent, a bronze tag on a string.

const SIZE := Vector2i(460, 300)
## Rendered at twice the size and scaled down, for clean edges.
const SUPERSAMPLE := 2
const CREAM := Color("#F3ECDF")
const BRONZE := Color("#8C6A3A")
const MODEL := "res://models/ocs/%s/%s.glb"

## image name -> {"parts": [[model, position, rotation degrees]], "tag": position},
## plus "size" for a picture that isn't a task card (a mode tile is 860 x 680).
## For Troubleshooting the bronze tag is a repair tag on the faulty part.
const IMAGES := {
	"task_build_challenges_gaming_800": {
		"parts": [["gpu_mid", Vector3(0.0, 0.0, 0.0), Vector3(90, 0, 0)], ["cpu_starter", Vector3(0.15, 0.0, 0.07), Vector3(0, 20, 0)]],
		"tag": Vector3(-0.04, 0.0, 0.13)},
	"task_build_challenges_editing_1500": {
		"parts": [["cpu_high", Vector3(-0.04, 0.0, 0.03), Vector3(0, 10, 0)], ["ram_mid", Vector3(0.04, 0.0, -0.01), Vector3(0, 90, 0)],
			["ram_mid", Vector3(0.065, 0.0, -0.01), Vector3(0, 90, 0)]],
		"tag": Vector3(-0.06, 0.0, -0.05)},
	"task_build_challenges_cheapest": {
		"parts": [["psu_starter", Vector3(-0.04, 0.0, -0.02), Vector3(0, 15, 0)], ["storage_starter", Vector3(0.12, 0.0, 0.05), Vector3(0, -10, 0)],
			["cpu_starter", Vector3(0.12, 0.0, -0.04), Vector3(0, 0, 0)]],
		"tag": Vector3(0.0, 0.0, 0.1)},
	"task_troubleshoot_pc": {
		"parts": [["psu_mid", Vector3(-0.05, 0.0, 0.0), Vector3(0, 15, 0)], ["ram_mid", Vector3(0.11, 0.0, -0.02), Vector3(0, 80, 20)],
			["tool_multimeter", Vector3(0.12, 0.0, 0.09), Vector3(0, -20, 0)]],
		"tag": Vector3(-0.06, 0.0, 0.12)},
	"task_troubleshoot_network": {
		"parts": [["net_switch", Vector3(-0.02, 0.0, 0.0), Vector3(0, 10, 0)], ["cable_ethernet", Vector3(0.05, 0.0, 0.12), Vector3(0, -30, 0)]],
		"tag": Vector3(0.14, 0.0, 0.1)},
	"mode_troubleshoot": {
		"size": Vector2i(860, 680),
		"parts": [["psu_mid", Vector3(-0.08, 0.0, -0.04), Vector3(0, 15, 0)], ["net_switch", Vector3(0.12, 0.0, -0.06), Vector3(0, 10, 0)],
			["tool_multimeter", Vector3(0.06, 0.0, 0.1), Vector3(0, -20, 0)]],
		"tag": Vector3(-0.1, 0.0, 0.12)},
}
## How much of the card the parts fill (the finished art leaves a margin).
const FILL := 0.78


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := Array(OS.get_cmdline_user_args())
	for image_name in IMAGES:
		if only.is_empty() or image_name in only:
			await _render(image_name, IMAGES[image_name])
	quit(0)


func _render(image_name: String, spec: Dictionary) -> void:
	var size: Vector2i = spec.get("size", SIZE)
	var viewport := SubViewport.new()
	viewport.size = size * SUPERSAMPLE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = CREAM
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 0.98, 0.95)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world := WorldEnvironment.new()
	world.environment = env
	viewport.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.9
	viewport.add_child(sun)
	sun.look_at_from_position(Vector3(0.5, 1.2, 0.8), Vector3.ZERO)
	var things: Array = []
	for p in spec.parts:
		var model: Node3D = (load(MODEL % [p[0], p[0]]) as PackedScene).instantiate()
		model.rotation_degrees = p[2]
		viewport.add_child(model)
		# Stand it on the table: its lowest point at y = 0.
		var low := _box(model)
		model.position = p[1] + Vector3(0, -low.position.y, 0)
		things.append(model)
	var tag := _tag(spec.tag)
	viewport.add_child(tag)
	things.append(tag)
	var all := AABB()
	for i in things.size():
		all = _box(things[i]) if i == 0 else all.merge(_box(things[i]))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)
	# The finished art's angle: from the front right, about 35 degrees down,
	# framed so the parts fill FILL of the card.
	var middle := all.get_center()
	camera.look_at_from_position(middle + Vector3(0.55, 0.5, 0.7), middle)
	var span := 0.0
	for corner in 8:
		var local: Vector3 = camera.global_transform.affine_inverse() * all.get_endpoint(corner)
		span = maxf(span, maxf(absf(local.x) * float(size.y) / size.x, absf(local.y)))
	camera.size = span * 2.0 / FILL
	camera.make_current()
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	picture.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	var file := "res://ui/images/%s.png" % image_name
	picture.save_png(ProjectSettings.globalize_path(file))
	print("made ", file)
	viewport.queue_free()
	await process_frame


## The box round everything a node draws, in world space.
func _box(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		var b: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## The price tag: a flat bronze tag with its corner clipped, a hole and a
## short string, lying on the table. No text on it.
func _tag(at: Vector3) -> Node3D:
	var tag := Node3D.new()
	tag.position = at
	tag.rotation_degrees.y = 25.0
	tag.scale = Vector3.ONE * 0.75
	var paint := StandardMaterial3D.new()
	paint.albedo_color = BRONZE
	paint.roughness = 0.6
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.07, 0.004, 0.045)
	box.material = paint
	body.mesh = box
	body.position.y = 0.002
	tag.add_child(body)
	var point := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.045, 0.02, 0.004)
	prism.material = paint
	point.mesh = prism
	point.rotation_degrees = Vector3(-90, 90, 0)
	point.position = Vector3(-0.045, 0.002, 0)
	tag.add_child(point)
	var hole := MeshInstance3D.new()
	var dot := CylinderMesh.new()
	dot.top_radius = 0.004
	dot.bottom_radius = 0.004
	dot.height = 0.005
	var dark := StandardMaterial3D.new()
	dark.albedo_color = CREAM
	dot.material = dark
	hole.mesh = dot
	hole.position = Vector3(-0.042, 0.003, 0)
	tag.add_child(hole)
	return tag
