extends SceneTree
## Measures how heavy a mission's room is to draw on this computer (Phase 10):
## the laptop view of each mission given, and the wide view of the whole room.
## Needs a real window:
##
##   godot --path . --resolution 1280x720 --script res://tools/measure_room_fps.gd [-- <mission ids>]
##
## It prints the frame rate and the GPU and CPU time each frame takes. The GPU
## time is the number to compare (vsync can hold the frame rate): the Quest has
## 13.9 ms a frame at 72 fps, and its GPU is several times slower than a
## laptop's, so a room that costs a laptop more than about 2 ms is too heavy.

const SECONDS := 4.0
const DEFAULT := ["setup_pc.unbox", "build_computer.build_your_own", "build_network.server_rack"]
## The wide view: high in the room's front right corner, looking at the desk.
const WIDE_FROM := Vector3(3.0, 2.3, 3.2)
const WIDE_AT := Vector3(-0.6, 1.0, -0.6)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var manager := root.get_node("TrainingManager")
	manager.scene_opener = func(_p: String) -> void: pass
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		ids = DEFAULT
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	for id in ids:
		var scene: Node3D = load(manager.registry.mission(id).scene).instantiate()
		root.add_child(scene)
		for i in 10:
			await process_frame
		await _measure(id + " (laptop view)", rid)
		var camera := Camera3D.new()
		camera.fov = 75.0
		scene.add_child(camera)
		camera.look_at_from_position(WIDE_FROM, WIDE_AT)
		camera.make_current()
		for i in 10:
			await process_frame
		await _measure(id + " (whole room)", rid)
		scene.queue_free()
		await process_frame
	quit(0)


func _measure(label: String, rid: RID) -> void:
	var frames := 0
	var gpu := 0.0
	var cpu := 0.0
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < SECONDS * 1e6:
		await process_frame
		frames += 1
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var fps := frames / ((Time.get_ticks_usec() - start) / 1e6)
	print("%s: %.0f fps, GPU %.2f ms and CPU %.2f ms a frame" % [label, fps, gpu / frames, cpu / frames])
