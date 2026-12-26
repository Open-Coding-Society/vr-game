extends SceneTree
## End-to-end check of the real game flow with real scene changes (needs a
## window, not --headless): Home -> Play locally -> Free Play -> start a
## mission -> finish it -> back on the Free Play page. Then Story Mode -> IRL
## -> the roadmap's first task -> finish it -> back on the roadmap with the
## next task open. Then Free Play again -> Build your own PC -> build a PC
## that works -> back on Free Play. Then a task of the later acts and of the
## Cloud, Open World, Settings, and the three endings. Before all that, signing in
## with an OCS account and out again, with made-up servers. Exit 0 when it all works.
##
##   godot --path . --script res://tools/e2e_menu_flow.gd

const StoryMap := preload("res://scripts/menus/story_map.gd")

var _failures := 0
## A script error stops the check it happens in, so it fails the run too.
var _errors := preload("res://tests/script_errors.gd").watch()


func _initialize() -> void:
	_run.call_deferred()


func check(label: String, ok: bool, detail = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok else "   [%s]" % str(detail)))
	if not ok:
		_failures += 1


func _wait(frames := 6) -> void:
	for i in frames:
		await process_frame


func _click(menu: Node, button_name: String) -> bool:
	var b: Button = menu.find_button(button_name)
	if b == null:
		return false
	await _wait(2)
	# Two clicks this close together would be one double click.
	while not menu.screen.takes_clicks():
		await process_frame
	return menu.pointer.click_world(menu.screen.control_to_world(b))


## Puts a part on a slot the way a grabber does.
func _put(mission: Node, manager: Node, part_path: String, slot_path: String) -> void:
	var part: Node3D = mission.get_node(part_path)
	var slot: Node3D = mission.get_node(slot_path)
	part.grab()
	manager.note_grab()
	part.global_position = (slot.get_node("CollisionShape3D") as Node3D).global_position
	for i in 4:
		await physics_frame
	part.drop()
	await _wait(4)


## Types on the laptop's keyboard. "\n" is Enter and "\t" is Tab.
func _type(text: String) -> void:
	for c in text:
		for pressed in [true, false]:
			var e := InputEventKey.new()
			e.pressed = pressed
			e.keycode = KEY_ENTER if c == "\n" else KEY_TAB if c == "\t" else OS.find_keycode_from_string(c.to_upper())
			e.unicode = 0 if c in "\n\t" else c.unicode_at(0)
			root.push_input(e)
		await process_frame


## Signs in as a made-up student the way a player does, then out. OCS gets the
## password and our server never does. Nothing real is asked.
func _sign_in_leg(menu: Node, saves: Node) -> void:
	var account := root.get_node("OcsAccount")
	var real: Callable = account.api.transport
	var was := [account.account_path, saves.cloud.guest_path, saves.cloud.save_path_format, saves.cloud.sync_path_format]
	account.account_path = "user://test_e2e_account.cfg"
	saves.cloud.guest_path = "user://test_e2e_save.json"
	saves.cloud.save_path_format = "user://test_e2e_save_%s.json"
	saves.cloud.sync_path_format = "user://test_e2e_sync_%s.cfg"
	var told_ours := []
	account.api.transport = func(_method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
		if url == account.api.ocs_url + "/api/authenticate":
			var right: bool = JSON.parse_string(body) == {"uid": "ocs_ada", "password": "secret-pass"}
			return {"code": 200 if right else 401, "headers": PackedStringArray(["Set-Cookie: jwt_python_flask=TOKEN123; Path=/"] if right else []), "body": {}}
		told_ours.append(url + str(headers) + body)
		if url.ends_with("/api/id"):
			return {"code": 200, "headers": PackedStringArray(), "body": {"uid": "ocs_ada", "name": "Ada Example"}}
		return {"code": 404, "headers": PackedStringArray(), "body": {"message": "none"}}
	await _click(menu, "LoginButton")
	await _wait()
	await _type("ocs_ada\tnot-it\n")
	await _wait(20)
	var problem: Label = menu.screen.ui_root.find_child("LoginProblem", true, false)
	check("a wrong OCS password is said on the form", problem != null and problem.text.contains("Wrong user ID or password"), problem.text if problem else "")
	await _type("secret-pass\n")
	await _wait(20)
	var who: Label = menu.screen.ui_root.find_child("SignedInAs", true, false)
	check("the right one signs in", account.is_signed_in() and who != null and who.text == "Signed in as Ada Example (ocs_ada)", who.text if who else menu.page)
	check("our server got the login and never the password", told_ours.any(func(t) -> bool: return t.contains("OCS TOKEN123"))
		and not told_ours.any(func(t) -> bool: return t.contains("secret-pass") or t.contains("not-it")))
	await _click(menu, "SignOutButton")
	await _wait()
	check("Sign out goes back to the empty form", not account.is_signed_in() and menu.screen.ui_root.find_child("PasswordField", true, false).text == "")
	account.api.transport = real
	account.account_path = was[0]
	saves.cloud.guest_path = was[1]
	saves.cloud.save_path_format = was[2]
	saves.cloud.sync_path_format = was[3]
	for f in ["account.cfg", "save_ocs_ada.json", "sync_ocs_ada.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_e2e_" + f))
	await _click(menu, "BackButton")
	await _wait()


## Story Mode: play the IRL roadmap's first task and come back to the roadmap.
func _story_leg(menu: Node, manager: Node, saves: Node) -> void:
	menu.show_page("modes")
	await _wait()
	await _click(menu, "StoryCard")
	await _wait()
	await _click(menu, "Chapter_irl")
	await _wait()
	check("Story Mode's IRL roadmap is open", menu.page == "roadmap", menu.page)
	await _click(menu, "Play_setup_pc_unbox")
	await _wait(20)
	var mission := current_scene
	check("the roadmap's first task opens Unbox the PC", mission != null and mission.scene_file_path == "res://scenes/setup_pc/unbox.tscn",
		mission.scene_file_path if mission else "none")
	if mission == null or mission.scene_file_path != "res://scenes/setup_pc/unbox.tscn":
		return
	for pair in [["Tower", "Desk/TowerSpot"], ["Monitor", "Desk/MonitorSpot"], ["Keyboard", "Desk/KeyboardSpot"], ["Mouse", "Desk/MouseSpot"]]:
		await _put(mission, manager, pair[0], pair[1])
	check("putting all four parts on the desk finishes it", manager.state == manager.State.SUCCESS, manager.state)
	await create_timer(1.5).timeout
	await _wait(10)
	var back := current_scene
	check("after the task the game is back on the roadmap", back != null and back.scene_file_path == "res://scenes/menus/menu.tscn"
		and back.page == "roadmap", back.page if back and back.scene_file_path == "res://scenes/menus/menu.tscn" else "not the menu")
	check("the task was saved in Story Mode, not Free Play", saves.is_story_done("irl", "setup_pc.unbox") and not saves.is_task_done("setup_pc.unbox"))
	var next_step: Node = back.screen.ui_root.find_child("Node_setup_pc_connect_peripherals", true, false) if back else null
	check("and the next task on the roadmap is open", next_step != null and next_step.get_meta("state") == StoryMap.NEXT
		and back.find_button("Play_setup_pc_connect_peripherals") != null)


## Free Play: start Build your own PC, build the mid tier PC and come back.
func _build_leg(menu: Node, manager: Node, saves: Node) -> void:
	menu.show_page("free_play", "computer")
	await _wait()
	var card: Button = menu.find_button("Task_build_computer_build_your_own")
	check("Free Play has a Build your own PC card", card != null)
	if card == null:
		return
	(menu.screen.ui_root.find_child("TaskList", true, false) as ScrollContainer).ensure_control_visible(card)
	await _wait()
	await _click(menu, "Task_build_computer_build_your_own")
	await _wait(20)
	var mission := current_scene
	check("the card opens Build your own PC", mission != null and mission.scene_file_path == "res://scenes/build_pc/build_your_own.tscn",
		mission.scene_file_path if mission else "none")
	if mission == null or mission.scene_file_path != "res://scenes/build_pc/build_your_own.tscn":
		return
	mission.get_node("Monitor/MonitorScreen").line_seconds = 0.1
	for pair in [["Boards/Mid", "Case/BoardTray"], ["Shelf/Mid/Cpu", "Case/CpuSocket"], ["Shelf/Mid/Ram", "Case/RamSlots"],
			["Shelf/Mid/Storage", "Case/StorageBay"], ["Shelf/Mid/Gpu", "Case/GpuSlot"], ["Shelf/Mid/Psu", "Case/PsuBay"],
			["Finger", "Case/PowerButton"]]:
		await _put(mission, manager, pair[0], pair[1])
	check("a mid tier build boots and finishes the mission with the balanced bonus",
		manager.state == manager.State.SUCCESS and manager.score == 100, "%s %s" % [manager.state, manager.score])
	await create_timer(2.0).timeout
	await _wait(10)
	var back := current_scene
	check("after the build the game is back on Free Play", back != null and back.scene_file_path == "res://scenes/menus/menu.tscn"
		and back.page == "free_play", back.page if back and back.scene_file_path == "res://scenes/menus/menu.tscn" else "not the menu")
	check("the build was saved", saves.is_task_done("build_computer.build_your_own"))


## Story Mode, a later act: with the acts before it done, the roadmap's
## task `task` is next; play it with `steps` ([part, slot] pairs, as the
## mouse does it) and come back to the roadmap.
func _act_leg(menu: Node, manager: Node, saves: Node, act_label: String, task: String, scene: String, steps: Array) -> void:
	var map = StoryMap.load_from(manager.registry)
	for t in map.tasks_of("irl"):
		if t.id == task:
			break
		if t.mission != "" and not saves.is_story_done("irl", t.id):
			saves.record_task_result(t.id, 100, 30, 1, "story", "irl")
	menu.show_page("roadmap", "irl")
	await _wait()
	var button: Button = menu.find_button("Play_" + task.replace(".", "_"))
	check("%s: the roadmap has %s next" % [act_label, task], button != null)
	if button == null:
		return
	(menu.screen.ui_root.find_child("Roadmap", true, false) as ScrollContainer).ensure_control_visible(button)
	await _wait()
	await _click(menu, "Play_" + task.replace(".", "_"))
	await _wait(20)
	var mission := current_scene
	check("%s: it opens the mission" % act_label, mission != null and mission.scene_file_path == scene, mission.scene_file_path if mission else "none")
	if mission == null or mission.scene_file_path != scene:
		return
	var screen := mission.get_node_or_null("Monitor/MonitorScreen")
	if screen:
		screen.line_seconds = 0.1
	for step in steps:
		await _put(mission, manager, step[0], step[1])
	check("%s: playing it through finishes it" % act_label, manager.state == manager.State.SUCCESS, manager.state)
	await create_timer(1.5).timeout
	await _wait(10)
	var back := current_scene
	check("%s: then the game is back on the roadmap" % act_label, back != null and back.scene_file_path == "res://scenes/menus/menu.tscn"
		and back.page == "roadmap", back.scene_file_path if back else "none")
	check("%s: and it was saved in Story Mode" % act_label, saves.is_story_done("irl", task))


## Presses the mouse button down or lets it go at a place in the scene, or in
## between moves it there with the button down.
func _mouse(camera: Camera3D, at: Vector3, down = null) -> void:
	var event: InputEventMouse = InputEventMouseMotion.new() if down == null else InputEventMouseButton.new()
	event.position = camera.unproject_position(at)
	if down == null:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
	root.push_input(event)
	await physics_frame


func _click_at(camera: Camera3D, at: Vector3) -> void:
	await _mouse(camera, at, true)
	if is_instance_valid(camera):  # the click may have left the scene
		await _mouse(camera, at, false)


func _drag_to(camera: Camera3D, from: Vector3, to: Vector3) -> void:
	await _mouse(camera, from, true)
	for i in 10:
		await _mouse(camera, from.lerp(to, (i + 1) / 10.0))
	await _mouse(camera, to, false)


## The Cloud: Follow a packet from the path, sent by hand, back on the path with
## the next task open.
func _cloud_leg(menu: Node, manager: Node, saves: Node) -> void:
	menu.show_page("story")
	await _wait()
	await _click(menu, "Chapter_cloud")
	await _wait()
	check("cloud: its path is open", menu.page == "roadmap" and menu.find_button("Play_cloud_internet_follow_a_packet") != null, menu.page)
	await _click(menu, "Play_cloud_internet_follow_a_packet")
	await _wait(20)
	var mission := current_scene
	check("cloud: it opens Follow a packet", mission.scene_file_path == "res://scenes/cloud/follow_a_packet.tscn", mission.scene_file_path)
	if mission.scene_file_path != "res://scenes/cloud/follow_a_packet.tscn":
		return
	mission.flow.speed = 3.0
	mission.flow.pause_s = 0.05
	await _drag_to(mission.get_node("Room").camera, mission.get_node("Packet").middle() + Vector3(0, 0.02, 0),
		mission.get_node("Laptop/Outbox").snap_transform().origin)
	check("cloud: dragging the packet to the Outbox sends it", not mission.flow.messages.is_empty())
	await _until(func() -> bool: return manager.state == manager.State.SUCCESS, 20.0)
	check("cloud: it arrives and that finishes the task", manager.state == manager.State.SUCCESS, manager.state)
	await create_timer(1.5).timeout
	await _wait(10)
	check("cloud: then the game is back on the path, with the next task open", current_scene.scene_file_path == "res://scenes/menus/menu.tscn"
		and current_scene.page == "roadmap" and current_scene.find_button("Play_cloud_internet_addresses_dns") != null, current_scene.scene_file_path)
	check("cloud: and it was saved in the Cloud's story", saves.is_story_done("cloud", "cloud_internet.follow_a_packet"))


func _until(done: Callable, seconds: float) -> void:
	var stop := Time.get_ticks_msec() + int(seconds * 1000)
	while not done.call() and Time.get_ticks_msec() < stop:
		await process_frame


## The three endings, from the menu and back, as a player's mouse does it: IRL's
## played to its end, the Cloud's skipped, the last one left half way, then
## played on with its credits.
func _endings_leg(menu: Node, manager: Node, saves: Node) -> void:
	var map = StoryMap.load_from(manager.registry)
	for chapter in ["irl", "cloud"]:
		for t in map.tasks_of(chapter):
			if t.mission != "" and not saves.is_story_done(chapter, t.id) and t.id != "build_network.pi_cluster":
				saves.record_task_result(t.id, 100, 30, 1, "story", chapter)
	menu.show_page("roadmap", "irl")
	await _wait()
	check("endings: IRL's is locked with one task to go", menu.find_button("Play_finale") == null)
	saves.record_task_result("build_network.pi_cluster", 100, 30, 1, "story", "irl")
	menu.show_page("roadmap", "irl")
	await _wait(12)
	check("endings: with it done the path opens at the ending", menu.find_button("Play_finale") != null and _is_seen(menu, "Play_finale"))
	await _click(menu, "Play_finale")
	await _wait(20)
	var scene := current_scene
	check("endings: it opens Switch it all on", scene.scene_file_path == "res://scenes/story/finale_irl.tscn", scene.scene_file_path)
	await _click_at(scene.room.camera, scene.switch_spot.global_position)
	check("endings: a click on the power strip starts it", scene.state == scene.State.PLAYING)
	await _until(func() -> bool: return scene.state == scene.State.OVER, 20.0)
	check("endings: and it plays to its end", scene.state == scene.State.OVER and saves.activity("seen") == ["finale_irl"], saves.activity("seen"))
	await _click_at(scene.room.camera, scene.room.back_button.global_position)
	await _wait(12)
	menu = current_scene
	check("endings: with both chapters done, Back to menu goes to the Story Mode page", menu.scene_file_path == "res://scenes/menus/menu.tscn" and menu.page == "story",
		menu.scene_file_path)
	menu.show_page("roadmap", "cloud")
	await _wait(12)
	(menu.screen.ui_root.find_child("Roadmap", true, false) as ScrollContainer).ensure_control_visible(menu.find_button("Play_finale"))
	await _wait()
	await _click(menu, "Play_finale")
	await _wait(20)
	scene = current_scene
	check("endings: the Cloud's path opens Let it break", scene.scene_file_path == "res://scenes/story/finale_cloud.tscn", scene.scene_file_path)
	await _drag_to(scene.room.camera, scene.packet.middle() + Vector3(0, 0.02, 0), scene.outbox.snap_transform().origin)
	check("endings: dragging the packet to the Outbox starts it", scene.state == scene.State.PLAYING)
	await _until(func() -> bool: return scene.broken, 15.0)
	check("endings: a link breaks", scene.broken)
	await _click_at(scene.room.camera, scene.screen.control_to_world(scene.find_button("Skip")))
	check("endings: Skip goes to the end", scene.state == scene.State.OVER and scene.cloud.towers_lit == 10)
	await _click_at(scene.room.camera, scene.room.back_button.global_position)
	await _wait(12)
	menu = current_scene
	await _click(menu, "Chapter_bridge")
	await _wait(20)
	scene = current_scene
	check("endings: the last card opens The whole trip", scene.scene_file_path == "res://scenes/story/finale_trip.tscn", scene.scene_file_path)
	await _click_at(scene.room.camera, scene.enter_key.global_position)
	await _until(func() -> bool: return scene.reached.has("router_a"), 15.0)
	check("endings: Enter sends the packet out into the Cloud", scene.reached.has("router_a"), scene.reached)
	await _click_at(scene.room.camera, scene.room.back_button.global_position)
	await _wait(12)
	menu = current_scene
	check("endings: left half way, it's back on Story Mode and not watched", menu.scene_file_path == "res://scenes/menus/menu.tscn" and menu.page == "story"
		and not saves.activity("seen").has("finale_trip"), saves.activity("seen"))
	await _click(menu, "Chapter_bridge")
	await _wait(20)
	scene = current_scene
	scene.flow.speed = 2.0
	await _click_at(scene.room.camera, scene.enter_key.global_position)
	await _until(func() -> bool: return scene.state == scene.State.OVER, 60.0)
	check("endings: played to its end, the whole page is there", scene.state == scene.State.OVER and scene.page.shown() == 4 and saves.activity("seen").has("finale_trip"))
	await _click_at(scene.room.camera, scene.screen.control_to_world(scene.find_button("Credits")))
	check("endings: Credits opens the credits", scene.credits_screen != null)
	await _click_at(scene.room.camera, scene.room.back_button.global_position)
	await _wait(12)
	check("endings: and Back to menu is the menu", current_scene.scene_file_path == "res://scenes/menus/menu.tscn" and current_scene.page == "story")


## True when a button on the path is in the part of it that shows.
func _is_seen(menu: Node, button: String) -> bool:
	var scroll: Control = menu.screen.ui_root.find_child("Roadmap", true, false)
	return scroll.get_global_rect().encloses(menu.find_button(button).get_global_rect())


## Back to menu in the middle of a mission: back on the page it came from,
## and nothing saved for it.
func _leave_early_leg(menu: Node, manager: Node, saves: Node) -> void:
	menu.show_page("free_play", "computer")
	await _wait()
	await _click(menu, "Task_build_computer_identify_components")
	await _wait(20)
	var mission := current_scene
	check("leave early: Identify the components opens", mission != null and mission.scene_file_path == "res://scenes/build_computer/identify_components.tscn")
	if mission == null:
		return
	await _put(mission, manager, "Cpu", "Motherboard/CpuSocket")
	mission.get_node("Room/BackButton").press()
	await _wait(10)
	var back := current_scene
	check("leave early: Back to menu goes straight back to Free Play", back != null and back.scene_file_path == "res://scenes/menus/menu.tscn"
		and back.page == "free_play", back.page if back and back.scene_file_path == "res://scenes/menus/menu.tscn" else "not the menu")
	check("leave early: nothing is saved for the unfinished mission", not saves.is_task_done("build_computer.identify_components")
		and not saves.is_story_done("irl", "build_computer.identify_components"))


## Open World: spawn two parts, leave, come back: the desk is as it was left.
func _open_world_leg(menu: Node, manager: Node, saves: Node) -> void:
	saves.save_world_layout([])
	menu.show_page("modes")
	await _wait()
	await _click(menu, "OpenWorldCard")
	await _wait(20)
	var world := current_scene
	check("open world: the card opens Open World", world != null and world.scene_file_path == "res://scenes/open_world/open_world.tscn",
		world.scene_file_path if world else "none")
	if world == null or world.scene_file_path != "res://scenes/open_world/open_world.tscn":
		return
	world.spawn("cpu_high")
	world.spawn("net_router")
	await _wait()
	world.get_node("Room/BackButton").press()
	await _wait(10)
	check("open world: Back to menu returns to the mode picker", current_scene.scene_file_path == "res://scenes/menus/menu.tscn"
		and current_scene.page == "modes", current_scene.page)
	check("open world: the layout was saved", saves.load_world_layout().size() == 2, saves.load_world_layout())
	await _click(current_scene, "OpenWorldCard")
	await _wait(20)
	world = current_scene
	check("open world: coming back, the two parts are on the desk", world.scene_file_path == "res://scenes/open_world/open_world.tscn"
		and world.items().size() == 2, world.items().size() if world.has_method("items") else "not Open World")
	world.clear_desk()
	world.get_node("Room/BackButton").press()
	await _wait(10)


## Settings: choose Seated, and a mission then lowers the desk in the headset.
## Comfort is headset-only (greyed out on a laptop, #44), so this leg plays
## the menu as in the headset, then checks that a laptop greys it out.
func _settings_leg(menu: Node, manager: Node, saves: Node) -> void:
	menu.show_page("modes")
	await _wait()
	await _click(menu, "Nav_settings")
	await _wait()
	check("settings: the mode picker opens Settings", menu.page == "settings", menu.page)
	check("settings: on a laptop, Seated is greyed out", menu.find_button("Setting_comfort_seated").disabled)
	menu.in_vr = true
	menu.show_page("settings")
	await _wait()
	await _click(menu, "Setting_comfort_seated")
	await _wait()
	check("settings: Seated is saved", saves.setting("comfort") == "seated")
	await _click(menu, "BackButton")
	await _wait()
	await _click(menu, "FreePlayCard")
	await _wait()
	await _click(menu, "Task_build_computer_install_ram")
	await _wait(20)
	var mission := current_scene
	check("settings: in a mission, the headset origin is raised for a seated player",
		mission != null and mission.has_node("Room") and is_equal_approx(mission.get_node("Room").xr_origin.position.y, 0.2))
	if mission and mission.has_node("Room"):
		mission.get_node("Room/BackButton").press()
		await _wait(10)
	saves.set_setting("comfort", "standing")


func _run() -> void:
	var saves := root.get_node("SaveService")
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_e2e_save.json"))
	saves.reset_free_play()
	saves.reset_story()
	var manager := root.get_node("TrainingManager")
	manager.advance_delay_s = 0.2
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await _wait(10)
	var menu := current_scene
	check("the game starts on the menu scene", menu != null and menu.scene_file_path == "res://scenes/menus/menu.tscn",
		menu.scene_file_path if menu else "none")
	check("on the Home page", menu.page == "home", menu.page)
	await _sign_in_leg(menu, saves)
	await _click(menu, "PlayLocallyButton")
	await _wait()
	await _click(menu, "FreePlayCard")
	await _wait()
	check("Free Play is open", menu.page == "free_play", menu.page)
	await _click(menu, "Task_build_computer_install_ram")
	await _wait(20)
	var mission := current_scene
	check("clicking a task really opens the mission scene", mission != null and mission.scene_file_path == "res://scenes/workbench.tscn",
		mission.scene_file_path if mission else "none")
	# Play it: put the RAM in its slot the way the mouse grabber does.
	var ram: Node3D = mission.get_node("RamStick")
	var slot: Node3D = mission.get_node("Motherboard/RamSlot")
	ram.grab()
	manager.note_grab()
	ram.global_position = slot.global_position
	for i in 4:
		await physics_frame
	ram.drop()
	await _wait(4)
	check("dropping the RAM in its slot finishes the mission", manager.state == manager.State.SUCCESS, manager.state)
	await create_timer(1.5).timeout
	await _wait(10)
	var back := current_scene
	check("after the mission the game is back on the menu", back != null and back.scene_file_path == "res://scenes/menus/menu.tscn",
		back.scene_file_path if back else "none")
	check("it reopened Free Play", back != null and back.page == "free_play", back.page if back else "")
	check("the finished task was saved", saves.is_task_done("build_computer.install_ram"))
	await _story_leg(back, manager, saves)
	await _build_leg(current_scene, manager, saves)
	# Phase 5: leaving early (before the acts below mark earlier tasks done),
	# one task from each later act, Open World, Settings.
	await _leave_early_leg(current_scene, manager, saves)
	await _act_leg(current_scene, manager, saves, "Act 1", "setup_pc.power_on", "res://scenes/setup_pc/power_on.tscn", [
		["TowerPower/EndA", "Tower/PowerIn"], ["MonitorPower/EndA", "Monitor/PowerIn"],
		["TowerPower/EndB", "Wall/Socket"], ["MonitorPower/EndB", "Wall/Socket"], ["Finger", "Tower/PowerButton"]])
	await _act_leg(current_scene, manager, saves, "Act 2", "build_computer.swap_ssd", "res://scenes/build_computer/swap_ssd.tscn", [
		["ToolRack/WristStrap", "Wrist"],
		["ToolRack/Screwdriver", "Case/PanelScrews"], ["ToolRack/Screwdriver", "Case/PanelScrews"],
		["ToolRack/Screwdriver", "Case/PanelScrews"], ["ToolRack/Screwdriver", "Case/PanelScrews"],
		["SidePanel", "PanelSpot"], ["ToolRack/Screwdriver", "Case/DriveScrew"], ["OldSsd", "OldTray"],
		["NewSsd", "Case/DriveBay"], ["ToolRack/Screwdriver", "Case/ScrewDown"], ["SidePanel", "Case/CloseCase"]])
	await _act_leg(current_scene, manager, saves, "Act 4", "build_network.server_rack", "res://scenes/network/server_rack.tscn", [
		["Server1", "Rack/Bay1"], ["Server2", "Rack/Bay2"], ["Server3", "Rack/Bay3"], ["SwitchUnit", "Rack/Bay4"],
		["CableA/EndA", "Server1/Device/Eth0"], ["CableA/EndB", "SwitchUnit/Device/Port1"],
		["CableB/EndA", "Server2/Device/Eth0"], ["CableB/EndB", "SwitchUnit/Device/Port2"],
		["CableC/EndA", "Server3/Device/Eth0"], ["CableC/EndB", "SwitchUnit/Device/Port3"]])
	await _cloud_leg(current_scene, manager, saves)
	await _open_world_leg(current_scene, manager, saves)
	await _settings_leg(current_scene, manager, saves)
	await _endings_leg(current_scene, manager, saves)
	var crashed: Array[String] = []
	_errors.add_to(crashed)
	_failures += crashed.size()
	print("\n%s" % ("E2E PASSED" if _failures == 0 else "%d FAILED" % _failures))
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_e2e_save.json"))
	quit(0 if _failures == 0 else 1)
