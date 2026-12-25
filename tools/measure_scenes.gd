extends SceneTree
## Measures how heavy scenes are, as the headset would see them. Run it before
## and after a change to models, lights or scenes, on the same computer. Needs
## a real window:
##
##   godot --path . --script res://tools/measure_scenes.gd [-- <mission ids, "menu", "open_world", an ending ("finale_trip") or "all">]
##
## One line per scene:
## - load: from asking for the scene to its second frame. In the headset the
##   picture is frozen that long.
## - memory: all textures in use.
## - draws: draw calls in the heaviest direction, turning all the way round at
##   the player's place. The Quest's budget is about 150.
## - GPU: one frame at the size of both eyes together, looking at the desk. The
##   Quest has 13.9 ms a frame, and its GPU is slower than a laptop's.
##
## Other programs move the times, so run it twice.

const DEFAULT := ["menu", "setup_pc.unbox", "setup_pc.go_online", "build_computer.cooler_paste", "build_computer.build_your_own",
	"build_network.redundancy", "cloud_internet.addresses_dns", "open_world"]
## Both of a Quest 3's eyes at the usual size.
const EYES := Vector2i(3360, 1760)
const EYE := Vector3(0, 1.6, 0.55)
const SECONDS := 1.5

var _manager: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	# Never the player's own save.
	root.get_node("SaveService").use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://measure_scenes.json"))
	_manager = root.get_node("TrainingManager")
	_manager.scene_opener = func(_path: String) -> void: pass
	var ids := Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		ids = DEFAULT
	elif ids == ["all"]:
		ids = ["menu"]
		for module in _manager.registry.modules:
			ids.append_array(module.mission_ids)
		ids.append("open_world")
	print("%s, %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method()])
	print("%-38s %8s %10s %6s %9s" % ["scene", "load ms", "memory MB", "draws", "GPU ms"])
	for id in ids:
		await _measure(id)
	quit(0)


func _measure(id: String) -> void:
	var path: String = {"menu": "res://scenes/menus/menu.tscn", "open_world": "res://scenes/open_world/open_world.tscn"}.get(id, "")
	if id.begins_with("finale_"):
		path = "res://scenes/story/%s.tscn" % id
	if path == "":
		path = _manager.registry.mission(id).scene
	var start := Time.get_ticks_usec()
	var scene: Node3D = load(path).instantiate()
	root.add_child(scene)
	for i in 2:
		await process_frame
	var load_ms := (Time.get_ticks_usec() - start) / 1000.0
	var eye := Camera3D.new()
	scene.add_child(eye)
	eye.keep_aspect = Camera3D.KEEP_WIDTH
	eye.fov = 110.0
	eye.position = EYE
	eye.make_current()
	var draws := 0
	for turn in range(0, 360, 45):
		eye.rotation_degrees = Vector3(-20, turn, 0)
		await _frames(4)
		draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	var memory := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1e6
	print("%-38s %8.0f %10.0f %6d %9.2f" % [id, load_ms, memory, draws, await _gpu_ms(eye)])
	scene.queue_free()
	await _frames(5)


## The middle GPU time of a frame at the headset's size, looking down at the desk.
func _gpu_ms(eye: Camera3D) -> float:
	var view := SubViewport.new()
	view.size = EYES
	view.msaa_3d = root.msaa_3d
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.world_3d = root.world_3d
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 80.0
	camera.global_transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-30), 0, 0)), eye.global_position)
	root.disable_3d = true
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	await _frames(15)
	var times: Array[float] = []
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < SECONDS * 1e6:
		await process_frame
		times.append(RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()))
	view.queue_free()
	root.disable_3d = false
	times.sort()
	return times[times.size() / 2]


func _frames(count: int) -> void:
	for i in count:
		await process_frame
