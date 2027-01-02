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
##
## "-- sign_in" takes the sign-in screens instead, signed out, refused, run out
## and signed in, with made-up servers and accounts. <name>_laptop.png is the
## window and <name>_headset.png what one eye of a Quest 3 sees of the panel.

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
			out = arg.substr(4) if arg.substr(4).is_absolute_path() else "res://" + arg.substr(4)
		else:
			pages.append(arg)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	if pages == ["sign_in"]:
		await _sign_in_shots(menu, saves, out)
		quit(0)
		return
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


## One eye of a Quest 3, standing: its pixels and how much it sees up and down.
const EYE_PIXELS := Vector2i(1680, 1760)
const EYE_FOV := 96.0
const EYE := Vector3(0, 1.6, 0)

const OK_TOKEN := {"code": 200, "headers": ["Set-Cookie: jwt_python_flask=MADEUP; Path=/"], "body": {}}
const LONG_REASON := "This account is switched off until the end of the school year, because it has not been used in a class for a long time. Ask the teacher of your class to switch it on again, or write to the people who look after the OCS website."

## What the made-up servers say next: OCS to a sign-in, and /api/id.
var _ocs_says := {}
var _id_says := {}


func _made_up_servers(_method: int, url: String, _headers: PackedStringArray, _body: String) -> Dictionary:
	var says: Dictionary = {"code": 404, "headers": [], "body": {"message": "none"}}
	if url.ends_with("/api/authenticate"):
		says = _ocs_says
	elif url.ends_with("/api/id"):
		says = _id_says
	elif url.contains("/progress"):
		says = {"code": 200, "headers": [], "body": {"summary": {"modules_completed": 4, "sessions_completed": 9}}}
	elif url.contains("/api/vr/profile"):
		says = {"code": 200, "headers": [], "body": {"learner_id": "ada", "schema_version": 2, "data": {}, "updated_at": "2026-12-26T10:00:00Z"}}
	return {"code": says.code, "headers": PackedStringArray(says.headers), "body": says.body}


func _sign_in_shots(menu: Node3D, saves: Node, out: String) -> void:
	var account := root.get_node("OcsAccount")
	account.account_path = "user://screenshot_account.cfg"
	account.api.transport = _made_up_servers
	saves.cloud.guest_path = "user://screenshot_save.json"
	saves.cloud.save_path_format = "user://screenshot_save_%s.json"
	saves.cloud.sync_path_format = "user://screenshot_sync_%s.cfg"
	account.assignments.list_path_format = "user://screenshot_assigned_%s.json"
	var eye := SubViewport.new()
	eye.size = EYE_PIXELS
	eye.world_3d = root.world_3d
	eye.msaa_3d = Viewport.MSAA_4X
	eye.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.fov = EYE_FOV
	eye.add_child(camera)
	root.add_child(eye)
	camera.look_at_from_position(EYE, menu.screen.global_position)
	camera.make_current()
	var ran_out := func(uid: String, ocs_uid: String, shown_name: String) -> void:
		menu.sign_out()
		account.uid = uid
		account.ocs_uid = ocs_uid
		account.display_name = shown_name
	var shoot := func(file: String, page: String, uid := "", password := "") -> void:
		# The headset's Home has a line about the controller too.
		for headset in [false, true]:
			menu.in_vr = headset
			if password == "" or not account.is_signed_in():
				menu.show_page(page)
			if password != "" and not account.is_signed_in():
				await process_frame
				menu.screen.ui_root.find_child("UidField", true, false).text = uid
				menu.screen.ui_root.find_child("PasswordField", true, false).text = password
				await menu.sign_in_with(uid, password)
			await create_timer(0.8).timeout
			await RenderingServer.frame_post_draw
			var image: Image = (eye if headset else root).get_texture().get_image()
			image.save_png(ProjectSettings.globalize_path("%s/%s_%s.png" % [out, file, "headset" if headset else "laptop"]))
		print("saved ", file)
	account.sign_out()
	await shoot.call("1_signed_out_home", "home")
	await shoot.call("1_signed_out_form", "login")
	_ocs_says = {"code": 401, "headers": [], "body": {"message": "Invalid user id or password"}}
	await shoot.call("2_wrong_password", "login", "ocs_ada", "secret-pass")
	_ocs_says = OK_TOKEN
	_id_says = {"code": 403, "headers": [], "body": {"message": LONG_REASON}}
	ran_out.call("ocs_ada", "ocs_ada", "Ada Example")
	await shoot.call("3_longest_message", "login", "ocs_ada", "secret-pass")
	_id_says = {"code": 200, "headers": [], "body": null}
	await shoot.call("3_longest_of_our_own", "login", "ocs_ada", "secret-pass")
	await shoot.call("4_ran_out_home", "home")
	await shoot.call("4_ran_out_form", "login")
	ran_out.call("hop", "", "Grace Example")
	await shoot.call("5_old_account_home", "home")
	await shoot.call("5_old_account_form", "login")
	await shoot.call("5_old_account_header", "modes")
	account.sign_out()
	_id_says = {"code": 200, "headers": [], "body": {"uid": "ocs_ada", "name": "Ada Example"}}
	await shoot.call("6_signed_in", "login", "ocs_ada", "secret-pass")
	await shoot.call("6_signed_in_home", "home")
	await shoot.call("6_signed_in_modes", "modes")
	account.sign_out()
	_id_says = {"code": 200, "headers": [], "body": {"uid": "ocs_ada-ocs", "name": "Ada Example", "uid_taken": true}}
	await shoot.call("7_signed_in_uid_taken", "login", "ocs_ada", "secret-pass")
	account.sign_out()
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("screenshot_"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + f))
