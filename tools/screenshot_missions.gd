extends SceneTree
## Saves a picture of missions as the player first sees them, from the laptop
## camera, to build/shots/missions/ (git-ignored). Needs a real window:
##
##   godot --path . --resolution 1280x720 --script res://tools/screenshot_missions.gd [-- <mission ids>] [out=<folder>]
##
## With no ids, every mission is shot. "wide" also shoots each one from the
## back corner of the room (<id>_wide.png), to see the whole room around the
## desk. Phase 10 uses it for the room's before and after pictures.

## The wide shot's camera: high in the front right corner, looking at the desk.
const WIDE_FROM := Vector3(3.0, 2.3, 3.2)
const WIDE_AT := Vector3(-0.6, 1.0, -0.6)

var out := "res://build/shots/missions"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var manager := root.get_node("TrainingManager")
	manager.scene_opener = func(_p: String) -> void: pass
	manager.auto_advance = false
	var ids := []
	var wide := false
	for arg in OS.get_cmdline_user_args():
		if arg == "wide":
			wide = true
		elif arg.begins_with("out="):
			out = "res://" + arg.substr(4)
		else:
			ids.append(arg)
	if ids.is_empty():
		for module in manager.registry.modules:
			ids.append_array(module.mission_ids)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for id in ids:
		var scene: Node3D = load(manager.registry.mission(id).scene).instantiate()
		root.add_child(scene)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var file := "%s/%s.png" % [out, id]
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
		print("saved ", file)
		if wide:
			var camera := Camera3D.new()
			camera.fov = 75.0
			scene.add_child(camera)
			camera.look_at_from_position(WIDE_FROM, WIDE_AT)
			camera.make_current()
			for i in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			file = "%s/%s_wide.png" % [out, id]
			root.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
			print("saved ", file)
		scene.queue_free()
		await process_frame
	quit(0)
