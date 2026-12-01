extends SceneTree
## Measures how heavy the menu room is to draw on this computer, with the glass
## panel see-through and with the solid fallback (Phase 6). Needs a real
## window:
##
##   godot --path . --resolution 1280x720 --script res://tools/measure_menu_fps.gd
##
## It prints the frame rate and the GPU and CPU time each frame takes. The
## frame rate is often held at the screen's refresh rate (vsync can't always
## be turned off, e.g. on a Mac), so the GPU time is the number to compare:
## the Quest has 13.9 ms a frame at 72 fps.

const MenuScene := preload("res://scenes/menus/menu.tscn")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const SECONDS := 4.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var menu: Node3D = MenuScene.instantiate()
	root.add_child(menu)
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	menu.show_page("modes")
	for mode in [false, true]:
		MenuTheme.solid = mode
		menu.screen.refresh_glass()
		for i in 60:
			await process_frame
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
		print("%s: %.0f fps, GPU %.2f ms and CPU %.2f ms a frame" % ["solid fallback" if mode else "glass",
			fps, gpu / frames, cpu / frames])
	MenuTheme.solid = false
	quit()
