extends SceneTree
## Saves pictures of the three endings to docs/polish/, from the laptop's camera
## and from a headset player's eyes. Needs a real window (not --headless):
##
##   godot --path . --resolution 1280x720 --script res://tools/screenshot_finales.gd
##
## After "--": "out=<folder>" saves somewhere else, and names of pictures take only
## those.

const Progress := preload("res://scripts/progress/progress.gd")
## [picture, ending, what to do, seconds after that, from a headset's eye].
const SHOTS := [
	["finale_irl_dark", "finale_irl", "", 0.6, false],
	["finale_irl_beats", "finale_irl", "start", 8.6, false],
	["finale_irl_beats_headset", "finale_irl", "start", 8.6, true],
	["finale_irl_on", "finale_irl", "finish", 3.2, false],
	["finale_irl_on_headset", "finale_irl", "finish", 3.2, true],
	["finale_cloud", "finale_cloud", "start", 4.0, false],
	["finale_cloud_headset", "finale_cloud", "start", 13.0, true],
	["finale_cloud_end", "finale_cloud", "finish", 0.6, false],
	["finale_trip_out", "finale_trip", "start", 15.6, false],
	["finale_trip_out_headset", "finale_trip", "start", 28.5, true],
	["finale_trip_page", "finale_trip", "finish", 1.0, false],
	["finale_trip_page_headset", "finale_trip", "finish", 1.0, true],
	["finale_trip_credits", "finale_trip", "show_credits", 0.8, false],
]
## Standing, looking at the back of the desk, as wide as one of a Quest 3's eyes.
const EYE := Vector3(0, 1.6, 0.55)
const LOOKS_AT := Vector3(0, 1.0, -0.4)
const EYE_FOV := 75.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "res://docs/polish"
	var only := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = arg.substr(4)
		else:
			only.append(arg)
	var saves := root.get_node("SaveService")
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://screenshot_finales.json"))
	saves.reset_story()
	root.get_node("TrainingManager").scene_opener = func(_path: String) -> void: pass
	var n := 0
	for chapter in ["irl", "cloud"]:
		for task in Progress._story_map().tasks_of(chapter):
			if task.mission != "":
				saves.today = func() -> String: return "2026-12-%02d" % (1 + n / 3)
				saves.record_task_result(task.id, 100 if n % 4 else 80, 60, 1, "story", chapter)
				n += 1
	for shot in SHOTS:
		if not only.is_empty() and not shot[0] in only:
			continue
		var scene: Node = load("res://scenes/story/%s.tscn" % shot[1]).instantiate()
		root.add_child(scene)
		current_scene = scene
		if shot[4]:
			var eye := Camera3D.new()
			scene.add_child(eye)
			eye.fov = EYE_FOV
			eye.look_at_from_position(EYE, LOOKS_AT)
			eye.make_current()
		await create_timer(0.3).timeout
		if shot[2] == "show_credits":
			scene.finish()
		if shot[2] != "":
			scene.call(shot[2])
		await create_timer(shot[3]).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s.png" % [out, shot[0]]))
		print("saved ", shot[0])
		scene.queue_free()
		current_scene = null
		await process_frame
	quit(0)
