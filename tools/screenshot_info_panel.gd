extends SceneTree
## Saves pictures of the instruction panel (Phase 7) to build/shots/info_panel/
## (git-ignored), to check how it looks without a headset. Needs a real window:
##
##   godot --path . --resolution 1280x720 --script res://tools/screenshot_info_panel.gd
##
## It plays "Unbox the PC" and shoots the panel at each stage: the intro, the
## steps with the hint under the current one, a miss, and the success screen,
## plus the room around it and a long checklist on a bare panel. An argument
## "out=<folder>" saves somewhere else (e.g. out=docs/info_panel).

const Unbox := preload("res://scenes/setup_pc/unbox.tscn")
const InfoPanel := preload("res://scripts/ui/info_panel.gd")

var out := "res://build/shots/info_panel"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = "res://" + arg.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var saves := root.get_node_or_null("SaveService")
	if saves:
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://screenshot_info_panel.json"))
	var manager := root.get_node("TrainingManager")
	manager.auto_advance = false
	var mission: Node3D = Unbox.instantiate()
	root.add_child(mission)
	await _frames(6)
	await _panel(mission.panel, "intro")

	await _place(mission, "Tower", "Desk/TowerSpot")
	await _frames(4)
	await _panel(mission.panel, "steps_and_hint")
	await _shot("in_the_room")

	mission.panel.miss_seconds = 60.0
	await _place(mission, "Keyboard", "Desk/MonitorSpot")
	await _frames(4)
	await _panel(mission.panel, "miss")

	for pair in [["Monitor", "Desk/MonitorSpot"], ["Keyboard", "Desk/KeyboardSpot"], ["Mouse", "Desk/MouseSpot"]]:
		await _place(mission, pair[0], pair[1])
	await _frames(8)
	await _panel(mission.panel, "success")
	mission.queue_free()
	await _frames(2)

	var panel := Node3D.new()
	panel.set_script(InfoPanel)
	root.add_child(panel)
	await _frames(2)
	var steps := PackedStringArray()
	for i in 12:
		steps.append(("[x] " if i < 5 else "[  ] ") + "PC %d plugged into the switch" % (i + 1))
	panel.set_header("Build a Network", "task_build_network_switch")
	panel.show_steps("Connect a switch", steps, "", false, "Every PC needs one cable to the switch.")
	await _frames(4)
	await _panel(panel, "long_checklist")
	quit(0)


## Carries a part onto a slot and lets go, the way the mouse does it.
func _place(mission: Node3D, part_path: String, slot_path: String) -> void:
	var part = mission.get_node(part_path)
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	var to: Vector3 = (mission.get_node(slot_path).get_node("CollisionShape3D") as Node3D).global_position
	grabber.try_grab_at(camera.unproject_position((part.get_node("CollisionShape3D") as Node3D).global_position))
	grabber.carry_to(camera.unproject_position(Vector3(to.x, grabber.carry_height, to.z)))
	for i in 3:
		await physics_frame
	grabber.release()
	for i in 3:
		await physics_frame


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var file := "%s/%s.png" % [out, shot_name]
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
	print("saved ", file)


func _panel(on, shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var file := "%s/%s.png" % [out, shot_name]
	on._viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path(file))
	print("saved ", file)
