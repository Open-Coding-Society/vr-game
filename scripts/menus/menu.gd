extends Node3D
## The menu room: where the game starts. One big 3D screen shows one page at a
## time (Home, Log in, the mode picker, Free Play, Story Mode); the mouse or the
## controller chosen in Settings points at it.
##
## Pages are built in code from menu_theme.gd's pieces, so they all share one
## look. Every button has a name (e.g. "PlayLocallyButton"), which the tests use.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const MenuScreen3D := preload("res://scripts/ui/menu_screen_3d.gd")
const MenuPointer := preload("res://scripts/input/menu_pointer.gd")
const StoryMap := preload("res://scripts/menus/story_map.gd")
const StoryPath := preload("res://scripts/ui/story_path.gd")
const Room := preload("res://scripts/room.gd")
const Passthrough := preload("res://scripts/passthrough.gd")
const Progress := preload("res://scripts/progress/progress.gd")
const MenuBench := preload("res://scripts/menus/menu_bench.gd")
const VolumeRow := preload("res://scripts/ui/volume_row.gd")

## The page on screen ("home", "login", "modes", "coming_soon", ...).
var page := ""
## True when playing in a headset.
var in_vr := false
## The Story Mode roadmap (data/story.json).
var story = null

@onready var screen: MenuScreen3D = $MenuScreen
@onready var pointer: MenuPointer = $MenuPointer
@onready var bench: MenuBench = $Bench


func _ready() -> void:
	_follow_the_settings()
	_dress_room()
	var xr := XRServer.find_interface("OpenXR")
	in_vr = xr != null and xr.is_initialized()
	if in_vr:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		$XROrigin3D/XRCamera3D.make_current()
	else:
		$Camera3D.make_current()
		$XROrigin3D.visible = false
	pointer.use_vr(in_vr)
	apply_pointer_hand()
	apply_look()
	apply_comfort()
	apply_background()
	_listen_to_the_account()
	_listen_to_the_assignments()
	var manager_for_story := _manager()
	story = StoryMap.load_from(manager_for_story.registry if manager_for_story else null)
	for problem in story.errors:
		push_error("story.json: " + problem)
	for problem in bench.errors:
		push_error("bench.json: " + problem)
	get_viewport().size_changed.connect(place_bench)
	place_bench()
	# Back from a mission started here: reopen the page it was started from.
	var manager := _manager()
	if manager and manager.return_page != "":
		var bits: PackedStringArray = manager.return_page.split(":", true, 1)
		manager.return_scene = ""
		manager.return_page = ""
		manager.return_label = ""
		manager.play_mode = ""
		manager.story_chapter = ""
		_back_from_mission = true
		show_page(bits[0], bits[1] if bits.size() > 1 else "")
		_back_from_mission = false
		if page == "free_play":
			_back_to_task("Task_" + _last_free_play.replace(".", "_"))
		elif page == "assigned":
			_back_to_task(_last_assigned)
	else:
		show_page("home")


## Replaces the screen's page. `arg` is page-specific (e.g. which mode).
func show_page(name: String, arg := "") -> void:
	# Lining up the desk listens to the controllers only on its own page.
	_listen_for_corners(name == "desk_lineup")
	if name != "desk_lineup":
		_lineup_points.clear()
	if name != "login":
		_go_on = false  # they went somewhere else themselves
	# A reset still waiting for its second press is called off by leaving.
	if name != "settings":
		_confirm_reset = ""
		_settings_scroll = 0
	if "desk_lineup" in [name, page]:
		place_bench(name)
	if _show_kept_page(name, arg):
		_page_arg = arg
		_update_rail()
		_show_account_note()
		return
	for child in screen.ui_root.get_children():
		screen.ui_root.remove_child(child)
		child.queue_free()
	if name != page:
		screen.page_changed()
	page = name
	_page_arg = arg
	var content: Control
	match name:
		"home":
			content = _home_page()
		"login":
			content = _login_page()
		"modes":
			content = _modes_page()
		"free_play":
			content = _free_play_page(arg if arg != "" else "computer")
		"story":
			content = _story_page()
		"roadmap":
			content = _roadmap_page(arg if arg != "" else "irl")
		"assigned":
			content = _assigned_page()
		"troubleshoot":
			content = _troubleshoot_page()
		"settings":
			content = _settings_page()
		"desk_lineup":
			content = _lineup_page()
		_:
			content = _coming_soon_page(arg)
	var frame := MenuTheme.panel()
	frame.name = "Page_" + name
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if RAIL_SECTION.has(name):
		# Every page after the welcome screen: the nav rail, then the page.
		var body := HBoxContainer.new()
		body.add_theme_constant_override("separation", MenuTheme.SPACE_XL)
		body.add_child(_rail(RAIL_SECTION[name]))
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_child(content)
		frame.add_child(body)
	else:
		frame.add_child(content)
	screen.ui_root.add_child(frame)
	_show_account_note()
	# The same page with news on it is simply there: only a new one comes in.
	if not _redrawing:
		MenuTheme.page_enter(frame)


## Free Play's pages by tab: {layer, made_from}. A tab has up to 25 tiles, the
## slowest thing the menu makes, so its page stays (hidden, on a layer of its
## own) and is shown again as long as what's on it is still true.
var _kept_pages := {}


## Puts the screen on the layer `name` belongs on. True when that already holds
## the page, so there's nothing left to make.
func _show_kept_page(name: String, arg: String) -> bool:
	if name != "free_play":
		screen.show_layer(screen.base_layer)
		return false
	var tab := arg if arg != "" else "computer"
	var saves := get_node_or_null("/root/SaveService")
	var account := get_node_or_null("/root/OcsAccount")
	var made_from := [saves.profile.free_play.hash() if saves else 0, shows_rewards(), account.uid if account and account.is_signed_in() else ""]
	if not _kept_pages.has(tab):
		_kept_pages[tab] = {"layer": screen.new_layer(), "made_from": []}
	var kept: Dictionary = _kept_pages[tab]
	screen.show_layer(kept.layer)
	if kept.made_from != made_from:
		kept.made_from = made_from
		return false
	if page != name:
		screen.page_changed()
	page = name
	(screen.ui_root.find_child("TaskList", true, false) as ScrollContainer).scroll_vertical = 0
	MenuTheme.page_enter(screen.ui_root.get_child(0))
	return true


## Starts a mission from the menu. When it ends, the game comes back here and
## reopens `return_page` (e.g. "free_play:computer"); `label` names it on the
## mission's success panel. `mode` ("story" with its `chapter`, or
## "free_play") is where its result is saved (Phase 9).
func launch_task(full_id: String, return_page: String, label: String, mode := "free_play", chapter := "") -> void:
	var manager := _manager()
	if manager == null:
		return
	var mission: Dictionary = manager.registry.mission(full_id)
	if mission.is_empty():
		push_error("Menu: no mission %s" % full_id)
		return
	manager.return_scene = scene_file_path
	manager.return_page = return_page
	manager.return_label = label
	manager.play_mode = mode
	manager.story_chapter = chapter
	if mode == "free_play":
		_last_free_play = full_id
	manager.open_scene(mission.scene)


## The last mission started from Free Play. Static, so it's still here when the
## menu is opened again after the mission, and the list can go back to it.
static var _last_free_play := ""


func _back_to_task(button_name: String) -> void:
	var button := find_button(button_name)
	var list := screen.ui_root.find_child("TaskList", true, false) as ScrollContainer
	if button == null or list == null:
		return
	# The tiles' text wraps, and the rows find their places, over two frames.
	await get_tree().process_frame
	if is_instance_valid(list) and is_instance_valid(button):
		_scroll_to_middle(list, button.get_parent())


## Opens Open World (scenes/open_world/open_world.tscn). "Back to menu" there
## comes back to the mode picker.
func open_world() -> void:
	var manager := _manager()
	if manager == null:
		return
	manager.return_scene = scene_file_path
	manager.return_page = "modes"
	manager.return_label = "the menu"
	manager.play_mode = ""
	manager.story_chapter = ""
	manager.open_scene(OPEN_WORLD_SCENE)


const OPEN_WORLD_SCENE := "res://scenes/open_world/open_world.tscn"
const OnscreenKeyboard := preload("res://scripts/ui/onscreen_keyboard.gd")
const DeskAnchor := preload("res://scripts/desk_anchor.gd")


## The button named `button_name` on the current page, or null.
func find_button(button_name: String) -> Button:
	return screen.ui_root.find_child(button_name, true, false) as Button


# ---------------------------------------------------------------- pages

func _home_page() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MenuTheme.SPACE_XL + MenuTheme.SPACE_LG)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	column.add_child(MenuTheme.label("OCS VR", MenuTheme.SIZE_DISPLAY))
	column.add_child(MenuTheme.label("Learn how computers and the cloud work, with your own hands.",
		MenuTheme.SIZE_BODY + 4, MenuTheme.MUTED))
	column.add_child(_spacer(MenuTheme.SPACE_LG))
	var account := get_node_or_null("/root/OcsAccount")
	var signed_in: bool = account != null and account.is_signed_in()
	var login := MenuTheme.secondary_button("Your account (%s)" % account.shown_uid()) if signed_in else MenuTheme.primary_button(
		"Sign in with your OCS account" if account == null or account.can_sign_in_again() == "" or account.needs_ocs_account()
		else "Sign in again: " + account.can_sign_in_again())
	login.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var play := MenuTheme.primary_button("Play") if signed_in else MenuTheme.secondary_button("Play locally")
	column.add_child(_button("LoginButton", login, func(): show_page("login")))
	column.add_child(_button("PlayLocallyButton", play, play_locally))
	if signed_in:
		column.move_child(play, login.get_index())
	if in_vr:
		column.add_child(_spacer(MenuTheme.SPACE_SM))
		column.add_child(MenuTheme.label(_how_to_point(), MenuTheme.SIZE_SMALL, MenuTheme.MUTED))
	row.add_child(column)
	var hero := MenuTheme.image("home_hero", Vector2(640, 640))
	hero.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hero)
	return row


## Log in (Phase 16): the player's OCS account, the one for the OCS website.
## Signed out: its user ID and password (typed on the panel's keyboard in the
## headset, or the real one on a laptop), Sign in, or Play locally. Signed in:
## who, whether the save is in step with the account, their progress, and Sign out.
func _login_page() -> Control:
	var account := get_node_or_null("/root/OcsAccount")
	var signed_in: bool = account != null and account.is_signed_in()
	var column := _page_column("Your account" if signed_in else "Sign in", "home")
	if signed_in:
		column.add_child(_signed_in_view(account))
	else:
		column.add_child(_sign_in_form())
	return column


## The user ID last typed there, so a wrong password doesn't clear it.
var _login_uid := ""


func _sign_in_form() -> Control:
	var row := HBoxContainer.new()
	row.name = "SignInForm"
	row.add_theme_constant_override("separation", MenuTheme.SPACE_XL)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var account := get_node_or_null("/root/OcsAccount")
	var ran_out: bool = account != null and account.can_sign_in_again() != ""
	# An account made for OCS VR alone can't sign in any more: news, not a problem.
	var needs_ocs: bool = account != null and account.needs_ocs_account()
	# The OCS website quotes this first sentence, Home's button, the fields and Sign in.
	var note := MenuTheme.label("Use the same user ID and password as on the OCS website. " + (
		"OCS VR now uses your normal OCS account. Your old game stays on this device." if needs_ocs
		else "Your sign-in ran out, so sign in again to save your progress." if ran_out
		else "Your progress is then saved to your OCS account and follows you to any headset or laptop."),
		MenuTheme.SIZE_BODY, MenuTheme.WORLD_NOTE_COLOR if ran_out and not needs_ocs else MenuTheme.TEXT)
	note.name = "LoginNote"
	form.add_child(note)
	var uid_field := _field("UidField", "OCS user ID", false)
	var password_field := _field("PasswordField", "Password", true)
	form.add_child(uid_field)
	form.add_child(password_field)
	uid_field.text = _login_uid if _login_uid != "" else (account.can_sign_in_again() if ran_out and not needs_ocs else "")
	var waiting: bool = account != null and account.signing_in
	var sign_in := _button("SignInButton", MenuTheme.primary_button("Signing in..." if waiting else "Sign in"), func() -> void: sign_in_with(uid_field.text, password_field.text))
	sign_in.disabled = waiting
	sign_in.add_theme_color_override("font_disabled_color", MenuTheme.MUTED)  # "Signing in..." is there to be read
	form.add_child(sign_in)
	# Side by side, so a long message over them still leaves both on the panel.
	var others := HBoxContainer.new()
	others.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	others.add_child(_button("PlayLocallyButton", MenuTheme.secondary_button("Play locally"), play_locally))
	if ran_out:
		# So this headset stops offering them.
		others.add_child(_button("SignOutButton", MenuTheme.secondary_button("Use another account"), sign_out))
	for button in others.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_child(others)
	row.add_child(form)
	var keyboard: Node = OnscreenKeyboard.new()
	keyboard.name = "Keyboard"
	# With the user ID there already, the password is next.
	var first := password_field if uid_field.text != "" else uid_field
	keyboard.target = first
	uid_field.focus_entered.connect(func() -> void: keyboard.target = uid_field)
	# Typed again after a mistake, the password takes the place of the dots that are
	# there: every way into the field marks them all, also a click when it's in use
	# already, and after that click has placed the caret (select_all_on_focus is too early).
	password_field.focus_entered.connect(func() -> void:
		keyboard.target = password_field
		password_field.select_all.call_deferred())
	password_field.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed:
			password_field.select_all.call_deferred())
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", MenuTheme.SPACE_LG)
	side.add_child(keyboard)
	var no_account := MenuTheme.label("No OCS account yet? Make one at\npages.opencodingsociety.com/signup\nYou can also play without signing in.",
		MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
	no_account.name = "NoAccountLine"
	side.add_child(no_account)
	row.add_child(side)
	(func() -> void:
		if first.is_inside_tree():  # not when the page has changed since
			first.grab_focus()).call_deferred()
	# Enter goes on to the password, then signs in.
	uid_field.text_submitted.connect(func(_text: String) -> void: password_field.edit())
	password_field.text_submitted.connect(func(_text: String) -> void: sign_in_with(uid_field.text, password_field.text))
	return row


func _field(field_name: String, hint: String, secret: bool) -> LineEdit:
	var field := LineEdit.new()
	field.name = field_name
	field.placeholder_text = hint
	field.secret = secret
	field.keep_editing_on_text_submit = true  # Enter doesn't put it down
	field.custom_minimum_size = Vector2(0, MenuTheme.BUTTON_HEIGHT_SMALL)
	field.add_theme_font_size_override("font_size", MenuTheme.SIZE_BODY)
	field.add_theme_color_override("font_color", MenuTheme.TEXT)
	field.add_theme_color_override("font_placeholder_color", MenuTheme.MUTED)
	field.add_theme_stylebox_override("normal", MenuTheme.box(MenuTheme.SURFACE, MenuTheme.BORDER, MenuTheme.RADIUS_SM, MenuTheme.SPACE_SM))
	field.add_theme_stylebox_override("focus", MenuTheme.box(MenuTheme.SURFACE_HOVER, MenuTheme.ACCENT, MenuTheme.RADIUS_SM, MenuTheme.SPACE_SM))
	return field


## Signs in with what was typed; the page then shows the account, or why not.
## The button says so while the server is asked, and can't be pressed again. A
## refusal can come late, so it only changes the message and the button: what
## was typed meanwhile stays. On another page it isn't said at all.
func sign_in_with(uid_text: String, password_text: String) -> void:
	var account := get_node_or_null("/root/OcsAccount")
	if account == null or account.signing_in:
		return
	_login_uid = uid_text.strip_edges()
	_say_signing_in(true)
	var form := screen.ui_root.find_child("SignInForm", true, false)
	_go_on = true
	var why: String = await account.sign_in(uid_text, password_text)
	if why == "":
		_login_uid = ""
	else:
		_go_on = false
	if not is_inside_tree() or page != "login":
		return
	if account.is_signed_in():
		show_page("login")
		return
	_say_signing_in(false)
	if not is_instance_valid(form) or not form.is_inside_tree():
		return  # they left the page, and came back to a new one
	if why != "":
		var problem := MenuTheme.label(_cut(why), MenuTheme.SIZE_SMALL, MenuTheme.WORLD_NOTE_COLOR)
		problem.name = "LoginProblem"
		problem.max_lines_visible = PROBLEM_LINES
		find_button("SignInButton").add_sibling(problem)
	var password_field := form.find_child("PasswordField", true, false) as LineEdit
	if password_text != "" and password_field.text == password_text:
		password_field.edit()
		password_field.select_all()  # the next key starts it again


## A reason in a server's own words can be any length: this much of it is shown,
## in this many lines at most, so the buttons under it stay on the panel.
const PROBLEM_LETTERS := 200
const PROBLEM_LINES := 5


func _cut(text: String) -> String:
	text = " ".join(text.split("\n", false))
	return text if text.length() <= PROBLEM_LETTERS else text.left(PROBLEM_LETTERS).strip_edges() + "..."


## The Sign in button while the server is asked, and after. The last reason goes
## as it's asked again.
func _say_signing_in(waiting: bool) -> void:
	var old := screen.ui_root.find_child("LoginProblem", true, false)
	if old:
		old.get_parent().remove_child(old)
		old.queue_free()
	var button := find_button("SignInButton")
	if button:
		button.text = "Signing in..." if waiting else "Sign in"
		button.disabled = waiting


# ------------------------------------------- the account and the saved game

## What the page was opened with, so it can be drawn again.
var _page_arg := ""


## The account's save can come in, a sign-in can run out, and the device can
## stop taking saves while the menu is open: the page says so, and shows it.
func _listen_to_the_account() -> void:
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		saves.profile_loaded.connect(_on_profile_loaded)
		saves.problem_changed.connect(func(_why: String) -> void: _show_account_note())
		if saves.cloud:
			saves.cloud.synced.connect(_on_synced)
	var account := get_node_or_null("/root/OcsAccount")
	if account:
		account.changed.connect(_on_account_changed)


## Another save is in use (the account's came in, or somebody signed in or
## out): a page that shows progress is drawn again. Its settings apply too
## (_follow_the_settings: a loaded save is also a changed one).
func _on_profile_loaded() -> void:
	if page in ["modes", "free_play", "story", "roadmap", "settings"]:
		_draw_again()


func _draw_again() -> void:
	_remember_settings_scroll()
	var list := screen.ui_root.find_child("TaskList", true, false) as ScrollContainer
	var at := list.scroll_vertical if list else 0
	_rows_above = floori(at / float(ROW_LEAST))
	show_page(page, _page_arg)
	_rows_above = 0
	list = screen.ui_root.find_child("TaskList", true, false) as ScrollContainer
	if list and at > 0:
		await get_tree().process_frame
		if is_instance_valid(list):
			list.scroll_vertical = at


## Home's and the Sign in page's button (Play, when signed in): this is the only
## way into the save of playing without an account, whoever's was open here.
func play_locally() -> void:
	_login_uid = ""  # the next player starts with an empty form
	var account := get_node_or_null("/root/OcsAccount")
	if account:
		account.play_locally()
	show_page("modes")


## Somebody signed in or out, or their login ran out while a page says who's
## playing: it's drawn again. (Not the Sign in form: somebody is typing in it.)
func _on_account_changed() -> void:
	for kept in _kept_pages.values():
		kept.made_from = []
	if page != "login" or screen.ui_root.find_child("SignedIn", true, false):
		if page == "home" or page == "login" or get_node("/root/OcsAccount").ran_out():
			_draw_again()
			return
	_show_account_note()


## Somebody has just signed in on this page: once their game is here too, it goes
## on to Choose how to play by itself.
var _go_on := false


## The first sync can end after the page was drawn. After a sign-in, a good one
## goes on to Choose how to play. When something is wrong, or there's a line about
## an older account to read, the account's page stays, with its Play button.
func _on_synced(ok: bool, message: String) -> void:
	var line := screen.ui_root.find_child("SyncStatus", true, false) as Label
	if line:
		line.text = message
	var account := get_node_or_null("/root/OcsAccount")
	if _go_on and page == "login" and account and account.is_signed_in():
		_go_on = false
		if ok and not account.uid_taken and account.older_uid == "":
			show_page("modes")


## One line for something the player should know wherever they are: the device
## can't save, or (on Home) their sign-in ran out. Under the page's header, or
## Home's buttons.
func _show_account_note() -> void:
	var old := screen.ui_root.find_child("AccountNote", true, false)
	if old:
		old.get_parent().remove_child(old)
		old.queue_free()
	var saves := get_node_or_null("/root/SaveService")
	var account := get_node_or_null("/root/OcsAccount")
	var text: String = saves.problem if saves else ""
	if text == "" and page == "home" and account and account.can_sign_in_again() != "":
		text = ("OCS VR now uses your normal OCS account. %s's game is kept on this device. Sign in with your OCS account." if account.needs_ocs_account()
			else "%s's sign-in ran out. Their game is kept on this device until they sign in again.") % _name_to_show(account)
	if text == "":
		return
	var beside := find_button("PlayLocallyButton") if page == "home" else find_button("BackButton")
	if beside == null:
		return
	var is_news: bool = (saves == null or saves.problem == "") and account.needs_ocs_account()
	var note := MenuTheme.label(text, MenuTheme.SIZE_SMALL, MenuTheme.TEXT if is_news else MenuTheme.WORLD_NOTE_COLOR)
	note.name = "AccountNote"
	# Home: after the last button (signed in, that's your account's). Other
	# pages: after the header row.
	if page == "home" and find_button("LoginButton").get_index() > beside.get_index():
		beside = find_button("LoginButton")
	var row: Node = beside if page == "home" else beside.get_parent()
	row.add_sibling(note)


## Whose game it is, signed in or with a login that ran out. An account without a
## name goes by its user ID, and then it's the one they know.
func _name_to_show(account: Node) -> String:
	var id: String = account.uid if account.uid != "" else account.last_uid
	var known: String = account.display_name if account.uid != "" else account.last_name
	if known not in ["", id]:
		return known
	return account.shown_uid() if account.is_signed_in() else account.can_sign_in_again()


func _signed_in_view(account: Node) -> Control:
	var view := VBoxContainer.new()
	view.name = "SignedIn"
	view.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var known := _name_to_show(account)
	var who := MenuTheme.label("Signed in as " + (known if known == account.shown_uid() else "%s (%s)" % [known, account.shown_uid()]), MenuTheme.SIZE_HEADING)
	who.name = "SignedInAs"
	view.add_child(who)
	if account.uid_taken or account.older_uid != "":
		var taken := MenuTheme.label("An older OCS VR account already has this user ID. If it was yours, ask your teacher to move its scores to this one." if account.uid_taken
			else "The old game of %s is still on this device. If it was yours, ask your teacher to move it to this account." % account.older_uid.left(40),
			MenuTheme.SIZE_SMALL, MenuTheme.WORLD_NOTE_COLOR)
		taken.name = "UidTaken"
		view.add_child(taken)
	var saves := get_node_or_null("/root/SaveService")
	var sync_line := MenuTheme.label(saves.cloud.status if saves and saves.cloud and saves.cloud.status != "" else "Checking your saved game...",
		MenuTheme.SIZE_BODY, MenuTheme.MUTED)
	sync_line.name = "SyncStatus"
	sync_line.max_lines_visible = PROBLEM_LINES  # it can hold a server's own words
	view.add_child(sync_line)
	var progress := MenuTheme.label("Checking your progress...", MenuTheme.SIZE_BODY, MenuTheme.MUTED)
	progress.name = "OcsProgress"
	view.add_child(progress)
	_fill_progress(progress, account)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var play := _button("PlayButton", MenuTheme.primary_button("Play"), func(): show_page("modes"))
	play.custom_minimum_size = Vector2(320, MenuTheme.BUTTON_HEIGHT)
	buttons.add_child(play)
	var out := _button("SignOutButton", MenuTheme.secondary_button("Sign out"), sign_out)
	out.custom_minimum_size = Vector2(320, MenuTheme.BUTTON_HEIGHT)
	buttons.add_child(out)
	view.add_child(buttons)
	return view


## The account's progress from the training API (GET /api/learners/<uid>/progress).
func _fill_progress(line: Label, account: Node) -> void:
	var report: Dictionary = await account.api.get_progress(account.uid)
	if not is_instance_valid(line):
		return
	if int(report.get("code", 0)) == 403:
		line.hide()  # nothing is kept for this account, and the line above says so
		return
	if report.has("error"):
		line.text = "Your progress can't be read right now."
		return
	var summary: Dictionary = report.get("summary", {})
	line.text = "Your progress: %d lessons completed, %d runs saved." % [int(summary.get("modules_completed", 0)),
		int(summary.get("sessions_completed", summary.get("sessions_started", 0)))]


func sign_out() -> void:
	_login_uid = ""  # the next player starts with an empty form
	var account := get_node_or_null("/root/OcsAccount")
	var shown := screen.ui_root.get_child(0) if page == "login" and screen.ui_root.get_child_count() > 0 else null
	if account:
		account.sign_out()
	# The account's page draws itself again as they're signed out.
	if shown == null or not is_instance_valid(shown) or shown.get_parent() == screen.ui_root:
		show_page("login")


## On the Log in page a laptop's real keyboard types into the panel's fields.
func _input(event: InputEvent) -> void:
	if page == "login" and event is InputEventKey and screen and screen.viewport:
		screen.viewport.push_input(event, true)
		get_viewport().set_input_as_handled()


func _modes_page() -> Control:
	var column := _page_column("Choose how to play", "home")
	var next := next_story_step()
	if not next.is_empty():
		var go_on := _button("ContinueButton", MenuTheme.primary_button("Continue: " + next.task.title),
			func(): open_finale(next.task.scene, next.back_to) if next.task.has("scene") else play_step(next.chapter, next.task))
		go_on.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		column.add_child(go_on)
	var assigned := _assigned_line(next.is_empty())
	var start := first_story_step()
	if not start.is_empty() and assigned == null:
		column.add_child(_start_line(start))
		column.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	if assigned:
		column.add_child(assigned)
		if not next.is_empty():
			column.find_child("ContinueButton", false, false).custom_minimum_size.y = MenuTheme.BUTTON_HEIGHT_SMALL
		column.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var cards := HBoxContainer.new()
	cards.name = "ModeCards"
	cards.add_theme_constant_override("separation", MenuTheme.SPACE_LG)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards.add_child(_card("FreePlayCard", "mode_free_play", "Free Play",
		"Pick any lesson to practice, in any order.", [], func(): show_page("free_play", "computer")))
	cards.add_child(_card("StoryCard", "mode_story", "Story Mode",
		"Learn step by step: every lesson, in order.", [],
		func(): show_page("story"), "Open" if start.is_empty() else "Start here"))
	cards.add_child(_card("OpenWorldCard", "mode_open_world", "Open World",
		"Build anything you like. No lessons, no score.", [], open_world))
	cards.add_child(_card("TroubleshootCard", "mode_troubleshoot", "Troubleshoot",
		"Find and fix a secret fault against the clock.", [], func(): show_page("troubleshoot")))
	column.add_child(cards)
	cards.resized.connect(_fit_cards.bind(cards))
	return column


## A mode picture's height for its width (they're 860 x 680).
const CARD_SHAPE := 680.0 / 860.0


## Where somebody new to Story Mode starts: {chapter, act, task}, or {} once they
## have finished a step of it (Continue is there from then on).
func first_story_step() -> Dictionary:
	if Progress.last_chapter(_profile()) != "" or story.chapters.is_empty():
		return {}
	var chapter: Dictionary = story.chapters[0]
	var states: Dictionary = story.states(chapter.id, _story_done(chapter.id))
	for act in chapter.acts:
		for task in act.tasks:
			if states[task.id] == StoryMap.NEXT:
				return {"chapter": chapter, "act": act, "task": task}
	return {}


## Choose how to play, for a new player: one line on where to start, in the place
## Continue has later, and a button that opens that lesson.
func _start_line(start: Dictionary) -> Control:
	var strip := _strip("StartLine")
	# "Act 1: Set up a pre-built PC" is just "Act 1" here, so it stays one line.
	var words := MenuTheme.label("New here? Start with Story Mode, %s, %s." % [start.chapter.title, str(start.act.title).get_slice(":", 0)], MenuTheme.SIZE_BODY)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	strip.get_child(0).add_child(words)
	var go := _button("StartHereButton", MenuTheme.primary_button("Start"), func(): play_step(start.chapter.id, start.task))
	go.custom_minimum_size = Vector2(ASSIGNED_START_WIDTH, MenuTheme.BUTTON_HEIGHT_SMALL)
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	strip.get_child(0).add_child(go)
	return strip


## A line over the cards: a glass strip with a row in it.
func _strip(strip_name: String) -> PanelContainer:
	var strip := PanelContainer.new()
	strip.name = strip_name
	var look := MenuTheme.box(MenuTheme.SURFACE, MenuTheme.BORDER, MenuTheme.RADIUS, MenuTheme.SPACE_SM)
	look.content_margin_left = MenuTheme.SPACE_LG
	strip.add_theme_stylebox_override("panel", look)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	strip.add_child(row)
	return strip


## The lines over the cards (Continue, where to start, what's assigned, a note about the account)
## take their room: the pictures are then as tall as leaves everything on the
## cards inside them, all alike.
func _fit_cards(cards: Control) -> void:
	# The words wrap to the cards' new width first.
	await get_tree().process_frame
	if not is_instance_valid(cards) or not cards.is_inside_tree():
		return
	var tall := float(MenuTheme.CARD_IMAGE_HEIGHT)
	var pictures := []
	for card in cards.get_children():
		var inside := card.get_child(0) as VBoxContainer
		var picture := inside.get_child(0) as Control
		pictures.append(picture)
		var words := inside.get_combined_minimum_size().y - picture.custom_minimum_size.y
		# Four cards in a row are narrow: their pictures keep their shape too.
		tall = minf(tall, minf(card.size.y - 2.0 * MenuTheme.SPACE_MD - words, picture.size.x * CARD_SHAPE))
	for picture in pictures:
		picture.custom_minimum_size.y = maxf(0.0, floorf(tall))


# --------------------------------------------------------------- assigned missions

## The signed-in learner's assigned missions (scripts/net/assignments.gd).
func _assignments() -> Node:
	var account := get_node_or_null("/root/OcsAccount")
	return account.assignments if account else null


func _listen_to_the_assignments() -> void:
	var assignments := _assignments()
	if assignments == null:
		return
	assignments.menu_opened(self)
	assignments.changed.connect(_on_assignments_changed)
	assignments.minute.connect(_say_due_dates)
	tree_exiting.connect(func() -> void: assignments.menu_closed(self))


## The list changed while the menu is open: the rail gets its item, or loses it,
## and a page that shows the list has the news. With a button held down it waits:
## the press is for what's there now. (Not for a list that's gone: signed out.)
func _on_assignments_changed() -> void:
	if _news_waits:
		return
	while screen.is_held() and not _assignments().items.is_empty():
		_news_waits = true
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_news_waits = false
	_update_rail()
	if page == "assigned" and _update_assigned_page():
		return
	if page == "assigned" or (page == "modes" and _assignments().next_up() != _on_the_line):
		_redrawing = true
		_draw_again()
		_redrawing = false


var _news_waits := false
## The mission Choose how to play has on its line, or {}.
var _on_the_line := {}
var _redrawing := false


## The due dates on the page again: "Due in 2 hours" gets shorter.
func _say_due_dates() -> void:
	for line in screen.ui_root.find_children("Due*", "Label", true, false):
		if line.has_meta("due"):
			line.text = line.get_meta("due").call()


## A line whose words follow the clock (_say_due_dates).
func _due_label(words: Callable, size: int, color := MenuTheme.TEXT) -> Label:
	var line := MenuTheme.label(words.call(), size, color)
	line.name = "DueLine"
	line.set_meta("due", words)
	return line


## Choose how to play: the assigned mission to do next, or null for none. `main`
## makes its Start the page's main button, when Continue isn't there to be it.
func _assigned_line(main: bool) -> Control:
	var assignments := _assignments()
	var item: Dictionary = assignments.next_up() if assignments else {}
	_on_the_line = item
	if item.is_empty():
		return null
	var strip := _strip("AssignedLine")
	var row := strip.get_child(0)
	var words := _due_label(assignments.next_text.bind(item), MenuTheme.SIZE_BODY)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var text: String = assignments.say("start")
	var start := _button("AssignedStart", MenuTheme.primary_button(text) if main else MenuTheme.secondary_button(text), start_assigned.bind(item))
	start.custom_minimum_size = Vector2(ASSIGNED_START_WIDTH, MenuTheme.BUTTON_HEIGHT_SMALL)
	start.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(start)
	return strip


const ASSIGNED_START_WIDTH := 200
## A row's picture, in the shape of the task pictures (460 x 300), and the room
## on its right for the status and the scores.
const ASSIGNED_IMAGE := Vector2(214, 140)
const ASSIGNED_SIDE_WIDTH := 290


## What teachers assigned, one row each: what to do first at the top, what's
## finished at the end.
func _assigned_page() -> Control:
	var assignments := _assignments()
	var column := _page_column(assignments.say("page"), "modes")
	column.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	_say_when_checked(column)
	if assignments.items.is_empty():
		var none := MenuTheme.label(assignments.say("none"), MenuTheme.SIZE_BODY, MenuTheme.MUTED)
		none.name = "EmptyList"
		column.add_child(none)
		return column
	var scroll := MenuTheme.scroll()
	scroll.name = "TaskList"
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	# Down to where the list was, or the row they come back to, there's no waiting.
	var above := _rows_above
	if _back_from_mission:
		above = maxi(0, assignments.items.find_custom(func(i) -> bool: return _assigned_button(i) == _last_assigned))
	_place_rows(list, above + ROWS_AT_ONCE)
	list.name = "AssignedRows"
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	all.add_child(list)
	_say_if_more(all)
	scroll.add_child(all)
	column.add_child(scroll)
	_add_rows(list)
	return column


## The page as it is, with the news in it: only the rows that changed are made
## again, so the list stays where it is. False when the page has no list yet, or
## none any more.
func _update_assigned_page() -> bool:
	var scroll := screen.ui_root.find_child("TaskList", true, false)
	if scroll == null or _assignments().items.is_empty():
		return false
	_say_when_checked(scroll.get_parent())
	var list := scroll.find_child("AssignedRows", true, false)
	_say_if_more(list.get_parent())
	_place_rows(list, maxi(list.get_child_count(), ROWS_AT_ONCE))
	_add_rows(list)
	return true


## Under the last row, when there are more than the page shows.
func _say_if_more(all: Node) -> void:
	var line := all.find_child("MoreAssigned", false, false)
	if line and not _assignments().more:
		all.remove_child(line)
		line.queue_free()
	elif line == null and _assignments().more:
		line = MenuTheme.label(_assignments().say("more", {"count": _assignments().items.size()}), MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
		line.name = "MoreAssigned"
		all.add_child(line)


## Over the list, when it's from an earlier time: when, and what to do about it.
func _say_when_checked(column: Node) -> void:
	var assignments := _assignments()
	var line := column.find_child("DueChecked", false, false) as Label
	if line and not assignments.is_old():
		column.remove_child(line)
		line.queue_free()
	elif line:
		line.text = assignments.checked_text()
	elif assignments.is_old():
		line = _due_label(assignments.checked_text, MenuTheme.SIZE_SMALL, MenuTheme.WORLD_NOTE_COLOR)
		line.name = "DueChecked"
		column.add_child(line)
		var list := column.find_child("TaskList", false, false)
		if list:
			column.move_child(line, list.get_index())


## A row takes a few milliseconds to make, so a long list is made a few rows a
## frame, under the ones that show first: the headset never waits for all of it.
const ROWS_AT_ONCE := 8
const ROWS_A_FRAME := 2
## The least a row and the space under it take, to tell how many are above.
const ROW_LEAST := 200
var _rows_above := 0


## The rest of the list's rows, unless they're being made already.
func _add_rows(list: Node) -> void:
	var items: Array = _assignments().items
	if list.has_meta("adding") or list.get_child_count() >= items.size():
		return
	list.set_meta("adding", true)
	while list.get_child_count() < items.size():
		await get_tree().process_frame
		if not is_instance_valid(list) or not list.is_inside_tree():
			return
		items = _assignments().items
		for item in items.slice(list.get_child_count(), list.get_child_count() + ROWS_A_FRAME):
			list.add_child(_assigned_row(item, _assignments()))
	list.remove_meta("adding")


## Makes the list's rows the first `count` assigned missions, in order. A row that
## still says what's true is kept.
func _place_rows(list: Node, count: int) -> void:
	var assignments := _assignments()
	var items: Array = assignments.items.slice(0, count)
	var wanted := items.map(func(item) -> String: return _row_says(item, assignments))
	var there := {}
	for row in list.get_children():
		var says: String = row.get_meta("says")
		if says in wanted and not there.has(says):
			there[says] = row
		else:
			list.remove_child(row)
			row.queue_free()
	for i in items.size():
		var row: Node = there.get(wanted[i])
		if row == null:
			row = _assigned_row(items[i], assignments)
			list.add_child(row)
		there.erase(wanted[i])
		list.move_child(row, i)


## Everything a row shows that can change, apart from the due date's words.
func _row_says(item: Dictionary, assignments: Node) -> String:
	return str([item, assignments.status_text(item), assignments.action_text(item), assignments.is_waiting(item)])


## One assigned mission: its picture, name, class, due date and the teacher's
## note, then how it's going and the scores. The whole row starts it, like a
## Free Play tile.
func _assigned_row(item: Dictionary, assignments: Node) -> Control:
	var task: Dictionary = _manager().registry.mission(item.mission_id)
	var finished: bool = assignments.is_finished(item)
	var card := PanelContainer.new()
	card.name = "AssignedCard_%d" % item.id
	card.set_meta("says", _row_says(item, assignments))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.SURFACE, MenuTheme.BORDER, MenuTheme.RADIUS, MenuTheme.SPACE_MD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var picture := MenuTheme.image(task.image, ASSIGNED_IMAGE)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(picture)
	var about := VBoxContainer.new()
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	about.add_child(MenuTheme.label(assignments.title_of(item), MenuTheme.SIZE_BODY + 4))
	about.add_child(_due_label(assignments.due_text.bind(item), MenuTheme.SIZE_SMALL, MenuTheme.MUTED if finished else MenuTheme.TEXT))
	for words in [item["class_name"], item.note]:
		if words != "":
			about.add_child(MenuTheme.label(words, MenuTheme.SIZE_SMALL, MenuTheme.MUTED))
	row.add_child(about)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(ASSIGNED_SIDE_WIDTH, 0)
	side.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	var status: String = assignments.status_text(item)
	var chip := MenuTheme.done_tag(status) if finished else MenuTheme.tag(status, MenuTheme.TAG_FILL, MenuTheme.TEXT)
	chip.name = "Status"
	side.add_child(chip)
	var scores := []
	if finished and assignments.is_waiting(item):
		scores.append(assignments.say("waiting"))
	if item.best_score >= 0:
		scores.append(assignments.say("best", {"score": item.best_score}))
	if item.min_score > 0:
		scores.append(assignments.say("needed", {"score": item.min_score}))
	for words in scores:
		side.add_child(_nowrap(MenuTheme.label(words, MenuTheme.SIZE_SMALL, MenuTheme.MUTED)))
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(push)
	side.add_child(MenuTheme.link(assignments.action_text(item)))
	for part in side.get_children():
		part.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(side)
	_ignore_mouse(row)
	card.add_child(row)
	var layer := MenuTheme.click_layer(_assigned_button(item))
	layer.pressed.connect(start_assigned.bind(item))
	card.add_child(layer)
	return card


static func _assigned_button(item: Dictionary) -> String:
	return "Assigned_%d" % item.id


## Opens an assigned mission as Free Play does, and comes back to the page.
func start_assigned(item: Dictionary) -> void:
	_last_assigned = _assigned_button(item)
	launch_task(item.mission_id, "assigned", _assignments().say("page"))


## The row the last assigned mission was started from (static: see _last_free_play).
static var _last_assigned := ""


## The step Continue starts: the next one in the chapter they played last, or in
## the other one when that's finished. A finished chapter's ending comes first
## while they haven't watched it, and the whole trip after both. {chapter, task}
## (an ending is a task with a "scene", and a page to come back to), or {} for a
## new player and when all of it is done.
func next_story_step() -> Dictionary:
	var saves := get_node_or_null("/root/SaveService")
	var last: String = Progress.last_chapter(saves.profile) if saves else ""
	if last == "":
		return {}
	for id in [last] + story.chapters.map(func(c) -> String: return c.id):
		var states: Dictionary = story.states(id, _story_done(id))
		for task in story.tasks_of(id):
			if states[task.id] == StoryMap.NEXT:
				return {"chapter": id, "task": task}
		var ending: Dictionary = StoryMap.finale_of(story.chapter(id))
		if not ending.is_empty() and story.chapter_complete(id, _story_done(id)) and not saves.activity("seen").has(Progress.FINALE + id):
			return {"chapter": id, "task": ending, "back_to": "roadmap:" + id}
	var trip: Dictionary = StoryMap.finale_of(story.bridge)
	if not trip.is_empty() and not saves.activity("seen").has(Progress.FINALE + "trip"):
		return {"chapter": "bridge", "task": trip, "back_to": "story"}
	return {}


## The settings (Phase 5), each with its choices. Only settings that really
## change something are here: no hand tracking until it's built. The ones that
## work everywhere come first, so a laptop's page doesn't open greyed out. Sound
## volume is over them: a slider, with its own row (scripts/ui/volume_row.gd).
const SETTINGS := [
	{"key": "rewards", "title": "Stars and streak", "default": "show",
		"help": "Stars, act badges and the days you've played.",
		"options": [["show", "Show"], ["hide", "Hide"]]},
	{"key": "room_extras", "title": "Room extras", "default": "show",
		"help": "Things that appear around you as you finish lessons, like the PC beside this menu.",
		"options": [["show", "Show"], ["hide", "Hide"]]},
	{"key": "vibration", "title": "Vibration", "default": "on", "headset_only": true,
		"help": "The controllers tick when a part is over a slot and when it goes in.",
		"options": [["off", "Off"], ["on", "On"]]},
	{"key": "comfort", "title": "Comfort", "default": "standing", "headset_only": true,
		"help": "Seated lowers the desk by 20 cm in the headset, so everything is in reach sitting down.",
		"options": [["standing", "Standing"], ["seated", "Seated"]]},
	{"key": "desk_height", "title": "Desk height", "default": "90", "headset_only": true,
		"help": "The desk's height above your real floor.",
		"options": [["80", "80 cm"], ["90", "90 cm"], ["100", "100 cm"], ["110", "110 cm"]]},
	{"key": "pointer_hand", "title": "Menu pointer", "default": "right", "headset_only": true,
		"help": "The controller whose ray points at menus and panels in the headset.",
		"options": [["right", "Right hand"], ["left", "Left hand"]]},
	{"key": "background", "title": "Play on", "default": "real", "headset_only": true,
		"help": "Real desk shows your own room and desk through the headset's cameras (line it up below). Virtual room is the game's lab.",
		"options": [["real", "Real desk"], ["virtual", "Virtual room"]]},
	{"key": "reduce_motion", "title": "Reduce motion", "default": "off",
		"help": "Pages open and buttons react without fading, sliding or growing.",
		"options": [["off", "Off"], ["on", "On"]]},
	{"key": "reduce_transparency", "title": "Reduce transparency", "default": "off",
		"help": "Menu panels are solid instead of see-through.",
		"options": [["off", "Off"], ["on", "On"]]},
]


## The settings come from the save in use, and that can change while the menu is
## open: a learner's own save comes in after the first page, or somebody signs
## in or out. Whatever changes it, what it says applies at once.
func _follow_the_settings() -> void:
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		saves.profile_changed.connect(func() -> void:
			apply_pointer_hand()
			apply_look()
			apply_comfort()
			apply_background()
			place_bench())


## Settings > Stars and streak: whether stars, badges and days show.
func shows_rewards() -> bool:
	var saves := get_node_or_null("/root/SaveService")
	return saves == null or saves.setting("rewards", "show") == "show"


## Puts the bench beside the menu with what's finished on it, or away: with
## Room extras off, and while the desk is lined up, when it could stand right
## over the player's real desk.
func place_bench(on_page := page) -> void:
	var saves := get_node_or_null("/root/SaveService")
	if saves and saves.setting("room_extras", "show") != "show" or on_page == "desk_lineup":
		bench.visible = false
		return
	bench.refresh(func(task_id: String) -> bool:
		return saves != null and (saves.is_task_done(task_id) or saves.is_story_done("irl", task_id) or saves.is_story_done("cloud", task_id)))
	if in_vr:
		bench.place_in_vr()
	else:
		# The camera's own view for this window first: a menu that opens in a
		# narrow one hasn't got it yet.
		var session := get_node_or_null("/root/PlayerSession")
		if session:
			session.show_the_whole_desk()
		var window := get_viewport().get_visible_rect().size
		bench.place_on_laptop($Camera3D, screen.size.x / 2.0, $Camera3D.global_position.z - screen.global_position.z, window.x / window.y)


## Settings: one row per setting, its choices as buttons (the chosen one in
## the accent). Choices are saved through SaveService straight away.
func _settings_page() -> Control:
	var column := _page_column("Settings", "modes")
	column.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	# The rows scroll (Phase 9 added Progress below the settings). The
	# "Saved" note takes the place of the pressed row's help text, so nothing
	# moves, and the list keeps its scroll position as the page redraws.
	var scroll := MenuTheme.scroll()
	scroll.name = "SettingsList"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	scroll.add_child(rows)
	column.add_child(scroll)
	var saves := get_node_or_null("/root/SaveService")
	rows.add_child(VolumeRow.make(saves, get_node_or_null("/root/Sfx")))
	for s in SETTINGS:
		# A headset-only setting can't do anything on a laptop (#44): it's
		# greyed out there and says why, instead of looking like it's broken.
		var asleep: bool = s.get("headset_only", false) and not in_vr
		var row := HBoxContainer.new()
		row.name = "SettingRow_" + s.key
		row.add_theme_constant_override("separation", 20)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var heading := HBoxContainer.new()
		heading.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
		heading.add_child(_nowrap(MenuTheme.label(s.title, MenuTheme.SIZE_BODY + 4, MenuTheme.MUTED if asleep else MenuTheme.TEXT)))
		if asleep:
			var chip := MenuTheme.tag("Headset only")
			chip.name = "HeadsetOnly"
			heading.add_child(chip)
		text.add_child(heading)
		text.add_child(_help_or_saved(s.key, s.help))
		row.add_child(text)
		var chosen: String = saves.setting(s.key, s.default) if saves else s.default
		for option in s.options:
			var look: Button = MenuTheme.selected_button(option[1]) if option[0] == chosen else MenuTheme.secondary_button(option[1])
			var b := _button("Setting_%s_%s" % [s.key, option[0]], look, choose_setting.bind(s.key, option[0]))
			b.custom_minimum_size = Vector2(250 if s.options.size() <= 2 else 130, 80)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.disabled = asleep
			row.add_child(b)
		rows.add_child(row)
	rows.add_child(_lineup_row())
	rows.add_child(_reset_row())
	_just_saved = ""
	_just_saved_key = ""
	var keep := _settings_scroll
	scroll.ready.connect(func() -> void:
		await get_tree().process_frame
		if is_instance_valid(scroll):
			scroll.scroll_vertical = keep)
	return column


## A settings row's help text, or, on the row just pressed, the note saying
## what was saved: every press says so, once (#44).
func _help_or_saved(key: String, help_text: String) -> Control:
	if key == _just_saved_key and _just_saved != "":
		var note := MenuTheme.done_tag(_just_saved)
		note.name = "SavedNote"
		note.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return note
	var help := MenuTheme.label(help_text, MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return help


## Where the settings list was scrolled, kept while the page redraws.
var _settings_scroll := 0


func _remember_settings_scroll() -> void:
	var list := screen.ui_root.find_child("SettingsList", true, false) as ScrollContainer if screen else null
	_settings_scroll = list.scroll_vertical if list else 0


## What the last press did ("Saved: Comfort: Seated"), shown once as the
## page redraws, on the row with this key; "" when nothing was just saved.
var _just_saved := ""
var _just_saved_key := ""

# ---------------------------------------------------------------- real desk

## Real desk (Phase 11): the corners touched so far while lining up the desk
## (tracking space), and what the line-up page says.
var _lineup_points: Array = []
var _lineup_message := ""
## The controllers' trigger, as the line-up page listens to it, and the
## buttons that leave it.
const LINEUP_ACTIONS := ["trigger_click", "select_button"]
const LINEUP_BACK_ACTIONS := ["by_button", "menu_button"]
## The dot shown at each controller's tip while lining up: how far ahead of
## the controller (meters, along where it points). The dot's own place is what
## is saved, so it's right however the controller is held or shaped.
const DOT_AHEAD := 0.05
const DOT_RADIUS := 0.004


## Settings' "Line up my desk" row (headset only): opens the line-up page.
func _lineup_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "SettingRow_desk_lineup"
	row.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var asleep := not in_vr
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	heading.add_child(_nowrap(MenuTheme.label("Line up my desk", MenuTheme.SIZE_BODY + 4, MenuTheme.MUTED if asleep else MenuTheme.TEXT)))
	if asleep:
		var chip := MenuTheme.tag("Headset only")
		chip.name = "HeadsetOnly"
		heading.add_child(chip)
	text.add_child(heading)
	var saves := get_node_or_null("/root/SaveService")
	var lined_up: bool = saves != null and not DeskAnchor.corners(saves.setting(DeskAnchor.SETTING)).is_empty()
	text.add_child(_help_or_saved("desk_lineup", "Your desk is lined up. Do it again if you move it." if lined_up
		else "For Real desk: touch your desk's two front corners so the game sits on it."))
	row.add_child(text)
	var b := _button("LineUpDesk", MenuTheme.secondary_button("Line up again" if lined_up else "Line up"), start_desk_lineup)
	b.custom_minimum_size = Vector2(250, 80)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.disabled = asleep
	row.add_child(b)
	return row


## Opens the line-up page: touch the left front corner, then the right one.
func start_desk_lineup() -> void:
	_lineup_points.clear()
	_lineup_message = ""
	show_page("desk_lineup")


func _lineup_page() -> Control:
	var column := _page_column("Line up your desk", "settings")
	var steps := ["Put the yellow dot on the front LEFT corner of your desk, and pull the trigger.",
		"Now the front RIGHT corner, and pull the trigger."]
	var step := MenuTheme.label(steps[mini(_lineup_points.size(), 1)], MenuTheme.SIZE_HEADING)
	step.name = "LineupStep"
	step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(step)
	var progress := MenuTheme.label("Corner %d of 2" % (_lineup_points.size() + 1), MenuTheme.SIZE_BODY, MenuTheme.MUTED)
	progress.name = "LineupProgress"
	column.add_child(progress)
	if _lineup_message != "":
		var problem := MenuTheme.label(_lineup_message, MenuTheme.SIZE_BODY, MenuTheme.WORLD_NOTE_COLOR)
		problem.name = "LineupProblem"
		problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(problem)
	column.add_child(MenuTheme.label("Stand where you'll play. Real desk mode then puts every lesson on your desk.",
		MenuTheme.SIZE_SMALL, MenuTheme.MUTED))
	return column


## A touched corner (tracking space: the dot's place under the XROrigin3D).
## The second one checks and saves the desk, then goes back to Settings; a
## corner pair that isn't a desk says why and starts again. Touched right
## corner first, they're put in order: the player is in front of the desk.
func lineup_point(point: Vector3) -> void:
	_lineup_points.append(point)
	if _lineup_points.size() < 2:
		_lineup_message = ""
		show_page("desk_lineup")
		return
	var pair := DeskAnchor.in_order(_lineup_points[0], _lineup_points[1], $XROrigin3D/XRCamera3D.transform)
	var left: Vector3 = pair[0]
	var right: Vector3 = pair[1]
	var why := DeskAnchor.problem(left, right)
	_lineup_points.clear()
	if why != "":
		_lineup_message = why
		show_page("desk_lineup")
		return
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		saves.set_setting(DeskAnchor.SETTING, DeskAnchor.to_setting(left, right))
	var narrow := DeskAnchor.note(left, right)
	_just_saved = "Desk lined up" + (". " + narrow if narrow != "" else "")
	_just_saved_key = "desk_lineup"
	show_page("settings")


func _listen_for_corners(on: bool) -> void:
	for hand in [get_node_or_null("XROrigin3D/LeftHand"), get_node_or_null("XROrigin3D/RightHand")]:
		var c := hand as XRController3D
		if c == null:
			continue
		for conn in c.button_pressed.get_connections():
			if conn.callable.get_method() == "_on_corner_pressed":
				c.button_pressed.disconnect(conn.callable)
		if on or c.has_node("CornerDot"):
			_corner_dot(c).visible = on
		if on:
			c.button_pressed.connect(_on_corner_pressed.bind(c))


## The dot at a controller's tip, made the first time it's needed. It shows
## through the desk, so it can be seen on the corner itself, and it isn't the
## pointer ray's blue, which runs through it.
func _corner_dot(hand: XRController3D) -> Node3D:
	var dot := hand.get_node_or_null("CornerDot") as MeshInstance3D
	if dot:
		return dot
	dot = MeshInstance3D.new()
	dot.name = "CornerDot"
	var ball := SphereMesh.new()
	ball.radius = DOT_RADIUS
	ball.height = DOT_RADIUS * 2.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = true
	mat.albedo_color = MenuTheme.WORLD_NOTE_COLOR
	ball.material = mat
	dot.mesh = ball
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dot.position = Vector3(0, 0, -DOT_AHEAD)
	hand.add_child(dot)
	return dot


## A trigger pull takes the corner under that controller's dot, unless it's
## pointing at the page: then it's a click there (Back, the rail).
func _on_corner_pressed(action: String, hand: XRController3D) -> void:
	if page != "desk_lineup":
		return
	if action in LINEUP_BACK_ACTIONS:
		show_page("settings")
	elif action in LINEUP_ACTIONS and not pointer.is_on_screen(hand):
		lineup_point($XROrigin3D.global_transform.affine_inverse() * _corner_dot(hand).global_position)


## The reset waiting for its second press ("story" or "free_play"), or "", and
## when it was asked for.
var _confirm_reset := ""
var _confirm_ms := 0
## "Press again" comes up right under the pointer, so a double click would press
## it: the second press only counts after this long (milliseconds).
const RESET_WAIT_MS := 700

## Settings' Progress row (Phase 9): reset Story progress or Free Play scores,
## each on its own. The first press asks ("Press again"), the second one resets,
## so a stray click or a double click can't wipe anything.
const RESETS := [["story", "Reset Story", "Story progress"], ["free_play", "Reset Free Play", "Free Play scores"]]


func _reset_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "SettingRow_progress"
	row.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(_nowrap(MenuTheme.label("Progress", MenuTheme.SIZE_BODY + 4)))
	# Short enough for two lines either way, so the row keeps its height.
	var asked: Array = RESETS.filter(func(r) -> bool: return r[0] == _confirm_reset)
	if asked.is_empty():
		text.add_child(_help_or_saved("progress", "Start Story Mode or Free Play over. Each one asks first."))
	else:
		text.add_child(MenuTheme.label("Press again to reset your %s. This can't be undone." % asked[0][2], MenuTheme.SIZE_SMALL, MenuTheme.WORLD_NOTE_COLOR))
	row.add_child(text)
	for r in RESETS:
		var asking: bool = _confirm_reset == r[0]
		var look: Button = MenuTheme.primary_button("Press again") if asking else MenuTheme.secondary_button(r[1])
		var b := _button("Reset_" + r[0], look, press_reset.bind(r[0]))
		b.custom_minimum_size = Vector2(RESET_WIDTH, 80)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	return row


## Wide enough for "Reset Free Play", so the buttons don't move when one asks.
const RESET_WIDTH := 320


## A press on a reset button: the first asks, the second resets that mode only.
func press_reset(which: String) -> void:
	_remember_settings_scroll()
	if _confirm_reset != which:
		_confirm_reset = which
		_confirm_ms = Time.get_ticks_msec()
		show_page("settings")
		return
	if Time.get_ticks_msec() - _confirm_ms < RESET_WAIT_MS:
		return
	_confirm_reset = ""
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		if which == "story":
			saves.reset_story()
		else:
			saves.reset_free_play()
	for r in RESETS:
		if r[0] == which:
			_just_saved = "%s reset" % r[2]
			_just_saved_key = "progress"
	show_page("settings")


## Saves a setting, and shows the page again with it chosen.
func choose_setting(key: String, value: String) -> void:
	_confirm_reset = ""
	_remember_settings_scroll()
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		saves.set_setting(key, value)  # which applies it (_follow_the_settings)
	for s in SETTINGS:
		if s.key == key:
			for option in s.options:
				if option[0] == value:
					_just_saved = "Saved: %s: %s" % [s.title, option[1]]
					_just_saved_key = key
	show_page("settings")


## Applies Comfort here in the menu room too, as room.gd does in a mission:
## seated raises the player's origin, which brings everything down to them.
func apply_comfort() -> void:
	var saves := get_node_or_null("/root/SaveService")
	var seated: bool = saves != null and saves.setting("comfort", "standing") == "seated"
	$XROrigin3D.position.y = Room.SEATED_LOWER if seated else 0.0


## Applies Background: the real room through the headset's cameras, or the
## virtual menu room (scripts/passthrough.gd). On a laptop it's always the
## virtual room.
func apply_background() -> void:
	Passthrough.use_real_room(in_vr and Passthrough.wanted(get_tree()), get_viewport(), $WorldEnvironment, virtual_room())


## The menu room's floor and ring, which hide over the real room.
func virtual_room() -> Array:
	return [$Floor, $StandRing]


## Applies "Reduce motion" and "Reduce transparency" to the menu theme, which
## every menu screen and panel builds from (MenuTheme.reduce_motion and the
## solid fallback, MenuTheme.solid).
func apply_look() -> void:
	var saves := get_node_or_null("/root/SaveService")
	MenuTheme.reduce_motion = saves != null and saves.setting("reduce_motion", "off") == "on"
	MenuTheme.set_solid(saves != null and saves.setting("reduce_transparency", "off") == "on", get_tree())


## Points the menu with the controller the "pointer_hand" setting names.
func apply_pointer_hand() -> void:
	var saves := get_node_or_null("/root/SaveService")
	var side: String = saves.setting("pointer_hand", "right") if saves else "right"
	pointer.set_hand($XROrigin3D/LeftHand if side == "left" else $XROrigin3D/RightHand)


func _free_play_page(category: String) -> Control:
	var column := _page_column("Free Play", "modes")
	# Closer together than other pages, so the first row of tiles shows whole.
	column.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	for tab in [["computer", "Computer"], ["cloud", "Cloud"]]:
		var look: Button = MenuTheme.selected_button(tab[1]) if tab[0] == category else MenuTheme.secondary_button(tab[1])
		var b := _button("Tab" + tab[1], look, func(): show_page("free_play", tab[0]))
		b.custom_minimum_size = MenuTheme.TAB_SIZE
		b.add_theme_font_size_override("font_size", MenuTheme.SIZE_LABEL)
		tabs.add_child(b)
	column.add_child(tabs)
	var manager := _manager()
	var tasks: Array = manager.registry.missions_in(category) if manager else []
	if tasks.is_empty():
		var empty := MenuTheme.label("No %s lessons yet." % category.capitalize(),
			MenuTheme.SIZE_BODY, MenuTheme.MUTED)
		empty.name = "EmptyList"
		column.add_child(empty)
		return column
	var scroll := MenuTheme.scroll()
	scroll.name = "TaskList"
	var grid := GridContainer.new()
	grid.columns = MenuTheme.TASK_COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", MenuTheme.SPACE_MD)
	grid.add_theme_constant_override("v_separation", MenuTheme.SPACE_MD)
	for task in tasks:
		grid.add_child(_task_row(task, "free_play:" + category))
	scroll.add_child(grid)
	column.add_child(scroll)
	return column


## One task tile: image, title, chips (topic, difficulty), the best score
## when it's done, then Done with a tick and "Start ›". A clear layer on top ("Task_<id>")
## makes the whole tile one target, and the tile grows a little while it's
## pointed at.
func _task_row(task: Dictionary, return_page: String, label := "Free Play") -> Control:
	var card := PanelContainer.new()
	card.name = "TaskCard_" + task.full_id.replace(".", "_")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", MenuTheme.box(MenuTheme.SURFACE, MenuTheme.BORDER, MenuTheme.RADIUS, MenuTheme.SPACE_MD))
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	inside.add_child(MenuTheme.image(task.image, Vector2(0, MenuTheme.TASK_IMAGE_HEIGHT)))
	var title := MenuTheme.label(task.title.strip_edges(), MenuTheme.SIZE_BODY)
	inside.add_child(title)
	if task.description != "":
		inside.add_child(MenuTheme.label(task.description, MenuTheme.SIZE_SMALL, MenuTheme.MUTED))
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", MenuTheme.SPACE_XS)
	tags.add_theme_constant_override("v_separation", MenuTheme.SPACE_XS)
	for t in [task.topic, task.difficulty, "Practice" if task.practice else ""]:
		if t != "":
			var chip := MenuTheme.tag(t)
			chip.get_child(0).add_theme_font_size_override("font_size", MenuTheme.SIZE_CAPTION)
			tags.add_child(chip)
	inside.add_child(tags)
	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inside.add_child(push)
	# The best score has a line of its own, so the bottom row stays narrow
	# enough for three finished tiles to sit side by side.
	var saves := get_node_or_null("/root/SaveService")
	var progress: Dictionary = saves.task_progress(task.full_id) if saves else {}
	if not progress.is_empty():
		var best := MenuTheme.label("Best score %d" % progress.best_score, MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
		best.name = "BestScore"
		best.autowrap_mode = TextServer.AUTOWRAP_OFF
		best.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var score := HBoxContainer.new()
		score.add_child(best)
		if shows_rewards():
			score.add_child(MenuTheme.star_row(Progress.stars(progress)))
		inside.add_child(score)
		if task.category == "troubleshoot" and int(progress.get("best_time_s", 0)) > 0:
			var fastest := MenuTheme.label("Best time %d:%02d" % [progress.best_time_s / 60, progress.best_time_s % 60],
				MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
			fastest.name = "BestTime"
			inside.add_child(fastest)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
	if not progress.is_empty():
		var done := MenuTheme.done_tag("Done")
		done.name = "DoneTag"
		bottom.add_child(done)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(gap)
	bottom.add_child(MenuTheme.link("Start"))
	inside.add_child(bottom)
	_ignore_mouse(inside)
	card.add_child(inside)
	var layer := MenuTheme.click_layer("Task_" + task.full_id.replace(".", "_"))
	layer.pressed.connect(func(): launch_task(task.full_id, return_page, label))
	MenuTheme.lift_on_hover(card, layer)
	card.add_child(layer)
	return card


## Troubleshooting: a working PC or network gets one secret fault (scripts/
## troubleshoot/). One tile per round, from the registry's "troubleshoot"
## list, and Surprise me, which picks the round too. Results are kept like
## Free Play's, with the best time on the tile.
func _troubleshoot_page() -> Control:
	var column := _page_column("Troubleshooting", "modes")
	column.add_child(MenuTheme.label("Each round starts from something that works, with one thing secretly broken. Test it, find the fault and fix it: the faster, the more points.",
		MenuTheme.SIZE_BODY, MenuTheme.MUTED))
	var manager := _manager()
	var rounds: Array = manager.registry.missions_in("troubleshoot") if manager else []
	var grid := GridContainer.new()
	grid.columns = MenuTheme.TASK_COLUMNS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", MenuTheme.SPACE_MD)
	for task in rounds:
		grid.add_child(_task_row(task, "troubleshoot", "Troubleshooting"))
	if not rounds.is_empty():
		var surprise := _button("SurpriseButton", MenuTheme.primary_button("Surprise me"),
			func(): launch_task(rounds.pick_random().full_id, "troubleshoot", "Troubleshooting"))
		surprise.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(surprise)
	column.add_child(grid)
	return column


func _story_page() -> Control:
	var column := _page_column("Story Mode", "modes")
	# Closer together than other pages: the badges need the room.
	column.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", MenuTheme.SPACE_LG)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for id in ["irl", "cloud"]:
		var c: Dictionary = story.chapter(id)
		if c.is_empty():
			continue
		var p: Array = story.progress(id, _story_done(id))
		var footer := VBoxContainer.new()
		footer.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
		if p[1] > 0:
			footer.add_child(MenuTheme.progress(float(p[0]) / p[1]))
			footer.add_child(MenuTheme.label("%d of %d done" % [p[0], p[1]], MenuTheme.SIZE_SMALL, MenuTheme.MUTED))
			if shows_rewards():
				var stars := MenuTheme.label("%d of %d stars" % Progress.star_total(_profile(), id, story), MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
				stars.name = "StarTotal"
				footer.add_child(stars)
		else:
			footer.add_child(MenuTheme.tag("No lessons yet"))
		var card := MenuTheme.tile("Chapter_" + id, "story_" + id, c.title, c.subtitle, footer, MenuTheme.CARD_IMAGE_HEIGHT)
		card.pressed.connect(func(): show_page("roadmap", id))
		cards.add_child(card)
	var both_done: bool = story.chapter_complete("irl", _story_done("irl")) and story.chapter_complete("cloud", _story_done("cloud"))
	# The Bridge is the game's ending, once that's built (story.json's "finale").
	var ending: Dictionary = StoryMap.finale_of(story.bridge)
	var tags := ["Locked"] if not both_done else ["Coming soon"] if ending.is_empty() else []
	var bridge := _card("Chapter_bridge", "story_bridge", str(ending.get("title", story.bridge.get("title", "Bridge"))),
		str(ending.text if both_done and ending.get("text", "") != "" else story.bridge.get("subtitle", "")), tags,
		func(): show_page("coming_soon", "Bridge") if ending.is_empty() else open_finale(ending.scene, "story"))
	bridge.disabled = not both_done
	cards.add_child(bridge)
	column.add_child(cards)
	if shows_rewards():
		column.add_child(_badges())
	return column


## Under the chapters: a badge for each act with something to play, earned or
## still empty, and the days played.
func _badges() -> Control:
	var both := VBoxContainer.new()
	both.name = "Badges"
	both.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	for act in Progress.acts(story, _profile()):
		if row.get_child_count() > 0:
			var gap := Control.new()  # the same between any two, however long the names
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(gap)
		row.add_child(StoryPath.badge(act, str(story.chapter(act.chapter).title)))
	both.add_child(row)
	var days := days_line()
	if days != "":
		var line := MenuTheme.label(days, MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
		line.name = "DaysLine"
		both.add_child(line)
	return both


## "3 days in a row. 12 days played.", or "" before the first. Days in a row are
## only said from two on: a broken streak is never mentioned.
func days_line() -> String:
	var saves := get_node_or_null("/root/SaveService")
	var days: Array = saves.activity("days") if saves else []
	if days.is_empty():
		return ""
	var played := "1 day played." if days.size() == 1 else "%d days played." % days.size()
	var in_a_row := Progress.streak(days, saves.today.call())
	return played if in_a_row < 2 else "%d days in a row. %s" % [in_a_row, played]


func _profile() -> Dictionary:
	var saves := get_node_or_null("/root/SaveService")
	return saves.profile if saves else {}


## True while the menu opens the page a mission was started from.
var _back_from_mission := false


## A chapter's roadmap: one winding path of round steps, act by act
## (scripts/ui/story_path.gd). Done and next steps can be played; the page
## opens scrolled to the next step, or where the player was (_step_to_show).
func _roadmap_page(chapter_id: String) -> Control:
	var c: Dictionary = story.chapter(chapter_id)
	var column := _page_column("Story: " + str(c.get("title", chapter_id)), "story")
	var about := VBoxContainer.new()
	about.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	about.add_child(MenuTheme.label(str(c.get("subtitle", "")), MenuTheme.SIZE_BODY, MenuTheme.MUTED))
	var stars := {}
	var bests := {}
	var acts := {}
	var results: Dictionary = _profile().get("story", {}).get(chapter_id, {}).get("results", {})
	for task in story.tasks_of(chapter_id):
		if _story_done(chapter_id).call(task.id):
			bests[task.id] = int(results.get(task.id, {}).get("best_score", 0))
	if shows_rewards():
		var rule := MenuTheme.label("One star for finishing, two for 80 points, three for 100.", MenuTheme.SIZE_SMALL, MenuTheme.MUTED)
		rule.name = "StarRule"
		about.add_child(rule)
		for id in bests:
			stars[id] = Progress.stars(results.get(id, {"best_score": 0}))
		for act in Progress.acts(story, _profile()):
			if act.chapter == chapter_id:
				acts[act.number] = act
	column.add_child(about)
	var scroll := MenuTheme.scroll()
	scroll.name = "Roadmap"
	var path: Control = StoryPath.new()
	path.name = "Path"
	path.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ending: Dictionary = StoryMap.finale_of(c)
	if not ending.is_empty():
		var saves := get_node_or_null("/root/SaveService")
		var seen: bool = saves != null and saves.activity("seen").has(Progress.FINALE + chapter_id)
		ending.state = StoryMap.LOCKED if not story.chapter_complete(chapter_id, _story_done(chapter_id)) \
			else StoryMap.DONE if seen else StoryMap.NEXT
	path.build(c, story.states(chapter_id, _story_done(chapter_id)), stars, acts, ending, bests)
	path.step_pressed.connect(func(task: Dictionary) -> void:
		if task.has("scene"):
			open_finale(task.scene, "roadmap:" + chapter_id)
		else:
			play_step(chapter_id, task))
	var show_first := _step_to_show(chapter_id, path)
	path.laid_out.connect(func() -> void: _scroll_to_middle(scroll, show_first), CONNECT_ONE_SHOT)
	scroll.add_child(path)
	column.add_child(scroll)
	return column


## The step the path opens at: the next one to play. Back from a replay it's the
## step just replayed, and with nothing left to play the last one played.
func _step_to_show(chapter_id: String, path: Control) -> Control:
	var saves := get_node_or_null("/root/SaveService")
	var last: String = saves.story_current(chapter_id) if saves else ""
	if path.step(last) == null:
		return path.next_step
	if path.next_step == null or (_back_from_mission and not path.is_just_before_next(last)):
		return path.step(last)
	return path.next_step


## Starts a step of a chapter's path. Its mission comes back to the path.
func play_step(chapter_id: String, task: Dictionary) -> void:
	var saves := get_node_or_null("/root/SaveService")
	if saves:
		saves.set_story_current(chapter_id, task.id)
	launch_task(task.mission, "roadmap:" + chapter_id, "Story Mode", "story", chapter_id)


## Opens an ending: a scene to watch, with nothing to score or save as a task.
## It comes back to `return_page`.
func open_finale(scene: String, return_page: String) -> void:
	var manager := _manager()
	if manager == null:
		return
	manager.return_scene = scene_file_path
	manager.return_page = return_page
	manager.return_label = "Story Mode"
	manager.play_mode = ""
	manager.story_chapter = ""
	manager.open_scene(scene)


## Scrolls so `target` sits in the middle of `scroll` (once the scroll knows
## its content's new height).
func _scroll_to_middle(scroll: ScrollContainer, target: Control) -> void:
	if target == null:
		return
	await get_tree().process_frame
	if not is_instance_valid(scroll) or not is_instance_valid(target):
		return
	var middle := target.position.y + target.size.y / 2.0
	scroll.scroll_vertical = int(maxf(0.0, middle - scroll.size.y / 2.0))


## Done in Free Play (the cards' Done tag and best score).
func _is_done(task_id: String) -> bool:
	var saves := get_node_or_null("/root/SaveService")
	return saves != null and saves.is_task_done(task_id)


## A chapter's "is this step done?" for the Story roadmap: Story progress
## only, so Free Play never ticks a step (Phase 9).
func _story_done(chapter_id: String) -> Callable:
	return func(task_id: String) -> bool:
		var saves := get_node_or_null("/root/SaveService")
		return saves != null and saves.is_story_done(chapter_id, task_id)


## The Bridge, once both chapters are done.
func _coming_soon_page(what: String) -> Control:
	var column := _page_column(what if what != "" else "Coming soon", "story")
	column.add_child(MenuTheme.label("You finished both chapters! The Bridge isn't built yet.", MenuTheme.SIZE_BODY, MenuTheme.MUTED))
	return column


# ---------------------------------------------------------------- pieces

## The menu room takes its colors from the theme: a deep navy lobby, a soft
## floor and a faint accent ring, so the glass panel reads as glass.
func _dress_room() -> void:
	var env: Environment = $WorldEnvironment.environment
	env.background_mode = Environment.BG_COLOR
	env.background_color = MenuTheme.ROOM_BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = MenuTheme.ROOM_AMBIENT
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var floor_mat := ($Floor.mesh as PlaneMesh).material as StandardMaterial3D
	floor_mat.albedo_color = MenuTheme.ROOM_FLOOR
	var ring_mat := ($StandRing.mesh as TorusMesh).material as StandardMaterial3D
	ring_mat.albedo_color = MenuTheme.ROOM_RING
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

## A page's header and body: Back on the left, the title in the middle,
## "Playing locally" on the right (pages with the rail), then whatever the
## page adds below.
func _page_column(heading: String, back_to: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", MenuTheme.SPACE_LG)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", MenuTheme.SPACE_MD)
	var back := _button("BackButton", MenuTheme.secondary_button("Back"), func(): show_page(back_to))
	back.custom_minimum_size = Vector2(HEADER_SIDE, MenuTheme.BUTTON_HEIGHT_SMALL)
	back.add_theme_font_size_override("font_size", MenuTheme.SIZE_SMALL + 2)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(back)
	var title := _nowrap(MenuTheme.label(heading, MenuTheme.SIZE_TITLE))
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	# As wide as Back, so the title sits in the middle. On pages with the
	# rail it holds how you're playing ("Playing locally"), on the right.
	var side := HBoxContainer.new()
	side.custom_minimum_size = Vector2(HEADER_SIDE, 0)
	side.alignment = BoxContainer.ALIGNMENT_END
	if RAIL_SECTION.has(page):
		var account := get_node_or_null("/root/OcsAccount")
		var chip := MenuTheme.tag("Playing locally" if account == null or account.uid == "" else "Signed in: " + account.shown_uid() if account.is_signed_in() \
			else "Use your OCS account" if account.needs_ocs_account() else "Sign in again: " + account.shown_uid(),
			MenuTheme.TAG_FILL, MenuTheme.MUTED, MenuTheme.CHIP_MAX)
		chip.name = "PlayingChip"
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		side.add_child(chip)
	top.add_child(side)
	column.add_child(top)
	return column


## How wide the header's Back button (and the space balancing it) is.
const HEADER_SIDE := 230

## Which rail item each page belongs to. Pages not listed (the welcome
## screen and Log in) have no rail.
const RAIL_SECTION := {
	"modes": "home", "free_play": "free_play", "story": "story", "roadmap": "story",
	"assigned": "assigned", "settings": "settings", "desk_lineup": "settings", "coming_soon": "story",
	"troubleshoot": "troubleshoot",
}


## The nav rail: the game's name and its main sections (the one you're in is
## marked). How you're playing is on the right of the page's header.
func _rail(section: String) -> Control:
	var rail := VBoxContainer.new()
	rail.name = "Rail"
	rail.custom_minimum_size = Vector2(RAIL_WIDTH, 0)
	rail.add_theme_constant_override("separation", MenuTheme.SPACE_XS)
	var brand := MenuTheme.label("OCS VR", MenuTheme.SIZE_HEADING - 4)
	brand.autowrap_mode = TextServer.AUTOWRAP_OFF
	rail.add_child(brand)
	rail.add_child(_spacer(MenuTheme.SPACE_LG))
	for item in [["home", "Home", func(): show_page("modes")], ["free_play", "Free Play", func(): show_page("free_play", "computer")],
			["story", "Story Mode", func(): show_page("story")], ["troubleshoot", "Troubleshooting", func(): show_page("troubleshoot")],
			["open_world", "Open World", open_world],
			["settings", "Settings", func(): show_page("settings")]]:
		var b := MenuTheme.nav_item("Nav_" + item[0], item[1], item[0] == section)
		b.pressed.connect(item[2])
		rail.add_child(b)
	_put_assigned_in(rail, section == "assigned")
	return rail


## The rail's "Assigned", over Settings: there while something is assigned.
func _put_assigned_in(rail: Node, selected := false) -> void:
	var there := rail.find_child("Nav_assigned", true, false)
	var assignments := _assignments()
	var wanted: bool = assignments != null and not assignments.items.is_empty()
	if wanted and there == null:
		var b := MenuTheme.nav_item("Nav_assigned", assignments.say("page"), selected)
		b.pressed.connect(func(): show_page("assigned"))
		rail.add_child(b)
		rail.move_child(b, rail.find_child("Nav_settings", true, false).get_index())
	elif there and not wanted:
		rail.remove_child(there)
		there.queue_free()


## The rail of the page that's showing, when the list came in or went away.
func _update_rail() -> void:
	var rail := screen.ui_root.find_child("Rail", true, false)
	if rail:
		_put_assigned_in(rail, page == "assigned")


## How wide the nav rail is (pixels on the menu screen).
const RAIL_WIDTH := 260


func _button(button_name: String, button: Button, on_press: Callable) -> Button:
	button.name = button_name
	button.pressed.connect(on_press)
	return button


## A big clickable tile: image, title, description, then either an action
## link ("Open  >") or tags such as "Locked" along the bottom.
func _card(card_name: String, image_name: String, title: String, text: String, tags: Array, on_press: Callable, action := "Open") -> Button:
	var footer: Control
	if tags.is_empty():
		footer = MenuTheme.link(action)
	else:
		footer = HBoxContainer.new()
		footer.add_theme_constant_override("separation", MenuTheme.SPACE_SM)
		for t in tags:
			footer.add_child(MenuTheme.tag(t))
	var card := MenuTheme.tile(card_name, image_name, title, text, footer, MenuTheme.CARD_IMAGE_HEIGHT)
	card.pressed.connect(on_press)
	return card


## Children of a card pass clicks through to the card.
func _ignore_mouse(node: Node) -> void:
	MenuTheme.pass_clicks_through(node)


## A label that stays on one line (in a row, a wrapping label gets no width).
func _nowrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func _manager() -> Node:
	return get_node_or_null("/root/TrainingManager")


func _spacer(height: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c


func _how_to_point() -> String:
	if in_vr:
		var saves := get_node_or_null("/root/SaveService")
		var side: String = saves.setting("pointer_hand", "right") if saves else "right"
		return "Point with your %s controller and pull the trigger. Push its thumbstick to scroll." % side
	return "Click to choose. Scroll with the mouse wheel."
