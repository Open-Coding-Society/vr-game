extends SceneTree
## Saves pictures of the lab around a mission to build/shots/room/
## (git-ignored): what the laptop sees, and what a headset player sees from the
## standing spot looking ahead, left, right and behind. Needs a real window:
##
##   godot --path . --resolution 1280x720 --script res://tools/screenshot_room.gd [-- <mission ids>] [done=all|none|<number of Story tasks>] [extras=hide] [views=laptop,ahead,...] [out=<folder>]
##
## `done` is how much of Story Mode the player has finished, which is what
## fills the room up (scripts/room/lab_extras.gd). The save it makes up is its
## own file, never the player's.

const LocalSave := preload("res://scripts/save/local_save_backend.gd")
const LabExtras := preload("res://scripts/room/lab_extras.gd")
const EYES := Vector3(0, 1.6, 0.55)
## Each view: where the eyes are, what they look at, and how wide (degrees).
const VIEWS := {
	"ahead": [EYES, Vector3(0, 1.35, -1.2), 80.0],
	"left": [EYES, Vector3(-3.0, 1.2, -0.75), 80.0],
	"right": [EYES, Vector3(2.4, 1.35, -1.2), 80.0],
	"right_wall": [EYES, Vector3(3.6, 1.45, 0.5), 80.0],
	"behind": [EYES, Vector3(0, 1.4, 3.6), 80.0],
	"wide": [Vector3(3.0, 2.3, 3.2), Vector3(-0.6, 1.0, -0.6), 75.0],
	"clock": [EYES, Vector3(1.0, 1.0, -1.2), 22.0],
	"shelf": [EYES, Vector3(-1.45, 1.0, -1.05), 40.0],
	"rack": [Vector3(-1.9, 1.5, 0.6), Vector3(-2.95, 0.55, -0.7), 45.0],
	"tools": [Vector3(1.6, 1.6, 0.4), Vector3(2.2, 1.45, -1.2), 55.0],
	"corner": [Vector3(-1.2, 1.6, 1.2), Vector3(-3.2, 0.5, 3.2), 50.0],
	"boxes": [Vector3(1.2, 1.6, 1.2), Vector3(2.9, 0.9, 3.3), 60.0],
	"cables": [EYES, Vector3(0.32, 1.86, -1.2), 45.0],
	"poster": [Vector3(2.0, 1.6, 0.0), Vector3(3.6, 1.55, 0.0), 60.0],
	"board": [Vector3(2.0, 1.6, 1.4), Vector3(3.6, 1.55, 1.4), 60.0],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var manager := root.get_node("TrainingManager")
	manager.scene_opener = func(_p: String) -> void: pass
	manager.auto_advance = false
	var out := "res://build/shots/room"
	var ids := []
	var done := "all"
	var extras := "show"
	var views := ["laptop", "ahead", "left", "right", "right_wall", "behind"]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = "res://" + arg.substr(4)
		elif arg.begins_with("done="):
			done = arg.substr(5)
		elif arg.begins_with("extras="):
			extras = arg.substr(7)
		elif arg.begins_with("views="):
			views = Array(arg.substr(6).split(","))
		else:
			ids.append(arg)
	if ids.is_empty():
		ids = ["build_computer.install_ram"]
	var saves := root.get_node("SaveService")
	saves.use_backend(LocalSave.new("user://room_shots_save.json"))
	saves.reset_story()
	saves.reset_free_play()
	saves.set_setting(LabExtras.SETTING, extras)
	var story := []
	for chapter in ["irl", "cloud"]:
		for act in JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json")).chapters.filter(
				func(c): return c.id == chapter)[0].acts:
			for task in act.tasks:
				if task.has("mission"):
					story.append([chapter, task.mission])
	var count := story.size() if done == "all" else 0 if done == "none" else int(done)
	for task in story.slice(0, count):
		saves.record_task_result(task[1], 100, 60, 1, saves.MODE_STORY, task[0])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for id in ids:
		var scene: Node3D = load(manager.registry.mission(id).scene).instantiate()
		root.add_child(scene)
		var laptop := root.get_camera_3d()
		for view in views:
			var camera := laptop
			if view != "laptop":
				camera = Camera3D.new()
				scene.add_child(camera)
				camera.fov = VIEWS[view][2]
				camera.look_at_from_position(VIEWS[view][0], VIEWS[view][1])
			camera.make_current()
			for i in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var file := "%s/%s_%s_%s.png" % [out, id.get_slice(".", 1), done, view]
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
			print("saved ", file, "  draws ", root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
				"+", root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		scene.queue_free()
		await process_frame
	quit(0)
