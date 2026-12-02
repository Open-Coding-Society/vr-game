extends SceneTree
## Saves a picture of each Cloud task as the laptop sees it, to build/shots/
## (git-ignored), to check the Cloud's look without a headset. Needs a real
## window (not --headless):
##
##   godot --path . --resolution 1280x720 --script res://tools/screenshot_cloud.gd
##
## Each argument after "--" is a mission id to shoot (e.g. -- cloud_internet.routing);
## with none, every Cloud task is shot. "out=<folder>" saves somewhere else,
## "wait=<seconds>" lets packets move first (default 1.5).

const CLOUD_MODULES := ["cloud_internet", "cloud_parallel"]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var manager := root.get_node("TrainingManager")
	manager.scene_opener = func(_path: String) -> void: pass
	var out := "res://build/shots"
	var wait := 1.5
	var ids: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = "res://" + arg.substr(4)
		elif arg.begins_with("wait="):
			wait = float(arg.substr(5))
		else:
			ids.append(arg)
	if ids.is_empty():
		for module in manager.registry.modules:
			if module.id in CLOUD_MODULES:
				ids.append_array(module.mission_ids)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	for id in ids:
		var mission: Dictionary = manager.begin(id)
		var scene: Node = load(mission.scene).instantiate()
		root.add_child(scene)
		current_scene = scene
		await create_timer(wait).timeout
		await RenderingServer.frame_post_draw
		var file := "%s/%s.png" % [out, str(id).replace(".", "_")]
		root.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
		print("saved ", file)
		scene.queue_free()
		current_scene = null
		await process_frame
	quit(0)
