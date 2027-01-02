extends SceneTree
## Menu checks (Phase 1, steps 4-7): the 3D screen and pointer, then the
## menus themselves. No headset or mouse needed: clicks go through the same
## pointer code a controller or mouse uses.
##
##   godot --headless --script res://tests/run_menu_tests.gd

const MenuScreen3D := preload("res://scripts/ui/menu_screen_3d.gd")
const MenuPointer := preload("res://scripts/input/menu_pointer.gd")
const Passthrough := preload("res://scripts/passthrough.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const MenuScene := preload("res://scenes/menus/menu.tscn")
const StoryMap := preload("res://scripts/menus/story_map.gd")

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


var _opened: Array = []


func _run() -> void:
	var manager := root.get_node_or_null("TrainingManager")
	if manager:
		manager.scene_opener = func(path: String) -> void: _opened.append(path)
		manager.auto_advance = false
	var saves := root.get_node_or_null("SaveService")
	if saves:
		# Start from an empty test save, so one run's results don't change the next.
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ocsvr_save.json"))
		saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_save.json"))
	for test in _tests():
		# `-- <words>` runs only the tests whose names have one of them.
		var only := Array(OS.get_cmdline_user_args())
		if not only.is_empty() and not only.any(func(w) -> bool: return w in test.get_method()):
			continue
		await test.call()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


## Act 4's two extras (Phase 5), after Build a Network's seven.
const ACT_4_EXTRAS := ["build_network.server_rack", "build_network.pi_cluster"]


## Build a Network's seven missions (Phase 3), in order.
const BUILD_NETWORK := ["build_network.connect_two", "build_network.switch", "build_network.router",
	"build_network.send_packets", "build_network.interrupt", "build_network.redundancy", "build_network.distribute"]


func _tests() -> Array:
	return [_test_screen_pixels, _test_pointer_clicks_button, _test_pointer_misses_off_screen,
		_test_theme_placeholder_image, _test_theme_text_is_readable, _test_theme_switches, _test_glass_panel,
		_test_components_have_every_state, _test_hover_lifts, _test_pages_use_the_theme, _test_tag_keeps_its_size,
		_test_ray_transform, _test_home_page, _test_login_placeholder,
		_test_mode_picker, _test_free_play_lists_tasks, _test_free_play_lists_the_new_modes, _test_free_play_cloud_tasks,
		_test_free_play_starts_task, _test_done_task_shows_best, _test_finished_tiles_fit, _test_settings_reduce_motion_and_transparency, _test_page_opens_with_motion, _test_playing_chip_in_header, _test_mission_returns_to_menu,
		_test_settings_page, _test_settings_on_a_laptop, _test_background_menu, _test_background_room, _test_settings_say_saved, _test_settings_comfort_in_the_menu, _test_settings_comfort_lowers_the_desk, _test_settings_desk_height, _test_settings_pointer_hand,
		_test_back_to_menu_leaves_early, _test_back_to_menu_without_the_menu, _test_back_button_in_every_mission,
		_test_menu_reopens_return_page, _test_story_map_states, _test_story_act_1_unlocks_in_order,
		_test_story_act_2_plays_the_new_tasks, _test_free_play_lists_act_2, _test_story_act_3_starts_with_build_your_own, _test_story_act_4_unlocks_in_order,
		_test_free_play_lists_build_network, _test_roadmap_plays_act_4,
		_test_story_map_bad_mission,
		_test_story_chapters, _test_roadmap_plays_next, _test_roadmap_cloud_planned,
		_test_roadmap_is_a_winding_path, _test_roadmap_goal_lights_up, _test_roadmap_scrolls_to_the_next_step,
		_test_roadmap_reopens_where_you_were, _test_roadmap_shows_best_scores,
		_test_free_play_finish_leaves_story, _test_story_finish_leaves_free_play, _test_menu_starts_tasks_in_their_mode,
		_test_settings_resets_ask_first, _test_menu_images_are_linked, _test_image_tool_keeps_the_art,
		_test_room_kit_closes, _test_room_fixtures_on_their_snaps, _test_room_lighting,
		_test_desk_anchor_math, _test_room_on_the_real_desk, _test_every_scene_follows_the_anchor, _test_desk_lineup_in_settings,
		_test_every_task_has_its_own_picture, _test_double_click_is_one_click,
		_test_reset_needs_two_real_presses, _test_scroll_bar_can_be_dragged, _test_wheel_reaches_the_end,
		_test_card_lets_go_off_the_panel, _test_long_user_id_fits_the_header, _test_home_when_signed_in,
		_test_account_settings_apply_at_once, _test_free_play_comes_back_to_the_task,
		_test_settings_show_what_is_chosen, _test_bridge_belongs_to_story, _test_help_names_the_pointing_hand,
		_test_done_marks_are_drawn, _test_pictures_keep_their_edges, _test_menu_fills_the_laptop_window,
		_test_tiles_hold_what_is_in_them, _test_keyboard_replaces_a_selection,
		_test_screen_rests_when_nothing_happens, _test_free_play_keeps_its_tiles, _test_login_page_signs_in,
		_test_onscreen_keyboard_types, _test_login_page_says_what_the_sync_says, _test_vr_lineup_can_be_left,
		_test_vr_lineup_takes_the_dot, _test_lineup_in_the_wrong_order, _test_vr_menu_is_in_front,
		_test_vr_ray_shows_on_the_menu,
		_test_sign_in_shows_it_is_waiting, _test_the_accounts_save_shows_at_once,
		_test_a_run_out_login_is_said, _test_a_failed_save_is_said, _test_keyboard_has_every_symbol,
		_test_extras_in_settings, _test_stars_in_the_menu, _test_act_badges, _test_days_line, _test_a_new_player_sees_where_to_start, _test_signing_in_goes_on_to_the_modes, _test_continue,
		_test_endings_open_when_built, _test_bench_follows_the_save, _test_bench_data,
		_test_bench_stands_clear_of_the_menu, _test_bench_is_light,
		_test_play_locally_is_never_somebody_elses, _test_enter_signs_in,
		_test_play_locally_calls_off_a_sign_in, _test_a_late_answer_keeps_what_you_type,
		_test_one_of_every_setting, _test_signing_out_draws_the_form_once, _test_no_connection_says_what_to_do, _test_menus_say_mission, _test_nothing_assigned_shows_nothing, _test_the_assigned_line_starts_it,
		_test_assigned_pages_fit, _test_the_last_of_a_hundred_can_be_played, _test_news_does_not_take_a_press_away,
		_test_signing_out_takes_the_list_away,
		_test_an_old_vr_account_needs_ocs, _test_menus_show_the_ocs_user_id, _test_every_reason_fits,
		_test_the_panels_keys_type_any_password, _test_tab_goes_to_the_next_field, _test_the_password_does_not_stay]


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


## A screen at the origin facing +z, plus a pointer, in a fresh world.
func _screen_world() -> Array:
	var world := Node3D.new()
	root.add_child(world)
	var screen := MenuScreen3D.new()
	world.add_child(screen)
	var pointer := MenuPointer.new()
	world.add_child(pointer)
	await physics_frame
	await physics_frame
	return [world, screen, pointer]


func _test_screen_pixels() -> void:
	var parts := await _screen_world()
	var screen = parts[1]
	check("the screen's viewport is 1600 x 1000 px", screen.viewport.size == Vector2i(1600, 1000), screen.viewport.size)
	check("the middle of the screen is the middle pixel", screen.world_to_pixel(Vector3.ZERO) == Vector2(800, 500),
		screen.world_to_pixel(Vector3.ZERO))
	check("the top-left corner is pixel (0, 0)", screen.world_to_pixel(Vector3(-0.8, 0.5, 0)).is_equal_approx(Vector2.ZERO),
		screen.world_to_pixel(Vector3(-0.8, 0.5, 0)))
	check("a point off the screen is (-1, -1)", screen.world_to_pixel(Vector3(2, 0, 0)) == Vector2(-1, -1))
	parts[0].queue_free()


func _test_pointer_clicks_button() -> void:
	var parts := await _screen_world()
	var screen = parts[1]
	var pointer = parts[2]
	var button := MenuTheme.primary_button("Play")
	button.position = Vector2(700, 450)
	button.size = Vector2(200, 100)
	screen.ui_root.add_child(button)
	var clicks := [0]
	button.pressed.connect(func(): clicks[0] += 1)
	await process_frame
	# Pixel (800, 500) is the screen's middle, which is world (0, 0, 0).
	check("the pointer reaches the screen", pointer.click_world(Vector3(0, 0, 0)))
	await process_frame
	check("clicking on a button presses it", clicks[0] == 1, clicks[0])
	pointer.click_world(Vector3(0.6, 0.4, 0))
	await process_frame
	check("clicking elsewhere on the screen doesn't", clicks[0] == 1, clicks[0])
	parts[0].queue_free()


func _test_pointer_misses_off_screen() -> void:
	var parts := await _screen_world()
	check("pointing past the screen hits nothing", not parts[2].click_world(Vector3(3, 0, 0)))
	parts[0].queue_free()


func _test_theme_placeholder_image() -> void:
	var img := MenuTheme.image("not_a_real_image_name", Vector2(400, 300))
	check("a missing image shows a named placeholder", img.name == "Placeholder_not_a_real_image_name"
		and img.custom_minimum_size == Vector2(400, 300) and img.get_meta("image_name", "") == "not_a_real_image_name", img.name)
	var picture := img.get_child(0) as TextureRect if img.get_child_count() > 0 else null
	check("and it looks finished: the interim picture tile, with no debug text", picture != null and picture.texture != null
		and img.find_children("*", "Label", true, false).is_empty())
	img.free()
	var missing := []
	var manager := root.get_node_or_null("TrainingManager")
	for task in (manager.registry.missions_in("computer") if manager else []):
		if not ResourceLoader.exists(MenuTheme.IMAGE_DIR + task.image + ".png"):
			missing.append(task.image)
	check("every Free Play task has its interim image", missing.is_empty(), missing)


## How far apart two colors are in brightness, from 1 (the same) to 21 (black
## on white). Text needs 4.5 or more to read easily.
static func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


static func _luminance(c: Color) -> float:
	var parts := []
	for v in [c.r, c.g, c.b]:
		parts.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]


## The theme only works if every kind of text stands out from what it sits
## on: a soft gray or the accent on a raised glass card is the easy mistake.
func _test_theme_text_is_readable() -> void:
	var pairs := [
		["text on the screen", MenuTheme.TEXT, MenuTheme.PANEL],
		["text on a card", MenuTheme.TEXT, MenuTheme.CARD],
		["quiet text on the screen", MenuTheme.MUTED, MenuTheme.PANEL],
		["quiet text on a card", MenuTheme.MUTED, MenuTheme.CARD],
		["quiet text on a tag", MenuTheme.MUTED, MenuTheme.CARD_HOVER],
		["accent text on a card", MenuTheme.ACCENT, MenuTheme.CARD],
		["accent text on the screen", MenuTheme.ACCENT, MenuTheme.PANEL],
		["text on the main button", MenuTheme.ON_PRIMARY, MenuTheme.PRIMARY],
		["text on the main button when pointed at", MenuTheme.ON_PRIMARY, MenuTheme.PRIMARY_HOVER],
		["the Done word on a card", MenuTheme.DONE, MenuTheme.CARD],
		["text on a card that's pointed at", MenuTheme.TEXT, MenuTheme.CARD_HOVER],
		["quiet text on a locked step", MenuTheme.MUTED, MenuTheme.LOCKED],
		["accent text on a pointed-at card", MenuTheme.ACCENT, MenuTheme.CARD_HOVER],
		["text on a chosen option", MenuTheme.TEXT, MenuTheme.ACCENT_SOFT_ON_PANEL],
		["accent text on a tile's link pill", MenuTheme.ACCENT, MenuTheme.ACCENT_SOFT_ON_PANEL],
	]
	# The glass is lightest along its top, and a card, then a tag, make it
	# lighter still. What the shader draws there is what the text sits on.
	var glass := MenuTheme.GLASS_TINT + Color(1, 1, 1, 0) * MenuTheme.GLASS_SHEEN
	for where in [["the glass", glass], ["the solid panel", MenuTheme.PANEL]]:
		var card: Color = where[1].blend(MenuTheme.SURFACE)
		var made := {"tag": MenuTheme.tag("A"), "link": MenuTheme.link("A")}
		var fill := {}
		var ink := {}
		for kind in made:
			fill[kind] = card.blend((made[kind].get_theme_stylebox("panel") as StyleBoxFlat).bg_color)
			ink[kind] = made[kind].get_child(0).get_theme_color("font_color")
			made[kind].free()
		if where[0] == "the glass":
			# A bright wall behind the glass (Open World's, or the player's own
			# room) shows through it, mixed in linear light as the GPU does.
			var bright := Color(0.8, 0.8, 0.8)
			for on in [["the glass", where[1]], ["a card", card]]:
				var seen: Color = on[1].srgb_to_linear().lerp(bright, 1.0 - MenuTheme.GLASS_ALPHA).linear_to_srgb()
				pairs.append(["quiet text on %s in front of a bright wall" % on[0], MenuTheme.MUTED, seen])
		pairs.append_array([["quiet text on %s" % where[0], MenuTheme.MUTED, where[1]],
			["accent text on %s" % where[0], MenuTheme.ACCENT, where[1]],
			["quiet text on a card on %s" % where[0], MenuTheme.MUTED, card],
			["quiet text on a pointed-at card on %s" % where[0], MenuTheme.MUTED, where[1].blend(MenuTheme.SURFACE_HOVER)],
			["a tag's text on a card on %s" % where[0], ink.tag, fill.tag],
			["a link's text on a card on %s" % where[0], ink.link, fill.link]])
	for pair in pairs:
		var ratio := _contrast(pair[1], pair[2])
		check("%s is readable" % pair[0], ratio >= 4.5, "contrast %.2f" % ratio)


## Phase 6: the two switches the look depends on.
func _test_theme_switches() -> void:
	MenuTheme.solid = false
	check("the glass is see-through by default", MenuTheme.glass_color().a < 1.0, MenuTheme.glass_color())
	MenuTheme.solid = true
	check("the solid fallback makes it fully solid", MenuTheme.glass_color() == MenuTheme.PANEL and MenuTheme.glass_color().a == 1.0)
	MenuTheme.solid = false
	MenuTheme.reduce_motion = true
	check("Reduce motion makes every motion instant", MenuTheme.motion() == 0.0 and MenuTheme.motion(MenuTheme.MOTION_FAST) == 0.0)
	MenuTheme.reduce_motion = false
	check("otherwise motions are short", MenuTheme.motion() > 0.0 and MenuTheme.motion() <= 0.2)


## Phase 6, step 3: every menu screen floats on a frosted glass panel, drawn
## with its UI by one shader on one quad.
func _test_glass_panel() -> void:
	var menu := await _menu()
	var glass: MeshInstance3D = menu.screen.glass_mesh
	check("the menu screen is drawn on a glass panel", glass != null and (glass.mesh as QuadMesh).size == menu.screen.size)
	var m: ShaderMaterial = glass.material_override
	check("one shader draws the glass and the UI on it", m.shader == preload("res://scripts/ui/glass_panel.gdshader")
		and m.get_shader_parameter("ui") == menu.screen.viewport.get_texture())
	check("it's see-through, with the theme's tint", is_equal_approx((m.get_shader_parameter("tint") as Color).a, MenuTheme.GLASS_ALPHA))
	MenuTheme.set_solid(true, self)
	check("the solid fallback switches every open screen to the opaque shader, with no frost",
		m.shader == preload("res://scripts/ui/glass_panel_solid.gdshader") and (m.get_shader_parameter("tint") as Color).a == 1.0
		and m.get_shader_parameter("grain") == 0.0)
	MenuTheme.set_solid(false, self)
	check("and back", m.shader == preload("res://scripts/ui/glass_panel.gdshader"))
	check("the page frame is clear, so the glass shows through",
		menu.screen.ui_root.get_child(0).get_theme_stylebox("panel") is StyleBoxEmpty)
	check("the menu room takes its colors from the theme",
		(menu.get_node("Floor").mesh.material as StandardMaterial3D).albedo_color == MenuTheme.ROOM_FLOOR)
	menu.queue_free()
	await process_frame


## Phase 6: the look lives only in menu_theme.gd. A page script with a
## color or font size of its own would drift from the rest.
func _test_pages_use_the_theme() -> void:
	var found := []
	var font_size := RegEx.create_from_string("font_size\"?, *[0-9]")
	for path in ["res://scripts/menus/menu.gd", "res://scripts/menus/story_map.gd", "res://scripts/ui/story_path.gd",
			"res://scripts/open_world/open_world.gd", "res://scripts/open_world/world_menus.gd",
			"res://scripts/ui/info_panel.gd"]:
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			var line: String = lines[i]
			if line.strip_edges().begins_with("#"):
				continue
			if "Color(" in line or "Color.html" in line or font_size.search(line) != null:
				found.append("%s:%d" % [path.get_file(), i + 1])
	check("no menu page sets a color or font size of its own: they all come from menu_theme.gd", found.is_empty(), found)


## Phase 6, step 4: every kind of button has a style for every state.
func _test_components_have_every_state() -> void:
	var made := {
		"main button": MenuTheme.primary_button("A"),
		"normal button": MenuTheme.secondary_button("A"),
		"quiet button": MenuTheme.quiet_button("A"),
		"tile": MenuTheme.tile("T", "mode_story", "Title", "Text", MenuTheme.link("Open")),
		"nav item": MenuTheme.nav_item("N", "Home", false),
		"selected nav item": MenuTheme.nav_item("N", "Home", true),
		"card's click layer": MenuTheme.click_layer("C"),
	}
	var picks := MenuTheme.choice("Pick_", [["a", "A"], ["b", "B"]], "a", func(_v) -> void: pass)
	made["chosen option"] = picks.get_child(0)
	made["other option"] = picks.get_child(1)
	var missing := []
	for kind in made:
		for state in MenuTheme.BUTTON_STATES:
			if not made[kind].has_theme_stylebox_override(state):
				missing.append("%s: %s" % [kind, state])
	check("every kind of button has normal, hover, pressed, focus and disabled styles", missing.is_empty(), missing)
	check("the chosen option has the accent tint, not the main button's white (one main action per screen)",
		picks.get_child(0).get_theme_stylebox("normal").bg_color == MenuTheme.ACCENT_SOFT
		and picks.get_child(0).get_theme_stylebox("normal").border_color == MenuTheme.ACCENT)
	made["selected button"] = MenuTheme.selected_button("A")
	check("a tile passes clicks from its contents to itself",
		made.tile.find_children("*", "Control", true, false).all(func(c) -> bool: return c.mouse_filter == Control.MOUSE_FILTER_IGNORE))
	for kind in made:
		made[kind].free()
	picks.free()


func _test_hover_lifts() -> void:
	var tile := MenuTheme.tile("T", "mode_story", "Title", "Text", null)
	tile.custom_minimum_size = Vector2(300, 300)
	root.add_child(tile)
	await process_frame
	tile.mouse_entered.emit()
	await create_timer(MenuTheme.MOTION_FAST + 0.1).timeout
	check("a tile grows a little while it's pointed at", is_equal_approx(tile.scale.x, MenuTheme.HOVER_SCALE), tile.scale)
	check("it grows from its middle", tile.pivot_offset.is_equal_approx(tile.size / 2.0), tile.pivot_offset)
	tile.mouse_exited.emit()
	await create_timer(MenuTheme.MOTION_FAST + 0.1).timeout
	check("and goes back when the pointer leaves", tile.scale.is_equal_approx(Vector2.ONE), tile.scale)
	MenuTheme.reduce_motion = true
	tile.mouse_entered.emit()
	await process_frame
	check("with Reduce motion on, nothing moves", tile.scale.is_equal_approx(Vector2.ONE), tile.scale)
	MenuTheme.reduce_motion = false
	tile.queue_free()


## A tag in a column or a tall row used to be stretched to the container's size.
func _test_tag_keeps_its_size() -> void:
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(600, 300)
	var wide := MenuTheme.label("A much longer line than the tag", MenuTheme.SIZE_BODY)
	wide.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(wide)
	var tag := MenuTheme.tag("Done")
	column.add_child(tag)
	root.add_child(column)
	await process_frame
	await process_frame
	var want: float = tag.get_combined_minimum_size().x
	check("a tag in a column stays as wide as its text", is_equal_approx(tag.size.x, want) and tag.size.x < wide.size.x,
		"%s wide, text needs %s" % [tag.size.x, want])
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(600, 120)
	var tall := MenuTheme.tag("Playing locally")
	row.add_child(tall)
	root.add_child(row)
	await process_frame
	await process_frame
	check("a tag in a tall row stays as tall as its text", is_equal_approx(tall.size.y, tall.get_combined_minimum_size().y),
		"%s tall in a row %s tall" % [tall.size.y, row.size.y])
	column.queue_free()
	row.queue_free()


func _test_ray_transform() -> void:
	var t: Transform3D = MenuPointer._ray_transform(Vector3(0, 1, 0), Vector3(0, 0, -1), 2.0)
	check("the controller ray starts at the hand and points forward",
		t.origin.is_equal_approx(Vector3(0, 1, -1)) and (t.basis.y).is_equal_approx(Vector3(0, 0, -2)), t)


# ---------------------------------------------------------------- menu scene

## The menu scene, loaded fresh, on its Home page.
func _menu() -> Node3D:
	var menu: Node3D = MenuScene.instantiate()
	root.add_child(menu)
	await physics_frame
	await process_frame
	await process_frame
	return menu


## Clicks a named button on the menu's current page the way the pointer does.
func _click(menu: Node3D, button_name: String) -> bool:
	var button: Button = menu.find_button(button_name)
	if button == null:
		return false
	await process_frame
	# Two clicks this close together would be one double click.
	while menu.screen.has_method("takes_clicks") and not menu.screen.takes_clicks():
		await process_frame
	var hit: bool = menu.pointer.click_world(menu.screen.control_to_world(button))
	await process_frame
	await process_frame
	return hit


func _test_home_page() -> void:
	var menu := await _menu()
	check("the game opens on the Home page", menu.page == "home", menu.page)
	check("Home has Log in and Play locally", menu.find_button("LoginButton") != null
		and menu.find_button("PlayLocallyButton") != null)
	check("Home shows the hero image (or its placeholder)", menu.screen.ui_root.find_child("Image_home_hero", true, false) != null
		or menu.screen.ui_root.find_child("Placeholder_home_hero", true, false) != null)
	await _click(menu, "PlayLocallyButton")
	check("Play locally opens the mode picker", menu.page == "modes", menu.page)
	menu.queue_free()


func _test_login_placeholder() -> void:
	var menu := await _menu()
	await _click(menu, "LoginButton")
	check("Log in opens the sign-in page", menu.page == "login", menu.page)
	check("the sign-in page offers Play locally", menu.find_button("PlayLocallyButton") != null)
	await _click(menu, "BackButton")
	check("Back returns to Home", menu.page == "home", menu.page)
	menu.queue_free()


func _test_mode_picker() -> void:
	var menu := await _menu()
	menu.show_page("modes")
	await process_frame
	for card in ["FreePlayCard", "StoryCard", "OpenWorldCard"]:
		check("the mode picker has %s" % card, menu.find_button(card) != null)
	_opened.clear()
	await _click(menu, "OpenWorldCard")
	check("Open World opens its scene (Phase 5)", _opened == ["res://scenes/open_world/open_world.tscn"], _opened)
	var manager := root.get_node("TrainingManager")
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""
	await _click(menu, "StoryCard")
	await _click(menu, "BackButton")
	check("Back returns to the mode picker", menu.page == "modes", menu.page)
	menu.queue_free()


func _test_free_play_lists_tasks() -> void:
	var menu := await _menu()
	menu.show_page("modes")
	await process_frame
	await _click(menu, "FreePlayCard")
	check("Free Play opens on the Computer tab", menu.page == "free_play", menu.page)
	var manager := root.get_node("TrainingManager")
	var tasks: Array = manager.registry.missions_in("computer")
	check("the registry's Computer tasks start with the six Build a Computer ones",
		tasks.size() >= 6 and tasks[0].full_id == "build_computer.install_ram" and tasks[5].full_id == "build_computer.diagnose_failure",
		tasks.size())
	var missing := []
	for task in tasks:
		if menu.find_button("Task_" + task.full_id.replace(".", "_")) == null:
			missing.append(task.full_id)
	check("every Computer task has a card", missing.is_empty(), missing)
	check("each card shows its description", menu.screen.ui_root.find_child("TaskList", true, false) != null
		and tasks.all(func(t) -> bool: return t.description != ""))
	await process_frame
	var overlaps := []
	var rects := tasks.map(func(t) -> Rect2: return menu.find_button("Task_" + t.full_id.replace(".", "_")).get_parent().get_global_rect().grow(-0.5))
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			if rects[i].intersects(rects[j]):
				overlaps.append("%s / %s" % [tasks[i].id, tasks[j].id])
	check("task cards don't overlap", overlaps.is_empty(), overlaps)
	var first: Control = menu.find_button("Task_" + tasks[0].full_id.replace(".", "_")).get_parent()
	var second: Control = menu.find_button("Task_" + tasks[1].full_id.replace(".", "_")).get_parent()
	check("Free Play's tasks are tiles side by side (Phase 6)", is_equal_approx(first.position.y, second.position.y)
		and second.position.x > first.position.x)
	menu.queue_free()


## The two Phase 2 modes are in Free Play: Build your own PC and the four
## Set up a pre-built PC tasks, after the six that were there.
func _test_free_play_lists_the_new_modes() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var ids: Array = manager.registry.missions_in("computer").map(func(task) -> String: return task.full_id)
	check("Free Play's Computer list has Phase 2's tasks after the first six, then Phase 5's Act 2 tasks, then Build a Network's seven, then Phase 9's three challenges",
		ids.size() == 25 and ids.slice(22) == ["build_challenges.gaming_800", "build_challenges.editing_1500", "build_challenges.cheapest"] and ids.slice(6, 9) == ["build_computer.build_your_own", "build_computer.swap_ssd", "build_computer.cooler_paste"]
			and ids.slice(9, 13) == ["setup_pc.unbox", "setup_pc.connect_peripherals", "setup_pc.power_on", "setup_pc.go_online"]
			and ids.slice(13, 22) == BUILD_NETWORK + ACT_4_EXTRAS, ids)
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	var card: Button = menu.find_button("Task_build_computer_build_your_own")
	check("Build your own PC has a card", card != null)
	if card == null:
		menu.queue_free()
		return
	var words := []
	for label in card.get_parent().find_children("*", "Label", true, false):
		words.append(label.text)
	check("the card shows the plan's description, topic and difficulty",
		words.has("Build your own PC") and words.has("Pick parts from three tiers and build a PC that works.")
			and words.has("Compatibility") and words.has("Intermediate"), words)
	# It is far down the list: scroll to it, as a player would, then click.
	var list := menu.screen.ui_root.find_child("TaskList", true, false) as ScrollContainer
	list.ensure_control_visible(card)
	await process_frame
	await process_frame
	await _click(menu, "Task_build_computer_build_your_own")
	check("clicking it opens the Build your own PC scene", _opened == ["res://scenes/build_pc/build_your_own.tscn"], _opened)
	check("and it will come back to Free Play", manager.return_page == "free_play:computer" and manager.return_label == "Free Play",
		manager.return_page)
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""
	menu.queue_free()


func _test_free_play_cloud_tasks() -> void:
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	await _click(menu, "TabCloud")
	var cards := ["follow_a_packet", "addresses_dns", "routing"].map(func(id) -> Button: return menu.find_button("Task_cloud_internet_" + id)) \
		+ ["rebuild_route", "split_job"].map(func(id) -> Button: return menu.find_button("Task_cloud_parallel_" + id))
	check("the Cloud tab lists the five Cloud tasks", menu.screen.ui_root.find_child("TaskList", true, false) != null
		and cards.all(func(card) -> bool: return card != null), cards)
	await _click(menu, "TabComputer")
	check("the Computer tab lists tasks again", menu.screen.ui_root.find_child("TaskList", true, false) != null)
	menu.queue_free()


func _test_free_play_starts_task() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	await _click(menu, "Task_build_computer_assemble_system")
	check("clicking a task opens its mission scene", _opened == ["res://scenes/build_computer/assemble_system.tscn"], _opened)
	check("the mission will come back to Free Play", manager.return_scene == "res://scenes/menus/menu.tscn"
		and manager.return_page == "free_play:computer" and manager.return_label == "Free Play",
		[manager.return_scene, manager.return_page])
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""
	menu.queue_free()


func _test_done_task_shows_best() -> void:
	var saves := root.get_node("SaveService")
	saves.record_task_result("build_computer.execute_task", 88, 70, 2)
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	var row: Button = menu.find_button("Task_build_computer_execute_task")
	var other: Button = menu.find_button("Task_build_computer_add_capacity")
	check("a finished task is marked Done", row != null and row.get_parent().find_child("DoneTag", true, false) != null)
	check("an unfinished task isn't", other != null and other.get_parent().find_child("DoneTag", true, false) == null)
	menu.queue_free()


## Three finished tiles side by side (Done, the best score and Start) still
## fit across the page, so no column is pushed off its right edge.
func _test_finished_tiles_fit() -> void:
	var saves := root.get_node("SaveService")
	var manager := root.get_node("TrainingManager")
	var first: Array = manager.registry.missions_in("computer").slice(0, 3)
	for task in first:
		saves.record_task_result(task.full_id, 100, 30, 1)
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	await process_frame
	var scroll := menu.screen.ui_root.find_child("TaskList", true, false) as ScrollContainer
	var grid := scroll.get_child(0) as Control
	var right_edge := scroll.get_global_rect().end.x
	check("a row of three finished tiles fits on the screen",
		right_edge <= menu.screen.ui_root.size.x and grid.size.x <= scroll.size.x, "list ends at %s of %s" % [right_edge, menu.screen.ui_root.size.x])
	var card: Node = menu.screen.ui_root.find_child("TaskCard_" + first[0].full_id.replace(".", "_"), true, false)
	var best := card.find_child("BestScore", true, false) as Label if card else null
	check("a finished tile shows its best score on a line of its own", best != null and best.text == "Best score 100")
	for task in first:
		saves.profile.free_play.erase(task.full_id)
	menu.queue_free()


## Reduce motion and Reduce transparency (MENU_STYLE.md) are in Settings,
## saved, applied straight away and again when the game starts.
func _test_settings_reduce_motion_and_transparency() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting("reduce_motion", "off")
	saves.set_setting("reduce_transparency", "off")
	var menu := await _menu()
	menu.show_page("settings")
	await process_frame
	var names := ["Setting_reduce_motion_off", "Setting_reduce_motion_on", "Setting_reduce_transparency_off", "Setting_reduce_transparency_on"]
	check("Settings has Reduce motion and Reduce transparency, each Off or On", names.all(func(n) -> bool: return menu.find_button(n) != null))
	check("both start off", not MenuTheme.reduce_motion and not MenuTheme.solid)
	await _scroll_to(menu, "Setting_reduce_motion_on")
	await _click(menu, "Setting_reduce_motion_on")
	check("Reduce motion on is saved and turns motion off", saves.setting("reduce_motion", "") == "on" and MenuTheme.reduce_motion
		and MenuTheme.motion() == 0.0)
	await _scroll_to(menu, "Setting_reduce_transparency_on")
	await _click(menu, "Setting_reduce_transparency_on")
	check("Reduce transparency on is saved and makes the menu solid", saves.setting("reduce_transparency", "") == "on" and MenuTheme.solid
		and MenuTheme.glass_color().a == 1.0)
	var glass: ShaderMaterial = menu.screen.glass_mesh.material_override
	check("the open menu screen switches to the solid shader", glass.shader == preload("res://scripts/ui/glass_panel_solid.gdshader"))
	menu.queue_free()
	MenuTheme.reduce_motion = false
	MenuTheme.set_solid(false, self)
	var again := await _menu()
	check("a new start applies the saved choices", MenuTheme.reduce_motion and MenuTheme.solid)
	again.show_page("settings")
	await process_frame
	await _scroll_to(again, "Setting_reduce_motion_off")
	await _click(again, "Setting_reduce_motion_off")
	await _scroll_to(again, "Setting_reduce_transparency_off")
	await _click(again, "Setting_reduce_transparency_off")
	check("turned off again, the glass and motion are back", not MenuTheme.reduce_motion and not MenuTheme.solid
		and saves.setting("reduce_transparency", "") == "off")
	again.queue_free()


## A page fades in and rises into place as it opens (about 180 ms), and with
## Reduce motion on it's simply there.
func _test_page_opens_with_motion() -> void:
	MenuTheme.reduce_motion = false
	var menu := await _menu()
	menu.show_page("modes")
	var frame := menu.screen.ui_root.find_child("Page_modes", false, false) as Control
	check("an opening page starts faded and a little low", frame != null and frame.modulate.a < 0.5 and frame.offset_top > 0.0,
		[frame.modulate.a, frame.offset_top] if frame else null)
	var waited := 0.0
	while waited < MenuTheme.MOTION + 0.15:
		await process_frame
		waited += menu.get_process_delta_time()
	check("and settles in place, fully shown", is_equal_approx(frame.modulate.a, 1.0) and is_zero_approx(frame.offset_top)
		and is_zero_approx(frame.offset_bottom), [frame.modulate.a, frame.offset_top])
	MenuTheme.reduce_motion = true
	menu.show_page("story")
	var still := menu.screen.ui_root.find_child("Page_story", false, false) as Control
	check("with Reduce motion on a page just appears", still != null and still.modulate.a == 1.0 and still.offset_top == 0.0)
	MenuTheme.reduce_motion = false
	menu.queue_free()


## "Playing locally" is on the right of the header, as the style guide has
## it, on every page with the rail, and not on Log in.
func _test_playing_chip_in_header() -> void:
	var menu := await _menu()
	var wrong := []
	for spec in [["modes", ""], ["free_play", "computer"], ["story", ""], ["roadmap", "irl"], ["settings", ""]]:
		menu.show_page(spec[0], spec[1])
		await process_frame
		var chip := menu.screen.ui_root.find_child("PlayingChip", true, false) as Control
		for label in menu.screen.ui_root.find_children("*", "Label", true, false):
			if label.text == "Playing locally" and label.get_parent() != chip:
				wrong.append("%s: a second chip" % spec[0])
		if chip == null:
			wrong.append("%s: no chip" % spec[0])
		elif chip.get_global_rect().end.x < menu.screen.ui_root.size.x * 0.85:
			wrong.append("%s: not on the right" % spec[0])
		elif menu.screen.ui_root.find_child("Rail", true, false).is_ancestor_of(chip):
			wrong.append("%s: in the rail" % spec[0])
	check("every page with the rail shows Playing locally on the right of its header", wrong.is_empty(), wrong)
	menu.show_page("login")
	await process_frame
	check("Log in doesn't (you haven't chosen yet)", menu.screen.ui_root.find_child("PlayingChip", true, false) == null)
	menu.queue_free()


# ---- Phase 5, step 10: Settings ----

func _test_settings_page() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting("comfort", "standing")
	saves.set_setting("pointer_hand", "right")
	var menu := await _menu()
	# As in the headset: on a laptop the headset-only settings are greyed out
	# (_test_settings_on_a_laptop).
	menu.in_vr = true
	menu.show_page("modes")
	await process_frame
	await _click(menu, "Nav_settings")
	check("the mode picker opens Settings", menu.page == "settings", menu.page)
	var names := ["Setting_comfort_standing", "Setting_comfort_seated", "Setting_pointer_hand_right", "Setting_pointer_hand_left"]
	check("it has Comfort (standing or seated) and the menu pointer's hand", names.all(func(n) -> bool: return menu.find_button(n) != null))
	var labels: Array = menu.screen.ui_root.find_children("*", "Label", true, false).map(func(l) -> String: return l.text)
	check("and no dead switch for hand tracking, which isn't built", not labels.any(func(t) -> bool: return "Hands" in t), labels)
	await _click(menu, "Setting_comfort_seated")
	check("choosing Seated saves it", saves.setting("comfort") == "seated", saves.setting("comfort"))
	saves.load_profile()
	check("in the save file", saves.setting("comfort") == "seated")
	check("and the page shows it chosen", menu.page == "settings" and menu.find_button("Setting_comfort_seated").get_theme_stylebox("normal").bg_color
		!= menu.find_button("Setting_comfort_standing").get_theme_stylebox("normal").bg_color)
	await _click(menu, "BackButton")
	check("Back returns to the mode picker", menu.page == "modes", menu.page)
	saves.set_setting("comfort", "standing")
	menu.queue_free()
	await process_frame


## On a laptop the headset-only settings (Comfort, Menu pointer) are greyed
## out with a "Headset only" chip instead of looking dead (#44); the ones that
## work on a laptop stay live.
## Desk height (To_Aaditya_24): in the headset the worktop never moves from
## Room.TABLE_TOP, where the parts are; the floor, walls, desk legs and player
## move to TABLE_TOP - h, so the desk is h above the real floor.
func _test_settings_desk_height() -> void:
	var saves := root.get_node("SaveService")
	var manager := root.get_node("TrainingManager")
	saves.set_setting("comfort", "standing")
	for cm in ["80", "90", "100", "110"]:
		saves.set_setting("desk_height", cm)
		var mission: Node3D = load("res://scenes/workbench.tscn").instantiate()
		root.add_child(mission)
		await process_frame
		var room: Node3D = mission.get_node("Room")
		room.in_vr = true
		room.apply_comfort()
		var h := float(cm) / 100.0
		var floor_y: float = room.TABLE_TOP - h
		var desk: Node3D = room.get_node("Desk")
		var worktop: float = desk.top().global_position.y + desk.MODEL_TOP + desk.MAT + desk.GAP
		check("desk %s cm: the worktop stays at the table top" % cm, is_equal_approx(worktop, room.TABLE_TOP), worktop)
		check("desk %s cm: the floor, the desk's legs and the player go to %.2f" % [cm, floor_y],
			is_equal_approx(room.get_node("Floor").position.y, floor_y) and is_equal_approx(desk.position.y, floor_y)
			and is_equal_approx(room.xr_origin.position.y, floor_y), [room.get_node("Floor").position.y, desk.position.y, room.xr_origin.position.y])
		check("desk %s cm: the walls, ceiling and furniture move with the floor" % cm, is_equal_approx(room.get_node("BackWall").position.y, floor_y)
			and is_equal_approx(room.get_node("Ceiling").position.y, floor_y) and is_equal_approx(room.get_node("PartsShelf").position.y, floor_y))
		check("desk %s cm: the table the parts rest on doesn't move" % cm, is_equal_approx(room.get_node("Table").position.y, 0.875))
		mission.queue_free()
		await process_frame
	# Seated still brings the desk 20 cm lower on top of the desk height.
	saves.set_setting("desk_height", "100")
	saves.set_setting("comfort", "seated")
	var seated: Node3D = load("res://scenes/workbench.tscn").instantiate()
	root.add_child(seated)
	await process_frame
	var seated_room: Node3D = seated.get_node("Room")
	seated_room.in_vr = true
	seated_room.apply_comfort()
	check("seated at 100 cm, the player's origin is 20 cm above the moved floor", is_equal_approx(seated_room.xr_origin.position.y, -0.1 + 0.2), seated_room.xr_origin.position.y)
	seated.queue_free()
	await process_frame
	# On a laptop the setting does nothing: the room is where it always was.
	saves.set_setting("comfort", "standing")
	var laptop: Node3D = load("res://scenes/workbench.tscn").instantiate()
	root.add_child(laptop)
	await process_frame
	var laptop_room: Node3D = laptop.get_node("Room")
	check("on a laptop the floor and origin stay at 0", is_equal_approx(laptop_room.get_node("Floor").position.y, 0.0)
		and is_equal_approx(laptop_room.xr_origin.position.y, 0.0))
	check("and the desk's top still meets the table", is_equal_approx(laptop_room.get_node("Desk").top().global_position.y + 0.743, laptop_room.TABLE_TOP))
	laptop.queue_free()
	manager.leave()
	await process_frame
	# It's chosen and saved from Settings, in the headset.
	var menu := await _menu()
	menu.in_vr = true
	menu.show_page("settings")
	await process_frame
	check("Settings has Desk height at 80, 90, 100 and 110 cm",
		["80", "90", "100", "110"].all(func(cm) -> bool: return menu.find_button("Setting_desk_height_" + cm) != null))
	await _click(menu, "Setting_desk_height_110")
	check("choosing 110 cm saves it", saves.setting("desk_height", "") == "110", saves.setting("desk_height", ""))
	saves.set_setting("desk_height", "90")
	menu.queue_free()
	await process_frame


func _test_settings_on_a_laptop() -> void:
	var menu := await _menu()
	check("the tests run as a laptop", not menu.in_vr)
	menu.show_page("settings")
	await process_frame
	var asleep := ["Setting_comfort_standing", "Setting_comfort_seated", "Setting_pointer_hand_right", "Setting_pointer_hand_left",
		"Setting_background_real", "Setting_background_virtual", "Setting_desk_height_80", "Setting_desk_height_110", "Setting_vibration_on"]
	check("on a laptop, Comfort, Desk height, Menu pointer and Background can't be pressed", asleep.all(func(n) -> bool: return menu.find_button(n).disabled))
	var chips: Array = menu.screen.ui_root.find_children("HeadsetOnly", "", true, false)
	check("and each says Headset only (with Line up my desk, six)", chips.size() == 6
		and menu.screen.ui_root.find_child("SettingRow_comfort", true, false).find_child("HeadsetOnly", true, false) != null)
	var live := ["Setting_reduce_motion_off", "Setting_reduce_motion_on", "Setting_reduce_transparency_off", "Setting_reduce_transparency_on"]
	check("the settings that work on a laptop stay live", live.all(func(n) -> bool: return not menu.find_button(n).disabled))
	menu.in_vr = true
	menu.show_page("settings")
	await process_frame
	check("in the headset all of them are live, with no chip", asleep.all(func(n) -> bool: return not menu.find_button(n).disabled)
		and menu.screen.ui_root.find_child("HeadsetOnly", true, false) == null)
	menu.queue_free()


## Background (passthrough): the real room by default in the headset. On a
## laptop the menu room always stays. The scene side (clear background, fixed
## light, floor and ring hidden) works without a headset, and goes back.
func _test_background_menu() -> void:
	root.transparent_bg = false
	var saves := root.get_node("SaveService")
	saves.set_setting("background", "real")
	var menu := await _menu()
	var world: WorldEnvironment = menu.get_node("WorldEnvironment")
	check("Background defaults to the real room", Passthrough.wanted(self))
	check("the menu's virtual room is its floor and ring", menu.virtual_room() == [menu.get_node("Floor"), menu.get_node("StandRing")])
	check("a laptop keeps the virtual menu room", world.environment.background_mode == Environment.BG_COLOR
		and world.environment.background_color.a == 1.0 and menu.get_node("Floor").visible and not root.transparent_bg)
	# As in a headset that can't blend: Real room is chosen but nothing changes.
	menu.in_vr = true
	menu.choose_setting("background", "real")
	await process_frame
	check("a headset that can't blend keeps the virtual room", menu.get_node("Floor").visible and not root.transparent_bg)
	menu.in_vr = false
	Passthrough.dress(true, root, world, menu.virtual_room())
	check("the real room: a clear background", root.transparent_bg and world.environment.background_color.a == 0.0)
	check("with the floor and ring hidden", not menu.get_node("Floor").visible and not menu.get_node("StandRing").visible)
	Passthrough.dress(false, root, world, menu.virtual_room())
	check("the virtual room comes back as it was", not root.transparent_bg and world.environment.background_color.a == 1.0
		and menu.get_node("Floor").visible and menu.get_node("StandRing").visible)
	saves.set_setting("background", "virtual")
	check("choosing Virtual room is saved", not Passthrough.wanted(self))
	saves.set_setting("background", "real")
	menu.queue_free()


## In a mission's room the real room hides the walls and floor, and keeps the
## desk and table; its sky light becomes a fixed light so nothing goes dark.
func _test_background_room() -> void:
	root.transparent_bg = false
	var room: Node3D = load("res://scenes/room.tscn").instantiate()
	root.add_child(room)
	await process_frame
	var world: WorldEnvironment = room.get_node("WorldEnvironment")
	var walls: Array = room.virtual_room()
	check("the room's virtual room is its walls, floor, ceiling and furniture", walls.size() == room.VIRTUAL_ROOM.size()
		and ["BackWall", "LeftWall", "RightWall", "FrontWall", "Floor", "Ceiling", "RackCorner", "PartsShelf", "ToolBoard"].all(
			func(n: String) -> bool: return room.get_node(n) in walls)
		and not room.get_node("Desk") in walls)
	check("on a laptop the room keeps its walls", walls.all(func(n) -> bool: return n.visible) and not root.transparent_bg)
	room.in_vr = true
	room.apply_background()
	check("a headset that can't blend keeps the walls too", walls.all(func(n) -> bool: return n.visible) and not root.transparent_bg)
	var sky_light: int = world.environment.ambient_light_source
	Passthrough.dress(true, root, world, walls)
	check("the real room hides the walls and floor", walls.all(func(n) -> bool: return not n.visible))
	check("and keeps the desk and table", room.get_node("Desk").visible and room.get_node("Table").visible)
	check("the sky still lights the room's things, not drawn", world.environment.ambient_light_source == sky_light
		and world.environment.background_color.a == 0.0)
	Passthrough.dress(false, root, world, walls)
	check("and the virtual room comes back", walls.all(func(n) -> bool: return n.visible) and not root.transparent_bg)
	room.queue_free()


## Every press says it was saved (#44), once.
func _test_settings_say_saved() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting("reduce_motion", "off")
	var menu := await _menu()
	menu.show_page("settings")
	await process_frame
	check("no Saved note before anything is pressed", menu.screen.ui_root.find_child("SavedNote", true, false) == null)
	await _scroll_to(menu, "Setting_reduce_motion_on")
	await _click(menu, "Setting_reduce_motion_on")
	var note: Node = menu.screen.ui_root.find_child("SavedNote", true, false)
	var words: Array = note.find_children("*", "Label", true, false).map(func(l) -> String: return l.text) if note else []
	check("a press shows what was saved", words == ["Saved: Reduce motion: On"], words)
	menu.show_page("settings")
	await process_frame
	check("and only once: coming back to the page doesn't repeat it", menu.screen.ui_root.find_child("SavedNote", true, false) == null)
	await _scroll_to(menu, "Setting_reduce_motion_off")
	await _click(menu, "Setting_reduce_motion_off")
	menu.queue_free()


## Comfort applies straight away in the menu room too, not only in the next
## mission (#44).
func _test_settings_comfort_in_the_menu() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting("comfort", "standing")
	var menu := await _menu()
	var origin: Node3D = menu.get_node("XROrigin3D")
	check("standing: the menu room's origin is at the floor", origin.position.y == 0.0)
	menu.in_vr = true
	menu.show_page("settings")
	await process_frame
	await _click(menu, "Setting_comfort_seated")
	check("seated: it rises 20 cm at once, as in a mission", is_equal_approx(origin.position.y, 0.2), origin.position.y)
	await _click(menu, "Setting_comfort_standing")
	check("standing again: back down", origin.position.y == 0.0)
	menu.queue_free()


func _test_settings_comfort_lowers_the_desk() -> void:
	var saves := root.get_node("SaveService")
	var manager := root.get_node("TrainingManager")
	saves.set_setting("comfort", "seated")
	var mission: Node3D = load("res://scenes/workbench.tscn").instantiate()
	root.add_child(mission)
	await process_frame
	var room: Node3D = mission.get_node("Room")
	check("seated, the headset player's origin goes up 20 cm, so the desk is 20 cm lower to them",
		is_equal_approx(room.xr_origin.position.y, 0.2), room.xr_origin.position)
	check("the laptop camera stays where it was", is_equal_approx(room.camera.position.y, 1.6), room.camera.position)
	mission.queue_free()
	await process_frame
	saves.set_setting("comfort", "standing")
	mission = load("res://scenes/workbench.tscn").instantiate()
	root.add_child(mission)
	await process_frame
	check("standing, it's back at the floor", is_equal_approx(mission.get_node("Room").xr_origin.position.y, 0.0))
	mission.queue_free()
	manager.leave()
	await process_frame


func _test_settings_pointer_hand() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting("pointer_hand", "right")
	var menu := await _menu()
	check("the menu points with the right controller by default", menu.pointer.hand == menu.get_node("XROrigin3D/RightHand"))
	menu.choose_setting("pointer_hand", "left")
	check("choosing Left hand points with the left one", menu.pointer.hand == menu.get_node("XROrigin3D/LeftHand")
		and saves.setting("pointer_hand") == "left")
	check("aiming forward, as the right one does", menu.pointer.hand.pose == &"aim")
	menu.queue_free()
	await process_frame
	var again := await _menu()
	check("the next time the menu opens, it still uses the left", again.pointer.hand == again.get_node("XROrigin3D/LeftHand"))
	again.queue_free()
	saves.set_setting("pointer_hand", "right")
	await process_frame


# ---- Phase 5, step 1: leave a mission early ----

func _test_back_to_menu_leaves_early() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	manager.return_scene = "res://scenes/menus/menu.tscn"
	manager.return_page = "roadmap:irl"
	manager.return_label = "Story Mode"
	var mission: Node3D = load("res://scenes/build_computer/assemble_system.tscn").instantiate()
	root.add_child(mission)
	await process_frame
	var button = mission.get_node("Room/BackButton")
	check("every mission has a Back to menu button", button != null and button.get_node("Label").text == "Back to menu")
	var left := []
	manager.mission_left.connect(func(id: String) -> void: left.append(id))
	var finished := []
	var on_done := func(id: String, _score: int, _time: int) -> void: finished.append(id)
	manager.module_completed.connect(on_done)
	manager.note_grab()
	button.press()
	check("pressing it opens the menu scene the mission came from", _opened == ["res://scenes/menus/menu.tscn"], _opened)
	check("the mission ends with no result", manager.state == manager.State.IDLE and left == ["build_computer.assemble_system"] and finished.is_empty(),
		"%s %s %s" % [manager.state, left, finished])
	check("nothing is saved for it", not saves.is_task_done("build_computer.assemble_system"))
	check("the menu will reopen the page it came from", manager.return_page == "roadmap:irl", manager.return_page)
	check("its slots take nothing more once it's left", mission.zones.all(func(z) -> bool: return z.locked))
	button.press()
	check("a second press does nothing more", _opened.size() == 1, _opened)
	manager.module_completed.disconnect(on_done)
	mission.queue_free()
	await process_frame
	var menu: Node3D = MenuScene.instantiate()
	root.add_child(menu)
	await process_frame
	check("back on the menu, the roadmap it was started from is open", menu.page == "roadmap", menu.page)
	menu.queue_free()
	await process_frame


func _test_back_to_menu_without_the_menu() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	manager.return_scene = ""
	manager.return_page = ""
	var mission: Node3D = load("res://scenes/workbench.tscn").instantiate()
	root.add_child(mission)
	await process_frame
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	mission.get_node("Room/BackButton")._unhandled_input(esc)
	check("Esc on the laptop does the same, and a mission opened on its own goes to the menu's Home",
		_opened == ["res://scenes/menus/menu.tscn"] and manager.state == manager.State.IDLE, "%s %s" % [_opened, manager.state])
	mission.queue_free()
	await process_frame


## The button is beside the info panel, off the desk, in sight of the laptop
## camera, and nothing in any mission's scene sits in front of it.
func _test_back_button_in_every_mission() -> void:
	# Headless runs use a 100x100 window; look through the game's real one.
	var old_size := root.size
	root.size = Vector2i(ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	var manager := root.get_node("TrainingManager")
	var bad := []
	for id in manager.registry.missions:
		var mission: Node3D = load(manager.registry.mission(id).scene).instantiate()
		root.add_child(mission)
		await process_frame
		await physics_frame
		var button: Node3D = mission.get_node("Room/BackButton")
		var camera: Camera3D = mission.get_node("Room/Camera3D")
		var at := camera.unproject_position(button.global_position)
		var view := Rect2(Vector2.ZERO, mission.get_viewport().get_visible_rect().size)
		if camera.is_position_behind(button.global_position) or not view.has_point(at):
			bad.append("%s: off screen" % id)
		elif not button.is_under(at):
			bad.append("%s: something is in front of it" % id)
		else:
			var blocking := _meshes_between(mission, camera.global_position, button)
			if not blocking.is_empty():
				bad.append("%s: hidden by %s" % [id, ", ".join(blocking)])
		mission.queue_free()
		await process_frame
	manager.leave()
	root.size = old_size
	check("every mission's Back to menu button can be seen and clicked from the laptop camera", bad.is_empty(), bad)


## Meshes of a mission (not the room's) on the line from the eye to any of the
## button's corners: the laptop camera couldn't see the whole button.
func _meshes_between(mission: Node3D, eye: Vector3, button: Node3D) -> Array:
	var out := []
	var half: Vector2 = button.SIZE / 2.0
	var corners := []
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		corners.append(button.global_transform * Vector3(c.x * half.x, c.y * half.y, 0.006))
	for node in mission.find_children("*", "MeshInstance3D", true, false):
		if mission.get_node("Room").is_ancestor_of(node) or not node.is_visible_in_tree() or node.mesh == null:
			continue
		var box: AABB = node.global_transform * node.mesh.get_aabb()
		for corner in corners:
			if box.intersects_segment(eye, corner):
				out.append(str(mission.get_path_to(node)))
				break
	return out


func _test_mission_returns_to_menu() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	manager.return_scene = "res://scenes/menus/menu.tscn"
	manager.return_page = "free_play:computer"
	manager.return_label = "Free Play"
	var old_delay: float = manager.advance_delay_s
	manager.advance_delay_s = 0.05
	var mission: Node3D = load("res://scenes/build_computer/identify_components.tscn").instantiate()
	root.add_child(mission)
	await process_frame
	manager.note_grab()
	manager.complete()
	await create_timer(0.3).timeout
	check("a mission started from the menu goes back to it when done", _opened == ["res://scenes/menus/menu.tscn"], _opened)
	var panel_text: String = str(mission.panel.lines)
	check("its success panel says where it's going", panel_text.contains("Back to Free Play"), panel_text)
	manager.advance_delay_s = old_delay
	mission.queue_free()
	await process_frame


func _test_menu_reopens_return_page() -> void:
	var manager := root.get_node("TrainingManager")
	manager.return_scene = "res://scenes/menus/menu.tscn"
	manager.return_page = "free_play:computer"
	manager.return_label = "Free Play"
	var menu := await _menu()
	check("back from a mission, the menu reopens Free Play", menu.page == "free_play", menu.page)
	check("the return is used once", manager.return_page == "" and manager.return_scene == "")
	menu.queue_free()


func _test_story_map_states() -> void:
	var manager := root.get_node("TrainingManager")
	var map = StoryMap.load_from(manager.registry)
	check("data/story.json loads cleanly", map.errors.is_empty(), map.errors)
	check("Story has the IRL and Cloud chapters", not map.chapter("irl").is_empty() and not map.chapter("cloud").is_empty())
	var done := {}
	var is_done := func(id: String) -> bool: return done.has(id)
	var s: Dictionary = map.states("irl", is_done)
	check("with nothing done, the first playable task is next", s["setup_pc.unbox"] == StoryMap.NEXT, s)
	check("later playable tasks are locked", s["setup_pc.connect_peripherals"] == StoryMap.LOCKED
		and s["build_computer.install_ram"] == StoryMap.LOCKED)
	var cloud: Dictionary = map.states("cloud", is_done)
	check("tasks without a mission are planned", cloud["cloud.data.binary"] == StoryMap.PLANNED, cloud)
	check("Cloud's first task (Phase 7) is playable and next", cloud["cloud_internet.follow_a_packet"] == StoryMap.NEXT, cloud)
	done["setup_pc.unbox"] = true
	s = map.states("irl", is_done)
	check("finishing it makes the next one playable", s["setup_pc.unbox"] == StoryMap.DONE
		and s["setup_pc.connect_peripherals"] == StoryMap.NEXT, s)
	check("progress counts playable tasks only", map.progress("irl", is_done) == [1, 22], map.progress("irl", is_done))
	check("the IRL chapter isn't complete yet", not map.chapter_complete("irl", is_done))


## Act 1, "Set up a pre-built PC", is four missions that open one at a time.
func _test_story_act_1_unlocks_in_order() -> void:
	var manager := root.get_node("TrainingManager")
	var map = StoryMap.load_from(manager.registry)
	var act: Dictionary = map.chapter("irl").acts[0]
	var ids: Array = act.tasks.map(func(task) -> String: return task.mission)
	check("Act 1 is the four Set up a pre-built PC missions",
		ids == ["setup_pc.unbox", "setup_pc.connect_peripherals", "setup_pc.power_on", "setup_pc.go_online"], ids)
	check("each roadmap step takes its title from the mission",
		act.tasks.map(func(task) -> String: return task.title) == ids.map(func(id) -> String: return manager.registry.mission(id).title))
	var done := {}
	var is_done := func(id: String) -> bool: return done.has(id)
	var wrong := []
	for at in ids.size():
		var s: Dictionary = map.states("irl", is_done)
		for i in ids.size():
			var want: String = StoryMap.DONE if i < at else (StoryMap.NEXT if i == at else StoryMap.LOCKED)
			if s[ids[i]] != want:
				wrong.append("%s done: %s is %s" % [at, ids[i], s[ids[i]]])
		done[ids[at]] = true
	check("its tasks unlock in order: done ones Done, one Next, the rest Locked", wrong.is_empty(), wrong)
	var after: Dictionary = map.states("irl", is_done)
	check("finishing Act 1 opens the first task of Act 2",
		ids.all(func(id) -> bool: return after[id] == StoryMap.DONE) and after["build_computer.install_ram"] == StoryMap.NEXT, after)
	check("and counts as four of the chapter's twenty-two playable tasks", map.progress("irl", is_done) == [4, 22], map.progress("irl", is_done))


## Phase 5, step 6: Act 2 ("Inside the PC") is four playable missions now:
## the two from Module 1, then Swap in an SSD and Reseat the cooler.
func _test_story_act_2_plays_the_new_tasks() -> void:
	var manager := root.get_node("TrainingManager")
	var saves := root.get_node("SaveService")
	var map = StoryMap.load_from(manager.registry)
	var act: Dictionary = map.chapter("irl").acts[1]
	var ids: Array = act.tasks.map(func(task) -> String: return task.mission)
	check("Act 2 has no planned tasks left: four missions",
		ids == ["build_computer.install_ram", "build_computer.identify_components", "build_computer.swap_ssd", "build_computer.cooler_paste"], ids)
	check("the cooler keeps the roadmap's longer title", act.tasks[3].title == "Reseat the cooler with thermal paste", act.tasks[3].title)
	var done := {"setup_pc.unbox": true, "setup_pc.connect_peripherals": true, "setup_pc.power_on": true,
		"setup_pc.go_online": true, "build_computer.install_ram": true, "build_computer.identify_components": true}
	var is_done := func(id: String) -> bool: return done.has(id)
	var s: Dictionary = map.states("irl", is_done)
	check("after Module 1's two, Swap in an SSD is next and the cooler is locked",
		s["build_computer.swap_ssd"] == StoryMap.NEXT and s["build_computer.cooler_paste"] == StoryMap.LOCKED, s)
	done["build_computer.swap_ssd"] = true
	s = map.states("irl", is_done)
	check("then the cooler", s["build_computer.cooler_paste"] == StoryMap.NEXT, s)
	saves.load_profile()
	_clear_progress(saves)
	for id in done:
		saves.record_task_result(id, 100, 30, 1, "story", "irl")
	_opened.clear()
	var menu := await _menu()
	menu.show_page("roadmap", "irl")
	await process_frame
	await _click(menu, "Play_build_computer_cooler_paste")
	check("the roadmap plays Reseat the cooler", _opened == ["res://scenes/build_computer/cooler_paste.tscn"], _opened)
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""
	_clear_progress(saves)
	menu.queue_free()


func _test_free_play_lists_act_2() -> void:
	_opened.clear()
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	check("Free Play has a card for Swap in an SSD and for Reseat the cooler",
		menu.find_button("Task_build_computer_swap_ssd") != null and menu.find_button("Task_build_computer_cooler_paste") != null)
	await _scroll_to(menu, "Task_build_computer_swap_ssd")
	await _click(menu, "Task_build_computer_swap_ssd")
	check("its card starts the mission", _opened == ["res://scenes/build_computer/swap_ssd.tscn"], _opened)
	var manager := root.get_node("TrainingManager")
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""
	menu.queue_free()


## Act 3 opens with Build your own PC, under the roadmap's own title for it.
func _test_story_act_3_starts_with_build_your_own() -> void:
	var manager := root.get_node("TrainingManager")
	var map = StoryMap.load_from(manager.registry)
	var first: Dictionary = map.chapter("irl").acts[2].tasks[0]
	check("Act 3's first task is the Build your own PC mission", first.mission == "build_computer.build_your_own", first)
	check("the roadmap keeps its own name for it", first.title == "Pick parts that work together", first.title)
	var done := {}
	var is_done := func(id: String) -> bool: return done.has(id)
	check("it is locked until the acts before it are done", map.states("irl", is_done)["build_computer.build_your_own"] == StoryMap.LOCKED)
	for id in ["setup_pc.unbox", "setup_pc.connect_peripherals", "setup_pc.power_on", "setup_pc.go_online",
			"build_computer.install_ram", "build_computer.identify_components", "build_computer.swap_ssd",
			"build_computer.cooler_paste"]:
		done[id] = true
	var s: Dictionary = map.states("irl", is_done)
	check("then it is the next task, ahead of Assemble the system",
		s["build_computer.build_your_own"] == StoryMap.NEXT and s["build_computer.assemble_system"] == StoryMap.LOCKED, s)


func _test_story_map_bad_mission() -> void:
	var manager := root.get_node("TrainingManager")
	var map = StoryMap.new()
	map.read({"chapters": [{"id": "irl", "acts": [{"title": "A", "tasks": [{"mission": "build_computer.nope"}]}]}]}, manager.registry)
	check("a task naming a mission that doesn't exist is reported", map.errors.size() == 1
		and map.errors[0].contains("build_computer.nope"), map.errors)


func _test_story_chapters() -> void:
	var menu := await _menu()
	menu.show_page("modes")
	await process_frame
	await _click(menu, "StoryCard")
	check("Story Mode opens the chapter picker", menu.page == "story", menu.page)
	check("it offers IRL, Cloud and Bridge", menu.find_button("Chapter_irl") != null
		and menu.find_button("Chapter_cloud") != null and menu.find_button("Chapter_bridge") != null)
	check("Bridge is locked until both chapters are done", menu.find_button("Chapter_bridge").disabled)
	await _click(menu, "Chapter_irl")
	check("IRL opens its roadmap", menu.page == "roadmap", menu.page)
	menu.queue_free()


func _test_roadmap_plays_next() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var saves := root.get_node("SaveService")
	saves.load_profile()
	_clear_progress(saves)
	saves.record_task_result("setup_pc.unbox", 100, 30, 1, "story", "irl")
	var menu := await _menu()
	menu.show_page("roadmap", "irl")
	await process_frame
	var node := func(id: String) -> Node: return menu.screen.ui_root.find_child("Node_" + id.replace(".", "_"), true, false)
	check("the done task shows as done", node.call("setup_pc.unbox").get_meta("state") == StoryMap.DONE)
	check("the next task shows as next", node.call("setup_pc.connect_peripherals").get_meta("state") == StoryMap.NEXT)
	check("the tasks after it show as locked", node.call("setup_pc.power_on").get_meta("state") == StoryMap.LOCKED
		and node.call("setup_pc.go_online").get_meta("state") == StoryMap.LOCKED)
	check("a locked task can't be played", menu.find_button("Play_setup_pc_power_on") == null
		and menu.find_button("Play_build_computer_install_ram") == null)
	check("Act 2's new tasks are locked this early", menu.find_button("Play_build_computer_swap_ssd") == null
		and node.call("build_computer.swap_ssd").get_meta("state") == StoryMap.LOCKED)
	await _click(menu, "Play_setup_pc_connect_peripherals")
	check("playing the next task opens its mission", _opened == ["res://scenes/setup_pc/connect_peripherals.tscn"], _opened)
	check("it will come back to this roadmap", manager.return_page == "roadmap:irl" and manager.return_label == "Story Mode",
		manager.return_page)
	check("the roadmap position is saved", saves.story_current("irl") == "setup_pc.connect_peripherals")
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""
	menu.queue_free()


func _test_roadmap_cloud_planned() -> void:
	var menu := await _menu()
	menu.show_page("roadmap", "cloud")
	await process_frame
	var node: Node = menu.screen.ui_root.find_child("Node_cloud_internet_follow_a_packet", true, false)
	check("Cloud's first task is next on its roadmap", node != null and node.get_meta("state") == StoryMap.NEXT)
	var planned: Node = menu.screen.ui_root.find_child("Node_cloud_data_binary", true, false)
	check("tasks after Act 2 are still planned", planned != null and planned.get_meta("state") == StoryMap.PLANNED)
	check("a planned task can't be played", menu.find_button("Play_cloud_data_binary") == null)
	menu.queue_free()



## The roadmap is one winding path: the steps swing left and right of the
## middle and stay inside the page, each act has its banner and ends with a
## star, and the page opens with the next step in view.
func _test_roadmap_is_a_winding_path() -> void:
	var saves := root.get_node("SaveService")
	saves.load_profile()
	_clear_progress(saves)
	saves.record_task_result("setup_pc.unbox", 100, 30, 1, "story", "irl")
	var menu := await _menu()
	menu.show_page("roadmap", "irl")
	for i in 4:
		await process_frame
	var roadmap := menu.screen.ui_root.find_child("Roadmap", true, false) as ScrollContainer
	var path := menu.screen.ui_root.find_child("Path", true, false) as Control
	check("the roadmap is a path in a scroll area", roadmap != null and path != null)
	if roadmap == null or path == null:
		menu.queue_free()
		return
	var steps := []
	for child in path.get_children():
		if str(child.name).begins_with("Node_"):
			steps.append(child)
	var xs := {}
	var inside := true
	var going_down := true
	for i in steps.size():
		var step: Control = steps[i]
		xs[int(step.position.x + step.size.x / 2.0)] = true
		if step.position.x < 0.0 or step.position.x + step.size.x > path.size.x:
			inside = false
		if i > 0 and step.position.y <= (steps[i - 1] as Control).position.y:
			going_down = false
	check("every task and the ending is a step on the path", steps.size() == 1 + menu.story.chapter("irl").acts.reduce(
		func(n, act) -> int: return n + act.tasks.size(), 0), steps.size())
	check("the path winds: its steps sit at several places across", xs.size() >= 3, xs.keys())
	check("every step stays inside the page", inside)
	check("the steps go down the page in order", going_down)
	var acts: int = menu.story.chapter("irl").acts.size()
	var banners := 0
	var goals := 0
	for n in range(1, acts + 1):
		if path.find_child("Act_%d" % n, false, false):
			banners += 1
		if path.find_child("Goal_%d" % n, false, false):
			goals += 1
	check("every act has its banner and its star", banners == acts and goals == acts, "%d banners, %d stars of %d" % [banners, goals, acts])
	check("an act's star isn't reached while its tasks aren't done", path.find_child("Goal_1", false, false).get_meta("reached") == false)
	var next := path.find_child("Node_setup_pc_connect_peripherals", false, false) as Control
	var done := path.find_child("Node_setup_pc_unbox", false, false) as Control
	check("the next step is bigger than a done one", next != null and done != null and next.size.x > done.size.x)
	_clear_progress(saves)
	menu.queue_free()


## With Acts 1 to 3 done, the next step is far down the path: the page opens
## scrolled so it sits in the middle, and its Start pill plays it like the
## step itself.
func _test_roadmap_scrolls_to_the_next_step() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var saves := root.get_node("SaveService")
	saves.load_profile()
	_clear_progress(saves)
	var map = StoryMap.load_from(manager.registry)
	for a in 3:
		for task in map.chapter("irl").acts[a].tasks:
			if task.mission != "":
				saves.record_task_result(task.mission, 100, 30, 1, "story", "irl")
	var menu := await _menu()
	menu.show_page("roadmap", "irl")
	for i in 4:
		await process_frame
	var roadmap := menu.screen.ui_root.find_child("Roadmap", true, false) as ScrollContainer
	var next := menu.screen.ui_root.find_child("Node_build_network_connect_two", true, false) as Control
	check("Act 4's first task is next", next != null and next.get_meta("state") == StoryMap.NEXT)
	if roadmap == null or next == null:
		_clear_progress(saves)
		menu.queue_free()
		return
	var middle := next.position.y + next.size.y / 2.0 - roadmap.scroll_vertical
	check("the page opens scrolled down the path", roadmap.scroll_vertical > 0, roadmap.scroll_vertical)
	check("with the next step in the middle of the view", absf(middle - roadmap.size.y / 2.0) <= MenuTheme.PATH_ROW / 2.0,
		"step at %s, view %s" % [middle, roadmap.size.y])
	check("Acts 1 to 3 have their stars", [1, 2, 3].all(func(n) -> bool:
		return menu.screen.ui_root.find_child("Goal_%d" % n, true, false).get_meta("reached") == true))
	var play: Button = menu.find_button("Play_build_network_connect_two")
	check("the step only takes the pointer inside its circle", play != null
		and play._has_point(play.size / 2.0) and not play._has_point(Vector2(2, 2)))
	await _click(menu, "Start_build_network_connect_two")
	check("the Start pill plays the next step", _opened.size() == 1 and manager.return_page == "roadmap:irl", _opened)
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""
	_clear_progress(saves)
	menu.queue_free()


## After a mission the path opens at the step that matters: the next one after
## a step forward, the same one after a replay, and the last one played once
## there's nothing left to play. Never just at Act 1.
func _test_roadmap_reopens_where_you_were() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var saves := root.get_node("SaveService")
	saves.load_profile()
	_clear_progress(saves)
	var map = StoryMap.load_from(manager.registry)
	var tasks: Array = map.tasks_of("irl").map(func(t) -> String: return t.mission)
	# [how many are done before, the step played, the step in the middle after]
	for spec in [[12, tasks[12], tasks[13], "a step forward"], [16, tasks[9], tasks[9], "a replay"],
			[tasks.size(), tasks[13], tasks[13], "a replay once all is done"],
			[tasks.size() - 1, tasks[-1], tasks[-1], "the chapter's last step"]]:
		_clear_progress(saves)
		for id in tasks.slice(0, spec[0]):
			saves.record_task_result(id, 100, 30, 1, "story", "irl")
		var before := await _menu()
		before.play_step("irl", map.tasks_of("irl")[tasks.find(spec[1])])
		before.queue_free()
		saves.record_task_result(spec[1], 100, 30, 1, "story", "irl")
		var menu := await _menu()
		for i in 5:
			await process_frame
		var step := _find(menu, "Node_" + String(spec[2]).replace(".", "_")) as Control
		var roadmap := _find(menu, "Roadmap") as ScrollContainer
		var top := step.position.y - roadmap.scroll_vertical if step and roadmap else -1.0
		check("after %s the path shows %s" % [spec[3], spec[2]], menu.page == "roadmap" and step != null
			and top >= 0.0 and top + step.size.y <= roadmap.size.y, "%s at %d of %d" % [menu.page, top, roadmap.size.y if roadmap else -1.0])
		menu.queue_free()
	# Opened from the Story page, with nothing left to play, it's the same place.
	var again := await _menu()
	again.show_page("roadmap", "irl")
	for i in 5:
		await process_frame
	check("a finished chapter opens at the last step played", (_find(again, "Roadmap") as ScrollContainer).scroll_vertical > 0)
	again.queue_free()
	_clear_progress(saves)


## Each done step says its best score, so a 90 can be made a 100.
func _test_roadmap_shows_best_scores() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	saves.record_task_result("setup_pc.unbox", 100, 30, 1, "story", "irl")
	saves.record_task_result("setup_pc.connect_peripherals", 90, 30, 1, "story", "irl")
	saves.record_task_result("setup_pc.connect_peripherals", 60, 30, 4, "story", "irl")
	var menu := await _menu()
	for shown in ["show", "hide"]:
		saves.set_setting("rewards", shown)
		menu.show_page("roadmap", "irl")
		await process_frame
		var said := ["unbox", "connect_peripherals", "power_on"].map(func(id: String) -> String:
			var best := _find(menu, "Title_setup_pc_" + id).find_child("BestScore", true, false) as Label
			return best.text if best else "")
		check("the path says each done step's best score (Stars and streak: %s)" % shown, said == ["Best score 100", "Best score 90", ""], said)
	saves.set_setting("rewards", "show")
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


## Finishing every task of an act lights its star.
func _test_roadmap_goal_lights_up() -> void:
	var saves := root.get_node("SaveService")
	saves.load_profile()
	_clear_progress(saves)
	var map = StoryMap.load_from(root.get_node("TrainingManager").registry)
	for task in map.chapter("irl").acts[0].tasks:
		saves.record_task_result(task.mission, 100, 30, 1, "story", "irl")
	var menu := await _menu()
	menu.show_page("roadmap", "irl")
	await process_frame
	await process_frame
	var goal: Node = menu.screen.ui_root.find_child("Goal_1", true, false)
	check("Act 1's star is reached once its tasks are done", goal != null and goal.get_meta("reached") == true)
	_clear_progress(saves)
	menu.queue_free()


## Act 4, "Small rigs", is Build a Network's seven missions in Mr. Mortensen's
## order, then two tasks that are still planned. They open one at a time
## once Act 3 is done.
func _test_story_act_4_unlocks_in_order() -> void:
	var manager := root.get_node("TrainingManager")
	var map = StoryMap.load_from(manager.registry)
	var act: Dictionary = map.chapter("irl").acts[3]
	var ids: Array = act.tasks.map(func(task) -> String: return task.mission)
	check("Act 4 is called Small rigs", act.title == "Act 4: Small rigs", act.title)
	check("Act 4 is the seven Build a Network missions, then Phase 5's two extras", ids == BUILD_NETWORK + ACT_4_EXTRAS, ids)
	check("the extras are the server rack and the Raspberry Pi cluster",
		act.tasks.slice(7).map(func(t) -> String: return t.title) == ["Build a mini server rack", "A Raspberry Pi cluster"])
	check("each step takes its title from the mission",
		act.tasks.slice(0, 7).map(func(task) -> String: return task.title) == BUILD_NETWORK.map(func(id) -> String: return manager.registry.mission(id).title))
	var done := {}
	var is_done := func(id: String) -> bool: return done.has(id)
	for task in map.tasks_of("irl"):
		if task.mission != "" and not task.mission.begins_with("build_network."):
			done[task.id] = true
	check("with Acts 1 to 3 done, Connect two computers is next", map.states("irl", is_done)["build_network.connect_two"] == StoryMap.NEXT)
	var wrong := []
	for at in BUILD_NETWORK.size():
		var s: Dictionary = map.states("irl", is_done)
		for i in BUILD_NETWORK.size():
			var want: String = StoryMap.DONE if i < at else (StoryMap.NEXT if i == at else StoryMap.LOCKED)
			if s[BUILD_NETWORK[i]] != want:
				wrong.append("%s done: %s is %s" % [at, BUILD_NETWORK[i], s[BUILD_NETWORK[i]]])
		done[BUILD_NETWORK[at]] = true
	check("its missions unlock in order: done ones Done, one Next, the rest Locked", wrong.is_empty(), wrong)
	var after: Dictionary = map.states("irl", is_done)
	check("then the server rack is next, and the Pi cluster after it",
		after["build_network.server_rack"] == StoryMap.NEXT and after["build_network.pi_cluster"] == StoryMap.LOCKED, after)
	check("no Act 4 task is planned any more", not after.values().has(StoryMap.PLANNED), after)
	for id in ACT_4_EXTRAS:
		done[id] = true
	check("with Act 4 done, every IRL task is done", map.progress("irl", is_done) == [22, 22] and map.chapter_complete("irl", is_done), map.progress("irl", is_done))


func _test_free_play_lists_build_network() -> void:
	var manager := root.get_node("TrainingManager")
	var difficulty: Array = BUILD_NETWORK.map(func(id) -> String: return manager.registry.mission(id).difficulty)
	check("Build a Network goes Beginner, Intermediate, Advanced",
		difficulty == ["Beginner", "Beginner", "Beginner", "Intermediate", "Intermediate", "Intermediate", "Advanced"], difficulty)
	var topics: Array = BUILD_NETWORK.map(func(id) -> String: return manager.registry.mission(id).topic)
	check("its topics are Networks, Packets, Fault tolerance and Parallel computing",
		topics == ["Networks", "Networks", "Networks", "Packets", "Fault tolerance", "Fault tolerance", "Parallel computing"], topics)
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	var missing: Array = BUILD_NETWORK.filter(func(id) -> bool: return menu.find_button("Task_" + id.replace(".", "_")) == null)
	check("each of the seven has a card in Free Play", missing.is_empty(), missing)
	var card: Node = menu.screen.ui_root.find_child("TaskCard_build_network_router", true, false)
	check("its card shows its image, task_build_network_router (an interim icon for now)",
		card != null and card.find_child("Image_task_build_network_router", true, false) != null)
	_opened.clear()
	await _scroll_to(menu, "Task_build_network_redundancy")
	await _click(menu, "Task_build_network_redundancy")
	check("a card starts its mission", _opened == ["res://scenes/network/redundancy.tscn"], _opened)
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""
	menu.queue_free()


func _test_roadmap_plays_act_4() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var saves := root.get_node("SaveService")
	saves.load_profile()
	_clear_progress(saves)
	var map = StoryMap.load_from(manager.registry)
	for task in map.tasks_of("irl"):
		if task.mission != "" and not task.mission.begins_with("build_network."):
			saves.record_task_result(task.id, 100, 30, 1, "story", "irl")
	saves.record_task_result("build_network.connect_two", 100, 30, 1, "story", "irl")
	var menu := await _menu()
	menu.show_page("roadmap", "irl")
	await process_frame
	var node := func(id: String) -> Node: return menu.screen.ui_root.find_child("Node_" + id.replace(".", "_"), true, false)
	check("Act 4's first mission shows as done", node.call("build_network.connect_two").get_meta("state") == StoryMap.DONE)
	check("Add a switch shows as next", node.call("build_network.switch").get_meta("state") == StoryMap.NEXT)
	check("the rest of Act 4 shows as locked", BUILD_NETWORK.slice(2).all(func(id) -> bool: return node.call(id).get_meta("state") == StoryMap.LOCKED))
	check("a locked mission can't be played", menu.find_button("Play_build_network_router") == null)
	check("the server rack is locked and can't be played yet", node.call("build_network.server_rack").get_meta("state") == StoryMap.LOCKED
		and menu.find_button("Play_build_network_server_rack") == null)
	await _scroll_to(menu, "Play_build_network_switch")
	await _click(menu, "Play_build_network_switch")
	check("playing it opens Add a switch", _opened == ["res://scenes/network/switch.tscn"], _opened)
	check("the roadmap position is saved", saves.story_current("irl") == "build_network.switch")
	_clear_progress(saves)
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""
	menu.queue_free()


## Scrolls the list a button is in until the button is on screen, as a
## player would before clicking something far down.
func _scroll_to(menu: Node3D, button_name: String) -> void:
	var button: Control = menu.find_button(button_name)
	var at: Node = button
	while at != null and not at is ScrollContainer:
		at = at.get_parent()
	if at:
		(at as ScrollContainer).ensure_control_visible(button)
	await process_frame
	await process_frame


## Clears both modes' progress (Phase 9's save keeps them apart).
func _clear_progress(saves: Node) -> void:
	saves.profile.free_play.clear()
	for chapter in saves.profile.story:
		saves.profile.story[chapter] = saves.new_chapter()


# --- Phase 9: Free Play doesn't sync to Story, and the menu images ------------

func _node_state(menu: Node, id: String):
	var n: Node = menu.screen.ui_root.find_child("Node_" + id.replace(".", "_"), true, false)
	return n.get_meta("state") if n else null


func _test_free_play_finish_leaves_story() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	saves.record_task_result("setup_pc.unbox", 100, 30, 1)
	var menu := await _menu()
	menu.show_page("roadmap", "irl")
	await process_frame
	check("a task finished in Free Play is still the next step on the Story roadmap",
		_node_state(menu, "setup_pc.unbox") == StoryMap.NEXT, _node_state(menu, "setup_pc.unbox"))
	menu.show_page("story")
	await process_frame
	check("and the chapter card counts nothing done", menu.screen.ui_root.find_child("Chapter_irl", true, false) != null
		and _find_label(menu, "0 of ") != null)
	menu.show_page("free_play", "computer")
	await process_frame
	var card: Node = menu.find_button("Task_setup_pc_unbox")
	check("Free Play's card shows it done with its best", card != null and card.get_parent().find_child("DoneTag", true, false) != null
		and card.get_parent().find_child("BestScore", true, false) != null)
	_clear_progress(saves)
	menu.queue_free()


func _test_story_finish_leaves_free_play() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	saves.record_task_result("setup_pc.unbox", 100, 30, 1, "story", "irl")
	var menu := await _menu()
	menu.show_page("roadmap", "irl")
	await process_frame
	check("a task finished in Story is done on the roadmap", _node_state(menu, "setup_pc.unbox") == StoryMap.DONE)
	menu.show_page("free_play", "computer")
	await process_frame
	var card: Node = menu.find_button("Task_setup_pc_unbox")
	check("but Free Play's card has no done tag or best score", card != null and card.get_parent().find_child("DoneTag", true, false) == null
		and card.get_parent().find_child("BestScore", true, false) == null)
	_clear_progress(saves)
	menu.queue_free()


func _test_menu_starts_tasks_in_their_mode() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	var menu := await _menu()
	menu.show_page("roadmap", "irl")
	await process_frame
	await _click(menu, "Play_setup_pc_unbox")
	check("a roadmap step starts its task in Story Mode, in its chapter", manager.play_mode == "story" and manager.story_chapter == "irl",
		[manager.play_mode, manager.story_chapter])
	menu.queue_free()
	menu = await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	var card: Button = menu.find_button("Task_setup_pc_unbox")
	(menu.screen.ui_root.find_child("TaskList", true, false) as ScrollContainer).ensure_control_visible(card)
	for i in 3:
		await process_frame
	await _click(menu, "Task_setup_pc_unbox")
	check("a Free Play card starts it in Free Play", manager.play_mode == "free_play" and manager.story_chapter == "", manager.play_mode)
	menu.queue_free()
	# Back in the menu, the mode is cleared with the rest of the return info.
	manager.return_page = "free_play:computer"
	menu = await _menu()
	check("coming back to the menu clears the mode", manager.play_mode == "" and manager.story_chapter == "")
	menu.queue_free()
	await process_frame


func _test_settings_resets_ask_first() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	saves.record_task_result("build_computer.install_ram", 90, 30, 1)
	saves.record_task_result("setup_pc.unbox", 90, 30, 1, "story", "irl")
	var menu := await _menu()
	menu.show_page("settings")
	await process_frame
	check("Settings has a reset for each mode", menu.find_button("Reset_story") != null and menu.find_button("Reset_free_play") != null)
	await _reset_in_view(menu)
	await _click(menu, "Reset_story")
	check("the first press only asks", saves.is_story_done("irl", "setup_pc.unbox")
		and menu.find_button("Reset_story").text == "Press again", menu.find_button("Reset_story").text)
	await _reset_in_view(menu)
	await _click(menu, "Reset_story")
	check("the second press resets Story progress only", not saves.is_story_done("irl", "setup_pc.unbox")
		and saves.is_task_done("build_computer.install_ram"))
	check("and says so", _find_label(menu, "Story progress reset") != null)
	await _reset_in_view(menu)
	await _click(menu, "Reset_free_play")
	menu.show_page("home")
	menu.show_page("settings")
	await process_frame
	await _reset_in_view(menu)
	await _click(menu, "Reset_free_play")
	check("leaving the page calls off a reset that was waiting", saves.is_task_done("build_computer.install_ram")
		and menu.find_button("Reset_free_play").text == "Press again")
	await _reset_in_view(menu)
	await _click(menu, "Reset_free_play")
	check("then Reset Free Play clears Free Play's scores", not saves.is_task_done("build_computer.install_ram"))
	var page := menu.screen.ui_root.find_child("Page_settings", true, false) as Control
	check("the settings page fits the panel (its rows scroll)", page != null
		and page.size.y <= menu.screen.viewport.size.y + 1.0, page.size if page else null)
	_clear_progress(saves)
	menu.queue_free()


## Every image the menus name is a finished file, so no card shows the
## placeholder: the modes, the chapters and every task (the Cloud ones too).
func _test_menu_images_are_linked() -> void:
	var manager := root.get_node("TrainingManager")
	var names := ["home_hero", "mode_free_play", "mode_story", "mode_open_world", "story_irl", "story_cloud", "story_bridge"]
	for id in manager.registry.missions:
		names.append(manager.registry.mission(id).image)
	var missing := names.filter(func(n: String) -> bool: return not ResourceLoader.exists("res://ui/images/%s.png" % n))
	check("every menu image is a finished file in ui/images/", missing.is_empty(), missing)
	var menu := await _menu()
	var placeholders := []
	for p in [["home", ""], ["modes", ""], ["story", ""], ["free_play", "computer"], ["free_play", "cloud"]]:
		menu.show_page(p[0], p[1])
		await process_frame
		for n in menu.screen.ui_root.find_children("Placeholder_*", "", true, false):
			placeholders.append("%s: %s" % [p[0] + (":" + p[1] if p[1] != "" else ""), n.name])
	check("no page shows a placeholder image", placeholders.is_empty(), placeholders)
	menu.queue_free()


func _test_image_tool_keeps_the_art() -> void:
	var tool := load("res://tools/make_menu_images.gd")
	check("the interim image tool makes nothing when every image is there", tool.to_make().is_empty(), tool.to_make())
	check("and only remakes them when told to", tool.to_make(true).size() == tool.IMAGES.size())


func _find_label(menu: Node, part: String) -> Label:
	for l in menu.screen.ui_root.find_children("*", "Label", true, false):
		if part in (l as Label).text:
			return l
	return null


## Scrolls Settings so the Progress row is in view.
func _reset_in_view(menu: Node) -> void:
	var list := menu.screen.ui_root.find_child("SettingsList", true, false) as ScrollContainer
	var row := menu.screen.ui_root.find_child("SettingRow_progress", true, false) as Control
	if list and row:
		await process_frame
		list.ensure_control_visible(row)
	# A reset takes its second press only after a moment (press_reset).
	await create_timer(0.8).timeout


# --- Phase 10: the room, its furniture and its light ---------------------------

## The room scene on its own, with its models loaded.
func _room() -> Node3D:
	var room: Node3D = load("res://scenes/room.tscn").instantiate()
	root.add_child(room)
	await process_frame
	return room


## A model's snap empty, by name, anywhere under `node`.
func _snap(node: Node, snap_name: String) -> Node3D:
	return node.find_child(snap_name, true, false) as Node3D


func _near(a: Vector3, b: Vector3, within := 0.002) -> bool:
	return a.distance_to(b) <= within


func _test_room_kit_closes() -> void:
	var room := await _room()
	var size: Vector2 = room.ROOM_SIZE
	var floor_box := AABB()
	var first := true
	for m in room.get_node("Floor").find_children("*", "MeshInstance3D", true, false):
		var b: AABB = m.global_transform * m.mesh.get_aabb()
		floor_box = b if first else floor_box.merge(b)
		first = false
	check("the floor covers the whole room: %.1f by %.1f m" % [size.x, size.y],
		_near(floor_box.position, Vector3(-size.x / 2, 0, room.BACK_WALL_Z), 0.01) and absf(floor_box.size.x - size.x) < 0.01
		and absf(floor_box.size.z - size.y) < 0.01, floor_box)
	# The four walls go round the room: every module starts where the one
	# before it ends (its snap_next), and the last wall ends where the first starts.
	var gaps := []
	var walls := ["BackWall", "RightWall", "FrontWall", "LeftWall"]
	var modules := []
	for w in walls:
		modules.append_array(room.get_node(w).get_children())
	for i in modules.size():
		var next: Node3D = modules[(i + 1) % modules.size()]
		var end := _snap(modules[i], "snap_next")
		if end == null or not _near(end.global_position, next.global_position):
			gaps.append("%s/%s" % [modules[i].get_parent().name, modules[i].name])
	check("the walls close round the room with no gaps (each module on the last one's snap_next)", gaps.is_empty() and modules.size() == 10, gaps)
	check("the ceiling is %.0f m up and as big as the floor" % room.CEILING, room.get_node("Ceiling").get_child_count() == 6
		and room.get_node("Ceiling").get_children().all(func(t) -> bool: return is_equal_approx(t.position.y, room.CEILING)))
	check("there's a window beside the desk and a door behind the player",
		room.get_node("LeftWall/Module1").scene_file_path.ends_with("room_wall_window.glb")
		and room.get_node("FrontWall/Module1").scene_file_path.ends_with("room_wall_door.glb"))
	var glass := room.find_child("room_wall_window_glass", true, false) as MeshInstance3D
	check("the window's glass is see-through", glass != null and glass.material_override != null
		and glass.material_override.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and glass.material_override.albedo_color.a < 0.5)
	room.queue_free()
	await process_frame


func _test_room_fixtures_on_their_snaps() -> void:
	var room := await _room()
	check("the server rack stands on the rack corner's snap_rack",
		_near(room.get_node("RackCorner/ServerRack").global_position, _snap(room.get_node("RackCorner/Corner"), "snap_rack").global_position))
	check("the Ethernet jack is on the back wall's snap_jack, behind the desk",
		_near(room.get_node("WallJack/Jack").global_position, _snap(room.get_node("BackWall/Module1"), "snap_jack").global_position)
		and absf(room.get_node("WallJack/Jack").global_position.x) < 0.01)
	check("the wall shelf is on the right wall's snap_shelf",
		_near(room.get_node("WallShelf/Shelf").global_position, _snap(room.get_node("RightWall/Module0"), "snap_shelf").global_position))
	var board := room.get_node("ToolBoard/Board") as Node3D
	check("the tool board hangs on the back wall, with its desk clamps hidden",
		absf(board.global_position.z - room.BACK_WALL_Z) < 0.06 and not room.find_child("tool_rack_brackets", true, false).visible)
	var shelf := room.get_node("PartsShelf/Shelf") as Node3D
	var desk_box := AABB(Vector3(-0.75, 0, -0.375), Vector3(1.5, room.TABLE_TOP, 0.75))
	var shelf_box := AABB()
	var first := true
	for m in shelf.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = m.global_transform * m.mesh.get_aabb()
		shelf_box = b if first else shelf_box.merge(b)
		first = false
	check("the parts shelf stands on the floor beside the desk, against the back wall",
		is_equal_approx(shelf.global_position.y, 0.0) and not shelf_box.intersects(desk_box)
		and shelf_box.position.z >= room.BACK_WALL_Z - 0.001 and shelf_box.end.x < -0.75, shelf_box)
	room.queue_free()
	await process_frame


func _test_room_lighting() -> void:
	var room := await _room()
	var lights := room.find_children("*", "Light3D", true, false)
	var shadowed := lights.filter(func(l) -> bool: return l.shadow_enabled)
	check("the window's light is the only one, and it casts the shadows", lights.size() == 1 and shadowed.size() == 1
		and shadowed[0].name == "Sun", lights.map(func(l): return l.name))
	# Two real lights on the ceiling took a third of every frame on the
	# headset's kind of GPU, so the panels only look lit.
	var panels := room.get_node("Ceiling").find_children("room_ceiling_led", "MeshInstance3D", true, false)
	check("the ceiling's LED panels glow by themselves", panels.size() == 6 and panels.all(func(p: MeshInstance3D) -> bool:
		var glow := p.material_override as StandardMaterial3D
		return glow != null and glow.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED and glow.albedo_color.get_luminance() > 0.9), panels.size())
	var sun := room.get_node("Sun") as DirectionalLight3D
	var shines: Vector3 = -sun.global_transform.basis.z
	check("the window's light comes in from the left, the window's side, and down", shines.x > 0.5 and shines.y < -0.3, shines)
	var casters := room.get_node("BackWall").find_children("*", "GeometryInstance3D", true, false) \
		+ room.get_node("Ceiling").find_children("*", "GeometryInstance3D", true, false)
	check("its shadow is cheap: only the work area (4 m), and the walls and ceiling cast none",
		sun.directional_shadow_max_distance <= 4.0 and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL
		and casters.all(func(g) -> bool: return g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	room.queue_free()
	await process_frame


# --- Phase 11: play on your real desk ------------------------------------------

const DeskAnchor := preload("res://scripts/desk_anchor.gd")
## A real desk 1.5 m wide (as wide as the virtual one), 74 cm high, turned 30
## degrees and off to the side of the tracking space's middle.
const REAL_TURN := 30.0
const REAL_LEFT := Vector3(1.0, 0.74, -0.6)


func _real_right(width := 1.5) -> Vector3:
	return REAL_LEFT + Basis(Vector3.UP, deg_to_rad(REAL_TURN)) * Vector3(width, 0, 0)


func _test_desk_anchor_math() -> void:
	var close: String = DeskAnchor.problem(Vector3(0, 0.9, 0), Vector3(0.1, 0.9, 0))
	check("corners too close together: it asks for the front ones, like every other step", "front left corner" in close and "front right" in close
		and not "far" in close, close)
	var right := _real_right()
	var o := DeskAnchor.origin_for(REAL_LEFT, right)
	check("the real desk's front corners land on the virtual desk's", _near(o * REAL_LEFT, DeskAnchor.FRONT_LEFT, 0.001)
		and _near(o * right, DeskAnchor.FRONT_RIGHT, 0.001), [o * REAL_LEFT, o * right])
	check("so the real desktop is at the game's table top", is_equal_approx((o * REAL_LEFT).y, 0.9))
	var narrow := DeskAnchor.origin_for(REAL_LEFT, _real_right(1.0))
	check("a narrower desk is centred on the virtual front edge", _near(narrow * REAL_LEFT, Vector3(-0.5, 0.9, 0.375), 0.001)
		and _near(narrow * _real_right(1.0), Vector3(0.5, 0.9, 0.375), 0.001))
	check("two presses at the same corner are turned away", DeskAnchor.problem(REAL_LEFT, REAL_LEFT + Vector3(0.1, 0, 0)).contains("10 cm apart"))
	check("so is a desk that isn't level", DeskAnchor.problem(REAL_LEFT, _real_right() + Vector3(0, 0.1, 0)).contains("higher"))
	check("and corners on the floor", DeskAnchor.problem(Vector3(0, 0.1, 0), Vector3(1.2, 0.1, 0)).contains("off the floor"))
	check("a good desk has no problem, and a narrow one gets a note", DeskAnchor.problem(REAL_LEFT, _real_right()) == ""
		and DeskAnchor.note(REAL_LEFT, _real_right()) == "" and DeskAnchor.note(REAL_LEFT, _real_right(1.0)).contains("100 cm wide"))
	check("the setting keeps both corners", DeskAnchor.corners(DeskAnchor.to_setting(REAL_LEFT, right)).size() == 2
		and _near(DeskAnchor.corners(DeskAnchor.to_setting(REAL_LEFT, right))[1], right, 0.0001))
	check("a missing or broken setting is no anchor", DeskAnchor.corners(null).is_empty() and DeskAnchor.corners({"left": [1, 2]}).is_empty()
		and DeskAnchor.corners(DeskAnchor.to_setting(REAL_LEFT, REAL_LEFT)).is_empty())


func _test_room_on_the_real_desk() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting(DeskAnchor.SETTING, DeskAnchor.to_setting(REAL_LEFT, _real_right()))
	var mission: Node3D = load("res://scenes/workbench.tscn").instantiate()
	root.add_child(mission)
	await process_frame
	var room: Node3D = mission.get_node("Room")
	var home: Transform3D = room.xr_origin.transform
	room.in_vr = true
	room.apply_desk_anchor(true)
	var o: Transform3D = room.xr_origin.transform
	check("on the real desk, the player's origin puts the virtual desk on the real one",
		room.on_real_desk and o.is_equal_approx(DeskAnchor.origin_for(REAL_LEFT, _real_right())))
	check("seen from the headset's tracking space, the game's desk corner is the real corner",
		_near(o.affine_inverse() * DeskAnchor.FRONT_LEFT, REAL_LEFT, 0.001))
	var slot: Node3D = mission.get_node("Motherboard/RamSlot")
	var real_slot: Vector3 = o.affine_inverse() * slot.global_position
	check("so the mission's slot is on the real desktop, in the same place on it", absf(real_slot.y - (REAL_LEFT.y + slot.global_position.y - 0.9)) < 0.001, real_slot)
	check("and the virtual desk hides (the real one is there)", not room.get_node("Desk").visible)
	room.apply_desk_anchor(false)
	check("in the virtual room the player is back where Comfort puts them, with the desk",
		not room.on_real_desk and room.xr_origin.transform.basis.is_equal_approx(home.basis)
		and is_equal_approx(room.xr_origin.position.z, home.origin.z) and room.get_node("Desk").visible)
	saves.set_setting(DeskAnchor.SETTING, null)
	room.apply_desk_anchor(true)
	check("Real desk without a lined-up desk keeps the game's desk where it was", not room.on_real_desk and room.get_node("Desk").visible)
	mission.queue_free()
	await process_frame


## Every kind of scene plays on the real desk: they all instance room.tscn.
func _test_every_scene_follows_the_anchor() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting(DeskAnchor.SETTING, DeskAnchor.to_setting(REAL_LEFT, _real_right()))
	var expected := DeskAnchor.origin_for(REAL_LEFT, _real_right())
	var missed := []
	for path in ["res://scenes/workbench.tscn", "res://scenes/build_pc/build_your_own.tscn", "res://scenes/network/switch.tscn",
			"res://scenes/cloud/follow_a_packet.tscn", "res://scenes/open_world/open_world.tscn"]:
		var scene: Node3D = load(path).instantiate()
		root.add_child(scene)
		await process_frame
		var room: Node3D = scene.get_node("Room")
		room.in_vr = true
		room.apply_desk_anchor(true)
		if not room.on_real_desk or not room.xr_origin.transform.is_equal_approx(expected):
			missed.append(path.get_file())
		scene.queue_free()
		await process_frame
	check("every mission and Open World line up on the real desk", missed.is_empty(), missed)
	saves.set_setting(DeskAnchor.SETTING, null)
	root.get_node("TrainingManager").leave()


func _test_desk_lineup_in_settings() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting(DeskAnchor.SETTING, null)
	var laptop := await _menu()
	laptop.show_page("settings")
	await process_frame
	var row: Node = laptop.screen.ui_root.find_child("SettingRow_desk_lineup", true, false)
	check("on a laptop, Line up my desk is greyed out, headset only", laptop.find_button("LineUpDesk").disabled
		and row != null and row.find_child("HeadsetOnly", true, false) != null)
	check("Play on offers Real desk or Virtual room", laptop.find_button("Setting_background_real").text == "Real desk"
		and laptop.find_button("Setting_background_virtual").text == "Virtual room")
	laptop.queue_free()
	var menu := await _menu()
	menu.in_vr = true
	menu.show_page("settings")
	await process_frame
	check("in the headset it can be pressed", not menu.find_button("LineUpDesk").disabled)
	menu.start_desk_lineup()
	await process_frame
	var step := func() -> String: return (menu.screen.ui_root.find_child("LineupStep", true, false) as Label).text
	check("the line-up page asks for the left corner first", menu.page == "desk_lineup" and step.call().contains("LEFT"), step.call())
	var hand: XRController3D = menu.get_node("XROrigin3D/LeftHand")
	hand.position = REAL_LEFT - menu.get_node("XROrigin3D/LeftHand/CornerDot").position
	hand.button_pressed.emit("trigger_click")
	await process_frame
	check("a trigger pull takes the dot's place as the corner, then asks for the right one", step.call().contains("RIGHT"), step.call())
	menu.lineup_point(REAL_LEFT + Vector3(0.05, 0, 0))
	await process_frame
	var problem := menu.screen.ui_root.find_child("LineupProblem", true, false) as Label
	check("two corners side by side are turned away, with why, and nothing is saved", problem != null and problem.text.contains("5 cm apart")
		and saves.setting(DeskAnchor.SETTING) == null and step.call().contains("LEFT"))
	menu.lineup_point(REAL_LEFT)
	menu.lineup_point(_real_right())
	await process_frame
	var kept: Array = DeskAnchor.corners(saves.setting(DeskAnchor.SETTING))
	check("the two front corners are saved, and Settings says so", menu.page == "settings" and kept.size() == 2
		and _near(kept[0], REAL_LEFT, 0.0001) and _near(kept[1], _real_right(), 0.0001)
		and _find_label(menu, "Desk lined up") != null)
	check("after that the row says it's lined up", menu.find_button("LineUpDesk").text == "Line up again")
	menu.show_page("desk_lineup")
	menu.show_page("settings")
	hand.button_pressed.emit("trigger_click")
	await process_frame
	check("off the line-up page, the trigger doesn't take corners", menu.page == "settings"
		and _near(DeskAnchor.corners(saves.setting(DeskAnchor.SETTING))[0], REAL_LEFT, 0.0001))
	saves.set_setting(DeskAnchor.SETTING, null)
	menu.queue_free()
	await process_frame


# --- Line up my desk with a stand-in headset (tests/headset_rig.gd) --------------

const HeadsetRig := preload("res://tests/headset_rig.gd")


## Points a controller at a named button from in front of the player, pulls
## the trigger and lets go.
func _shoot(rig: HeadsetRig, menu: Node3D, button_name: String) -> void:
	var spot: Vector3 = menu.screen.control_to_world(menu.find_button(button_name))
	var from := Vector3(0.2, 1.1, -0.3)
	rig.put(rig.right, rig.aimed(from, spot - from))
	for i in 3:
		await physics_frame
	# Two pulls this close together would be one double click.
	while not menu.screen.takes_clicks():
		await process_frame
	rig.press(rig.right, "trigger_click")
	for i in 2:
		await physics_frame
	rig.let_go(rig.right, "trigger_click")
	for i in 2:
		await physics_frame
	await process_frame


func _test_vr_lineup_can_be_left() -> void:
	var rig := HeadsetRig.new(self)
	rig.start()
	var menu := await _menu()
	check("the menu runs in the headset", menu.in_vr)
	menu.start_desk_lineup()
	await process_frame
	await _shoot(rig, menu, "BackButton")
	check("on the line-up page, Back goes back to Settings", menu.page == "settings", menu.page)
	check("and that trigger pull isn't taken as a corner", menu._lineup_points.is_empty(), menu._lineup_points)
	menu.start_desk_lineup()
	await process_frame
	await _shoot(rig, menu, "Nav_story")
	check("the buttons on the left work too", menu.page != "desk_lineup", menu.page)
	menu.start_desk_lineup()
	await process_frame
	rig.press(rig.left, "by_button")
	await process_frame
	rig.let_go(rig.left, "by_button")
	check("so does B or Y on either controller", menu.page == "settings", menu.page)
	menu.queue_free()
	await process_frame
	rig.stop()


## The corner that's saved is where the dot is, however the controller is held.
func _test_vr_lineup_takes_the_dot() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting(DeskAnchor.SETTING, null)
	var rig := HeadsetRig.new(self)
	rig.start()
	var menu := await _menu()
	menu.start_desk_lineup()
	await process_frame
	var dot := menu.get_node_or_null("XROrigin3D/RightHand/CornerDot") as Node3D
	check("each controller has a dot at its tip while lining up", dot != null and dot.is_visible_in_tree()
		and menu.get_node_or_null("XROrigin3D/LeftHand/CornerDot") != null)
	var words: String = (menu.screen.ui_root.find_child("LineupStep", true, false) as Label).text
	check("and the page says to put it on the corner", "dot" in words, words)
	var o: Transform3D = menu.get_node("XROrigin3D").global_transform
	var tilts := [Vector3(0.2, -1, -0.4), Vector3(0, -0.4, -1)]
	var corners := [REAL_LEFT, _real_right()]
	for i in 2:
		# Hold the controller at a slant with its dot on the corner.
		var hold := rig.aimed(Vector3.ZERO, tilts[i])
		var ahead: Vector3 = dot.position if dot else Vector3.ZERO
		rig.put(rig.right, o * Transform3D(hold.basis, corners[i] - hold.basis * ahead))
		for f in 2:
			await physics_frame
		rig.press(rig.right, "trigger_click")
		await process_frame
		rig.let_go(rig.right, "trigger_click")
		await process_frame
	var kept: Array = DeskAnchor.corners(saves.setting(DeskAnchor.SETTING))
	check("the saved corners are where the dot was, not the hand", dot != null and dot.position.length() > 0.02 and kept.size() == 2
		and _near(kept[0], REAL_LEFT, 0.001) and _near(kept[1], _real_right(), 0.001), kept)
	check("off the page the dots are gone", menu.page == "settings" and (menu.get_node_or_null("XROrigin3D/RightHand/CornerDot") == null
		or not menu.get_node("XROrigin3D/RightHand/CornerDot").visible))
	saves.set_setting(DeskAnchor.SETTING, null)
	menu.queue_free()
	await process_frame
	rig.stop()


## Right corner first: the desk still ends up in front of the player.
func _test_lineup_in_the_wrong_order() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting(DeskAnchor.SETTING, null)
	var rig := HeadsetRig.new(self)
	rig.start()
	var menu := await _menu()
	var out := Basis(Vector3.UP, deg_to_rad(REAL_TURN)) * Vector3.BACK
	var middle := (REAL_LEFT + _real_right()) / 2.0
	for stand in [["standing back from the desk", 0.4], ["leaning over it", -0.15]]:
		var head: Vector3 = middle + out * stand[1]
		rig.put_head(Vector3(head.x, 1.6, head.z), REAL_TURN)
		await process_frame
		for pair in [[REAL_LEFT, _real_right()], [_real_right(), REAL_LEFT]]:
			menu.start_desk_lineup()
			menu.lineup_point(pair[0])
			menu.lineup_point(pair[1])
			var kept: Array = DeskAnchor.corners(saves.setting(DeskAnchor.SETTING))
			check("%s, %s corner first: the left one is saved as the left" % [stand[0], "left" if pair[0] == REAL_LEFT else "right"],
				kept.size() == 2 and _near(kept[0], REAL_LEFT, 0.001), kept)
	saves.set_setting(DeskAnchor.SETTING, null)
	menu.queue_free()
	await process_frame
	rig.stop()


## Wherever they stand in their play area, the menu opens in front of them.
func _test_vr_menu_is_in_front() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting("comfort", "standing")
	var kept := DeskAnchor.to_setting(REAL_LEFT, _real_right())
	saves.set_setting(DeskAnchor.SETTING, kept)
	var rig := HeadsetRig.new(self)
	rig.start()
	rig.put_head(Vector3(0.9, 1.6, 0.7), 90.0)
	var menu := await _menu()
	rig.put_head(Vector3(0.9, 1.6, 0.7), 90.0)
	var camera: Node3D = menu.get_node("XROrigin3D/XRCamera3D")
	var away := func() -> float: return camera.global_position.distance_to(menu.screen.global_position)
	check("the menu opens straight ahead", absf(rig.turn_to(menu.screen.global_position)) < 5.0, rig.turn_to(menu.screen.global_position))
	check("at reading distance", away.call() < 1.4, away.call())
	rig.put_head(Vector3(0.9, 1.6, 0.7), -90.0)
	await process_frame
	check("turning round doesn't bring it along", absf(rig.turn_to(menu.screen.global_position)) > 90.0)
	rig.xr.pose_recentered.emit()
	check("recentring does", absf(rig.turn_to(menu.screen.global_position)) < 5.0 and away.call() < 1.4, rig.turn_to(menu.screen.global_position))
	menu.choose_setting("comfort", "seated")
	check("Comfort still raises the player, and leaves them where they are", is_equal_approx(rig.origin().position.y, 0.2)
		and absf(rig.turn_to(menu.screen.global_position)) < 5.0)
	check("the desk's saved corners are untouched", saves.setting(DeskAnchor.SETTING) == kept)
	saves.set_setting("comfort", "standing")
	saves.set_setting(DeskAnchor.SETTING, null)
	menu.queue_free()
	await process_frame
	rig.stop()


func _test_vr_ray_shows_on_the_menu() -> void:
	var rig := HeadsetRig.new(self)
	rig.start()
	var menu := await _menu()
	var ray: MeshInstance3D = menu.pointer._ray
	var color: Color = (ray.mesh as CylinderMesh).material.albedo_color
	check("the pointer's ray is on in the headset, and stands out on the menu's panel", ray.visible
		and _contrast(color, MenuTheme.PANEL) >= 4.5, "contrast %.2f" % _contrast(color, MenuTheme.PANEL))
	# A faint tick as the ray lands on a button: once for each, none between.
	menu.show_page("settings")
	await create_timer(0.5).timeout
	XRServer.primary_interface = rig.xr
	var ticks := []
	for button_name in ["", "BackButton", "BackButton", "", "Setting_reduce_motion_on", "Setting_reduce_motion_off"]:
		var button: Button = menu.find_button(button_name) if button_name != "" else null
		if button and button_name != "BackButton":
			(menu.screen.ui_root.find_child("SettingsList", true, false) as ScrollContainer).ensure_control_visible(button)
			await process_frame
		var at: Vector3 = menu.screen.control_to_world(button) if button else menu.screen.pixel_to_world(Vector2(4, 4))
		rig.xr.pulses.clear()
		rig.put(rig.right, rig.aimed(at + menu.screen.global_basis.z * 0.5 + Vector3(0.001 * ticks.size(), 0, 0), -menu.screen.global_basis.z))
		for i in 4:
			await physics_frame
		ticks.append(rig.xr.pulses.size())
	check("the menu ray ticks once as it lands on a button", ticks == [0, 1, 0, 0, 1, 1], ticks)
	menu.queue_free()
	await process_frame
	rig.stop()


# --- Phase 13: menu images ------------------------------------------------------

## Every Free Play task has a picture of its own (Phase 13 made the Build
## Challenges' pictures), the size the cards are made for.
func _test_every_task_has_its_own_picture() -> void:
	var registry = root.get_node("TrainingManager").registry
	var by_image := {}
	var wrong_size := []
	for id in registry.missions:
		var image: String = registry.mission(id).image
		by_image[image] = by_image.get(image, []) + [id]
		var file := "res://ui/images/%s.png" % image
		if ResourceLoader.exists(file):
			var tex := load(file) as Texture2D
			if tex.get_size() != Vector2(460, 300):
				wrong_size.append("%s %s" % [image, tex.get_size()])
	var shared := by_image.keys().filter(func(k) -> bool: return by_image[k].size() > 1).map(func(k) -> String: return "%s: %s" % [k, by_image[k]])
	check("no two tasks share a picture", shared.is_empty(), shared)
	check("every task picture is 460 x 300", wrong_size.is_empty(), wrong_size)


# --- Menu fixes from the December audit -------------------------------------------

## Clicks where a button is, at once, as the second half of a double click.
func _click_again(menu: Node3D, at: Vector3) -> void:
	menu.pointer.click_world(at)
	await process_frame
	await process_frame


## As if the last click was `ms` ago. The checks of a double click can't wait
## for real time: on a busy computer two clicks in a row are a second apart.
func _last_click_was(menu: Node3D, ms: int) -> void:
	menu.screen._clicked_ms = Time.get_ticks_msec() - ms
	if menu._confirm_reset != "":
		menu._confirm_ms = Time.get_ticks_msec() - ms


## The page's title, the biggest text on it.
func _page_title(menu: Node3D) -> Label:
	for l in menu.screen.ui_root.find_children("*", "Label", true, false):
		if (l as Label).get_theme_font_size("font_size") == MenuTheme.SIZE_TITLE:
			return l
	return null


func _forget_mission(manager: Node) -> void:
	manager.return_scene = ""
	manager.return_page = ""
	manager.return_label = ""


## The second half of a double click lands on whatever the first one opened: it
## must not start a mission or go back twice.
func _test_double_click_is_one_click() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var menu := await _menu()
	menu.show_page("modes")
	await process_frame
	await process_frame
	var card: Vector3 = menu.screen.control_to_world(menu.find_button("FreePlayCard"))
	await _click_again(menu, card)
	check("one click on the Free Play card opens Free Play", menu.page == "free_play", menu.page)
	_last_click_was(menu, 100)
	await _click_again(menu, card)
	check("a double click on it doesn't start the mission under it", menu.page == "free_play" and _opened.is_empty(), _opened)
	_last_click_was(menu, 500)
	var back: Vector3 = menu.screen.control_to_world(menu.find_button("BackButton"))
	await _click_again(menu, back)
	_last_click_was(menu, 100)
	await _click_again(menu, back)
	check("a double click on Back goes back one page, not two", menu.page == "modes", menu.page)
	_last_click_was(menu, 500)
	await _click_again(menu, back)
	check("a moment later a click counts again", menu.page == "home", menu.page)
	_forget_mission(manager)
	menu.queue_free()
	await process_frame


## "Press again" comes up under the pointer, so a double click pressed it.
func _test_reset_needs_two_real_presses() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	saves.record_task_result("build_computer.install_ram", 90, 30, 1)
	var menu := await _menu()
	menu.show_page("settings")
	await process_frame
	await _reset_in_view(menu)
	var row_was: float = (menu.screen.ui_root.find_child("SettingRow_progress", true, false) as Control).size.y
	var at: Vector3 = menu.screen.control_to_world(menu.find_button("Reset_free_play"))
	await _click_again(menu, at)
	_last_click_was(menu, 100)
	await _click_again(menu, at)
	check("a double click on a reset doesn't wipe the scores", saves.is_task_done("build_computer.install_ram"))
	check("it's still asking", menu.find_button("Reset_free_play").text == "Press again", menu.find_button("Reset_free_play").text)
	var row := menu.screen.ui_root.find_child("SettingRow_progress", true, false) as Control
	var list := menu.screen.ui_root.find_child("SettingsList", true, false) as Control
	check("and the row that asks stays the same height, all in view", is_equal_approx(row.size.y, row_was)
		and row.get_global_rect().end.y <= list.get_global_rect().end.y + 1.0, [row.size.y, row_was, row.get_global_rect().end.y, list.get_global_rect().end.y])
	_last_click_was(menu, 800)
	await _click_again(menu, at)
	check("a second press after a moment resets", not saves.is_task_done("build_computer.install_ram"))
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


## The scroll bar has a width, so it shows, and it can be dragged.
func _test_scroll_bar_can_be_dragged() -> void:
	var menu := await _menu()
	for spec in [["free_play", "computer", "TaskList"], ["roadmap", "irl", "Roadmap"], ["settings", "", "SettingsList"]]:
		menu.show_page(spec[0], spec[1])
		for i in 4:
			await process_frame
		var list := menu.screen.ui_root.find_child(spec[2], true, false) as ScrollContainer
		var bar := list.get_v_scroll_bar()
		check("%s: its scroll bar is wide enough to see and hold" % spec[0], bar.visible and bar.size.x >= 10.0, bar.size)
		list.scroll_vertical = 0
		await process_frame
		var top := bar.get_global_rect().position + Vector2(bar.size.x / 2.0, 20)
		while menu.screen.has_method("takes_clicks") and not menu.screen.takes_clicks():
			await process_frame
		menu.screen.pointer_move(top)
		menu.screen.pointer_button(top, true)
		menu.screen.pointer_move(top + Vector2(0, 60))
		menu.screen.pointer_move(top + Vector2(0, 150))
		menu.screen.pointer_button(top + Vector2(0, 150), false)
		await process_frame
		check("%s: dragging it moves the list" % spec[0], list.scroll_vertical > 100, list.scroll_vertical)
	menu.queue_free()
	await process_frame


func _test_wheel_reaches_the_end() -> void:
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	for i in 4:
		await process_frame
	var list := menu.screen.ui_root.find_child("TaskList", true, false) as ScrollContainer
	var end := list.get_v_scroll_bar().max_value - list.get_v_scroll_bar().page
	var notches := 0
	var middle := list.get_global_rect().get_center()
	menu.screen.pointer_move(middle)
	while list.scroll_vertical < end - 1.0 and notches < 200:
		menu.screen.pointer_scroll(middle, 1)
		notches += 1
	check("the wheel or the stick reaches the end of the longest list in 40 steps or fewer", notches <= 40 and notches > 5, notches)
	menu.queue_free()
	await process_frame


## Letting go off the panel lets go of the card too, and opens nothing.
func _test_card_lets_go_off_the_panel() -> void:
	var menu := await _menu()
	menu.show_page("modes")
	await process_frame
	await process_frame
	var card: Button = menu.find_button("StoryCard")
	var at: Vector2 = card.get_global_rect().get_center()
	menu.screen.pointer_move(at)
	menu.screen.pointer_button(at, true)
	await process_frame
	var held: bool = card.button_pressed or card.get_draw_mode() == BaseButton.DRAW_PRESSED or card.get_draw_mode() == BaseButton.DRAW_HOVER_PRESSED
	menu.screen.pointer_exit()
	await process_frame
	menu.screen.pointer_move(at)
	await process_frame
	check("a card let go off the panel isn't still pressed when the pointer comes back", held
		and card.get_draw_mode() == BaseButton.DRAW_HOVER, [held, card.get_draw_mode()])
	check("and nothing opened", menu.page == "modes", menu.page)
	menu.queue_free()
	await process_frame


## GitHub allows IDs of 39 letters. The header stays one row, whatever it is.
func _test_long_user_id_fits_the_header() -> void:
	var account := root.get_node("OcsAccount")
	account.api.transport = _menu_server
	var menu := await _menu()
	account.api.token = "TOK"
	var wrong := []
	for id in ["test_student", "test_student_with_a_very_long_account_id"]:
		account.uid = id
		for spec in [["home", ""], ["modes", ""], ["free_play", "computer"], ["story", ""], ["roadmap", "irl"], ["roadmap", "cloud"], ["settings", ""]]:
			menu.show_page(spec[0], spec[1])
			for i in 3:
				await process_frame
			var what := "%s, %d letters" % [spec[0], id.length()]
			var page := menu.screen.ui_root.get_child(0) as Control
			if page.size.y > menu.screen.viewport.size.y + 1.0 or page.size.x > menu.screen.viewport.size.x + 1.0:
				wrong.append("%s: the page is %s" % [what, page.size])
			var title := _page_title(menu)
			if title and (title.get_line_count() > 1 or title.get_visible_line_count() < 1 or title.size.x + 1.0 < title.get_theme_font("font").get_string_size(
					title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, MenuTheme.SIZE_TITLE).x):
				wrong.append("%s: the title is cut or wraps" % what)
			var back: Button = menu.find_button("BackButton")
			if back and back.size.y > MenuTheme.BUTTON_HEIGHT_SMALL + 1.0:
				wrong.append("%s: Back is %s" % [what, back.size])
	check("with a long user ID every page keeps its title on one line and fits the screen", wrong.is_empty(), wrong)
	account.uid = ""
	account.api.token = ""
	menu.queue_free()
	await process_frame


func _test_home_when_signed_in() -> void:
	var account := root.get_node("OcsAccount")
	account.api.transport = _menu_server
	account.uid = "ada"
	account.api.token = "TOK"
	var menu := await _menu()
	var play: Button = menu.find_button("PlayLocallyButton")
	var login: Button = menu.find_button("LoginButton")
	check("signed in, Home offers Play and your account, not signing in or playing locally", play.text == "Play" and login.text == "Your account (ada)",
		[play.text, login.text])
	check("with Play first and as the main button", play.get_index() < login.get_index()
		and play.get_theme_stylebox("normal").bg_color == MenuTheme.PRIMARY)
	account.uid = ""
	account.api.token = ""
	menu.show_page("home")
	await process_frame
	check("signed out, it offers both, in the same words as the sign-in page", menu.find_button("LoginButton").text == "Sign in with your OCS account"
		and menu.find_button("PlayLocallyButton").text == "Play locally", [menu.find_button("LoginButton").text, menu.find_button("PlayLocallyButton").text])
	menu.queue_free()
	await process_frame


## A learner's save can arrive after the menu opened: its settings apply then,
## not after the next scene.
func _test_account_settings_apply_at_once() -> void:
	var saves := root.get_node("SaveService")
	var was = saves.backend
	for s in [["reduce_motion", "off"], ["reduce_transparency", "off"], ["pointer_hand", "right"], ["comfort", "standing"]]:
		saves.set_setting(s[0], s[1])
	var menu := await _menu()
	check("this device's own settings: glass, motion, right hand", not MenuTheme.solid and not MenuTheme.reduce_motion
		and menu.pointer.hand == menu.get_node("XROrigin3D/RightHand"))
	var theirs = preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_save_theirs.json")
	var data: Dictionary = saves.profile.duplicate(true)
	data.settings.merge({"reduce_motion": "on", "reduce_transparency": "on", "pointer_hand": "left", "comfort": "seated"}, true)
	theirs.save_data(data)
	saves.use_backend(theirs)
	await process_frame
	check("another save coming in applies its look straight away", MenuTheme.solid and MenuTheme.reduce_motion, [MenuTheme.solid, MenuTheme.reduce_motion])
	check("and its menu pointer and comfort", menu.pointer.hand == menu.get_node("XROrigin3D/LeftHand")
		and is_equal_approx(menu.get_node("XROrigin3D").position.y, 0.2), menu.get_node("XROrigin3D").position.y)
	saves.use_backend(was)
	await process_frame
	check("and going back to this device's save puts them back", not MenuTheme.solid and not MenuTheme.reduce_motion)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_ocsvr_save_theirs.json"))
	menu.queue_free()
	await process_frame


## Back from a mission, Free Play shows the task you played, not the top.
func _test_free_play_comes_back_to_the_task() -> void:
	_opened.clear()
	var manager := root.get_node("TrainingManager")
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	await _scroll_to(menu, "Task_build_network_router")
	await _click(menu, "Task_build_network_router")
	check("the mission far down the list opens", _opened == ["res://scenes/network/router.tscn"], _opened)
	menu.queue_free()
	await process_frame
	var back := await _menu()
	for i in 5:
		await process_frame
	var list := back.screen.ui_root.find_child("TaskList", true, false) as ScrollContainer
	var card: Control = back.find_button("Task_build_network_router").get_parent()
	check("coming back, the list is where that mission is", back.page == "free_play" and list.scroll_vertical > 0
		and list.get_global_rect().has_point(card.get_global_rect().get_center()), [back.page, list.scroll_vertical])
	_forget_mission(manager)
	back.queue_free()
	await process_frame


func _test_settings_show_what_is_chosen() -> void:
	var saves := root.get_node("SaveService")
	saves.set_setting("desk_height", "100")
	var menu := await _menu()
	menu.show_page("settings")
	await process_frame
	var chosen: StyleBoxFlat = menu.find_button("Setting_desk_height_100").get_theme_stylebox("disabled")
	var other: StyleBoxFlat = menu.find_button("Setting_desk_height_90").get_theme_stylebox("disabled")
	check("greyed out on a laptop, a row still shows which option is chosen", menu.find_button("Setting_desk_height_100").disabled
		and chosen.bg_color != other.bg_color and chosen.border_width_left > 0, [chosen.bg_color, other.bg_color])
	var white := []
	for b in menu.screen.ui_root.find_children("Setting_*", "Button", true, false):
		if b.get_theme_stylebox("normal").bg_color == MenuTheme.PRIMARY:
			white.append(b.name)
	check("chosen options have the accent, not the main button's white", white.is_empty(), white)
	saves.set_setting("desk_height", "90")
	menu.queue_free()
	await process_frame


func _test_bridge_belongs_to_story() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	var menu := await _menu()
	menu.story.bridge.erase("finale")  # as before the ending is built
	menu.show_page("story")
	await process_frame
	check("the Bridge is locked until both chapters are done", menu.find_button("Chapter_bridge").disabled
		and _find_label(menu, "Locked") != null)
	for chapter in ["irl", "cloud"]:
		for task in menu.story.tasks_of(chapter):
			if task.mission != "":
				saves.record_task_result(task.id, 100, 30, 1, "story", chapter)
	menu.show_page("story")
	await process_frame
	check("with both done its card says it's coming soon", not menu.find_button("Chapter_bridge").disabled and _find_label(menu, "Coming soon") != null)
	await _click(menu, "Chapter_bridge")
	check("its page says so, in the Story part of the rail", menu.page == "coming_soon" and _find_label(menu, "The Bridge isn't built yet") != null
		and menu.find_button("Nav_story").get_theme_stylebox("normal").bg_color == MenuTheme.ACCENT_SOFT)
	await _click(menu, "BackButton")
	check("and Back goes to Story Mode", menu.page == "story", menu.page)
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


func _test_help_names_the_pointing_hand() -> void:
	var saves := root.get_node("SaveService")
	var menu := await _menu()
	menu.in_vr = true
	for hand in ["left", "right"]:
		saves.set_setting("pointer_hand", hand)
		menu.show_page("home")
		await process_frame
		check("Home tells a player pointing with the %s hand to use that controller" % hand, _find_label(menu, "Point with your %s controller" % hand) != null)
	menu.queue_free()
	await process_frame


## Ticks are drawn: the font's own came out as a purple emoji on Windows.
func _test_done_marks_are_drawn() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	var map = StoryMap.load_from(root.get_node("TrainingManager").registry)
	for task in map.chapter("irl").acts[0].tasks:
		saves.record_task_result(task.mission, 100, 30, 1, "story", "irl")
		saves.record_task_result(task.mission, 100, 30, 1)
	var menu := await _menu()
	var typed := []
	for spec in [["free_play", "DoneTag"], ["roadmap", "Act_1"]]:
		menu.show_page(spec[0])
		await process_frame
		var done: Node = menu.screen.ui_root.find_child(spec[1], true, false)
		check("%s: Done has a drawn tick" % spec[0], done != null and done.find_child("Tick", true, false) != null)
		for l in menu.screen.ui_root.find_children("*", "Label", true, false):
			if "✔" in l.text or "✓" in l.text:
				typed.append(l.text)
	menu.choose_setting("reduce_motion", "off")
	await process_frame
	var note: Node = menu.screen.ui_root.find_child("SavedNote", true, false)
	check("the Saved note has one too", note != null and note.find_child("Tick", true, false) != null)
	var slider := menu.screen.ui_root.find_child("VolumeSlider", true, false) as HSlider
	var volume: float = slider.value
	slider.value = 40
	var volume_note: Node = menu.screen.ui_root.find_child("SettingRow_volume", true, false).find_child("SavedNote", true, false)
	check("and the volume's", volume_note != null and volume_note.find_child("Tick", true, false) != null)
	for l in menu.screen.ui_root.find_children("*", "Label", true, false):
		if "✔" in l.text:
			typed.append(l.text)
	check("no page types a tick", typed.is_empty(), typed)
	slider.value = volume
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


## A picture's box has the picture's shape, so its edges aren't cropped away.
func _test_pictures_keep_their_edges() -> void:
	var menu := await _menu()
	var cropped := []
	for spec in [["home", ""], ["modes", ""], ["story", ""], ["free_play", "computer"], ["free_play", "cloud"]]:
		menu.show_page(spec[0], spec[1])
		await process_frame
		await process_frame
		for frame in menu.screen.ui_root.find_children("Image_*", "", true, false):
			var picture: Vector2 = (frame.get_child(0) as TextureRect).texture.get_size()
			var ratio: float = (frame.size.x / frame.size.y) / (picture.x / picture.y)
			if ratio < 0.9 or ratio > 1.1:
				cropped.append("%s %s in %s" % [frame.name, picture, frame.size])
	check("no picture loses more than a tenth of itself to its box", cropped.is_empty(), cropped.slice(0, 5))
	menu.queue_free()
	await process_frame


## On a laptop the panel fills most of the window, so its text can be read.
func _test_menu_fills_the_laptop_window() -> void:
	var window := _laptop_window()
	var menu := await _menu()
	var camera: Camera3D = menu.get_node("Camera3D")
	var away: float = camera.global_position.distance_to(menu.screen.global_position)
	var share: float = menu.screen.size.y / (2.0 * away * tan(deg_to_rad(camera.fov) / 2.0))
	check("the menu panel is 75% to 90% of the window's height", share >= 0.75 and share <= 0.9, share)
	# 4 by 3 is the narrowest window anyone is likely to use.
	check("and its sides still show in a 4 by 3 window", menu.screen.size.x / (2.0 * away * tan(deg_to_rad(camera.fov) / 2.0) * 4.0 / 3.0) <= 1.0)
	root.size = window
	menu.queue_free()
	await process_frame


## Every tag, link and line on a card is inside the card, and the first row of
## Free Play shows its Start pills without scrolling.
func _test_tiles_hold_what_is_in_them() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	for id in root.get_node("TrainingManager").registry.missions:
		saves.record_task_result(id, 100, 30, 1)
	var menu := await _menu()
	var out := []
	for spec in [["modes", ""], ["story", ""], ["free_play", "computer"], ["free_play", "cloud"]]:
		menu.show_page(spec[0], spec[1])
		for i in 3:
			await process_frame
		var cards: Array = menu.screen.ui_root.find_children("TaskCard_*", "", true, false) if spec[0] == "free_play" else \
			menu.screen.ui_root.find_children("*Card", "Button", true, false) + menu.screen.ui_root.find_children("Chapter_*", "Button", true, false)
		for card in cards:
			var room: Rect2 = card.get_global_rect().grow(1.0)
			for part in card.find_children("*", "PanelContainer", true, false) + card.find_children("*", "Label", true, false):
				if part.is_visible_in_tree() and not room.encloses(part.get_global_rect()):
					out.append("%s: %s" % [card.name, part.name])
	check("everything on a card is inside it, finished or not", out.is_empty(), out.slice(0, 6))
	menu.show_page("free_play", "computer")
	for i in 3:
		await process_frame
	var list := menu.screen.ui_root.find_child("TaskList", true, false) as Control
	var first: Control = menu.find_button("Task_build_computer_install_ram").get_parent()
	check("the first row of tiles shows whole when Free Play opens", first.get_global_rect().end.y <= list.get_global_rect().end.y + 1.0,
		[first.get_global_rect().end.y, list.get_global_rect().end.y])
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


func _test_keyboard_replaces_a_selection() -> void:
	var menu := await _menu()
	menu.show_page("login")
	await process_frame
	var field := menu.screen.ui_root.find_child("UidField", true, false) as LineEdit
	field.text = "wrong"
	field.select_all()
	await _click(menu, "Key_%d" % "a".unicode_at(0))
	check("a key types over the selected text", field.text == "a", field.text)
	field.text = "wrong"
	field.select(0, 3)
	await _click(menu, "KeyBackspace")
	check("Delete takes away just the selected text", field.text == "ng", field.text)
	menu.queue_free()
	await process_frame


## A menu nobody touches is drawn a few times a second, not on every frame, and
## a hidden one not at all.
func _test_screen_rests_when_nothing_happens() -> void:
	var menu := await _menu()
	menu.show_page("modes")
	await process_frame
	var view: SubViewport = menu.screen.viewport
	check("a page that just opened is drawn every frame, so its fade shows", view.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	await create_timer(1.2).timeout
	var every_frame := 0
	for i in 20:
		await process_frame
		every_frame += 1 if view.render_target_update_mode == SubViewport.UPDATE_ALWAYS else 0
	check("left alone, it rests", every_frame == 0, every_frame)
	menu.screen.pointer_move(Vector2(700, 400))
	await process_frame
	await process_frame
	check("the pointer moving over it wakes it", view.render_target_update_mode == SubViewport.UPDATE_ALWAYS)
	menu.screen.visible = false
	await process_frame
	await process_frame
	check("a hidden screen isn't drawn", view.render_target_update_mode == SubViewport.UPDATE_DISABLED, view.render_target_update_mode)
	menu.screen.visible = true
	await process_frame
	await process_frame
	check("shown again, it is", view.render_target_update_mode == SubViewport.UPDATE_ALWAYS, view.render_target_update_mode)
	menu.queue_free()
	await process_frame


func _test_free_play_keeps_its_tiles() -> void:
	_opened.clear()
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	var tile: Node = menu.find_button("Task_build_computer_install_ram")
	menu.show_page("free_play", "cloud")
	await process_frame
	check("the other tab shows only its own tiles", menu.find_button("Task_build_computer_install_ram") == null
		and menu.find_button("Task_cloud_internet_routing") != null)
	menu.show_page("home")
	await process_frame
	saves.problem = "This device can't save."
	menu.show_page("free_play", "computer")
	await process_frame
	check("a kept page still says when the device can't save, and knows its tab", _label_text(menu, "AccountNote").contains("can't save")
		and menu._page_arg == "computer", [_label_text(menu, "AccountNote"), menu._page_arg])
	saves.problem = ""
	menu._show_account_note()
	check("and stops saying it", _label_text(menu, "AccountNote") == "", _label_text(menu, "AccountNote"))
	check("opening Free Play again uses the same tiles", menu.find_button("Task_build_computer_install_ram") == tile)
	menu.show_page("home")
	menu.show_page("free_play", "computer")
	await create_timer(0.4).timeout
	var frame := menu.screen.ui_root.get_child(0) as Control
	check("opened twice in a hurry, the page still ends in its place", is_zero_approx(frame.offset_top) and is_equal_approx(frame.modulate.a, 1.0),
		[frame.offset_top, frame.modulate.a])
	await _click(menu, "Task_build_computer_install_ram")
	check("and they still start their missions", _opened == ["res://scenes/workbench.tscn"], _opened)
	_forget_mission(root.get_node("TrainingManager"))
	saves.record_task_result("build_computer.install_ram", 90, 30, 1)
	menu.show_page("free_play", "computer")
	await process_frame
	var now: Node = menu.find_button("Task_build_computer_install_ram")
	check("a new result makes them again, with Done on it", now != null and now.get_parent().find_child("DoneTag", true, false) != null)
	_clear_progress(saves)
	menu.show_page("home")
	await process_frame
	check("off its page, nothing of Free Play is on the screen", menu.find_button("TabCloud") == null and not now.is_visible_in_tree())
	menu.queue_free()
	await process_frame
	var picture := MenuTheme.image("task_unbox", Vector2(100, 65))
	var again := MenuTheme.image("task_unbox", Vector2(100, 65))
	check("a picture is loaded once and kept", MenuTheme._pictures.has("res://ui/images/task_unbox.png")
		and picture.get_child(0).texture == again.get_child(0).texture)
	picture.free()
	again.free()


# --- Phase 16: signing in from the menu -------------------------------------------

var _menu_replies: Array = []


## What the fake server says has been assigned: {code, body}. An older server's
## answer (404) unless a test sets it.
var _assigned_reply := {}


func _menu_server(_method: int, url: String, _headers: PackedStringArray, _body: String) -> Dictionary:
	if url.ends_with("/api/vr/assignments"):
		var assigned: Dictionary = _assigned_reply if not _assigned_reply.is_empty() else {"code": 404, "body": {"message": "none"}}
		return {"code": assigned.code, "headers": PackedStringArray(), "body": assigned.body}
	var reply: Dictionary = _menu_replies.pop_front() if not _menu_replies.is_empty() else {"code": 404, "headers": [], "body": {"message": "none"}}
	return {"code": reply.code, "headers": PackedStringArray(reply.headers), "body": reply.body}


func _test_login_page_signs_in() -> void:
	var account := root.get_node("OcsAccount")
	var saves := root.get_node("SaveService")
	account.account_path = "user://test_ocsvr_account.cfg"
	account.api.transport = _menu_server
	saves.cloud.guest_path = "user://test_ocsvr_save.json"
	saves.cloud.save_path_format = "user://test_ocsvr_save_%s.json"
	saves.cloud.sync_path_format = "user://test_ocsvr_sync_%s.cfg"
	var menu := await _menu()
	menu.show_page("login")
	await process_frame
	var said := " ".join(menu.screen.ui_root.find_children("*", "Label", true, false).map(func(l) -> String: return l.text))
	check("the Log in page says it's the account of the OCS website, and never a second one",
		_label_text(menu, "LoginNote").begins_with("Use the same user ID and password as on the OCS website.") and not said.contains("OCS VR account")
		and _find(menu, "UidField").placeholder_text == "OCS user ID" and _find(menu, "PasswordField").placeholder_text == "Password"
		and menu.find_button("SignInButton").text == "Sign in", said)
	check("and where somebody without one makes it, or plays without", said.contains("No OCS account yet? Make one at\npages.opencodingsociety.com/signup\n")
		and said.contains("play without signing in"), said)
	check("the Log in page has a user ID field, a password field (hidden) and Sign in",
		menu.screen.ui_root.find_child("UidField", true, false) != null
		and (menu.screen.ui_root.find_child("PasswordField", true, false) as LineEdit).secret and menu.find_button("SignInButton") != null)
	check("with a keyboard on the panel for the headset", menu.screen.ui_root.find_child("Keyboard", true, false) != null
		and menu.find_button("Key_%d" % "a".unicode_at(0)) != null)
	_menu_replies = [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	await menu.sign_in_with("ada", "wrong")
	await process_frame
	var problem := menu.screen.ui_root.find_child("LoginProblem", true, false) as Label
	check("a refused sign-in says why on the page", problem != null and problem.text == "Wrong user ID or password. Use the ones you use on the OCS website.", problem.text if problem else "")
	_menu_replies = [{"code": 200, "headers": ["Set-Cookie: jwt_python_flask=TOK; Path=/"], "body": {}},
		{"code": 200, "headers": [], "body": {"uid": "ada", "name": "Ada Lovelace"}}]
	await menu.sign_in_with("ada", "right")
	for i in 6:
		await process_frame
	var who := menu.screen.ui_root.find_child("SignedInAs", true, false) as Label
	check("signing in shows who's signed in, with Play and Sign out", who != null and who.text == "Signed in as Ada Lovelace (ada)"
		and menu.find_button("SignOutButton") != null and menu.find_button("PlayButton") != null)
	menu.show_page("modes")
	await process_frame
	var chip: Node = menu.screen.ui_root.find_child("PlayingChip", true, false)
	check("the header says who's signed in", chip != null and chip.find_children("*", "Label", true, false)[0].text == "Signed in: ada")
	menu.show_page("login")
	await process_frame
	await _click(menu, "SignOutButton")
	await process_frame
	check("Sign out goes back to the form, and playing locally", not account.is_signed_in()
		and menu.screen.ui_root.find_child("SignInForm", true, false) != null)
	menu.queue_free()
	await process_frame
	for f in ["user://test_ocsvr_account.cfg", "user://test_ocsvr_save_ada.json", "user://test_ocsvr_sync_ada.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _test_onscreen_keyboard_types() -> void:
	var menu := await _menu()
	menu.show_page("login")
	await process_frame
	var uid_field := menu.screen.ui_root.find_child("UidField", true, false) as LineEdit
	var password := menu.screen.ui_root.find_child("PasswordField", true, false) as LineEdit
	for c in "ada":
		await _click(menu, "Key_%d" % c.unicode_at(0))
	check("pressing the panel's keys types into the user ID field", uid_field.text == "ada", uid_field.text)
	await _click(menu, "KeyBackspace")
	check("Delete takes the last letter off", uid_field.text == "ad", uid_field.text)
	var keyboard: Node = menu.screen.ui_root.find_child("Keyboard", true, false)
	password.focus_entered.emit()
	await _click(menu, "KeyShift")
	await _click(menu, "Key_%d" % "p".unicode_at(0))
	await _click(menu, "Key_%d" % "w".unicode_at(0))
	check("pointing at the password field types there; Shift capitalises one letter", password.text == "Pw" and uid_field.text == "ad"
		and keyboard.target == password, password.text)
	await _click(menu, "KeySymbols")
	await _click(menu, "Key_%d" % "!".unicode_at(0))
	check("and #+= has the symbols a password needs", password.text == "Pw!", password.text)
	var rows := [preload("res://scripts/ui/onscreen_keyboard.gd").LETTERS, preload("res://scripts/ui/onscreen_keyboard.gd").SYMBOLS]
	check("both sets of keys are as wide and as high, so none moves under the pointer", rows[0].size() == rows[1].size()
		and rows.all(func(set) -> bool: return set.map(func(row) -> int: return row.length()).max() == 10), rows)
	# A typo in the user ID is put right, and the password is typed again.
	menu.pointer.click_world(menu.screen.control_to_world(uid_field))
	await process_frame
	menu.pointer.click_world(menu.screen.control_to_world(password))
	await process_frame
	await _press_keys(menu, "new1")
	check("typed again, the password takes the place of the old one", password.text == "new1", password.text)
	menu.pointer.click_world(menu.screen.control_to_world(password))
	await process_frame
	await _press_keys(menu, "new2")
	check("also after pointing at the field that's in use already", password.text == "new2", password.text)
	root.get_node("OcsAccount").api.transport = _menu_server
	_menu_replies = [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	await menu.sign_in_with("ad", "new2")
	check("(the password was refused)", _label_text(menu, "LoginProblem").begins_with("Wrong user ID or password"))
	menu.pointer.click_world(menu.screen.control_to_world(password))
	await process_frame
	await _press_keys(menu, "new3")
	check("and after a refusal", password.text == "new3", password.text)
	menu.queue_free()
	await process_frame


## The Log in page while things are slow, refused or run out.
var _slow := 0.0


func _slow_menu_server(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	if _slow > 0.0:
		await create_timer(_slow).timeout
	while _hold_sync and url.contains("/api/vr/profile") or _hold_login and url.contains("/api/authenticate"):
		await process_frame
	return _menu_server(method, url, headers, body)


## The fake server keeps the saved game's answers until this is off, so a
## check of what shows meanwhile doesn't depend on how busy the computer is.
var _hold_sync := false
## The same for the answer to a sign-in.
var _hold_login := false


## Waits until `ready` says true, 10 seconds at most.
func _until(ready: Callable) -> void:
	var give_up := Time.get_ticks_msec() + 10000
	while not ready.call() and Time.get_ticks_msec() < give_up:
		await process_frame


func _label_text(menu: Node, label_name: String) -> String:
	var l := menu.screen.ui_root.find_child(label_name, true, false) as Label
	return l.text if l else ""


func _sign_in_replies(then: Array) -> Array:
	return [{"code": 200, "headers": ["Set-Cookie: jwt_python_flask=TOK; Path=/"], "body": {}},
		{"code": 200, "headers": [], "body": {"uid": "ada", "name": "Ada Lovelace"}}] + then


## Signed out, on throwaway files, with the slow fake server.
func _login_test_setup() -> Node:
	var account := root.get_node("OcsAccount")
	var saves := root.get_node("SaveService")
	account.sign_out()
	_login_test_files()
	account.account_path = "user://test_ocsvr_account.cfg"
	account.api.transport = _slow_menu_server
	saves.cloud.guest_path = "user://test_ocsvr_save.json"
	saves.cloud.save_path_format = "user://test_ocsvr_save_%s.json"
	saves.cloud.sync_path_format = "user://test_ocsvr_sync_%s.cfg"
	return account


func _login_test_files() -> void:
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("test_ocsvr_account") or f.begins_with("test_ocsvr_save_") or f.begins_with("test_ocsvr_sync_") or (f.begins_with("test_") and f.ends_with(".moved")):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))


func _test_login_page_says_what_the_sync_says() -> void:
	var account := await _login_test_setup()
	var saves := root.get_node("SaveService")
	var menu := await _menu()
	menu.show_page("login")
	_menu_replies = _sign_in_replies([{"code": 403, "headers": [], "body": {"message": "Forbidden"}}, {"code": 403, "headers": [], "body": {"message": "Forbidden"}}])
	_slow = 0.1
	_hold_sync = true
	menu.sign_in_with("ada", "right")
	await _until(func() -> bool: return _label_text(menu, "SyncStatus") != "")
	check("until the first sync ends, the Log in page says it's checking", _label_text(menu, "SyncStatus").contains("Checking"), _label_text(menu, "SyncStatus"))
	_hold_sync = false
	await _until(func() -> bool: return saves.cloud.status.contains("Forbidden") and _label_text(menu, "SyncStatus") == saves.cloud.status)
	_slow = 0.0
	check("then it says what the server said", saves.cloud.status.contains("not online. Forbidden.") and _label_text(menu, "SyncStatus") == saves.cloud.status,
		[_label_text(menu, "SyncStatus"), saves.cloud.status])
	account.sign_out()
	menu.queue_free()
	await process_frame
	_login_test_files()


func _test_sign_in_shows_it_is_waiting() -> void:
	var account := await _login_test_setup()
	var menu := await _menu()
	menu.show_page("login")
	await process_frame
	(menu.screen.ui_root.find_child("UidField", true, false) as LineEdit).text = "ada-lovelace"
	(menu.screen.ui_root.find_child("PasswordField", true, false) as LineEdit).text = "wrong"
	_menu_replies = [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	_hold_login = true
	await _click(menu, "SignInButton")
	await process_frame
	var button: Button = menu.find_button("SignInButton")
	check("while it waits, the button says so and can't be pressed again", button.disabled and button.text == "Signing in...", [button.disabled, button.text])
	_hold_login = false
	await _until(func() -> bool: return not account.signing_in)
	await process_frame
	button = menu.find_button("SignInButton")
	check("then it can be pressed again", not button.disabled and button.text == "Sign in", [button.disabled, button.text])
	check("a wrong password keeps the user ID", (menu.screen.ui_root.find_child("UidField", true, false) as LineEdit).text == "ada-lovelace"
		and _label_text(menu, "LoginProblem").contains("Wrong user ID or password"))
	check("and the next key goes into the password", (menu.screen.ui_root.find_child("Keyboard", true, false) as Node).target.name == "PasswordField")
	account.sign_out()
	menu.queue_free()
	await process_frame
	_login_test_files()


## The account's save came in while the menu was open: its settings apply and
## its Done marks show, without leaving the page.
func _test_the_accounts_save_shows_at_once() -> void:
	var account := await _login_test_setup()
	var saves := root.get_node("SaveService")
	var menu := await _menu()
	menu.show_page("login")
	var theirs: Dictionary = saves.new_profile()
	theirs.free_play = {"setup_pc.unbox": {"best_score": 66, "completed_at": "2026-12-09T10:00:00Z"}}
	theirs.settings.merge({"reduce_motion": "on", "comfort": "seated", "pointer_hand": "left"}, true)
	theirs.updated_at = "2026-12-09T10:00:00.000Z"
	_menu_replies = _sign_in_replies([{"code": 404, "headers": [], "body": {}}, {"code": 200, "headers": [], "body": {"learner_id": "ada", "schema_version": 2, "data": theirs, "updated_at": "2026-12-09T10:00:01Z"}}])
	# The progress line asks first, then the sync; either may come first.
	_menu_replies[2] = _menu_replies[3]
	_slow = 0.1
	_hold_sync = true
	menu.sign_in_with("ada", "right")
	await _until(func() -> bool: return account.uid == "ada")
	menu.show_page("free_play", "computer")
	await process_frame
	var before: int = menu.screen.ui_root.find_children("DoneTag", "", true, false).size()
	_hold_sync = false
	await _until(func() -> bool: return saves.is_task_done("setup_pc.unbox"))
	for i in 5:
		await process_frame
	_slow = 0.0
	check("a task done on another headset is marked without reopening the page", saves.is_task_done("setup_pc.unbox")
		and menu.screen.ui_root.find_children("DoneTag", "", true, false).size() == before + 1, [before, menu.screen.ui_root.find_children("DoneTag", "", true, false).size()])
	check("their settings are applied at once", MenuTheme.reduce_motion and is_equal_approx(menu.get_node("XROrigin3D").position.y, preload("res://scripts/room.gd").SEATED_LOWER)
		and menu.page == "free_play", [MenuTheme.reduce_motion, menu.get_node("XROrigin3D").position.y])
	account.sign_out()
	await process_frame
	check("and signing out puts the guest's back", not MenuTheme.reduce_motion and menu.get_node("XROrigin3D").position.y == 0.0)
	menu.queue_free()
	await process_frame
	_login_test_files()


func _test_a_run_out_login_is_said() -> void:
	var account := await _login_test_setup()
	var menu := await _menu()
	menu.show_page("home")
	var file := ConfigFile.new()
	file.set_value("account", "uid", "ada")
	file.set_value("account", "name", "Ada")
	file.set_value("account", "ocs_uid", "ada")
	file.set_value("account", "kind", "ocs")
	file.set_value("account", "token", "OLD")
	file.save("user://test_ocsvr_account.cfg")
	_menu_replies = [{"code": 401, "headers": [], "body": {"message": "Token has expired!"}}]
	await account.restore()
	await process_frame
	check("a login that ran out is said on Home", _label_text(menu, "AccountNote").contains("ran out"), _label_text(menu, "AccountNote"))
	menu.show_page("modes")
	menu.show_page("home")
	check("and still is when you come back", _label_text(menu, "AccountNote").contains("ran out"))
	menu.show_page("login")
	await process_frame
	check("the Log in page says so, with the user ID filled in", _label_text(menu, "LoginNote").contains("ran out")
		and (menu.screen.ui_root.find_child("UidField", true, false) as LineEdit).text == "ada", _label_text(menu, "LoginNote"))
	check("somebody else can sign them out there", menu.find_button("SignOutButton") != null)
	if menu.find_button("SignOutButton"):
		await _click(menu, "SignOutButton")
	await process_frame
	_menu_replies = _sign_in_replies([{"code": 404, "headers": [], "body": {"message": "none"}}])
	await menu.sign_in_with("ada", "right")
	for i in 6:
		await process_frame
	var was_in: bool = menu.screen.ui_root.find_child("SignedIn", true, false) != null
	_menu_replies = [{"code": 401, "headers": [], "body": {"message": "Token has expired!"}}]
	await root.get_node("SaveService").cloud.sync_now()
	await process_frame
	check("one that runs out while the Log in page is open turns it into the form", was_in and _label_text(menu, "LoginNote").contains("ran out"))
	await _click(menu, "SignOutButton")
	await process_frame
	check("and the page is the empty form again", account.uid == "" and (menu.screen.ui_root.find_child("UidField", true, false) as LineEdit).text == ""
		and menu.find_button("SignOutButton") == null)
	account.sign_out()
	menu.queue_free()
	await process_frame
	_login_test_files()


## The device is full or won't take the save: one line on the page says so.
func _test_a_failed_save_is_said() -> void:
	var saves := root.get_node("SaveService")
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	var path: String = saves.backend.path
	saves.backend.path = "user://no_such_folder/save.json"
	saves.save_profile()
	await process_frame
	check("a save this device can't write is said on the page", _label_text(menu, "AccountNote").contains("can't save"), _label_text(menu, "AccountNote"))
	saves.backend.path = path
	saves.save_profile()
	await process_frame
	check("and the line goes when it can", _label_text(menu, "AccountNote") == "", _label_text(menu, "AccountNote"))
	menu.queue_free()
	await process_frame


## Every symbol the server's password rule names has a key, and so does every
## other one on a real keyboard.
func _test_keyboard_has_every_symbol() -> void:
	var menu := await _menu()
	menu.show_page("login")
	await process_frame
	var password := menu.screen.ui_root.find_child("PasswordField", true, false) as LineEdit
	password.focus_entered.emit()
	await _click(menu, "KeySymbols")
	var missing := []
	for c in "`~!@#$%^&*()-_=+[]{}\\|;:'\",.<>/?":
		if menu.find_button("Key_%d" % c.unicode_at(0)) == null:
			missing.append(c)
	check("the panel's keyboard has every symbol a password can have", missing.is_empty(), missing)
	if menu.find_button("KeySpace"):
		await _click(menu, "KeySpace")
		await _click(menu, "Key_%d" % "`".unicode_at(0))
	check("and a space, which it types like any other key", password.text == " `", password.text)
	var keyboard := menu.screen.ui_root.find_child("Keyboard", true, false) as Control
	check("and it still fits the panel", keyboard.get_global_rect().end.x <= 1600 - MenuTheme.SPACE_XL + 1, keyboard.get_global_rect())
	menu.queue_free()
	await process_frame


# ---- Rewards, their settings, the bench beside the menu, the endings ----

## Finishes the first `count` playable tasks of a chapter in Story Mode.
func _finish(menu: Node3D, chapter: String, count: int, score := 100) -> void:
	var saves := root.get_node("SaveService")
	var tasks: Array = menu.story.tasks_of(chapter).filter(func(t) -> bool: return t.mission != "")
	for task in tasks.slice(0, count):
		saves.record_task_result(task.id, score, 30, 1, "story", chapter)


func _find(menu: Node, node_name: String) -> Node:
	return menu.screen.ui_root.find_child(node_name, true, false)


func _test_extras_in_settings() -> void:
	var saves := root.get_node("SaveService")
	for key in ["vibration", "rewards", "room_extras"]:
		saves.profile.settings.erase(key)
	var menu := await _menu()
	menu.show_page("settings")
	for i in 3:
		await process_frame
	var chosen := func(button_name: String) -> bool:
		return menu.find_button(button_name).get_theme_stylebox("normal").bg_color == MenuTheme.ACCENT_SOFT
	check("Stars and streak, Room extras and Vibration start on", ["Setting_rewards_show", "Setting_room_extras_show",
		"Setting_vibration_on"].all(chosen))
	var list := (_find(menu, "SettingsList") as Control).get_global_rect()
	check("Sound volume is the first row", _find(menu, "SettingsList").get_child(0).get_child(0).name == "SettingRow_volume")
	check("a laptop's Settings opens on rows it can use", ["Setting_rewards_show", "Setting_room_extras_show"].all(func(n) -> bool:
		return not menu.find_button(n).disabled and list.encloses(menu.find_button(n).get_global_rect())))
	await _click(menu, "Setting_rewards_hide")
	await _click(menu, "Setting_room_extras_hide")
	check("each can be hidden, and that's saved", saves.setting("rewards") == "hide" and saves.setting("room_extras") == "hide")
	menu.in_vr = true
	menu.show_page("settings")
	await process_frame
	await _click(menu, "Setting_vibration_off")
	check("Vibration can be turned off in the headset", saves.setting("vibration") == "off")
	for key in ["vibration", "rewards", "room_extras"]:
		saves.profile.settings.erase(key)
	menu.queue_free()
	await process_frame


func _test_stars_in_the_menu() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	saves.set_setting("rewards", "show")
	saves.record_task_result("build_computer.install_ram", 90, 30, 1)
	saves.record_task_result("setup_pc.unbox", 100, 30, 1, "story", "irl")
	saves.record_task_result("setup_pc.connect_peripherals", 70, 30, 1, "story", "irl")
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await process_frame
	var stars := func(under: String) -> Variant:
		var node := _find(menu, under)
		var row: Node = node.find_child("Stars", true, false) if node else null
		return row.get_meta("stars") if row else null
	check("a Free Play tile has the stars of its best score", stars.call("TaskCard_build_computer_install_ram") == 2,
		stars.call("TaskCard_build_computer_install_ram"))
	check("a task never finished has none", stars.call("TaskCard_build_computer_swap_ssd") == null)
	menu.show_page("roadmap", "irl")
	await process_frame
	check("each done step on the path has its own", [stars.call("Title_setup_pc_unbox"), stars.call("Title_setup_pc_connect_peripherals"),
		stars.call("Title_setup_pc_power_on")] == [3, 1, null])
	check("the path says once what they mean", _find(menu, "StarRule") != null and "80" in _find(menu, "StarRule").text)
	menu.show_page("story")
	await process_frame
	check("Story Mode's card counts them", _find(menu, "Chapter_irl").find_child("StarTotal", true, false).text == "4 of 66 stars",
		_find(menu, "Chapter_irl").find_child("StarTotal", true, false).text)
	saves.set_setting("rewards", "hide")
	var left := []
	for spec in [["free_play", "computer"], ["story", ""], ["roadmap", "irl"]]:
		menu.show_page(spec[0], spec[1])
		await process_frame
		for name in ["Stars", "StarTotal", "StarRule", "Badges", "DaysLine", "Earned"]:
			if _find(menu, name):
				left.append("%s: %s" % [spec[0], name])
	check("Stars and streak: Hide takes them all away, on Free Play's kept page too", left.is_empty(), left)
	saves.set_setting("rewards", "show")
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


func _test_act_badges() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	var menu := await _menu()
	_finish(menu, "irl", 7)
	for task in menu.story.tasks_of("cloud"):
		if task.mission != "":
			saves.record_task_result(task.id, 100, 30, 1)  # Free Play only
	saves.profile.story.irl.results["setup_pc.unbox"].completed_at = "2026-03-02T20:00:00Z"
	for id in ["setup_pc.connect_peripherals", "setup_pc.power_on"]:
		saves.profile.story.irl.results[id].completed_at = "2026-03-04T20:00:00Z"
	saves.profile.story.irl.results["setup_pc.go_online"].completed_at = "2026-03-05T20:00:00Z"
	menu.show_page("story")
	for i in 3:
		await process_frame
	var badges: Array = _find(menu, "Badges").find_children("Badge_*", "", true, false)
	check("Story Mode has a badge for each act that can be played, none for planned ones", badges.map(func(b) -> String: return b.name)
		== ["Badge_irl_1", "Badge_irl_2", "Badge_irl_3", "Badge_irl_4", "Badge_cloud_1", "Badge_cloud_2"], badges)
	check("only a whole act earns one, and Free Play never does", badges.map(func(b) -> bool: return b.get_meta("earned"))
		== [true, false, false, false, false, false])
	var words: Array = badges[0].find_children("*", "Label", true, false).map(func(l) -> String: return l.text)
	check("it says the act and the day its last task was done", words == ["IRL Act 1", "Mar 5"], words)
	var page := menu.screen.ui_root.get_child(0) as Control
	var edge: float = _find(menu, "Chapter_bridge").get_global_rect().end.x
	_finish(menu, "irl", 22)
	_finish(menu, "cloud", 5)
	menu.show_page("story")
	for i in 3:
		await process_frame
	page = menu.screen.ui_root.get_child(0)
	check("all six fit across the page", page.size.x <= menu.screen.viewport.size.x and page.size.y <= menu.screen.viewport.size.y
		and is_equal_approx(edge, menu.screen.viewport.size.x - MenuTheme.SPACE_XL)
		and _find(menu, "Badge_cloud_2").get_global_rect().end.x <= edge + 1.0, [page.size, edge, _find(menu, "Badge_cloud_2").get_global_rect().end])
	# The most there can be on these pages: a line about the save, too.
	saves.profile.story.cloud = saves.new_chapter()
	_finish(menu, "cloud", 4)
	saves.problem = "This device can't save your game right now. Check that it has free space."
	var out := []
	for name in ["modes", "story"]:
		menu.show_page(name)
		for i in 3:
			await process_frame
		for card in menu.screen.ui_root.find_children("*Card", "Button", true, false) + menu.screen.ui_root.find_children("Chapter_*", "Button", true, false):
			for part in card.find_children("*", "Label", true, false):
				if not card.get_global_rect().grow(1.0).encloses(part.get_global_rect()):
					out.append("%s: %s, %d too low" % [card.name, part.text, part.get_global_rect().end.y - card.get_global_rect().end.y])
	saves.problem = ""
	check("nothing hangs out of a card when the page is fullest", out.is_empty(), out)
	_finish(menu, "cloud", 5)
	menu.show_page("roadmap", "cloud")
	await process_frame
	var earned := _find(menu, "GoalTitle_2").find_child("Earned", true, false) as Label
	check("on the path the act's star is its badge, with its number, day and stars", _find(menu, "Goal_2").get_child(0).number == 2
		and earned != null and earned.text.ends_with(", 6 of 6 stars"), earned.text if earned else null)
	check("an act that's only planned keeps its plain star", _find(menu, "Goal_3").get_child(0).number == 0)
	saves.set_setting("rewards", "hide")
	menu.show_page("roadmap", "cloud")
	await process_frame
	check("with Stars and streak hidden the old star stays", _find(menu, "Goal_2").get_meta("reached") and _find(menu, "Goal_2").get_child(0).number == 0)
	saves.set_setting("rewards", "show")
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


func _test_days_line() -> void:
	var saves := root.get_node("SaveService")
	var kept: Array = saves.profile.activity.days
	var real: Callable = saves.today
	saves.today = func() -> String: return "2026-12-23"
	var menu := await _menu()
	var said := []
	for days in [[], ["2026-12-23"], ["2026-12-01", "2026-12-23"], ["2026-12-01", "2026-12-21", "2026-12-22"],
			["2026-12-18", "2026-12-21", "2026-12-22", "2026-12-23"]]:
		saves.profile.activity.days = days
		menu.show_page("story")
		await process_frame
		var line := _find(menu, "DaysLine") as Label
		said.append(line.text if line else "")
	check("Story Mode says the days played, and days in a row from two on", said == ["", "1 day played.", "2 days played.",
		"2 days in a row. 3 days played.", "4 days in a row. 4 days played."], said)
	saves.today = real
	saves.profile.activity.days = kept
	menu.queue_free()
	await process_frame


## The first screen after signing in: what each way to play is for, and where a new
## player starts.
func _test_a_new_player_sees_where_to_start() -> void:
	var saves := root.get_node("SaveService")
	var manager := root.get_node("TrainingManager")
	_clear_progress(saves)
	var menu := await _menu()
	menu.show_page("modes")
	for i in 3:
		await process_frame
	var line := _find(menu, "StartLine")
	var words: Label = line.find_children("*", "Label", true, false)[0] if line else null
	check("a new player is told where to start", words != null and words.text == "New here? Start with Story Mode, IRL, Act 1.", words.text if words else "no line")
	check("in one line", words != null and words.get_line_count() == 1, words.get_line_count() if words else 0)
	var said := {}
	for card in ["FreePlayCard", "StoryCard", "OpenWorldCard"]:
		said[card] = _find(menu, card).find_children("*", "Label", true, false).map(func(l) -> String: return l.text)
	check("each card says what it's for in one short line", said.values().all(func(t) -> bool: return t[1].length() in range(20, 50)) and said.FreePlayCard[1].contains("any level")
		and said.StoryCard[1].contains("in order") and said.OpenWorldCard[1].contains("No levels, no score"), said)
	check("only Story Mode's card says to start there", said.StoryCard[2].begins_with("Start here") and said.FreePlayCard[2].begins_with("Open")
		and said.OpenWorldCard[2].begins_with("Open"), said)
	check("Start is the page's one main button", menu.find_button("StartHereButton").get_theme_color("font_color") == MenuTheme.ON_PRIMARY and menu.find_button("ContinueButton") == null)
	var out := _whats_out(menu)
	check("everything fits", out.is_empty(), out.slice(0, 5))
	_opened.clear()
	await _click(menu, "StartHereButton")
	check("it opens Act 1's first level, in Story Mode", _opened == [manager.registry.mission("setup_pc.unbox").scene] and manager.play_mode == "story"
		and manager.story_chapter == "irl" and manager.return_page == "roadmap:irl", [_opened, manager.play_mode, manager.return_page])
	_forget_mission(manager)
	saves.record_task_result("setup_pc.unbox", 100, 30, 1)
	menu.show_page("modes")
	await process_frame
	check("Free Play alone doesn't take it away", _find(menu, "StartLine") != null)
	_finish(menu, "irl", 1)
	menu.show_page("modes")
	await process_frame
	check("after the first step Continue takes its place", _find(menu, "StartLine") == null and menu.find_button("ContinueButton") != null
		and not _find(menu, "StoryCard").find_children("*", "Label", true, false).any(func(l) -> bool: return l.text.begins_with("Start here")))
	_clear_progress(saves)
	menu.queue_free()
	await process_frame
	var account := await _ada_has([_work(7, "build_network.switch", 2.5)])
	menu = await _menu()
	menu.show_page("modes")
	await _list_is_in()
	check("with something assigned, that line is there as before, alone", _find(menu, "AssignedLine") != null and _find(menu, "StartLine") == null
		and menu.find_button("AssignedStart").get_theme_color("font_color") == MenuTheme.ON_PRIMARY)
	check("whoever is signed in is the one playing", account.uid == "ada")
	await _ada_goes(menu)


func _test_signing_in_goes_on_to_the_modes() -> void:
	var account := await _login_test_setup()
	var saves := root.get_node("SaveService")
	var menu := await _menu()
	menu.show_page("login")
	# Nothing is saved for her yet: the progress line and the sync are told so, and then her save is taken.
	var none := {"code": 404, "headers": [], "body": {"message": "none"}}
	_menu_replies = _sign_in_replies([none, none, {"code": 200, "headers": [], "body": {"learner_id": "ada", "schema_version": 2,
		"data": saves.new_profile(), "updated_at": "2026-12-28T10:00:00Z"}}])
	_hold_sync = true
	menu.sign_in_with("ada", "right")
	await _until(func() -> bool: return _find(menu, "SignedIn") != null)
	check("while the saved game comes in, the account's page says so", menu.page == "login" and _label_text(menu, "SyncStatus").contains("Checking"), menu.page)
	_hold_sync = false
	await _until(func() -> bool: return menu.page != "login")
	check("once it's here, Choose how to play opens by itself", menu.page == "modes" and _find(menu, "StartLine") != null, [menu.page, saves.cloud.status])
	menu.show_page("login")
	await saves.cloud.sync_now()
	await process_frame
	check("the account's page, opened later, stays open", menu.page == "login" and _find(menu, "SignedIn") != null, menu.page)
	account.sign_out()
	menu.queue_free()
	await process_frame
	_login_test_files()


func _test_continue() -> void:
	var saves := root.get_node("SaveService")
	var manager := root.get_node("TrainingManager")
	var seen: Array = saves.profile.activity.seen
	saves.profile.activity.seen = []
	_clear_progress(saves)
	saves.record_task_result("build_computer.install_ram", 100, 30, 1)
	var menu := await _menu()
	menu.show_page("modes")
	await process_frame
	check("nobody new to Story Mode is offered Continue", menu.find_button("ContinueButton") == null)
	_finish(menu, "irl", 6)
	menu.show_page("modes")
	await process_frame
	var button: Button = menu.find_button("ContinueButton")
	check("Continue names the next step", button != null and button.text == "Continue: Swap in an SSD", button.text if button else null)
	_opened.clear()
	await _click(menu, "ContinueButton")
	check("it starts that mission in Story Mode, in its chapter", _opened == [manager.registry.mission("build_computer.swap_ssd").scene]
		and manager.play_mode == "story" and manager.story_chapter == "irl" and manager.return_page == "roadmap:irl"
		and saves.story_current("irl") == "build_computer.swap_ssd", [_opened, manager.play_mode, manager.story_chapter])
	_forget_mission(manager)
	await create_timer(0.01).timeout
	_finish(menu, "cloud", 1)
	check("it's the chapter played last", menu.next_story_step().get("chapter") == "cloud", menu.next_story_step())
	await create_timer(0.01).timeout
	_finish(menu, "irl", 22)
	menu.show_page("modes")
	await process_frame
	button = menu.find_button("ContinueButton")
	check("with that one finished, its ending is next, as the success panel says", button != null and button.text == "Continue: Switch it all on",
		button.text if button else null)
	_opened.clear()
	await _click(menu, "ContinueButton")
	check("it opens the ending, which comes back to the path", _opened == ["res://scenes/story/finale_irl.tscn"] and manager.return_page == "roadmap:irl"
		and manager.play_mode == "", [_opened, manager.return_page, manager.play_mode])
	_forget_mission(manager)
	saves.mark("seen", "finale_irl")
	check("watched, the other chapter goes on", menu.next_story_step().get("chapter") == "cloud" and menu.next_story_step().task.has("mission"), menu.next_story_step())
	var too_wide := []
	for chapter in menu.story.chapters:
		for task in menu.story.tasks_of(chapter.id):
			var wide: float = button.get_theme_font("font").get_string_size("Continue: " + task.title, HORIZONTAL_ALIGNMENT_LEFT, -1, MenuTheme.SIZE_BODY).x
			if wide > 1000.0:
				too_wide.append(task.title)
	check("every step's name fits on it", too_wide.is_empty(), too_wide)
	_finish(menu, "cloud", 5)
	menu.show_page("modes")
	await process_frame
	var offered := []
	for watched in ["finale_cloud", "finale_trip"]:
		button = menu.find_button("ContinueButton")
		offered.append(button.text if button else "")
		_opened.clear()
		await _click(menu, "ContinueButton")
		offered.append_array(_opened + [manager.return_page])
		_forget_mission(manager)
		saves.mark("seen", watched)
		menu.show_page("modes")
		await process_frame
	check("with both chapters done the endings are left, the whole trip last", offered == ["Continue: Let it break", "res://scenes/story/finale_cloud.tscn", "roadmap:cloud",
		"Continue: The whole trip", "res://scenes/story/finale_trip.tscn", "story"], offered)
	check("and with them watched it's gone", menu.find_button("ContinueButton") == null)
	saves.profile.activity.seen = seen
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


## The endings (story.json's "finale") show once their scene is in the game.
func _test_endings_open_when_built() -> void:
	var saves := root.get_node("SaveService")
	var manager := root.get_node("TrainingManager")
	_clear_progress(saves)
	var seen: Array = saves.profile.activity.seen
	saves.profile.activity.seen = []
	check("an ending whose scene isn't there yet is no ending", StoryMap.finale_of({"finale": "res://scenes/story/not_built.tscn"}).is_empty()
		and StoryMap.finale_of({}).is_empty())
	var menu := await _menu()
	var scene := "res://scenes/open_world/open_world.tscn"  # any scene will do
	for part in [menu.story.chapter("irl"), menu.story.chapter("cloud"), menu.story.bridge]:
		part.finale = "res://scenes/story/not_built.tscn"
	menu.show_page("roadmap", "irl")
	await process_frame
	check("without it the path is as it was", _find(menu, "Node_finale") == null)
	for part in [menu.story.chapter("irl"), menu.story.chapter("cloud"), menu.story.bridge]:
		part.finale = scene
	_finish(menu, "irl", 21)
	menu.show_page("roadmap", "irl")
	await process_frame
	check("the ending is locked with one task missing", _node_state(menu, "finale") == StoryMap.LOCKED and menu.find_button("Play_finale") == null)
	_finish(menu, "irl", 22)
	menu.show_page("roadmap", "irl")
	for i in 5:
		await process_frame
	check("it opens when the chapter is done", _node_state(menu, "finale") == StoryMap.NEXT)
	check("as the last row", (_find(menu, "Node_finale") as Control).position.y > (_find(menu, "Goal_4") as Control).position.y)
	_opened.clear()
	await _click(menu, "Play_finale")
	check("pressing it opens its scene and comes back to the path", _opened == [scene] and manager.return_page == "roadmap:irl"
		and manager.return_scene == "res://scenes/menus/menu.tscn" and manager.play_mode == "", [_opened, manager.return_page])
	_forget_mission(manager)
	saves.mark("seen", "finale_irl")
	menu.show_page("roadmap", "irl")
	await process_frame
	check("once watched it's done, and can be watched again", _node_state(menu, "finale") == StoryMap.DONE and menu.find_button("Play_finale") != null)
	menu.show_page("roadmap", "cloud")
	for i in 3:
		await process_frame
	var at: float = _find(menu, "Node_finale").position.y
	check("Cloud's ending comes after Act 2, before the planned acts", at > _find(menu, "Goal_2").position.y and at < _find(menu, "Act_3").position.y)
	menu.show_page("story")
	await process_frame
	check("the Bridge card has the ending's name, still locked", _find_label(menu, "The whole trip") != null and menu.find_button("Chapter_bridge").disabled)
	_finish(menu, "cloud", 5)
	menu.show_page("story")
	await process_frame
	_opened.clear()
	await _click(menu, "Chapter_bridge")
	check("with both chapters done it opens the ending and comes back to Story Mode", _opened == [scene] and manager.return_page == "story",
		[_opened, manager.return_page])
	_forget_mission(manager)
	saves.profile.activity.seen = seen
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


func _on_bench(menu: Node3D) -> Array:
	menu.bench.finish()
	return menu.bench.find_children("Piece_*", "", true, false).map(func(n) -> String: return String(n.name).trim_prefix("Piece_"))


## True when both sides of the bench are up and inside the laptop's window.
func _bench_in_view(menu: Node3D) -> bool:
	menu.bench.finish()
	var camera: Camera3D = menu.get_node("Camera3D")
	var view: Vector2 = root.get_visible_rect().size
	var edge := rad_to_deg(atan(tan(deg_to_rad(camera.fov / 2.0)) * view.x / view.y))
	return menu.bench.visible and ["irl", "cloud"].all(func(side) -> bool: return _seen_from(menu, side, camera.global_position).y < edge)


func _test_bench_follows_the_save() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	saves.set_setting("room_extras", "show")
	var window := root.size
	root.size = Vector2i(1280, 720)  # headless, the window is a small square
	var menu := await _menu()
	check("a new player's bench has the closed box", _on_bench(menu) == ["box", "tape", "label"], _on_bench(menu))
	_finish(menu, "irl", 8)
	_finish(menu, "cloud", 2)
	var half := _on_bench(menu)
	half.sort()
	check("half way, the PC has what they've done", half == ["board", "case", "cooler", "cpu", "power_light", "ram", "ssd", "tower_1", "tower_2"], half)
	_finish(menu, "irl", 22)
	_finish(menu, "cloud", 5)
	var full := _on_bench(menu)
	check("a full save has every piece but the box", full.size() == 16 and not full.has("box") and full.has("pi") and full.has("tower_5"), full)
	saves.reset_story()
	saves.reset_free_play()
	check("resetting both modes brings the box back", _on_bench(menu) == ["box", "tape", "label"], _on_bench(menu))
	saves.record_task_result("build_computer.install_ram", 100, 30, 1)
	var free := _on_bench(menu)
	check("Free Play counts too, and the memory brings the board and case it needs", free.has("ram") and free.has("board") and free.has("case"), free)
	menu.show_page("desk_lineup")
	check("it's away while the desk is lined up", not menu.bench.visible)
	menu.show_page("settings")
	check("and back after", menu.bench.visible)
	menu.choose_setting("room_extras", "hide")
	check("Room extras: Hide puts it away at once", not menu.bench.visible)
	menu.choose_setting("room_extras", "show")
	check("and Show brings it back", menu.bench.visible)
	# A narrow window looks wider (player_session.gd), so the bench stays in view,
	# in one that was narrow before the menu opened too.
	root.size = Vector2i(800, 720)
	check("it stays when the window is made narrow", _bench_in_view(menu))
	menu.queue_free()
	await process_frame
	menu = await _menu()
	check("and it's there when the menu opens in a narrow one", _bench_in_view(menu))
	root.size = window
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


func _test_bench_data() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	var menu := await _menu()
	check("the bench's data loads", menu.bench.errors.is_empty(), menu.bench.errors)
	var wrong := []
	for side in ["irl", "cloud"]:
		var tasks: Array = menu.story.tasks_of(side).map(func(t) -> String: return t.id)
		for piece in menu.bench.data[side]:
			for key in ["task", "until"]:
				if piece.has(key) and not tasks.has(piece[key]):
					wrong.append("%s: no task %s" % [piece.id, piece[key]])
	check("every piece belongs to a task of its chapter", wrong.is_empty(), wrong)
	_finish(menu, "irl", 22)
	_finish(menu, "cloud", 5)
	menu.bench.finish()
	for side in ["irl", "cloud"]:
		for piece in menu.bench.data[side]:
			var node := menu.bench.find_child("Piece_" + piece.id, true, false) as Node3D
			if piece.has("at") and (node == null or node.get_parent().find_child(piece.at, true, false) == null):
				wrong.append("%s: no %s" % [piece.id, piece.at])
			for hidden in piece.get("hide", []):
				if node == null or node.find_child(hidden, true, false) == null:
					wrong.append("%s: no %s to hide" % [piece.id, hidden])
	check("every snap point and hidden piece is in its model", wrong.is_empty(), wrong)
	var ram := menu.bench.find_child("Piece_ram", true, false) as Node3D
	var slot := menu.bench.find_child("Piece_board", true, false).find_child("snap_ram_2", true, false) as Node3D
	check("the memory is in its slot", _near(ram.global_position, slot.global_position))
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


## Where a stand and what's on it are, seen from `eye`: the angles (degrees from
## straight ahead) of its nearest and farthest edge.
func _seen_from(menu: Node3D, side: String, eye: Vector3) -> Vector2:
	var out := Vector2(180, 0)
	for mesh: GeometryInstance3D in menu.bench.get_node("Stand_" + side).find_children("*", "GeometryInstance3D", true, false):
		var points := []
		if mesh is MeshInstance3D and mesh.is_visible_in_tree():
			for i in mesh.mesh.get_surface_count():
				points.append_array(mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		for p: Vector3 in points:
			var v: Vector3 = mesh.global_transform * p - eye
			var angle := rad_to_deg(atan2(absf(v.x), -v.z))
			out = Vector2(minf(out.x, angle), maxf(out.y, angle))
	return out


func _test_bench_stands_clear_of_the_menu() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	var shape := root.size
	root.size = Vector2i(1280, 720)  # the camera's own view, not a narrow window's
	var menu := await _menu()
	var camera: Camera3D = menu.get_node("Camera3D")
	var ahead: float = camera.global_position.z - menu.screen.global_position.z
	var panel := rad_to_deg(atan(0.8 / ahead))
	var wrong := []
	for save in ["start", "full"]:
		if save == "full":
			_finish(menu, "irl", 22)
			_finish(menu, "cloud", 5)
		menu.bench.finish()
		for aspect in [16.0 / 9.0, 16.0 / 10.0, 21.0 / 9.0]:
			menu.bench.place_on_laptop(camera, 0.8, ahead, aspect)
			var window := rad_to_deg(atan(tan(deg_to_rad(camera.fov / 2.0)) * aspect))
			for side in ["irl", "cloud"]:
				var seen := _seen_from(menu, side, camera.global_position)
				if not menu.bench.visible or seen.x <= panel or seen.y >= window:
					wrong.append("%s %s %.2f: %s between %.1f and %.1f" % [save, side, aspect, seen, panel, window])
		menu.bench.place_in_vr()
		for side in ["irl", "cloud"]:
			var seen := _seen_from(menu, side, Vector3.ZERO)
			if seen.x <= rad_to_deg(atan(0.8 / 1.3)) + 1.0:
				wrong.append("%s %s headset: %s" % [save, side, seen])
	check("nothing on the bench is behind the menu or cut by the window's edge", wrong.is_empty(), wrong)
	menu.bench.place_on_laptop(camera, 0.8, ahead, 4.0 / 3.0)
	check("a window with no room beside the menu has no bench", not menu.bench.visible)
	menu.place_bench()
	check("the pointer can't land on it", menu.bench.find_children("*", "CollisionObject3D", true, false).is_empty())
	var missed := []
	for spec in [["modes", ""], ["story", ""], ["settings", ""]]:
		menu.show_page(spec[0], spec[1])
		await process_frame
		for button in menu.screen.ui_root.find_children("Nav_*", "Button", true, false) + [menu.find_button("BackButton")]:
			if not menu.pointer.click_world(menu.screen.control_to_world(button)):
				missed.append(button.name)
			menu.show_page(spec[0], spec[1])
	_forget_mission(root.get_node("TrainingManager"))
	check("and still reaches the menu", missed.is_empty(), missed)
	root.size = shape
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


func _test_bench_is_light() -> void:
	var saves := root.get_node("SaveService")
	_clear_progress(saves)
	var menu := await _menu()
	_finish(menu, "irl", 22)
	_finish(menu, "cloud", 5)
	menu.bench.finish()
	var draws := 0
	var casts := 0
	for node: GeometryInstance3D in menu.bench.find_children("*", "GeometryInstance3D", true, false):
		if node.is_visible_in_tree():
			draws += node.mesh.get_surface_count() if node is MeshInstance3D else 1
			casts += int(node is MeshInstance3D and node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	check("the full bench is at most 35 things to draw, with no shadows", draws <= 35 and casts == 0, [draws, casts])
	var lights: Array = menu.bench.find_children("*", "Light3D", true, false)
	check("its two lights have no shadows and light only the bench", lights.size() == 2 and lights.all(func(l) -> bool:
		return not l.shadow_enabled and l.light_cull_mask == menu.bench.LAYER))
	var before: Array = menu.bench.find_children("Piece_*", "", true, false)
	saves.set_setting("comfort", "standing")
	menu.show_page("story")
	menu.bench.finish()
	check("it isn't made again when nothing changed", before == menu.bench.find_children("Piece_*", "", true, false))
	_clear_progress(saves)
	menu.queue_free()
	await process_frame


# --- signing in on a shared headset, with a real mouse and keyboard ----------------

## The window as a laptop has it: a headless one is 64 pixels square.
func _laptop_window() -> Vector2i:
	var was := root.size
	root.size = Vector2i(1280, 720)
	return was


## Moves the mouse to a button, presses and lets go, as the window's events.
func _mouse_click(menu: Node3D, button_name: String) -> void:
	await _until(func() -> bool: return menu.screen.takes_clicks())
	for i in 2:
		await physics_frame
	var at: Vector2 = menu.get_node("Camera3D").unproject_position(menu.screen.control_to_world(menu.find_button(button_name)))
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move)
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = at
		e.global_position = at
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		e.pressed = pressed
		root.push_input(e)
	for i in 3:
		await process_frame


## Types on the real keyboard. "\n" is Enter and "\t" is Tab.
func _type(text: String) -> void:
	for c in text:
		for pressed in [true, false]:
			var e := InputEventKey.new()
			e.pressed = pressed
			match c:
				"\n": e.keycode = KEY_ENTER
				"\t": e.keycode = KEY_TAB
				_:
					e.unicode = c.unicode_at(0)
					e.keycode = OS.find_keycode_from_string(c.to_upper())
			root.push_input(e)
		await process_frame


func _chip_text(menu: Node3D) -> String:
	return menu.screen.ui_root.find_child("PlayingChip", true, false).find_children("*", "Label", true, false)[0].text


## Ada's login ran out on a shared headset. "Play locally" is for whoever has
## it now: nothing they play may count as hers, and nothing of hers is lost.
func _test_play_locally_is_never_somebody_elses() -> void:
	var window := _laptop_window()
	var account := await _login_test_setup()
	var saves := root.get_node("SaveService")
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_save.json"))
	_clear_progress(saves)
	_menu_replies = _sign_in_replies([])
	await account.sign_in("ada", "right")
	saves.record_task_result("build_computer.install_ram", 77, 30, 1)
	await _until(func() -> bool: return not saves.cloud._busy)
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	menu.show_page("home")
	_menu_replies = [{"code": 401, "headers": [], "body": {"message": "Token has expired!"}}]
	await saves.cloud.sync_now()
	await process_frame
	check("when a login runs out, Home changes at once: sign in again, or play locally", menu.find_button("LoginButton").text == "Sign in again: ada"
		and menu.find_button("PlayLocallyButton").text == "Play locally", [menu.find_button("LoginButton").text, menu.find_button("PlayLocallyButton").text])
	menu.show_page("modes")
	check("until then no page calls her game playing locally", _chip_text(menu) == "Sign in again: ada", _chip_text(menu))
	menu.show_page("home")
	await _mouse_click(menu, "PlayLocallyButton")
	check("Play locally is the guest's save", menu.page == "modes" and saves.backend.path == "user://test_ocsvr_save.json" and account.uid == ""
		and not saves.is_task_done("build_computer.install_ram"), [menu.page, saves.backend.path, account.uid])
	menu.show_page("free_play", "computer")
	await process_frame
	check("and says so, without her Done marks", _chip_text(menu) == "Playing locally"
		and menu.screen.ui_root.find_children("DoneTag", "", true, false).is_empty(), _chip_text(menu))
	saves.record_task_result("setup_pc.power_on", 50, 30, 1)
	menu.show_page("home")
	check("Home still offers her to sign in again", menu.find_button("LoginButton").text == "Sign in again: ada", menu.find_button("LoginButton").text)
	await _mouse_click(menu, "LoginButton")
	check("with her user ID filled in", (menu.screen.ui_root.find_child("UidField", true, false) as LineEdit).text == "ada")
	_menu_replies = _sign_in_replies([])
	await _type("right\n")
	await _until(func() -> bool: return account.is_signed_in())
	await process_frame
	check("and then her progress is back, with nobody else's in it", account.is_signed_in() and saves.task_progress("build_computer.install_ram").get("best_score") == 77
		and not saves.is_task_done("setup_pc.power_on"), saves.profile.free_play.keys())
	account.sign_out()
	await process_frame
	check("the guest's is still the guest's", saves.is_task_done("setup_pc.power_on"))
	# The Sign in page's own button does the same.
	_menu_replies = _sign_in_replies([])
	await account.sign_in("ada", "right")
	_menu_replies = [{"code": 401, "headers": [], "body": {"message": "Token has expired!"}}]
	await saves.cloud.sync_now()
	menu.show_page("login")
	await process_frame
	await _mouse_click(menu, "PlayLocallyButton")
	check("so does Play locally on the Sign in page", menu.page == "modes" and account.uid == "" and saves.backend.path == "user://test_ocsvr_save.json", [menu.page, account.uid])
	menu.show_page("login")
	await process_frame
	await _mouse_click(menu, "SignOutButton")
	menu.show_page("home")
	check("signing her out takes the offer away", menu.find_button("LoginButton").text == "Sign in with your OCS account", menu.find_button("LoginButton").text)
	_clear_progress(saves)
	menu.queue_free()
	root.size = window
	await process_frame
	_login_test_files()


## The Sign in page with the laptop's own keyboard: Enter goes on, and the
## field keeps taking keys.
func _test_enter_signs_in() -> void:
	var window := _laptop_window()
	var account := await _login_test_setup()
	var menu := await _menu()
	await _mouse_click(menu, "LoginButton")
	for i in 3:
		await process_frame
	await _type("ada\n")
	var uid_field := menu.screen.ui_root.find_child("UidField", true, false) as LineEdit
	var password := menu.screen.ui_root.find_child("PasswordField", true, false) as LineEdit
	await _type("wro")
	check("Enter in the user ID goes on to the password", uid_field.text == "ada" and password.text == "wro", [uid_field.text, password.text])
	_menu_replies = [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	_hold_login = true
	await _type("ng\n")
	check("Enter in the password signs in", account.signing_in and menu.find_button("SignInButton").text == "Signing in...", menu.find_button("SignInButton").text)
	await _type("\n")
	_hold_login = false
	await _until(func() -> bool: return not account.signing_in)
	for i in 3:
		await process_frame
	check("a wrong password says so", _label_text(menu, "LoginProblem").contains("Wrong user ID or password"), _label_text(menu, "LoginProblem"))
	_menu_replies = _sign_in_replies([])
	await _type("right\n")
	await _until(func() -> bool: return account.is_signed_in())
	check("and the password field takes keys straight away", account.is_signed_in(), account.uid)
	account.sign_out()
	menu.show_page("login")
	for i in 3:
		await process_frame
	await _type("\n\nx")
	check("an empty form stays, asks for both, and still takes keys", menu.page == "login" and not account.signing_in and _label_text(menu, "LoginProblem").contains("password")
		and (menu.screen.ui_root.find_child("Keyboard", true, false) as Node).target.text == "x", _label_text(menu, "LoginProblem"))
	menu.queue_free()
	root.size = window
	await process_frame
	_login_test_files()


## Sign in, then "Play locally" before the server has answered: they chose.
func _test_play_locally_calls_off_a_sign_in() -> void:
	var window := _laptop_window()
	var account := await _login_test_setup()
	var menu := await _menu()
	menu.show_page("login")
	for i in 3:
		await process_frame
	_menu_replies = _sign_in_replies([])
	_hold_login = true
	await _type("ada\nright\n")
	await _mouse_click(menu, "PlayLocallyButton")
	_hold_login = false
	for i in 20:
		await process_frame
	check("Play locally calls off a sign-in that's still waiting", menu.page == "modes" and not account.is_signed_in() and _chip_text(menu) == "Playing locally",
		[menu.page, account.uid, _chip_text(menu)])
	menu.show_page("login")
	check("and signing in can be tried again", not menu.find_button("SignInButton").disabled)
	account.sign_out()
	menu.queue_free()
	root.size = window
	await process_frame
	_login_test_files()


## The answer to a sign-in can take seconds. Only the message and the button change
## then: what they've typed meanwhile stays, and a page they left forgets it.
func _test_a_late_answer_keeps_what_you_type() -> void:
	var window := _laptop_window()
	var account := await _login_test_setup()
	var menu := await _menu()
	menu.show_page("login")
	for i in 3:
		await process_frame
	var refused := [{"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}]
	_menu_replies = refused.duplicate()
	_hold_login = true
	await _type("ada\nwrong\n")
	var uid_field := menu.screen.ui_root.find_child("UidField", true, false) as LineEdit
	var password := menu.screen.ui_root.find_child("PasswordField", true, false) as LineEdit
	uid_field.text = "ada-lovelace"
	password.text = "new one"
	_hold_login = false
	await _until(func() -> bool: return not account.signing_in)
	for i in 3:
		await process_frame
	check("a late answer says why", _label_text(menu, "LoginProblem").contains("Wrong user ID or password"), _label_text(menu, "LoginProblem"))
	var left := menu.screen.ui_root.find_child("UidField", true, false) as LineEdit
	var left_password := menu.screen.ui_root.find_child("PasswordField", true, false) as LineEdit
	check("and keeps what was typed while it was on its way", [left.text, left_password.text] == ["ada-lovelace", "new one"], [left.text, left_password.text.length()])
	check("Sign in can be pressed again", not menu.find_button("SignInButton").disabled and menu.find_button("SignInButton").text == "Sign in")
	# Asked again, then off to another page before the answer.
	_menu_replies = refused.duplicate()
	_hold_login = true
	await _mouse_click(menu, "SignInButton")
	check("the old reason goes while it asks again", _label_text(menu, "LoginProblem") == "", _label_text(menu, "LoginProblem"))
	menu.show_page("home")
	_hold_login = false
	await _until(func() -> bool: return not account.signing_in)
	menu.show_page("login")
	for i in 3:
		await process_frame
	check("a page they left doesn't bring the old reason back", _label_text(menu, "LoginProblem") == "", _label_text(menu, "LoginProblem"))
	menu.queue_free()
	root.size = window
	await process_frame
	_login_test_files()


## Collects what the engine complains about.
class Complaints extends Logger:
	var said: Array[String] = []
	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_ERROR:
			said.append(rationale if rationale != "" else code)


## Signing out drew the page twice, and the first one's field was asked for the
## keyboard when it was gone already.
func _test_signing_out_draws_the_form_once() -> void:
	var account := await _login_test_setup()
	var menu := await _menu()
	menu.show_page("login")
	_menu_replies = _sign_in_replies([])
	await menu.sign_in_with("ada", "right")
	await process_frame
	var complaints := Complaints.new()
	OS.add_logger(complaints)
	var drawn := [0]
	var count := func(_page: Node) -> void: drawn[0] += 1
	menu.screen.ui_root.child_entered_tree.connect(count)
	await _click(menu, "SignOutButton")
	for i in 3:
		await process_frame
	check("signing out draws the form once", drawn[0] == 1 and _find(menu, "SignInForm") != null, drawn[0])
	menu.show_page("login")
	menu.show_page("home")
	menu.show_page("login")
	for i in 3:
		await process_frame
	OS.remove_logger(complaints)
	check("and no field that's gone is asked for the keyboard", complaints.said.is_empty(), complaints.said)
	check("the form still takes keys at once", _find(menu, "UidField").has_focus())
	account.sign_out()
	menu.queue_free()
	await process_frame
	_login_test_files()


## A merge once left two volume sliders, and one didn't hear the other.
func _test_one_of_every_setting() -> void:
	var menu := await _menu()
	menu.show_page("settings")
	await process_frame
	var rows: Array = menu.screen.ui_root.find_child("SettingsList", true, false).get_child(0).get_children()
	var titles: Array = rows.map(func(row) -> String: return (row.find_children("*", "Label", true, false)[0] as Label).text)
	var twice := titles.filter(func(t) -> bool: return titles.count(t) != 1)
	check("Settings has one row for each setting", twice.is_empty() and titles.size() >= menu.SETTINGS.size() + 3, titles)
	check("and one volume slider", menu.screen.ui_root.find_children("*", "HSlider", true, false).size() == 1,
		menu.screen.ui_root.find_children("*", "HSlider", true, false).size())
	menu.queue_free()
	await process_frame


## A server's address is no help to a student.
func _test_no_connection_says_what_to_do() -> void:
	var window := _laptop_window()
	var account := await _login_test_setup()
	var menu := await _menu()
	menu.show_page("login")
	_menu_replies = [{"code": 0, "headers": [], "body": null}]
	await menu.sign_in_with("ada", "right")
	await process_frame
	check("with no connection, Sign in says what to check", _label_text(menu, "LoginProblem") == "OCS isn't answering. Check the Wi-Fi, or try again in a few minutes.",
		_label_text(menu, "LoginProblem"))
	account.sign_out()
	menu.queue_free()
	root.size = window
	await process_frame
	_login_test_files()


## A mission is called one thing. "Task" is left in names the player never sees.
func _test_menus_say_mission() -> void:
	var menu := await _menu()
	var says := []
	for spec in [["home", ""], ["modes", ""], ["free_play", "computer"], ["story", ""], ["roadmap", "irl"], ["settings", ""], ["desk_lineup", ""]]:
		menu.show_page(spec[0], spec[1])
		await process_frame
		for l in menu.screen.ui_root.find_children("*", "Label", true, false):
			# "Execute a task" is the mission about what a computer does with one.
			if RegEx.create_from_string("(?i)\\btasks?\\b").search(l.text) and not l.text in ["Execute a task", "Follow a task as its data moves from storage, to memory, to the CPU."]:
				says.append("%s: %s" % [spec[0], l.text])
	check("the menus say mission, not task", says.is_empty(), says)
	menu.queue_free()
	await process_frame


# --- what a teacher assigned ------------------------------------------------------

func _from_now(hours: float) -> String:
	return Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system() + hours * 3600.0)) + "Z"


func _work(id: int, mission: String, hours = 50.0, more := {}) -> Dictionary:
	var line := {"id": id, "class_name": "Period 3", "mission_id": mission, "title": "x", "note": "", "min_score": 80,
		"due_at": _from_now(hours) if hours != null else null, "status": "todo", "overdue": false, "score": null, "best_score": null, "played_at": null}
	line.merge(more, true)
	return line


func _assign(lines: Array) -> void:
	_assigned_reply = {"code": 200, "body": {"server_time": _from_now(0.0), "assignments": lines}}


## Ada, signed in on throwaway files, with these missions assigned.
func _ada_has(lines: Array) -> Node:
	var account := await _login_test_setup()
	account.assignments.list_path_format = "user://test_ocsvr_save_assigned_%s.json"
	root.get_node("ScoreReporter").queue_path_format = "user://test_ocsvr_save_scores_%s.json"
	_assign(lines)
	_menu_replies = _sign_in_replies([])
	await account.sign_in("ada", "right")
	await _list_is_in()
	return account


func _list_is_in() -> void:
	var list: Node = root.get_node("OcsAccount").assignments
	await _until(func() -> bool: return not list._busy)
	await process_frame
	await process_frame


func _ada_goes(menu: Node3D) -> void:
	root.get_node("OcsAccount").sign_out()
	_assigned_reply = {}
	menu.queue_free()
	await process_frame
	_login_test_files()
	_clear_progress(root.get_node("SaveService"))


## Every control on the page that isn't in the scrolled list, and every row of
## the list, holds what's in it: nothing is past the screen, a card or a row.
func _whats_out(menu: Node3D) -> Array:
	var out := []
	var page := menu.screen.ui_root.get_child(0) as Control
	if page.size.y > menu.screen.viewport.size.y + 1.0 or page.size.x > menu.screen.viewport.size.x + 1.0:
		out.append("the page is %s" % page.size)
	for card in page.find_children("*Card*", "Control", true, false) + page.find_children("AssignedLine", "", true, false) + page.find_children("Rail", "", true, false):
		if not (card is Button or card is PanelContainer or card.name == "Rail"):
			continue
		for part in card.find_children("*", "Control", true, false):
			if part.is_visible_in_tree() and (part is Label or part is PanelContainer or part is Button) and not card.get_global_rect().grow(1.0).encloses(part.get_global_rect()):
				out.append("%s: %s %s" % [card.name, part.name, part.text if part is Label else ""])
	for label in page.find_children("*", "Label", true, false):
		if label.autowrap_mode != TextServer.AUTOWRAP_OFF and label.get_visible_line_count() < label.get_line_count():
			out.append("cut: " + label.text.left(30))
		if label.get_theme_font_size("font_size") < MenuTheme.SIZE_CAPTION:
			out.append("too small: " + label.text.left(30))
	return out


func _test_nothing_assigned_shows_nothing() -> void:
	var account := await _ada_has([])
	var menu := await _menu()
	menu.show_page("modes")
	await _list_is_in()
	var rail := _find(menu, "Rail")
	var gaps := []
	var at := -1.0
	for item in rail.get_children().slice(2):
		if at >= 0.0:
			gaps.append(roundi(item.position.y - at))
		at = item.position.y
	check("with nothing assigned the rail has its six items, evenly", rail.get_child_count() == 8 and gaps.min() == gaps.max(), gaps)
	check("and Choose how to play has no line about it", _find(menu, "AssignedLine") == null)
	menu.show_page("assigned")
	await process_frame
	check("the page itself says so plainly", _label_text(menu, "EmptyList") == "Nothing is assigned to you right now." and _whats_out(menu).is_empty())
	# Something is assigned while the menu is open, on a page that isn't drawn again.
	menu.show_page("settings")
	await process_frame
	var page: Node = menu.screen.ui_root.get_child(0)
	_assign([_work(1, "build_network.switch")])
	account.assignments._timer.timeout.emit()
	await _list_is_in()
	var names: Array = _find(menu, "Rail").get_children().slice(2).map(func(n) -> String: return n.name)
	check("a new one puts Assigned in the rail, over Settings, and leaves the page alone", names == ["Nav_home", "Nav_free_play", "Nav_story",
		"Nav_troubleshoot", "Nav_open_world", "Nav_assigned", "Nav_settings"] and menu.screen.ui_root.get_child(0) == page, names)
	_assign([])
	account.assignments._timer.timeout.emit()
	await _list_is_in()
	check("and it goes when there's nothing any more", _find(menu, "Nav_assigned") == null)
	await _ada_goes(menu)


func _test_the_assigned_line_starts_it() -> void:
	var manager := root.get_node("TrainingManager")
	var account := await _ada_has([_work(7, "build_network.switch", 2.5), _work(8, "build_computer.swap_ssd", 90.0)])
	var menu := await _menu()
	menu.show_page("modes")
	await _list_is_in()
	var words: String = _find(menu, "AssignedLine").find_children("*", "Label", true, false)[0].text
	check("Choose how to play names the one due first", words.begins_with("Assigned: Add a switch. Due in 2 hours, at ") and words.ends_with("M."), words)
	check("its Start is the page's main button when Continue isn't there", menu.find_button("AssignedStart").get_theme_color("font_color") == MenuTheme.ON_PRIMARY)
	_finish(menu, "irl", 1)
	menu.show_page("modes")
	await process_frame
	check("and an ordinary one beside Continue", menu.find_button("ContinueButton") != null
		and menu.find_button("AssignedStart").get_theme_color("font_color") == MenuTheme.TEXT)
	account.assignments._ahead += 7200.0
	var had := _assigned_reply
	_assigned_reply = {"code": 0, "body": null}
	account.assignments._timer.timeout.emit()
	words = _find(menu, "AssignedLine").find_children("*", "Label", true, false)[0].text
	check("the words keep up with the clock", words.contains("Due in 30 minutes") or words.contains("Due in 29 minutes"), words)
	_assigned_reply = had
	_opened.clear()
	await _click(menu, "AssignedStart")
	check("Start opens it as Free Play does, and comes back to Assigned", _opened == [manager.registry.mission("build_network.switch").scene]
		and manager.play_mode == "free_play" and manager.return_page == "assigned" and manager.return_label == "Assigned", [_opened, manager.play_mode, manager.return_page])
	_assign([_work(7, "build_network.switch", 2.5, {"status": "done", "best_score": 90}), _work(8, "build_computer.swap_ssd", 90.0, {"status": "late"})])
	check("the menu keeps the list up to date while it's open", not account.assignments._timer.is_stopped())
	menu.queue_free()
	await process_frame
	check("and not once it's closed", account.assignments._timer.is_stopped())
	menu = await _menu()
	await _list_is_in()
	check("back from it, the page is open and has the new status", menu.page == "assigned" and menu.screen.ui_root.find_children("Status", "", true, false).all(
		func(c) -> bool: return c.find_child("Tick", true, false) != null) and manager.return_page == "", menu.page)
	menu.show_page("modes")
	await process_frame
	check("with everything done the line is gone, and the page is still in the rail", _find(menu, "AssignedLine") == null and _find(menu, "Nav_assigned") != null)
	_forget_mission(manager)
	await _ada_goes(menu)


## What each row says, and that every state of both pages fits.
func _test_assigned_pages_fit() -> void:
	var ids: Array = root.get_node("TrainingManager").registry.missions.keys()
	var note := "Play it twice, once alone and once with your partner reading the hints out loud, and be ready to say why. ".repeat(3).left(280)
	var states := {
		"one": [_work(1, ids[0])],
		"three": [_work(1, "setup_pc.connect_peripherals", -30.0, {"status": "below", "best_score": 60, "note": note, "class_name": "Advanced Placement Computer Science Principles, Period 3, with Mr. Mortensen, A101"}),
			_work(2, "build_challenges.editing_1500", 700.0, {"status": "started", "min_score": 100, "class_name": "W".repeat(80), "note": "W".repeat(280)}),
			_work(3, "build_computer.install_ram", null, {"status": "late", "best_score": 100, "min_score": 100, "note": "[b]Bold[/b]\nor not"})],
		"a hundred": range(100).map(func(i) -> Dictionary: return _work(i + 1, ids[i % ids.size()], i - 20.0, {"status": ["todo", "started", "below", "done", "late"][i % 5],
			"best_score": 60, "note": note if i % 7 == 0 else ""}))}
	var account := await _ada_has([])
	var saves := root.get_node("SaveService")
	var menu := await _menu()
	_finish(menu, "irl", 1)
	for state in states:
		_assign(states[state])
		menu.show_page("assigned")
		account.assignments._timer.timeout.emit()
		await _list_is_in()
		for offline in [false, true]:
			account.uid = "test_student_with_a_very_long_account_id" if offline else "ada"
			account.assignments._uid = account.uid
			account.assignments._failed = offline
			saves.problem = "This device can't save your game right now. Check that it has free space." if offline else ""
			for name in ["modes", "assigned"]:
				menu.show_page(name)
				await _until(func() -> bool: return name == "modes" or _find(menu, "AssignedRows").get_child_count() == states[state].size())
				for i in 3:
					await process_frame
				var out := _whats_out(menu)
				if name == "modes" and state == "one" and not offline:
					var box: Vector2 = _find(menu, "FreePlayCard").find_child("Image_mode_free_play", true, false).size
					check("  the cards' pictures keep their shape when there's room", absf(box.y / box.x - 680.0 / 860.0) < 0.03, box)
				check("%s, %s assigned%s: everything fits" % [name, state, ", offline with a note" if offline else ""], out.is_empty(), out.slice(0, 5))
				check("  and it %s when the list is from" % ("says" if offline and name == "assigned" else "doesn't say"),
					_label_text(menu, "DueChecked").begins_with("Last checked ") == (offline and name == "assigned"), _label_text(menu, "DueChecked"))
		account.uid = "ada"
		account.assignments._uid = "ada"
		account.assignments._failed = false
		saves.problem = ""
		if state == "three":
			menu.show_page("assigned")
			for i in 3:
				await process_frame
			var said: Array = menu.screen.ui_root.find_children("AssignedCard_*", "", true, false).map(func(c) -> Array:
				return c.find_children("*", "Label", true, false).map(func(l) -> String: return l.text))
			check("a row says what, when, whose, why, how it's going and the scores", said[0].slice(4) == ["Below 80: try again", "Best score 60", "Needs 80", "Try again  ›"]
				and said[0][0] == "Connect the monitor, keyboard and mouse" and said[0][1].begins_with("Was due ") and said[0][1].ends_with("You can still do it."), said[0])
			check("a finished one is last, and plain text stays plain", said[2].has("Done late") and said[2].has("[b]Bold[/b] or not") and said[2].has("No due date"), said[2])
	await _ada_goes(menu)


## The mouse, the wheel and coming back in a long list.
func _test_the_last_of_a_hundred_can_be_played() -> void:
	var ids: Array = root.get_node("TrainingManager").registry.missions.keys()
	var manager := root.get_node("TrainingManager")
	var lines := range(100).map(func(i) -> Dictionary: return _work(i + 1, ids[i % ids.size()], i + 1.0))
	var account := await _ada_has(lines)
	var menu := await _menu()
	menu.show_page("modes")
	await _list_is_in()
	menu.show_page("assigned")
	check("only the first rows are made at once", _find(menu, "AssignedRows").get_child_count() == 8, _find(menu, "AssignedRows").get_child_count())
	menu.show_page("modes")
	await process_frame
	await _click(menu, "Nav_assigned")
	check("the rail opens it", menu.page == "assigned", menu.page)
	await _until(func() -> bool: return menu.find_button("Assigned_100") != null)
	for i in 3:
		await process_frame
	var list := _find(menu, "TaskList") as ScrollContainer
	var turns := 0
	while list.scroll_vertical < list.get_v_scroll_bar().max_value - list.size.y - 1.0 and turns < 1000:
		menu.screen.pointer_scroll(list.get_global_rect().get_center(), 1)
		await process_frame
		turns += 1
	var last: Button = menu.find_button("Assigned_100")
	check("the wheel reaches the last one", list.get_global_rect().grow(1.0).encloses(last.get_global_rect()), [last.get_global_rect(), turns])
	check("a hundred are all there are, and nothing says otherwise", _label_text(menu, "MoreAssigned") == "")
	_assign(lines + [_work(101, ids[0], 500.0)])
	account.assignments._timer.timeout.emit()
	await _list_is_in()
	check("with more than that, the end of the list says so", _label_text(menu, "MoreAssigned") == "Only the first 100 are shown."
		and _find(menu, "MoreAssigned").get_global_rect().position.y > menu.find_button("Assigned_100").get_global_rect().end.y, _label_text(menu, "MoreAssigned"))
	_assign(lines)
	account.assignments._timer.timeout.emit()
	await _list_is_in()
	# News while reading: the list stays where it is.
	var at := list.scroll_vertical
	var rows := _find(menu, "AssignedRows").get_children()
	lines[0].status = "done"
	account.assignments._timer.timeout.emit()
	await _until(func() -> bool: return account.assignments.items[-1].status == "done")
	for i in 4:
		await process_frame
	list = _find(menu, "TaskList") as ScrollContainer
	check("the list drawn again stays where it was", absi(list.scroll_vertical - at) <= 200, [at, list.scroll_vertical])
	var now := _find(menu, "AssignedRows").get_children()
	check("only the row that changed is made again, and it goes to the end", now.size() == 100 and now.filter(func(r) -> bool: return not r in rows).size() == 1
		and now[99].name == "AssignedCard_1", [now.size(), now.filter(func(r) -> bool: return not r in rows).size()])
	_opened.clear()
	await _click(menu, "Assigned_100")
	check("a click starts it", _opened == [manager.registry.mission(ids[99 % ids.size()]).scene], _opened)
	menu.queue_free()
	await process_frame
	menu = await _menu()
	await create_timer(0.3).timeout
	list = _find(menu, "TaskList") as ScrollContainer
	last = menu.find_button("Assigned_100")
	check("back from it, the page is at the same row", menu.page == "assigned" and last != null and list.get_global_rect().intersects(last.get_global_rect()),
		last.get_global_rect() if last else null)
	_forget_mission(manager)
	await _ada_goes(menu)


## News that comes while a button is held waits: the press still counts.
func _test_news_does_not_take_a_press_away() -> void:
	var manager := root.get_node("TrainingManager")
	var account := await _ada_has([_work(1, "build_network.switch"), _work(2, "build_computer.swap_ssd", 90.0)])
	for spec in [["assigned", "Assigned_1"], ["modes", "AssignedStart"]]:
		_assign([_work(1, "build_network.switch"), _work(2, "build_computer.swap_ssd", 90.0)])
		var menu := await _menu()
		menu.show_page(spec[0])
		await _list_is_in()
		while not menu.screen.takes_clicks():
			await process_frame
		_opened.clear()
		var at: Vector2 = menu.find_button(spec[1]).get_global_rect().get_center()
		menu.screen.pointer_move(at)
		menu.screen.pointer_button(at, true)
		_assign([_work(1, "build_network.switch", 50.0, {"status": "started", "min_score": 60, "note": "New"}), _work(2, "build_computer.swap_ssd", 90.0)])
		account.assignments._timer.timeout.emit()
		await _list_is_in()
		check("%s: the new list is in, and the button still held" % spec[0], account.assignments.items[0].status == "started")
		menu.screen.pointer_button(at, false)
		check("  letting go starts the mission", _opened == [manager.registry.mission("build_network.switch").scene], _opened)
		await process_frame
		await process_frame
		if spec[0] == "assigned":
			check("  and then the page has the news", _find(menu, "AssignedCard_1").find_children("*", "Label", true, false).any(func(l) -> bool: return l.text == "Started"))
		_forget_mission(manager)
		menu.queue_free()
		await process_frame
	var last := await _menu()
	await _ada_goes(last)


## Nothing of Ada's list stays on any page, the kept Free Play ones too.
func _test_signing_out_takes_the_list_away() -> void:
	var account := await _ada_has([_work(1, "build_network.switch", 5.0, {"note": "For ada"})])
	var menu := await _menu()
	menu.show_page("free_play", "computer")
	await _list_is_in()
	check("Free Play's rail has it", _find(menu, "Nav_assigned") != null)
	menu.show_page("assigned")
	await process_frame
	account.sign_out()
	await process_frame
	var left := func() -> Array: return menu.screen.viewport.find_children("*", "Label", true, false).filter(func(l) -> bool:
		return l.is_visible_in_tree() and (l.text.contains("ada") or l.text.contains("Add a switch")))
	check("signed out on the page itself, it's empty at once", menu.page == "assigned" and _label_text(menu, "EmptyList") != "" and _find(menu, "Nav_assigned") == null
		and left.call().is_empty(), left.call())
	menu.show_page("free_play", "computer")
	await process_frame
	check("a kept page has lost its Assigned too", _find(menu, "Nav_assigned") == null)
	menu.show_page("modes")
	await process_frame
	check("and so has Choose how to play", _find(menu, "AssignedLine") == null)
	await _ada_goes(menu)


# --- signing in with the normal OCS account ---------------------------------------

## A learner whose login ran out: `ocs_uid` is "" for an account made for OCS VR alone.
func _ran_out(account: Node, uid: String, ocs_uid: String, shown_name: String) -> void:
	account.uid = uid
	account.ocs_uid = ocs_uid
	account.display_name = shown_name
	account.api.token = ""
	account.changed.emit()


## What's wrong with the page's size: off the panel, or a button off the glass.
func _off_the_panel(menu: Node3D) -> Array:
	for i in 4:
		await process_frame
	var out := []
	var glass := Rect2(Vector2.ZERO, menu.screen.viewport.size).grow(-MenuTheme.SPACE_XL + 1)
	for control in menu.screen.ui_root.find_children("*", "Button", true, false) + menu.screen.ui_root.find_children("*", "Label", true, false) + menu.screen.ui_root.find_children("*", "LineEdit", true, false):
		if not glass.encloses(control.get_global_rect()):
			out.append("%s: %s" % [control.name, control.get_global_rect()])
	return out


## Grace's login was for an account made for OCS VR alone. She's told which one
## to use now, calmly, wherever she'd sign in.
func _test_an_old_vr_account_needs_ocs() -> void:
	var account := await _login_test_setup()
	var menu := await _menu()
	menu.in_vr = true
	_ran_out(account, "hop", "", "Grace Hopper")
	menu.show_page("modes")
	check("the header says which account to use", _chip_text(menu) == "Use your OCS account", _chip_text(menu))
	for left in [false, true]:
		if left:
			account.play_locally()
		menu.show_page("home")
		var note := _label_text(menu, "AccountNote")
		check("Home asks for the OCS account and says her game is kept%s" % (", after Play locally too" if left else ""),
			menu.find_button("LoginButton").text == "Sign in with your OCS account" and note.contains("now uses your normal OCS account")
			and note.contains("Grace Hopper's game is kept on this device"), [menu.find_button("LoginButton").text, note])
		check("  not as an error", not note.contains("ran out") and _find(menu, "AccountNote").get_theme_color("font_color") == MenuTheme.TEXT, note)
		var off := await _off_the_panel(menu)
		check("  and it fits, in the headset too", off.is_empty(), off)
		menu.show_page("login")
		await process_frame
		note = _label_text(menu, "LoginNote")
		check("  the form says the same, and doesn't offer her old user ID", note.contains("now uses your normal OCS account") and note.contains("stays on this device")
			and not note.contains("ran out") and _find(menu, "UidField").text == "" and _find(menu, "Keyboard").target.name == "UidField", [note, _find(menu, "UidField").text])
	account.sign_out()
	menu.queue_free()
	await process_frame
	_login_test_files()


## Somebody's older OCS VR account has her name, so the server calls her
## ada-ocs. She only ever sees the user ID she typed.
func _test_menus_show_the_ocs_user_id() -> void:
	var account := await _login_test_setup()
	var menu := await _menu()
	menu.show_page("login")
	_menu_replies = [{"code": 200, "headers": ["Set-Cookie: jwt_python_flask=TOK; Path=/"], "body": {}},
		{"code": 200, "headers": [], "body": {"uid": "ada-ocs", "name": "Ada Lovelace", "uid_taken": true}}]
	await menu.sign_in_with("ada", "right")
	await process_frame
	check("signed in, the page names her by her OCS user ID", account.uid == "ada-ocs" and _label_text(menu, "SignedInAs") == "Signed in as Ada Lovelace (ada)", _label_text(menu, "SignedInAs"))
	check("one line says what to do about an older account with her name", _label_text(menu, "UidTaken").contains("older OCS VR account already has this user ID")
		and _label_text(menu, "UidTaken").contains("ask your teacher"), _label_text(menu, "UidTaken"))
	var off := await _off_the_panel(menu)
	check("and the page fits", off.is_empty(), off)
	account.display_name = "ada-ocs"  # the server has no name for her
	menu.show_page("login")
	check("without a name she's just her user ID", _label_text(menu, "SignedInAs") == "Signed in as ada", _label_text(menu, "SignedInAs"))
	account.uid_taken = false
	menu.show_page("login")
	check("nobody else sees that line", _find(menu, "UidTaken") == null)
	_menu_replies = [{"code": 403, "headers": [], "body": {"message": "This type of account is not allowed to do that."}}]
	menu.show_page("login")
	await process_frame
	check("an account that can't save has no line about progress to read later", not _find(menu, "OcsProgress").visible)
	_menu_replies.clear()
	account.older_uid = "ada.lovelace"
	menu.show_page("login")
	check("an older account by another name, whose game is still here, is named, for who it belongs to", _label_text(menu, "UidTaken").contains("old game of ada.lovelace is still on this device")
		and _label_text(menu, "UidTaken").contains("ask your teacher"), _label_text(menu, "UidTaken"))
	menu.show_page("home")
	check("so does Home", menu.find_button("LoginButton").text == "Your account (ada)", menu.find_button("LoginButton").text)
	menu.show_page("free_play", "computer")
	check("and the header", _chip_text(menu) == "Signed in: ada", _chip_text(menu))
	_ran_out(account, "ada-ocs", "ada", "ada-ocs")
	check("and the header when her login ran out", _chip_text(menu) == "Sign in again: ada", _chip_text(menu))
	menu.show_page("home")
	check("and Home's note", _label_text(menu, "AccountNote").begins_with("ada's sign-in ran out."), _label_text(menu, "AccountNote"))
	menu.show_page("login")
	check("and the form fills it in", _find(menu, "UidField").text == "ada", _find(menu, "UidField").text)
	account.sign_out()
	menu.queue_free()
	await process_frame
	_login_test_files()


## Everything sign_in() can answer, with the most there can be round it: the
## note of a login that ran out, and Sign out.
func _test_every_reason_fits() -> void:
	var account := await _login_test_setup()
	var menu := await _menu()
	var ok := {"code": 200, "headers": ["Set-Cookie: jwt_python_flask=TOK; Path=/"], "body": {}}
	var long := "Your account is switched off. ".repeat(40)
	var answers := [{"code": 0, "headers": [], "body": null}, {"code": 200, "headers": [], "body": null}, {"code": 200, "headers": [], "body": {}}]
	for code in [400, 401, 403, 404, 429, 500, 503]:
		answers.append({"code": code, "headers": [], "body": {}})
		answers.append({"code": code, "headers": [], "body": null})
	for words in [long, "W".repeat(900), "No\n".repeat(60)]:
		answers.append({"code": 403, "headers": [], "body": {"message": words}})
		answers.append({"code": 503, "headers": [], "body": {"message": words}})
	var said := {}
	var wrong := []
	for old in [false, true]:
		_ran_out(account, "ada", "" if old else "ada", "Ada")
		menu.show_page("login")
		for who in [[], [ok]]:
			for answer in answers:
				_menu_replies = who + [answer]
				await menu.sign_in_with("ada", "right")
				var why := _label_text(menu, "LoginProblem")
				said[why] = true
				if account.is_signed_in() or why == "" or menu.find_button("SignOutButton") == null:
					wrong.append([answer.code, why, "not refused"])
				wrong += await _off_the_panel(menu)
		await menu.sign_in_with("", "")
		said[_label_text(menu, "LoginProblem")] = true
		wrong += await _off_the_panel(menu)
	check("whatever the servers say, the form stays on the panel (%d reasons)" % said.size(), wrong.is_empty() and said.size() > 12, wrong.slice(0, 5))
	await _click(menu, "SignOutButton")
	check("signing out empties the form, after a refused sign-in too", _find(menu, "UidField").text == "" and _find(menu, "PasswordField").text == "")
	check("a server's long message is cut, and shows that it is", said.keys().any(func(t) -> bool: return t.begins_with("Your account is switched off.") and t.ends_with("...")), said.keys())
	account.sign_out()
	menu.queue_free()
	await process_frame
	_login_test_files()


## Presses the panel's own keys, as a controller does, for any text.
func _press_keys(menu: Node3D, text: String) -> void:
	for c in text:
		var letter := c.to_lower()
		if menu.find_button("Key_%d" % letter.unicode_at(0)) == null:
			await _click(menu, "KeySymbols")
		if c != letter:
			await _click(menu, "KeyShift")
		await _click(menu, "KeySpace" if c == " " else "Key_%d" % letter.unicode_at(0))


## The headset has only the panel's keys, so they must do for any OCS account.
func _test_the_panels_keys_type_any_password() -> void:
	var account := await _login_test_setup()
	var sent := []
	account.api.transport = func(_method: int, url: String, _headers: PackedStringArray, body: String) -> Dictionary:
		sent.append([url, body])
		return {"code": 401, "headers": PackedStringArray(), "body": {"message": "Invalid user id or password"}}
	var menu := await _menu()
	menu.show_page("login")
	for i in 3:
		await process_frame
	var uid := _find(menu, "UidField") as LineEdit
	var password := _find(menu, "PasswordField") as LineEdit
	var keyboard := _find(menu, "Keyboard")
	# The field the next key goes to is the one with the accent rim.
	var clear := func() -> bool: return keyboard.target.has_focus() and (uid.has_focus() != password.has_focus())
	check("the user ID is marked as the one being typed in", clear.call() and uid.has_focus()
		and uid.get_theme_stylebox("focus").border_color == MenuTheme.ACCENT and uid.get_theme_stylebox("normal").border_color != MenuTheme.ACCENT)
	await _press_keys(menu, "Ocs_Ada-1815")
	check("the panel's keys type a whole user ID", uid.text == "Ocs_Ada-1815", uid.text)
	menu.pointer.click_world(menu.screen.control_to_world(password))
	await process_frame
	check("pointing at the password marks that one instead", clear.call() and password.has_focus())
	var secret := "aZ09 `~!@#$%^&*()-_=+[]{}\\|;:'\",.<>/?"
	await _press_keys(menu, secret)
	check("and any password, with capitals, digits and every symbol", password.text == secret and uid.text == "Ocs_Ada-1815", password.text)
	check("which shows as dots", password.secret and password.secret_character == "\u2022", password.secret_character)
	check("the keys leave it marked", clear.call() and password.has_focus())
	await _click(menu, "SignInButton")
	await _until(func() -> bool: return _label_text(menu, "LoginProblem") != "")
	check("Sign in sends both, just as typed, and only to OCS", sent.size() == 1 and sent[0][0] == account.api.ocs_url + "/api/authenticate"
		and JSON.parse_string(sent[0][1]) == {"uid": "Ocs_Ada-1815", "password": secret}, sent.map(func(s) -> String: return s[0]))
	check("a wrong password leaves the password marked", clear.call() and password.has_focus())
	account.sign_out()
	menu.queue_free()
	await process_frame
	_login_test_files()


func _test_tab_goes_to_the_next_field() -> void:
	var window := _laptop_window()
	var account := await _login_test_setup()
	var menu := await _menu()
	await _mouse_click(menu, "LoginButton")
	for i in 3:
		await process_frame
	await _type("ada\tright")
	var uid := _find(menu, "UidField") as LineEdit
	var password := _find(menu, "PasswordField") as LineEdit
	check("Tab goes from the user ID to the password, ready to type in", [uid.text, password.text] == ["ada", "right"] and password.has_focus()
		and _find(menu, "Keyboard").target == password, [uid.text, password.text])
	await _type("\t")
	check("and round to the user ID again", uid.has_focus() and _find(menu, "Keyboard").target == uid)
	account.sign_out()
	menu.queue_free()
	root.size = window
	await process_frame
	_login_test_files()


## Everything printed, to look for a password in.
class Printed extends Logger:
	var said := ""
	func _log_message(message: String, _error: bool) -> void:
		said += message


## The nodes under `node` that hold `secret` in anything of theirs.
func _who_holds(node: Node, secret: String) -> Array:
	var holds := []
	for p in node.get_property_list():
		if p.usage & (PROPERTY_USAGE_SCRIPT_VARIABLE | PROPERTY_USAGE_STORAGE) and p.type != TYPE_OBJECT and str(node.get(p.name)).contains(secret):
			holds.append("%s.%s" % [node.name, p.name])
	for child in node.get_children(true):
		holds += _who_holds(child, secret)
	return holds


func _test_the_password_does_not_stay() -> void:
	var account := await _login_test_setup()
	var secret := "Secret-pass-1815"
	var printed := Printed.new()
	OS.add_logger(printed)
	var menu := await _menu()
	menu.show_page("login")
	await process_frame
	_find(menu, "PasswordField").text = secret
	check("(the search finds a password that's there)", not _who_holds(root, secret).is_empty())
	menu.show_page("home")
	await process_frame
	await process_frame
	var left := _who_holds(root, secret)
	menu.show_page("login")
	await process_frame
	check("leaving the page forgets the password", left.is_empty() and _find(menu, "PasswordField").text == "", left)
	_find(menu, "UidField").text = "ada"
	_find(menu, "PasswordField").text = secret
	_menu_replies = [{"code": 401, "headers": [], "body": {}}]
	await _click(menu, "SignInButton")
	await _until(func() -> bool: return not account.signing_in)
	_menu_replies = _sign_in_replies([])
	await _click(menu, "SignInButton")
	await _until(func() -> bool: return account.is_signed_in())
	for i in 3:
		await process_frame
	left = _who_holds(root, secret)
	check("signing in does too", account.is_signed_in() and left.is_empty(), left)
	account.sign_out()
	for i in 3:
		await process_frame
	check("and the form is empty after signing out", _find(menu, "PasswordField").text == "" and _find(menu, "UidField").text == "")
	OS.remove_logger(printed)
	check("it's never printed", not printed.said.contains(secret))
	var kept := Array(DirAccess.get_files_at("user://")).filter(func(f) -> bool: return FileAccess.get_file_as_bytes("user://" + f).get_string_from_ascii().contains(secret))
	check("or kept on this device", kept.is_empty(), kept)
	menu.queue_free()
	await process_frame
	_login_test_files()
