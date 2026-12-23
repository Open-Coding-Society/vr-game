extends SceneTree
## Saves a picture of every menu page to build/shots/ (git-ignored), to check
## how the menus look without a headset. Needs a real window (not --headless):
##
##   godot --path . --resolution 1280x720 --script res://tools/screenshot_menus.gd
##
## Each argument after "--" is a page to shoot as page[:arg], e.g.
## -- home modes free_play:computer; with none, every page is shot. An
## argument "out=<folder>" saves somewhere else (e.g. out=docs/phase6/after).
## Each page is saved twice: <page>.png is the screen's UI alone, and
## <page>_room.png is the whole window, the panel in the room as the player
## sees it (glass panels only look right with the room behind them).

const MenuScene := preload("res://scenes/menus/menu.tscn")
const DEFAULT_PAGES := ["home", "login", "modes", "free_play:computer", "free_play:cloud", "story",
	"roadmap:irl", "roadmap:cloud", "settings"]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var saves := root.get_node_or_null("SaveService")
	if saves:
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_save.json"))
	var menu: Node3D = MenuScene.instantiate()
	root.add_child(menu)
	for i in 5:
		await process_frame
	var out := "res://build/shots"
	var pages: Array = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			out = "res://" + arg.substr(4)
		else:
			pages.append(arg)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	if pages.is_empty():
		pages = DEFAULT_PAGES
	for spec in pages:
		var bits: PackedStringArray = str(spec).split(":", true, 1)
		menu.show_page(bits[0], bits[1] if bits.size() > 1 else "")
		# The page has faded in and everything has its place.
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		var image: Image = menu.screen.viewport.get_texture().get_image()
		var file := "%s/%s.png" % [out, str(spec).replace(":", "_").replace(" ", "_")]
		image.save_png(ProjectSettings.globalize_path(file))
		var room: Image = root.get_texture().get_image()
		room.save_png(ProjectSettings.globalize_path(file.replace(".png", "_room.png")))
		print("saved ", file)
	quit(0)
