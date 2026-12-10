extends SceneTree
## Makes the interim menu images in ui/images/: one Google Material Symbol
## (ui/icons/material/, Apache 2.0) drawn in the menu's bronze accent, centered on
## a flat cream tile, at each image's size from docs/IMAGES_NEEDED.md. Flat, no
## gradients. The finished art (Phase 9) replaced these files with the same
## names, so the tool only makes images that aren't there yet: it never
## overwrites the real art. "force" remakes every interim image anyway.
##
##   godot --headless --path . --script res://tools/make_menu_images.gd [-- force]

const ACCENT := "#8C6A3A"
const BACKGROUND := Color("#F3ECDF")

## image name -> [icon, width, height]
const IMAGES := {
	"home_hero": ["view_in_ar", 1240, 1240],
	"mode_free_play": ["grid_view", 860, 680],
	"mode_story": ["route", 860, 680],
	"mode_open_world": ["handyman", 860, 680],
	"story_irl": ["memory", 860, 680],
	"story_cloud": ["cloud", 860, 680],
	"story_bridge": ["hub", 860, 680],
	"task_install_ram": ["memory_alt", 460, 300],
	"task_identify_components": ["developer_board", 460, 300],
	"task_assemble_system": ["build", 460, 300],
	"task_execute_task": ["swap_horiz", 460, 300],
	"task_add_capacity": ["speed", 460, 300],
	"task_diagnose_failure": ["bug_report", 460, 300],
	"task_build_your_own": ["desktop_windows", 460, 300],
	"task_swap_ssd": ["hard_drive", 460, 300],
	"task_cooler_paste": ["mode_fan", 460, 300],
	"task_unbox": ["inventory_2", 460, 300],
	"task_connect_peripherals": ["keyboard", 460, 300],
	"task_power_on": ["power", 460, 300],
	"task_go_online": ["lan", 460, 300],
	"task_build_network_connect_two": ["cable", 460, 300],
	"task_build_network_switch": ["device_hub", 460, 300],
	"task_build_network_router": ["router", 460, 300],
	"task_build_network_send_packets": ["send", 460, 300],
	"task_build_network_interrupt": ["link_off", 460, 300],
	"task_build_network_redundancy": ["alt_route", 460, 300],
	"task_build_network_distribute": ["call_split", 460, 300],
	"task_build_network_server_rack": ["dns", 460, 300],
	"task_build_network_pi_cluster": ["workspaces", 460, 300],
	# Not a menu image of its own: what MenuTheme.image() shows for any image
	# that isn't made yet, so a new task's card still looks finished.
	"placeholder": ["image", 460, 300],
}


## The images to make: the ones with no file in ui/images/ yet, or all of
## them with `force`.
static func to_make(force := false) -> Array:
	return IMAGES.keys().filter(func(name: String) -> bool:
		return force or not FileAccess.file_exists("res://ui/images/%s.png" % name))


func _initialize() -> void:
	var out_dir := ProjectSettings.globalize_path("res://ui/images")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var failed := 0
	var names := to_make("force" in OS.get_cmdline_user_args())
	if names.is_empty():
		print("every menu image is already there; nothing to make (\"-- force\" remakes them)")
	for name in names:
		var spec: Array = IMAGES[name]
		var svg := FileAccess.get_file_as_string("res://ui/icons/material/%s.svg" % spec[0])
		if svg == "":
			push_error("missing icon " + spec[0])
			failed += 1
			continue
		svg = svg.replace("<svg ", '<svg fill="%s" ' % ACCENT)
		var size := Vector2i(spec[1], spec[2])
		# The icon is 48 px at scale 1; make it 45% of the shorter side.
		var scale := (mini(size.x, size.y) * 0.45) / 48.0
		var icon := Image.new()
		if icon.load_svg_from_string(svg, scale) != OK:
			push_error("couldn't draw " + spec[0])
			failed += 1
			continue
		icon.convert(Image.FORMAT_RGBA8)
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(BACKGROUND)
		image.blend_rect(icon, Rect2i(Vector2i.ZERO, icon.get_size()), (size - icon.get_size()) / 2)
		image.save_png(out_dir.path_join(name + ".png"))
		print("made ", name, ".png ", size)
	quit(1 if failed else 0)
