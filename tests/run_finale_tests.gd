extends SceneTree
## Checks for the three endings (scripts/story/). Run from the project folder:
##
##   godot --headless --script res://tests/run_finale_tests.gd
##
## Exit code 0 means every check passed. They play them as a player does: a click
## through the laptop's camera, or a controller in a stand-in headset. The time
## goes through the endings' own step(), so nothing waits for a clock.

const Finale := preload("res://scripts/story/finale.gd")
const FinaleTrip := preload("res://scripts/story/finale_trip.gd")
const StoryMap := preload("res://scripts/menus/story_map.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const PartLights := preload("res://scripts/parts/part_lights.gd")
const Passthrough := preload("res://scripts/passthrough.gd")
const HeadsetRig := preload("res://tests/headset_rig.gd")
const ScriptErrors := preload("res://tests/script_errors.gd")
const Cable := preload("res://scripts/parts/cable.gd")
const Menu := preload("res://scenes/menus/menu.tscn")
const IRL := "res://scenes/story/finale_irl.tscn"
const CLOUD := "res://scenes/story/finale_cloud.tscn"
const TRIP := "res://scenes/story/finale_trip.tscn"
const ALL := {"finale_irl": IRL, "finale_cloud": CLOUD, "finale_trip": TRIP}
const AUTOLOADS := [&"TrainingManager", &"ScoreReporter", &"SaveService", &"PlayerSession", &"Sfx"]
const STEP := 0.05
## The most the Quest is asked to draw (run_perf_tests.gd), and the trip's own.
const DRAWS_MOST := 170
const TRIP_DRAWS_MOST := 200
const CASTERS_MOST := 30

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []
var _opened: Array = []
var manager: Node
var saves: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	saves = root.get_node("SaveService")
	saves.use_backend(preload("res://scripts/save/local_save_backend.gd").new("user://test_ocsvr_finale_save.json"))
	manager = root.get_node("TrainingManager")
	manager.scene_opener = func(path: String) -> void: _opened.append(path)
	for test in [
		_test_the_menu_opens_them_when_theyre_earned, _test_nothing_starts_by_itself, _test_irl_starts_with_a_click,
		_test_irl_beats_come_one_by_one, _test_irl_lines_are_true, _test_the_numbers_are_the_saves, _test_the_numbers_can_be_hidden,
		_test_irl_ends_with_a_question, _test_the_cloud_is_sent_by_hand, _test_the_packet_turns_and_the_answer_comes,
		_test_the_trip_names_what_it_reaches, _test_the_trip_counts_its_path, _test_strips_wait_for_the_ones_before,
		_test_the_answer_comes_out_of_order, _test_enter_starts_the_trip, _test_credits_name_every_artist,
		_test_skipping_ends_the_same, _test_leaving_keeps_nothing, _test_the_chord_is_only_under_the_ending, _test_play_again, _test_reduce_motion,
		_test_after_both_chapters_the_trip_is_next, _test_a_headset_can_play_them, _test_on_a_real_desk,
		_test_everything_is_in_view, _test_the_words_fit, _test_they_are_light, _test_other_scenes_keep_their_light,
		_test_wires_hang_clear, _test_every_sound_is_heard,
	]:
		saves.reset_story()
		saves.reset_free_play()
		saves.profile.activity = {"days": [], "notes": [], "seen": []}
		saves.set_setting("rewards", "show")
		MenuTheme.reduce_motion = false
		_opened.clear()
		manager.return_scene = "res://scenes/menus/menu.tscn"
		manager.return_page = "roadmap:irl"
		await test.call()
	manager.return_scene = ""
	manager.return_page = ""
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or str(detail) == "" else "   [%s]" % str(detail).left(500)))
	if not ok:
		_failures.append(label)


# --- Playing them ---------------------------------------------------------------
func _clear() -> void:
	for child in root.get_children():
		if not child.name in AUTOLOADS:
			child.queue_free()
	await process_frame


## Opens a scene. An ending's own clock stands still: _play() moves it.
func _open(path: String, real_desk := false) -> Node:
	await _clear()
	var scene: Node = load(path).instantiate()
	if real_desk:
		var room := scene.get_node("Room")
		room.ready.connect(func() -> void: Passthrough.dress(true, root, room.get_node("WorldEnvironment"), room.virtual_room()))
	root.add_child(scene)
	for i in 3:
		await physics_frame
	scene.set_process(false)
	if "flow" in scene:
		scene.flow.set_process(false)
	return scene


## Moves an ending on until `until` says so, or it's over. Returns the seconds.
func _play(scene: Node, until := Callable(), most := 90.0) -> float:
	var t := 0.0
	while t < most and scene.state == Finale.State.PLAYING and not (until.is_valid() and until.call()):
		if "flow" in scene:
			scene.flow.step(STEP)
		scene.step(STEP)
		t += STEP
	return t


func _click(scene: Node, at: Vector3) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = scene.room.camera.unproject_position(at)
		root.push_input(event)
		await physics_frame


func _press(scene: Node, button: String) -> void:
	while not scene.screen.takes_clicks():
		await process_frame
	await process_frame
	await process_frame
	var screen: Node = scene.screen
	if "credits_screen" in scene and scene.credits_screen:
		screen = scene.credits_screen
	await _click(scene, screen.control_to_world(screen.ui_root.find_child(button, true, false)))


func _finish_chapter(chapter: String, score := 100, but := "") -> void:
	for task in Finale._map().tasks_of(chapter):
		if task.mission != "" and task.id != but:
			saves.record_task_result(task.id, score, 30, 1, "story", chapter)


func _last_of(chapter: String) -> String:
	return Finale._map().tasks_of(chapter).filter(func(t) -> bool: return t.mission != "").back().id


## What a player sees of an ending, to compare two of them.
func _picture(scene: Node) -> Dictionary:
	var out := {"panel": scene.panel_text(), "state": scene.state}
	for id in scene.devices:
		var tag: Label3D = scene.devices[id].get_node("Label")
		out[id] = [tag.text, tag.visible, scene.devices[id].ports().filter(func(p) -> bool: return p.has_node("Light")).map(func(p) -> Color: return p.get_node("Light").shown_color())]
	if scene.has_node("Monitor"):
		out.monitor = scene.monitor.text() if scene.monitor.is_on else "off"
	if "page" in scene:
		out.page = [scene.page.shown(), scene.page._status.text, scene.roads.map(func(r) -> bool: return r.lit), scene.cloud.towers_lit]
	if scene.finale_id == "finale_cloud":
		out.towers = [scene.cloud.towers_lit, scene.broken]
	if scene.finale_id == "finale_irl":
		out.parts = [scene.beat, scene._tiles.visible, scene._drive_light.visible, scene.blinking]
	return out


func _unlike(a: Dictionary, b: Dictionary) -> Array:
	return a.keys().filter(func(key) -> bool: return a[key] != b.get(key)).map(func(key) -> Array: return [key, a[key], b.get(key)])


# --- When they open -------------------------------------------------------------
func _test_the_menu_opens_them_when_theyre_earned() -> void:
	for chapter in ["irl", "cloud"]:
		_finish_chapter(chapter, 100, _last_of(chapter))
		var menu := await _open(Menu.resource_path)
		menu.show_page("roadmap", chapter)
		await process_frame
		check("%s: the ending is locked with one task missing" % chapter, menu.find_button("Play_finale") == null
			and menu.screen.ui_root.find_child("Node_finale", true, false).get_meta("state") == StoryMap.LOCKED)
		menu.show_page("story")
		check("and so is the last one", menu.find_button("Chapter_bridge").disabled)
		saves.record_task_result(_last_of(chapter), 100, 30, 1, "story", chapter)
		menu.show_page("roadmap", chapter)
		await process_frame
		check("%s: it opens with all of them done" % chapter, menu.find_button("Play_finale") != null)
	var menu := await _open(Menu.resource_path)
	menu.show_page("story")
	check("The whole trip opens once both chapters are done", not menu.find_button("Chapter_bridge").disabled)
	var story = Finale._map()
	check("and the menu opens these three scenes", [story.chapter("irl"), story.chapter("cloud"), story.bridge].map(
		func(part) -> String: return StoryMap.finale_of(part).get("scene", "")) == ALL.values())


func _test_nothing_starts_by_itself() -> void:
	for id in ALL:
		var scene := await _open(ALL[id])
		var before := _picture(scene)
		scene.set_process(true)
		for i in 40:
			await process_frame
		check("%s waits for the player" % id, scene.state == Finale.State.WAITING and _picture(scene) == before, scene.state)
		check("%s says what to do" % id, scene.data.wait in scene.panel_text() and scene.data.how.laptop in scene.panel_text(), scene.panel_text())
		var eye: Transform3D = scene.room.camera.global_transform
		scene.start()
		_play(scene)
		check("%s never moves the camera" % id, scene.room.camera.global_transform == eye)


# --- Switch it all on -----------------------------------------------------------
func _test_irl_starts_with_a_click() -> void:
	var scene := await _open(IRL)
	await _click(scene, scene.get_node("Monitor").global_position + Vector3(0, 0.2, 0))
	check("a click beside the switch does nothing", scene.state == Finale.State.WAITING)
	await _click(scene, scene.switch_spot.global_position)
	check("a click on the power strip's switch starts it", scene.state == Finale.State.PLAYING and scene.beat == 0, [scene.state, scene.beat])


func _test_irl_beats_come_one_by_one() -> void:
	var scene := await _open(IRL)
	var lit := func(id: String) -> bool:
		return scene.devices[id].ports().any(func(p) -> bool: return p.get_node("Light").is_lit)
	var on := func() -> Dictionary:
		return {
			"power": scene.monitor.is_on,
			"cooling": scene.get_node("Pc").has_node("FanSpin") and scene.get_node("Pc/FanSpin").is_on,
			"memory": PartLights.lights_in(scene.get_node("Pc")).any(PartLights.is_lit),
			"drive": scene._drive_light.visible,
			"network": lit.call("switch") and lit.call("router") and lit.call("pc"),
			"cluster": ["pi_a", "pi_b", "pi_c", "pi_d"].all(lit) and scene._tiles.visible,
		}
	check("at first nothing is on", not true in on.call().values(), on.call())
	check("and the room is dark", scene.room.get_node("Sun").light_energy < 0.1)
	scene.start()
	var ids: Array = scene.data.beats.map(func(b) -> String: return b.id)
	for i in ids.size():
		_play(scene, func() -> bool: return scene.beat >= i)
		var now: Dictionary = on.call()
		check("beat %d: %s comes on, and nothing after it" % [i + 1, ids[i]], ids.all(func(id) -> bool: return now[id] == (ids.find(id) <= i)), now)
		check("and the monitor has a line more", scene.monitor.lines.size() == i + 1 and scene.monitor.lines == scene.lines(), scene.monitor.lines)
	var took := _play(scene)
	check("then it's over by itself", scene.state == Finale.State.OVER and took <= 3.0, took)
	for i in 200:
		await process_frame
		if is_equal_approx(scene._light, 1.0):
			break
	check("and the room's light comes up", scene._light > 0.0, scene._light)


func _test_irl_lines_are_true() -> void:
	var scene := await _open(IRL)
	scene.start()
	_play(scene, func() -> bool: return scene.beat == 5)
	var said := "\n".join(scene.monitor.lines)
	var computers: int = scene.devices.values().filter(func(d) -> bool: return d.kind == "pc").size()
	check("it counts the computers that are on the desk", "%d computers online" % computers in said and computers == 5, said)
	check("and the Raspberry Pis", "4 Raspberry Pis" in said, said)
	check("all of them can reach the router, over the cables on the desk", scene.graph.devices.keys().all(
		func(id) -> bool: return id == "jack" or not scene.graph.path(id, "router").is_empty()), scene.graph.links)
	scene.graph.disconnect_ports("pi_d:eth0", "switch:port5")
	check("without a cable it would count one less", "4 computers online" in "\n".join(scene.lines()) and "3 Raspberry Pis" in "\n".join(scene.lines()), scene.lines())
	var cooler: Dictionary = manager.registry.mission("build_computer.cooler_paste")
	var boot := "\n".join(cooler.boot_lines)
	check("the fan and the CPU read what they did in Reseat the cooler", "1,250 RPM" in boot and "45 °C" in boot and "1,250 RPM" in said and "45 °C" in said)
	check("no words from a template are left", not "{" in said, said)


func _test_the_numbers_are_the_saves() -> void:
	saves.today = func() -> String: return "2026-12-03"
	_finish_chapter("irl", 80)
	saves.today = func() -> String: return "2026-12-09"
	_finish_chapter("cloud", 100)
	saves.today = func() -> String: return Time.get_date_string_from_system()
	var scene := await _open(IRL)
	scene.start()
	scene.finish()
	check("IRL's missions, stars and days", scene.monitor.stat_texts().map(func(n) -> Array: return [n[1], n[0]]) == [["22", "missions done"], ["44", "stars of 66"], ["2", "days played"]],
		scene.monitor.stat_texts())
	check("and the first day", "Started Dec 3, 2026" in scene.monitor.text(), scene.monitor.text())
	scene = await _open(CLOUD)
	scene.finish()
	check("the Cloud's own", "5 missions done, 15 of 15 stars, 2 days played" in scene.panel_text(), scene.panel_text())
	scene = await _open(TRIP)
	scene.finish()
	var on_page: Array = scene.page.strips[2].find_children("*", "Label", true, false).map(func(l) -> String: return l.text)
	check("both together on the page", on_page == ["27", "missions done", "59", "stars of 81", "2", "days played"], on_page)
	saves.reset_story()
	saves.profile.activity.days = []
	saves.record_task_result("setup_pc.unbox", 100, 30, 1, "story", "irl")
	scene = await _open(IRL)
	scene.finish()
	check("one is one mission, not one missions", scene.monitor.stat_texts()[0][0] == "mission done" and scene.monitor.stat_texts()[2][0] == "day played", scene.monitor.stat_texts())


func _test_the_numbers_can_be_hidden() -> void:
	_finish_chapter("irl")
	saves.set_setting("rewards", "hide")
	var scene := await _open(IRL)
	scene.finish()
	check("Stars and streak: Hide leaves only the missions", scene.monitor.stat_texts().map(func(n) -> String: return n[0]) == ["missions done"], scene.monitor.stat_texts())


func _test_irl_ends_with_a_question() -> void:
	_finish_chapter("irl")
	var scene := await _open(IRL)
	scene.start()
	_play(scene)
	check("the panel asks where the cable goes", scene.data.next in scene.panel_text(), scene.panel_text())
	var light: Node = scene.devices.jack.port("jack").get_node("Light")
	var seen := {}
	for i in 60:
		scene.step(STEP)
		seen[light.is_lit] = true
	check("and the wall jack's light blinks", seen.size() == 2, seen)
	_finish_chapter("cloud")
	scene = await _open(IRL)
	scene.finish()
	check("a player who has been there isn't sent there", scene.data.next_done in scene.panel_text() and not scene.data.next in scene.panel_text(), scene.panel_text())


# --- Let it break ---------------------------------------------------------------
func _test_the_cloud_is_sent_by_hand() -> void:
	var scene := await _open(CLOUD)
	var camera: Camera3D = scene.room.camera
	var from := camera.unproject_position(scene.packet.middle() + Vector3(0, 0.02, 0))
	var to := camera.unproject_position(scene.outbox.snap_transform().origin)
	for at in [[from, true], [to, false]]:
		if not at[1]:
			for i in 8:
				var move := InputEventMouseMotion.new()
				move.position = from.lerp(to, (i + 1) / 8.0)
				move.button_mask = MOUSE_BUTTON_MASK_LEFT
				root.push_input(move)
				await physics_frame
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = at[1]
		event.position = at[0]
		root.push_input(event)
		await physics_frame
	check("dragging the packet to the Outbox sends it", scene.state == Finale.State.PLAYING and scene.flow.live.size() == 1, [scene.state, scene.flow.live.size()])
	check("the one in the tray is the one on the links now", not scene.packet.visible)
	var loose: Array = scene.find_children("End*", "RigidBody3D", true, false).filter(func(end) -> bool: return end.can_grab())
	check("and no link can be pulled out", loose.is_empty(), loose)


func _test_the_packet_turns_and_the_answer_comes() -> void:
	var scene := await _open(CLOUD)
	var way := {"laptop": ["laptop"], "server": ["server"]}
	scene.flow.packet_hopped.connect(func(from, _to, _i, at) -> void: way[from].append(at))
	var planned: Array = scene.graph.path("laptop", "server")
	scene.start()
	_play(scene, func() -> bool: return scene.broken)
	var p: Dictionary = scene.flow.live[0]
	check("the link breaks while the packet is on its way", p.at == "router_a" and p.dist > 0.0 and not scene.graph.is_link_up("router_b:port1", "server:port2"), [p.at, p.dist])
	var ports := ["router_b", "server"].map(func(id) -> Array: return scene.devices[id].ports().map(func(z) -> bool: return z.get_node("Light").is_cut))
	check("it goes red at both ends", ports.all(func(cut) -> bool: return cut.count(true) == 1), ports)
	check("the panel doesn't say a word about it", scene.data.playing in scene.panel_text() and not scene.data.end in scene.panel_text())
	_play(scene, func() -> bool: return way.server.size() > 1)
	check("the packet turns and goes the other way", way.laptop == ["laptop", "router_a", "router_b", "router_a", "router_c", "server"] and planned == ["laptop", "router_a", "router_b", "server"], way.laptop)
	var lit: int = scene.cloud.towers_lit
	_play(scene, func() -> bool: return way.server.back() == "laptop")
	check("the answer comes home the way that still works", way.server == ["server", "router_c", "router_a", "laptop"], way.server)
	check("and lights the skyline behind it", lit < 10 and scene.cloud.towers_lit == 10, [lit, scene.cloud.towers_lit])
	_play(scene)
	check("then the panel says what happened", scene.state == Finale.State.OVER and scene.data.end in scene.panel_text(), scene.panel_text())


# --- The whole trip -------------------------------------------------------------
func _test_the_trip_names_what_it_reaches() -> void:
	var scene := await _open(TRIP)
	var names := func() -> Dictionary:
		var out := {}
		for id in scene.devices:
			out[id] = scene.devices[id].get_node("Label").text
		return out
	check("only the player's own PC has a name at first", names.call().values().filter(func(n) -> bool: return n != "") == ["Your PC"], names.call())
	check("and every road is dark", scene.roads.all(func(r) -> bool: return not r.lit) and scene.roads.size() == 5)
	var early := []
	var late := []
	scene.flow.packet_hopped.connect(func(_f, _t, _i, at) -> void:
		if scene.devices[at].get_node("Label").text == "":
			late.append(at))
	scene.start()
	_play(scene, func() -> bool:
		for id in scene.devices:
			if scene.devices[id].get_node("Label").text != "" and not scene.reached.has(id):
				early.append(id)
		return false)
	check("each gets its name when the packet gets there, no sooner and no later", early.is_empty() and late.is_empty(), [early, late])
	check("DNS is asked before the server", scene.reached.find("dns") < scene.reached.find("server") and scene.reached.has("dns"), scene.reached)
	check("at the end everything has one", not "" in names.call().values() and scene.roads.all(func(r) -> bool: return r.lit), names.call())
	check("and the player was told the address DNS gives in the mission", scene._ip == "10.0.0.2")


func _test_the_trip_counts_its_path() -> void:
	var scene := await _open(TRIP)
	var way := ["server"]
	scene.flow.packet_hopped.connect(func(from, _to, index, at) -> void:
		if from == "server" and index == 1:
			way.append(at))
	scene.start()
	_play(scene)
	var headline: String = scene.page.find_child("Headline", true, false).text
	check("the page's number is how many stops its packets made", "made %d stops" % way.size() in headline and way.size() == 8, [headline, way])
	var listed: Array = Array(scene.page.find_child("Stops", true, false).text.split("  ·  "))
	check("and it names every one of them, in order", listed == way.map(func(id) -> String: return scene.devices[id].display_name), listed)
	scene.graph.set_link_up("router_b:port2", "router_c:port1", false)
	scene.graph.connect_ports("router_b:port4", "server:port1")
	scene.again()
	check("with a shorter way it would say so", "made 7 stops" in scene.page.find_child("Headline", true, false).text, scene.page.find_child("Headline", true, false).text)


func _test_strips_wait_for_the_ones_before() -> void:
	var scene := await _open(TRIP)
	var wrong := []
	for order in [[1, 2, 3, 4], [4, 3, 2, 1], [2, 1, 4, 3], [3, 1, 4, 2]]:
		scene._wait()
		for i in order.size():
			scene.page.arrive(order[i], true)
			var here: Array = order.slice(0, i + 1)
			for strip in 4:
				var all_before := range(1, strip + 2).all(func(n) -> bool: return here.has(n))
				if (scene.page.strips[strip].modulate.a == 1.0) != all_before:
					wrong.append([order, here, strip + 1])
	check("a strip shows once every strip above it is there, whatever comes first", wrong.is_empty(), wrong)


func _test_the_answer_comes_out_of_order() -> void:
	var scene := await _open(TRIP)
	var said := []
	scene.flow.packet_arrived.connect(func(from, _t, _i) -> void:
		if from == "server":
			said.append(scene.page._status.text))
	scene.start()
	var took := _play(scene)
	check("the packets come as 2, 1, 4, 3", scene.page.arrived == [2, 1, 4, 3], scene.page.arrived)
	check("and the browser says what it's waiting for", said == ["Packets here: 2. Waiting for 1.", "Packets here: 2, 1", "Packets here: 2, 1, 4. Waiting for 3.", "Packets here: 2, 1, 4, 3. All in order now."], said)
	check("the whole trip takes under a minute", took > 15.0 and took < 60.0, took)


func _test_enter_starts_the_trip() -> void:
	var scene := await _open(TRIP)
	await _click(scene, scene.enter_key.global_position)
	check("a click on the Enter key starts it", scene.state == Finale.State.PLAYING)
	scene = await _open(TRIP)
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	root.push_input(event)
	await process_frame
	check("and so does the laptop's own", scene.state == Finale.State.PLAYING)


func _test_credits_name_every_artist() -> void:
	var scene := await _open(TRIP)
	scene.finish()
	await _press(scene, "Credits")
	check("the Credits button opens the credits", scene.credits_screen != null)
	if scene.credits_screen == null:
		return
	var text := "\n".join(scene.credits_screen.ui_root.find_children("*", "Label", true, false).map(func(l) -> String: return l.text))
	# Read here on its own, not with the scene's reader.
	var file := FileAccess.get_file_as_string("res://CREDITS.md")
	var section := file.get_slice("## 3D models (CC BY 4.0)", 1).get_slice("\n## ", 0)
	var artists := RegEx.create_from_string("(?m)^\\| [^|]+ \\| \".*\" \\| ([^|]+) \\| https").search_all(section).map(func(m) -> String: return m.get_string(1))
	check("they name every CC BY artist in CREDITS.md", artists.size() == section.count("| https") and artists.size() >= 10 and artists.all(func(a) -> bool: return a in text), [artists, text])
	check("and the license, and what we changed", "CC BY 4.0" in text and "scaled" in text)
	check("and the makers, without their names", "Made by students at Open Coding Society" in text)
	var exported := ConfigFile.new()
	exported.load("res://export_presets.cfg")
	check("the file is in the app", "CREDITS.md" in exported.get_value("preset.0", "include_filter", ""))
	await _press(scene, "Close")
	check("Back closes them", scene.credits_screen == null and scene.screen.visible)


# --- All of them ------------------------------------------------------------------
func _test_skipping_ends_the_same() -> void:
	_finish_chapter("irl")
	_finish_chapter("cloud")
	for id in ALL:
		var scene := await _open(ALL[id])
		scene.start()
		_play(scene)
		check("%s plays to its end" % id, scene.state == Finale.State.OVER)
		var played := _picture(scene)
		for wait in [0.0, 2.0, 7.0]:
			scene = await _open(ALL[id])
			scene.start()
			_play(scene, Callable(), wait)
			await _press(scene, "Skip")
			check("%s: Skip after %d s ends just the same" % [id, wait], scene.state == Finale.State.OVER and _picture(scene) == played, _unlike(_picture(scene), played))
	check("each is marked as watched", saves.activity("seen") == ["finale_cloud", "finale_irl", "finale_trip"], saves.activity("seen"))


func _test_leaving_keeps_nothing() -> void:
	for id in ALL:
		for wait in [-1.0, 0.0, 4.0]:
			_opened.clear()
			manager.return_page = "roadmap:irl"
			var before: String = JSON.stringify(saves.profile)
			var scene := await _open(ALL[id])
			if wait >= 0.0:
				scene.start()
				_play(scene, Callable(), wait)
			await _click(scene, scene.room.back_button.global_position)
			scene.leave()
			check("%s: Back to menu works %s" % [id, "before it starts" if wait < 0.0 else "after %d s" % wait],
				_opened == ["res://scenes/menus/menu.tscn"] and manager.return_page == "roadmap:irl", [_opened, manager.return_page])
			_play(scene, Callable(), 40.0)
			check("and nothing is saved, however long it would have gone on", JSON.stringify(saves.profile) == before and scene.state != Finale.State.OVER)
	check("no mission was begun", manager.state == manager.State.IDLE, manager.state)


## Six seconds of chord, so Skip and Play again have to stop it themselves.
func _test_the_chord_is_only_under_the_ending() -> void:
	var sfx := root.get_node("Sfx")
	sfx.stream_for(&"finale_pad")  # waits until they're all made
	var chords := func() -> int:
		return sfx.get_children().filter(func(c) -> bool: return c is AudioStreamPlayer and c.stream != null and c.stream == sfx.stream_for(&"finale_pad")).size()
	sfx.stop(&"finale_pad")
	for id in ALL:
		var scene := await _open(ALL[id])
		scene.start()
		check("%s: the chord starts with it" % id, chords.call() == 1, chords.call())
		await _press(scene, "Skip")
		check("%s: Skip stops it" % id, chords.call() == 0, chords.call())
		scene.again()
		scene.start()
		_play(scene)
		scene.again()
		check("%s: and so does Play again" % id, chords.call() == 0, chords.call())


func _test_play_again() -> void:
	for id in ALL:
		var scene := await _open(ALL[id])
		var fresh := _picture(scene)
		for round_number in 2:
			scene.start()
			_play(scene)
			await _press(scene, "Again")
			check("%s: Play again puts everything back" % id, _picture(scene) == fresh, _unlike(_picture(scene), fresh))
		scene.start()
		check("%s: and it starts again" % id, scene.state == Finale.State.PLAYING)


func _test_reduce_motion() -> void:
	MenuTheme.reduce_motion = true
	var scene := await _open(IRL)
	scene.start()
	_play(scene)
	check("Reduce motion: the light is there at once", is_equal_approx(scene._light, 1.0) and scene._tweens.is_empty(), scene._light)
	check("the fans stay still", not scene.get_node("Pc").has_node("FanSpin"))
	var light: Node = scene.devices.jack.port("jack").get_node("Light")
	for i in 60:
		scene.step(STEP)
	check("and the jack's light is on and doesn't blink", light.is_lit)
	for path in [CLOUD, TRIP]:
		scene = await _open(path)
		scene.start()
		var between := [0]
		_play(scene, func() -> bool:
			for p in scene.flow.live:
				between[0] += int(p.dist > 0.0)
			return false)
		check("%s: a packet is at one stop and then at the next, never between" % path.get_file(), between[0] == 0 and scene.state == Finale.State.OVER, [between, scene.state])
	check("and the link still breaks", (await _broke_in_steps()))


func _broke_in_steps() -> bool:
	var scene := await _open(CLOUD)
	var way := []
	scene.flow.packet_hopped.connect(func(_f, _t, _i, at) -> void: way.append(at))
	scene.start()
	_play(scene)
	return scene.broken and way.slice(0, 5) == ["router_a", "router_b", "router_a", "router_c", "server"]


func _test_after_both_chapters_the_trip_is_next() -> void:
	_finish_chapter("irl")
	var scene := await _open(IRL)
	scene.finish()
	check("with one chapter done nobody mentions the last ending", not "The whole trip" in scene.panel_text())
	scene.leave()
	check("and the menu opens on the path", manager.return_page == "roadmap:irl")
	_finish_chapter("cloud")
	for path in [IRL, CLOUD]:
		scene = await _open(path)
		scene.finish()
		check("with both done the panel says that one is left", "The whole trip" in scene.panel_text(), scene.panel_text())
		scene.leave()
		check("and the menu opens where it is", manager.return_page == "story", manager.return_page)


func _test_a_headset_can_play_them() -> void:
	var rig := HeadsetRig.new(self)
	rig.start()
	for id in ALL:
		var scene := await _open(ALL[id])
		check("%s: in a headset it says how with a controller" % id, scene.room.in_vr and scene.data.how.headset in scene.panel_text(), scene.panel_text())
		if id == "finale_cloud":
			rig.put(rig.right, _at(scene.packet.middle()))
			await _frames()
			rig.press(rig.right, "grip_click")
			await _frames()
			rig.put(rig.right, _at(scene.outbox.snap_transform().origin + Vector3(0, 0.02, 0)))
			await _frames()
			rig.let_go(rig.right, "grip_click")
		else:
			var spot: Node3D = scene.switch_spot if id == "finale_irl" else scene.enter_key
			rig.put(rig.right, _at(spot.global_position + Vector3(0, 0.5, 0)))
			await _frames()
			rig.press(rig.right, "trigger_click")
			await _frames()
			rig.let_go(rig.right, "trigger_click")
			check("%s: a trigger away from it does nothing" % id, scene.state == Finale.State.WAITING)
			rig.put(rig.right, _at(spot.global_position + Vector3(0, 0.03, 0)))
			await _frames()
			rig.press(rig.right, "trigger_click")
		await _frames()
		check("%s: a controller starts it" % id, scene.state == Finale.State.PLAYING)
		# Arms reach about 70 cm from the shoulders, seated or standing.
		var thing: Vector3 = {"finale_irl": func() -> Vector3: return scene.switch_spot.global_position,
			"finale_cloud": func() -> Vector3: return scene.packet.home_transform.origin,
			"finale_trip": func() -> Vector3: return scene.enter_key.global_position}[id].call()
		check("%s: what to touch is in reach" % id, Vector3(clampf(thing.x, -0.2, 0.2), 1.2, 0.55).distance_to(thing) < 0.75, thing)
	await _clear()
	rig.stop()


func _at(place: Vector3) -> Transform3D:
	return Transform3D(Basis(), place)


func _frames(count := 3) -> void:
	for i in count:
		await physics_frame


## With the player's real room showing, no room and no Cloud of the game's own are
## drawn over it. No headset here can show one, so the room is told it does.
func _test_on_a_real_desk() -> void:
	var scene := await _open(TRIP, true)
	check("a real desk: the player's room stays, without the Cloud's sky and floor", scene.on_real_desk() and scene.cloud == null
		and not scene.room.get_node("Floor").visible)
	check("the towers stand behind the desk", scene.get_node("Towers").get_children().all(func(t) -> bool: return t.visible and t.global_position.z < -0.4))
	scene.start()
	_play(scene)
	check("and the trip can be played", scene.state == Finale.State.OVER and scene.page.shown() == 4)
	scene = await _open(IRL, true)
	var sun: float = scene.room.get_node("Sun").light_energy
	scene.start()
	_play(scene)
	check("Switch it all on leaves the light alone there", scene._daylight.is_empty() and scene.room.get_node("Sun").light_energy == sun and not scene._pool.visible)
	check("and a laptop has its own room back", not (await _open(IRL)).on_real_desk())


func _test_everything_is_in_view() -> void:
	for size in [Vector2i(1280, 720), Vector2i(1280, 800)]:
		root.size = size
		for id in ALL:
			var scene := await _open(ALL[id])
			scene.finish()
			var camera: Camera3D = scene.room.camera
			var frame := Rect2(Vector2.ZERO, size).grow(-4)
			var out := []
			for screen in [scene.screen, scene.room.back_button]:
				var half: Vector2 = (screen.size if "size" in screen else screen.SIZE) / 2.0
				for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					var at := camera.unproject_position(screen.to_global(Vector3(half.x * corner.x, half.y * corner.y, 0)))
					if not frame.has_point(at):
						out.append([screen.name, at])
			for device in scene.devices.values():
				for at in [device.global_position, device.get_node("Label").global_position]:
					if not frame.has_point(camera.unproject_position(at)):
						out.append([device.name, camera.unproject_position(at)])
			check("%s at %d x %d: every device, its name and the panel are in the window" % [id, size.x, size.y], out.is_empty(), out)
	root.size = Vector2i(1280, 720)


func _test_the_words_fit() -> void:
	_finish_chapter("irl")
	_finish_chapter("cloud")
	saves.profile.activity.days = range(100, 400).map(func(i) -> String: return Time.get_date_string_from_unix_time(1780000000 + i * 86400))
	for id in ALL:
		var scene := await _open(ALL[id])
		var pages := [scene._wait, scene.start]
		if id == "finale_trip":
			for step_name in ["ask", "known", "answer"]:
				pages.append(scene._tell.bind(step_name))
		pages.append(scene.finish)
		var cut := []
		for page in pages:
			page.call()
			for i in 3:
				await process_frame
			var frame: Control = scene.screen.ui_root.get_child(0)
			if frame.get_combined_minimum_size().y > scene.screen.viewport.size.y or frame.size.y > scene.screen.viewport.size.y + 0.5:
				cut.append([scene.panel_text(), frame.get_combined_minimum_size().y, scene.screen.viewport.size.y])
		check("%s: the panel's words fit on it" % id, cut.is_empty(), cut)
		if scene.has_node("Monitor"):
			var fits: bool = scene.page.get_child(1).get_combined_minimum_size().y <= scene.page.size.y if id == "finale_trip" else not scene.monitor.overflows()
			check("%s: and the monitor's" % id, fits, scene.page.get_child(1).get_combined_minimum_size() if id == "finale_trip" else scene.monitor.content_height())
	var odd := RegEx.create_from_string("[—–!]").search(FileAccess.get_file_as_string("res://data/finales.json"))
	check("and there are no long dashes or exclamation marks in them", odd == null, odd.get_string() if odd else "")


func _test_they_are_light() -> void:
	for id in ALL:
		var scene := await _open(ALL[id])
		scene.start()
		var w := {"draws": 0, "casters": 0, "lights": 0, "screens": 0}
		for when in ["playing", "over"]:
			if when == "over":
				scene.finish()
				await process_frame
			var now := _weigh(scene)
			for key in w:
				w[key] = maxi(w[key], now[key])
		var most := TRIP_DRAWS_MOST if id == "finale_trip" else DRAWS_MOST
		check("%s: at most %d things to draw (%d), %d with a shadow (%d), 1 light (%d), 2 screens (%d)" % [id, most, w.draws, CASTERS_MOST, w.casters, w.lights, w.screens],
			w.draws <= most and w.casters <= CASTERS_MOST and w.lights <= 1 and w.screens <= 2, w)


func _weigh(scene: Node) -> Dictionary:
	var out := {"draws": 0, "casters": 0, "lights": 0, "screens": scene.find_children("*", "SubViewport", true, false).size()}
	var shadows: bool = scene.room.get_node("Sun").shadow_enabled
	for node: VisualInstance3D in scene.find_children("*", "VisualInstance3D", true, false):
		if not node.is_visible_in_tree():
			continue
		if node is Light3D:
			out.lights += 1
		elif node is Label3D:
			out.draws += 1
		elif node is MeshInstance3D and node.mesh:
			out.draws += node.mesh.get_surface_count()
			if shadows and node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				out.casters += node.mesh.get_surface_count()
		elif node is MultiMeshInstance3D:
			out.draws += 1
	out.draws += out.casters
	return out


## The room's light and colors are shared by every mission: an ending changes a
## copy.
func _test_other_scenes_keep_their_light() -> void:
	var look := func(scene: Node) -> Array:
		var world: WorldEnvironment = scene.find_child("WorldEnvironment", true, false)
		return [world.environment.ambient_light_energy, world.environment.ambient_light_color, world.environment.background_energy_multiplier,
			scene.find_child("room_ceiling_led", true, false).material_override.albedo_color]
	var before: Array = look.call(await _open("res://scenes/setup_pc/go_online.tscn"))
	for id in ALL:
		await _open(ALL[id])
	check("a mission after the endings looks as it did before", look.call(await _open("res://scenes/setup_pc/go_online.tscn")) == before, before)


## The desk's wires, once they have found their way: over or round everything,
## not through it, and not under the desk.
func _test_wires_hang_clear() -> void:
	for path in [IRL, TRIP]:
		var scene := await _open(path)
		for i in 120:
			await physics_frame
		var through := []
		var under := []
		var wires := scene.find_children("*", "Node3D", true, false).filter(func(n) -> bool: return n.get_script() == Cable)
		for wire in wires:
			for i in 101:
				var at: Vector3 = wire.wire_point(i / 100.0)
				if at.y < 0.9:
					under.append([wire.name, at])
				var ends: Array = wire.wire_ends()
				if minf(at.distance_to(ends[0]), at.distance_to(ends[1])) < 0.03:
					continue
				for id in scene.devices:
					var model: Node = scene.get_node("Pc/Case") if id == "pc" else scene.devices[id].get_node_or_null("OcsModel")
					if model == null:
						continue
					for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
						if mesh.is_visible_in_tree() and mesh.get_aabb().grow(-0.002).has_point(mesh.global_transform.affine_inverse() * at) and not id in through.map(func(t) -> String: return t[1] if t[0] == wire.name else ""):
							through.append([wire.name, id])
		check("%s: no wire goes through a device" % path.get_file(), through.is_empty() and wires.size() >= 4, through)
		check("%s: or under the desk's top" % path.get_file(), under.is_empty(), under.slice(0, 3))


## Every sound an ending asks for by name is one the game has, and is played.
func _test_every_sound_is_heard() -> void:
	var sfx := root.get_node("Sfx")
	sfx.stream_for(&"click")  # waits until they're all made
	var asked := {}
	var heard := {}
	for file in ["finale", "finale_irl", "finale_cloud", "finale_trip"]:
		for found in RegEx.create_from_string("sound\\(&\"([a-z_]+)\"").search_all(FileAccess.get_file_as_string("res://scripts/story/%s.gd" % file)):
			asked[found.get_string(1)] = true
	var listen := func(sound: StringName, _at) -> void: heard[String(sound)] = true
	sfx.played.connect(listen)
	for path in ALL.values():
		var scene := await _open(path)
		scene.start()
		while scene.state == Finale.State.PLAYING:
			_play(scene, Callable(), 0.2)
			await process_frame  # the same sound twice in a frame is heard once
	sfx.played.disconnect(listen)
	check("every sound the endings ask for is heard", asked.size() >= 8 and asked.keys().all(func(s) -> bool: return heard.has(s)), [asked.keys(), heard.keys()])
	check("and the PC's own start and the packets", ["boot", "fan", "packet"].all(func(s) -> bool: return heard.has(s)), heard.keys())
