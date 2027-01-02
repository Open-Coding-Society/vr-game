extends SceneTree
## Saves pictures of a Build Challenge (Phase 9) to build/shots/challenge/
## (git-ignored): the shelf with its price tags, then the monitor's stats and
## the success panel once the build starts. Needs a real window:
##
##   godot --path . --resolution 1280x720 --script res://tools/screenshot_challenge.gd
##
## An argument "out=<folder>" saves somewhere else (e.g. out=docs/phase9).
## "own" builds the best PC of "Build your own PC" instead (own_done.png).

const Challenge := preload("res://scenes/build_pc/challenge_gaming_800.tscn")
## The build: the starter platform with the mid graphics card ($600, 60 fps).
const BUILD := [["Boards/Starter", "Case/BoardTray"], ["Shelf/Starter/Cpu", "Case/CpuSocket"], ["Shelf/Starter/Ram", "Case/RamSlots"],
	["Shelf/Starter/Storage", "Case/StorageBay"], ["Shelf/Mid/Gpu", "Case/GpuSlot"], ["Shelf/Starter/Psu", "Case/PsuBay"],
	["Finger", "Case/PowerButton"]]
const Own := preload("res://scenes/build_pc/build_your_own.tscn")
const OWN_BUILD := [["Boards/High", "Case/BoardTray"], ["Shelf/High/Cpu", "Case/CpuSocket"], ["Shelf/High/Ram", "Case/RamSlots"],
	["Shelf/High/Storage", "Case/StorageBay"], ["Shelf/High/Gpu", "Case/GpuSlot"], ["Shelf/High/Psu", "Case/PsuBay"],
	["Finger", "Case/PowerButton"]]

var out := "res://build/shots/challenge"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var own := "own" in OS.get_cmdline_user_args()
	var shot := "own" if own else "challenge"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = "res://" + arg.substr(4)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var saves := root.get_node_or_null("SaveService")
	if saves:
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://screenshot_challenge.json"))
	root.get_node("TrainingManager").auto_advance = false
	var mission: Node3D = (Own if own else Challenge).instantiate()
	root.add_child(mission)
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.0
	await _frames(6)
	await _shot(shot + "_shelf")
	for step in (OWN_BUILD if own else BUILD):
		await create_timer(2.0).timeout  # or the panel says 0:01
		await _place(mission, step[0], step[1])
	await _frames(10)
	await _shot(shot + "_done")
	await RenderingServer.frame_post_draw
	mission.get_node("Monitor/MonitorScreen")._viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s_monitor.png" % [out, shot]))
	mission.panel._viewport.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s/%s_result.png" % [out, shot]))
	print("saved monitor and result")
	quit(0)


## Carries a part onto a slot and lets go, the way the mouse does it.
func _place(mission: Node3D, part_path: String, slot_path: String) -> void:
	var part = mission.get_node(part_path)
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	grabber.try_grab_at(camera.unproject_position((part.get_node("CollisionShape3D") as Node3D).global_position))
	grabber.carry_to(camera.unproject_position(mission.get_node(slot_path).places_for(part)[0]))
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
