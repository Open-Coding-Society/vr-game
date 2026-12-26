extends SceneTree
## Sound checks: the Sfx autoload (scripts/audio/sfx.gd), the sounds it
## builds, the signals it listens to, and Settings' volume slider
## (scripts/ui/volume_row.gd). Headless Godot has no sound card (a dummy
## driver), so these check what plays, not how it sounds.
##
##   godot --headless --script res://tests/run_sound_tests.gd

const Sfx := preload("res://scripts/audio/sfx.gd")
const SnapZone := preload("res://scripts/snap_zone.gd")
const MonitorScreen := preload("res://scripts/parts/monitor_screen.gd")
const BackButton := preload("res://scripts/ui/back_button.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const PartsCatalog := preload("res://scripts/parts/parts_catalog.gd")
const VolumeRow := preload("res://scripts/ui/volume_row.gd")
const LocalSaveBackend := preload("res://scripts/save/local_save_backend.gd")
const CableScene := preload("res://scenes/parts/cable.tscn")
const Workbench := preload("res://scenes/workbench.tscn")
const SwapSsd := preload("res://scenes/build_computer/swap_ssd.tscn")
const SendPackets := preload("res://scenes/network/send_packets.tscn")
const Diagnose := preload("res://scenes/build_computer/diagnose_failure.tscn")
const CoolerPaste := preload("res://scenes/build_computer/cooler_paste.tscn")
const Distribute := preload("res://scenes/network/distribute.tscn")
const OpenWorld := preload("res://scenes/open_world/open_world.tscn")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const MenuScene := preload("res://scenes/menus/menu.tscn")

const ScriptErrors := preload("res://tests/script_errors.gd")
const TEST_SAVE := "user://test_ocsvr_sound_save.json"

var _failures: Array[String] = []
## A crashed check fails the run.
var _errors := ScriptErrors.watch()
var sfx: Node
var saves: Node
## What the autoload played, as [name, where] pairs (the spy).
var heard: Array = []
## And at what pitch, as [name, pitch].
var notes: Array = []
## And on which frame.
var frames: Array = []
var _made: Array[Node] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	sfx = root.get_node_or_null("Sfx")
	saves = root.get_node_or_null("SaveService")
	var manager := root.get_node_or_null("TrainingManager")
	if manager:
		manager.auto_advance = false
		manager.scene_opener = func(_path: String) -> void: pass
	if sfx == null or saves == null:
		check("the Sfx and SaveService autoloads are loaded", false)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
		saves.use_backend(LocalSaveBackend.new(TEST_SAVE))
		sfx.played.connect(func(sound: StringName, at) -> void:
			heard.append([sound, at])
			frames.append(Engine.get_process_frames())
			notes.append([sound, sfx._last_pitch[sound]]))
		for test in [_test_every_sound_exists, _test_sounds_are_short_and_quiet, _test_built_at_start_up,
				_test_never_waits, _test_world_sounds_keep_their_level, _test_play, _test_players_are_reused, _test_volume_saved_and_applied,
				_test_volume_at_start_up, _test_snap_zone_hooks, _test_cable_plug_hook, _test_scene_setup_is_quiet,
				_test_only_the_player_makes_noise, _test_a_saved_desk_opens_in_silence, _test_leaving_stops_the_room, _test_the_endings_chord_stops_with_it, _test_a_mistake_is_heard_once,
				_test_a_part_is_heard_from_hand_to_slot, _test_parts_have_their_own_sounds, _test_static_without_the_strap,
				_test_set_down_on_the_desk, _test_a_mistake_is_not_like_not_yet,
				_test_packets_are_notes, _test_link_lights_follow_the_hand, _test_endings_take_turns,
				_test_a_faulty_pc_beeps, _test_results_are_heard_once, _test_parallel_by_ear,
				_test_real_drop_plays_snap, _test_buttons_click, _test_boot_and_fans, _test_the_fans_settle, _test_done_after_boot,
				_test_settings_volume_slider, _test_slider_lets_go_off_screen]:
			heard.clear()
			await test.call()
			await _clean()
		saves.set_setting(Sfx.SETTING, str(Sfx.DEFAULT_VOLUME))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func check(label: String, ok: bool, detail = "") -> void:
	var why := str(detail)
	print(("PASS  " if ok else "FAIL  ") + label + ("" if ok or why == "" else "   [%s]" % why))
	if not ok:
		_failures.append(label)


func _add(node: Node) -> Node:
	root.add_child(node)
	_made.append(node)
	return node


func _clean() -> void:
	for node in _made:
		if is_instance_valid(node):
			node.queue_free()
	_made.clear()
	await process_frame
	await process_frame


## Waits out the frame a scene loads in, when snaps are the scene setting up.
func _settle() -> void:
	for i in 3:
		await process_frame
	for i in 3:
		await physics_frame


func _names() -> Array:
	return heard.map(func(h) -> StringName: return h[0])


# ---------------------------------------------------------------- the sounds

func _test_every_sound_exists() -> void:
	var wanted := [&"click", &"snap", &"plug", &"unplug", &"wrong", &"refuse", &"probe", &"done", &"boot", &"fan"]
	var missing := wanted.filter(func(s) -> bool: return not sfx.names().has(s))
	check("every named sound exists (snap, plug, wrong, done, click, boot, fan, ...)", missing.is_empty(), missing)
	var empty := []
	for sound in sfx.names():
		var stream: AudioStreamWAV = sfx.stream_for(sound)
		if stream == null or stream.data.size() < 200 or stream.format != AudioStreamWAV.FORMAT_16_BITS:
			empty.append(sound)
	check("every sound is real audio, not empty", empty.is_empty(), empty)


func _test_sounds_are_short_and_quiet() -> void:
	var problems := []
	for sound in sfx.names():
		var stream: AudioStreamWAV = sfx.stream_for(sound)
		var peak := 0
		var sum := 0
		for i in range(0, stream.data.size(), 2):
			var value := stream.data.decode_s16(i)
			peak = maxi(peak, absi(value))
			sum += value
		# Off centre, or not starting from silence: a thud of its own.
		if absf(sum * 2.0 / stream.data.size()) > 200.0:
			problems.append("%s is off centre (%d)" % [sound, sum * 2 / stream.data.size()])
		if absi(stream.data.decode_s16(0)) > 300 and sound != &"hum":
			problems.append("%s starts with a click (%d)" % [sound, stream.data.decode_s16(0)])
		var last := absi(stream.data.decode_s16(stream.data.size() - 2))
		if sound == &"hum":
			# It goes on, so its end has to run into its start.
			last = absi(last - absi(stream.data.decode_s16(0)))
			if stream.loop_mode != AudioStreamWAV.LOOP_FORWARD or stream.loop_end * 2 != stream.data.size():
				problems.append("the hum doesn't loop")
			peak *= 4  # it's meant to be hardly there
		var longest: float = {&"boot": 1.5, &"fan": 1.5, &"done": 0.9, &"act_done": 1.7, &"post_beep": 0.5, &"post_beep_long": 2.1, &"hum": 2.0, &"finale_pad": 6.0}.get(sound, 0.3)
		if stream.get_length() > longest:
			problems.append("%s is %.2f s (at most %.1f)" % [sound, stream.get_length(), longest])
		# Quiet: well under full scale (about -6 dB at most), but audible.
		if peak > 16000:
			problems.append("%s is loud (peak %d)" % [sound, peak])
		if peak < 2500:
			problems.append("%s is too quiet to hear (peak %d)" % [sound, peak])
		if last > 300:
			problems.append("%s ends with a click (%d)" % [sound, last])
	check("sounds are short (boot and fans under 1.5 s, the rest mostly under 0.3 s), quiet and end cleanly",
		problems.is_empty(), problems)
	var wrong: Array = Sfx.RECIPES.wrong
	check("a wrong move is low, not an alarm: its notes are under 200 Hz, what's over them is faint, and it doesn't buzz",
		wrong.all(func(l) -> bool: return (l.hz[0] < 200.0 or l.gain <= 0.08) and not l.has("buzz")))


func _test_built_at_start_up() -> void:
	var before: AudioStreamWAV = sfx.stream_for(&"boot")
	check("every sound is there from the first play, with no waiting for one to be built",
		before != null and sfx.names().size() == Sfx.RECIPES.size(), sfx.names().size())
	sfx.play(&"boot")
	check("playing reuses the built sound instead of making it again", sfx.stream_for(&"boot") == before)


## The sounds take a while to make in the headset. A click before they're ready
## is silent; it never stops the picture.
func _test_never_waits() -> void:
	var quickest := INF
	for i in 3:
		var fresh: Node = Sfx.new()
		_add(fresh)
		var from := Time.get_ticks_usec()
		fresh.play(&"done")
		quickest = minf(quickest, (Time.get_ticks_usec() - from) / 1000.0)
	check("a sound asked for while they are still being made doesn't hold up the game", quickest < 10.0, "%.0f ms" % quickest)


## The recipes set how loud each sound is. On the way out nothing may make it
## louder than that, or dull it, and all of them together may not crackle.
func _test_world_sounds_keep_their_level() -> void:
	var world := sfx.get_children().filter(func(c) -> bool: return c is AudioStreamPlayer3D)
	check("a sound at arm's length is no louder than its recipe", world.all(func(p) -> bool: return p.max_db <= 0.0), world[0].max_db)
	check("and not dulled by the distance filter", world.all(func(p) -> bool: return p.attenuation_filter_cutoff_hz >= 20500.0), world[0].attenuation_filter_cutoff_hz)
	var bus := AudioServer.get_bus_index(Sfx.BUS)
	var limiters := range(AudioServer.get_bus_effect_count(bus)).filter(func(i) -> bool: return AudioServer.get_bus_effect(bus, i) is AudioEffectHardLimiter)
	check("one limiter keeps many sounds at once from crackling", limiters.size() == 1
		and AudioServer.get_bus_effect(bus, limiters[0]).ceiling_db <= -1.0, limiters)


# ---------------------------------------------------------------- playing

func _test_play() -> void:
	check("a flat sound plays", sfx.play(&"click"))
	check("an unknown name is quietly skipped, no crash", not sfx.play(&"kazoo") and not sfx.play(&""))
	check("a sound in the world plays where it happens", sfx.play(&"snap", Vector3(0.2, 0.9, -0.3)))
	check("the spy hears both, with where", heard.size() == 2 and heard[0] == [&"click", null]
		and heard[1] == [&"snap", Vector3(0.2, 0.9, -0.3)], heard)
	check("the same sound twice in one frame is heard once", not sfx.play(&"click"))
	check("unless it's another note", sfx.play(&"click", null, 1.5))
	await process_frame
	check("and again on the next frame", sfx.play(&"click"))
	await process_frame
	heard.clear()
	sfx.recent.clear()
	var there := _add(Node3D.new()) as Node3D
	there.global_position = Vector3(1, 2, 3)
	check("it can come from a node, at another pitch, and quieter", sfx.play("done", there, 1.5, -6.0) and heard == [[&"done", Vector3(1, 2, 3)]]
		and sfx.get_children().any(func(p) -> bool: return p is AudioStreamPlayer3D and is_equal_approx(p.pitch_scale, 1.5) and is_equal_approx(p.volume_db, -6.0)), heard)
	await process_frame
	check("the design's names work too", sfx.play("snap_part") and sfx.play("miss") and Sfx.ALSO.values().all(func(s) -> bool: return Sfx.RECIPES.has(String(s))))
	check("the last sounds can be asked for", sfx.recent == [&"done", &"snap", &"wrong"], sfx.recent)
	for i in 40:
		sfx.play(&"tile" if i % 2 else &"click", null, 1.0 + i * 0.01)
	check("only the last few", sfx.recent.size() == Sfx.REMEMBERED, sfx.recent.size())


func _test_players_are_reused() -> void:
	var before: int = sfx.get_child_count()
	for i in 20:
		sfx.play(&"snap", Vector3(i * 0.1, 1, 0))
		sfx.play(&"done")
		await process_frame
	var players := sfx.get_children().filter(func(c) -> bool: return c is AudioStreamPlayer3D or c is AudioStreamPlayer)
	check("many sounds make no new players (a fixed pool)", sfx.get_child_count() == before
		and players.size() == Sfx.WORLD_PLAYERS + 1 + Sfx.FLAT_PLAYERS and players.size() <= 11, [before, sfx.get_child_count(), players.size()])
	var world := sfx.get_children().filter(func(c) -> bool: return c is AudioStreamPlayer3D)
	var flat := sfx.get_children().filter(func(c) -> bool: return c is AudioStreamPlayer)
	check("world sounds are positional, menu sounds flat", world.size() == Sfx.WORLD_PLAYERS + 1 and flat.size() == Sfx.FLAT_PLAYERS)
	check("every player is on the Sfx bus", players.all(func(c) -> bool: return c.bus == Sfx.BUS))


# ---------------------------------------------------------------- volume

func _bus_db() -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Sfx.BUS))


func _test_volume_saved_and_applied() -> void:
	check("the Sfx bus exists and goes to Master", AudioServer.get_bus_index(Sfx.BUS) > 0
		and AudioServer.get_bus_send(AudioServer.get_bus_index(Sfx.BUS)) == &"Master")
	check("a fresh save has the default volume", is_equal_approx(sfx.volume, Sfx.DEFAULT_VOLUME / 100.0), sfx.volume)
	saves.set_setting(Sfx.SETTING, "40")
	check("a saved volume is applied straight away", is_equal_approx(sfx.volume, 0.4)
		and is_equal_approx(_bus_db(), linear_to_db(0.4)), [sfx.volume, _bus_db()])
	saves.load_profile()
	check("and it is in the save file", saves.setting(Sfx.SETTING) == "40", saves.setting(Sfx.SETTING))
	saves.set_setting(Sfx.SETTING, "0")
	check("at 0 the bus is muted and nothing plays", AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS))
		and not sfx.play(&"click") and heard.is_empty(), heard)
	saves.set_setting(Sfx.SETTING, "loud")
	check("a broken value falls back to the default", is_equal_approx(sfx.volume, Sfx.DEFAULT_VOLUME / 100.0), sfx.volume)
	saves.set_setting(Sfx.SETTING, "250")
	check("the volume stays between 0 and 100", is_equal_approx(sfx.volume, 1.0), sfx.volume)
	saves.set_setting(Sfx.SETTING, "70")
	check("turned up again, it is unmuted", not AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.BUS)))


func _test_volume_at_start_up() -> void:
	saves.set_setting(Sfx.SETTING, "35")
	# A second Sfx, as the game makes one when it starts with this save.
	var fresh: Node = Sfx.new()
	fresh.name = "SfxAtStart"
	_add(fresh)
	check("at start-up the saved volume is applied", is_equal_approx(fresh.volume, 0.35)
		and is_equal_approx(_bus_db(), linear_to_db(0.35)), fresh.volume)
	saves.set_setting(Sfx.SETTING, "70")


# ---------------------------------------------------------------- hooks

func _zone() -> SnapZone:
	var zone := SnapZone.new()
	zone.position = Vector3(0.3, 0.9, -0.2)
	_add(zone)
	return zone


## A part the player has just let go of: only then does a slot make a sound.
func _part(type := &"") -> GrabbablePart:
	var part := GrabbablePart.new()
	part.part_type = type
	_add(part)
	return part


func _test_snap_zone_hooks() -> void:
	var zone := _zone()
	var part := _part()
	await _settle()
	part.dropped.emit(part)
	zone.snapped.emit(zone, part)
	check("a zone's snapped plays the snap sound, from the zone", heard.size() == 1 and heard[0][0] == &"snap"
		and heard[0][1].is_equal_approx(zone.global_position), heard)
	for pair in [["rejected", &"wrong"], ["blocked", &"wrong"], ["refused", &"refuse"], ["removed", &"unplug"], ["probed", &"probe"]]:
		heard.clear()
		await process_frame
		if pair[0] == "removed":
			part.is_held = true  # pulled out by hand
		else:
			part.dropped.emit(part)
		zone.emit_signal(pair[0], zone, part)
		check("a zone's %s plays %s" % pair, _names() == [pair[1]], _names())
	heard.clear()
	await process_frame
	zone.swapped.emit(zone, part)
	check("swapped plays nothing of its own (the snap after it does)", heard.is_empty(), heard)


func _test_cable_plug_hook() -> void:
	var zone := _zone()
	var cable: Node3D = CableScene.instantiate()
	_add(cable)
	await _settle()
	cable.get_node("EndA").part_type = &"hdmi"
	cable.get_node("EndA").dropped.emit(cable.get_node("EndA"))
	zone.snapped.emit(zone, cable.get_node("EndA"))
	check("a cable's plug going into a port plays the plug sound, not the snap", _names() == [&"plug"], _names())


func _test_scene_setup_is_quiet() -> void:
	var zone := _zone()
	var part := _part()
	# The same frame the zone arrived in: a scene putting its parts in place.
	zone.snapped.emit(zone, part)
	check("snaps while a scene is loading are not heard", heard.is_empty(), heard)
	await _settle()
	part.dropped.emit(part)
	zone.snapped.emit(zone, part)
	check("but the player's are", _names() == [&"snap"], _names())


## Parts also move without the player: a cable that starts plugged in, a saved
## desk, the parts that go home when what they were in is swapped.
func _test_only_the_player_makes_noise() -> void:
	var zone := _zone()
	zone.accepts = &"ram"
	zone.capacity = 2
	var parts := [_part(&"ram"), _part(&"ram")]
	await _settle()
	for part in parts:
		zone.judge(part)
	check("a part put in by the game is silent", zone.is_filled() and heard.is_empty(), _names())
	await process_frame
	zone.eject_all()
	check("so are parts sent home", heard.is_empty(), _names())
	heard.clear()
	_add(SendPackets.instantiate())
	await _settle()
	await _settle()
	check("a mission that starts cabled opens in silence", heard.is_empty(), _names())


func _test_a_saved_desk_opens_in_silence() -> void:
	var world: Node3D = OpenWorld.instantiate()
	_add(world)
	await _settle()
	world.clear_desk()
	var board = world.place("board_mid", Transform3D(Basis(), Vector3(0, 0.9, 0)))
	var ram = world.place("ram_mid", Transform3D(Basis(), Vector3(0.3, 0.9, 0)))
	var slot = board.find_children("ram_*", "Area3D", true, false)[0]
	await _settle()
	check("a part goes into a board on the desk", world.try_install(ram, slot))
	world.save_layout()
	await _clean()
	heard.clear()
	world = OpenWorld.instantiate()
	_add(world)
	# A PC that was left on starts as the desk opens.
	world.monitor.boot_started.emit(world.monitor)
	await _settle()
	await _settle()
	check("a saved desk opens in silence, with its PC on", world.items().size() == 2 and heard.is_empty(), [world.items().size(), _names()])
	world.clear_desk()


## The sounds outlive the scene, so one that's still going has to be stopped.
func _test_leaving_stops_the_room() -> void:
	var manager := root.get_node("TrainingManager")
	manager.begin("build_computer.install_ram")
	manager.note_grab()
	sfx.play(&"boot", Vector3(0, 1, 0))
	await process_frame
	sfx.play(&"click")
	manager.leave()
	var going := sfx.get_children().filter(func(c) -> bool: return c is AudioStreamPlayer3D and c.stream != null)
	check("leaving a mission stops what was playing in the room", going.is_empty(), going.map(func(p) -> float: return p.stream.get_length()))


## The endings' chord lasts six seconds and has no place in the room. It belongs to
## the ending all the same; the click that left it and the chime are over soon.
func _test_the_endings_chord_stops_with_it() -> void:
	sfx.stream_for(&"finale_pad")  # waits until they're all made
	for left in [root.get_node("TrainingManager").mission_left.emit.bind(""), scene_changed.emit]:
		await process_frame
		sfx.play(&"finale_pad")
		sfx.play(&"click")
		sfx.play(&"done")
		left.call()
		var going: Array = sfx.get_children().filter(func(c) -> bool: return c is AudioStreamPlayer and c.stream != null).map(func(c): return c.stream)
		check("leaving an ending stops its chord", not going.has(sfx.stream_for(&"finale_pad")), going.size())
		check("but not a click or the mission-complete chime", going.has(sfx.stream_for(&"click")) and going.has(sfx.stream_for(&"done")), going.size())


## In a mission the manager says what's a mistake, so it's heard once, however
## it came about.
func _test_a_mistake_is_heard_once() -> void:
	var mission: Node3D = SwapSsd.instantiate()
	_add(mission)
	await _settle()
	var manager := root.get_node("TrainingManager")
	manager.note_grab()
	var driver: GrabbablePart = mission.get_node("ToolRack/Screwdriver")
	var tray: Node3D = mission.get_node("OldTray")
	driver.grab()
	driver.move_middle(tray.snap_transform().origin)
	await _settle()
	driver.drop()
	check("one wrong drop is one mistake and one sound", manager.mistakes == 1 and _names() == [&"wrong"], [manager.mistakes, _names()])
	check("from the slot it was dropped on", heard.size() == 1 and heard[0][1] is Vector3 and heard[0][1].is_equal_approx(tray.global_position), heard)
	heard.clear()
	for i in 2:
		await process_frame
	manager.note_mistake()
	check("a mistake no slot tells about is heard too", _names() == [&"wrong"], _names())
	manager.leave()


func _test_real_drop_plays_snap() -> void:
	var bench: Node3D = Workbench.instantiate()
	_add(bench)
	await _settle()
	for i in 3:
		await physics_frame
	var ram = bench.get_node("RamStick")
	var slot: Node3D = bench.get_node("Motherboard/RamSlot")
	ram.grab()
	ram.global_position = slot.global_position + Vector3(0, 0.05, 0)
	for i in 3:
		await physics_frame
	ram.drop()
	for i in 3:
		await physics_frame
	check("dropping the RAM into its slot in the practice mission clicks it in", ram.is_installed and _names() == [&"snap_ram"], _names())


## Picks a part up with the mouse and lets it go over a slot, as a player does.
func _drag(mission: Node3D, part: GrabbablePart, to: Vector3) -> void:
	var grabber = mission.get_node("Room/MouseGrabber")
	var camera: Camera3D = mission.get_node("Room/Camera3D")
	grabber.try_grab_at(camera.unproject_position((part.get_node("CollisionShape3D") as Node3D).global_position))
	await _settle()
	grabber.carry_to(camera.unproject_position(to))
	await physics_frame
	grabber.release()
	await _settle()


func _test_a_part_is_heard_from_hand_to_slot() -> void:
	var bench: Node3D = Workbench.instantiate()
	_add(bench)
	await _settle()
	sfx.recent.clear()
	await _drag(bench, bench.get_node("RamStick"), bench.get_node("Motherboard/RamSlot").snap_transform().origin)
	check("picking up the RAM and putting it in: a tick, then its two latches", sfx.recent.slice(0, 2) == [&"pickup", &"snap_ram"], sfx.recent)


## Every kind of part and tool in the game has a sound that exists, and the ones
## that teach something have their own.
func _test_parts_have_their_own_sounds() -> void:
	var types := {}
	var registry = root.get_node("TrainingManager").registry
	for id in registry.missions:
		var mission: Dictionary = registry.mission(id)
		for path in mission.get("parts", {}):
			types[StringName(mission.parts[path].type)] = true
		for path in mission.get("slots", {}):
			types[StringName(mission.slots[path].get("tool", mission.slots[path].get("accepts", "ram")))] = true
	var catalog = PartsCatalog.shared()
	for id in catalog.items:
		types[StringName(catalog.item(id).type)] = true
		for end in catalog.item(id).get("cable", {}).get("ends", []):
			types[StringName(end)] = true
	types.erase(&"")
	var part := _part()
	var missing := []
	var plain := []
	for type in types:
		part.part_type = type
		var sound: StringName = Sfx.sound_of(part)
		if not sfx.names().has(sound):
			missing.append(type)
		if sound == &"snap":
			plain.append(type)
	check("every kind of part and tool has a sound (%d kinds)" % types.size(), missing.is_empty() and types.size() > 40, [types.size(), missing])
	# Drives really are a plain click. The last few never go into a slot.
	var may := [&"storage", &"drive", &"old_ssd", &"device", &"tool", &"power_strip", &"cable", &"multimeter"]
	check("only drives, and things no slot takes, use the plain click", plain.all(func(t) -> bool: return may.has(t)), plain)
	part.part_type = &"screwdriver"
	check("a tool step sounds like the tool", Sfx.sound_of(part, &"screwdriver") == &"screw")


func _test_static_without_the_strap() -> void:
	var mission: Node3D = SwapSsd.instantiate()
	_add(mission)
	await _settle()
	var manager := root.get_node("TrainingManager")
	var grabber = mission.get_node("Room").grabber
	var drive: GrabbablePart = mission.get_node("NewSsd")
	var touch := func() -> void:
		heard.clear()
		if drive.grab():
			grabber.held = drive
			grabber.part_grabbed.emit(drive)
	touch.call()
	check("touching a drive without the strap is static, with a spark", _names() == [&"zap"] and manager.mistakes == 1 and sfx._spark.visible, [_names(), manager.mistakes])
	await process_frame
	check("and nothing else: no wrong move, no pick up", _names() == [&"zap"], _names())
	var until := Time.get_ticks_msec() + 1000
	while sfx._spark.visible and Time.get_ticks_msec() < until:
		await process_frame
	check("the spark is gone at once", not sfx._spark.visible and not sfx.is_processing())
	MenuTheme.reduce_motion = true
	await process_frame
	touch.call()
	check("with Reduce motion there's the sound but no spark", _names() == [&"zap"] and not sfx._spark.visible, _names())
	MenuTheme.reduce_motion = false
	var strap: GrabbablePart = mission.get_node("ToolRack/WristStrap")
	for zone in mission.zones:
		if zone.accepts == &"wrist_strap":
			zone.judge(strap)
	await process_frame
	touch.call()
	await process_frame
	check("with the strap on, it's just picked up", _names() == [&"pickup"] and mission.is_strap_on(), _names())
	manager.leave()


func _test_set_down_on_the_desk() -> void:
	var world: Node3D = OpenWorld.instantiate()
	_add(world)
	await _settle()
	world.clear_desk()
	var ram: GrabbablePart = world.place("ram_mid", Transform3D(Basis(), Vector3(0.3, 0.95, 0)))
	await _settle()
	heard.clear()
	ram.grab()
	ram.global_position = Vector3(0.1, 1.0, 0.1)
	ram.drop()
	world.room.grabber.part_dropped.emit(ram)
	await process_frame
	check("a part set down on Open World's desk is heard on it", _names() == [&"place"], _names())
	world.clear_desk()


## Nobody can tell from the sound that a friend made a mistake if it's harsh,
## and "not yet" isn't one.
func _test_a_mistake_is_not_like_not_yet() -> void:
	var notes := func(sound: String) -> Array: return Sfx.RECIPES[sound].filter(func(l) -> bool: return l.has("hz")).map(func(l) -> float: return l.at)
	var wrong: Array = Sfx.RECIPES.wrong
	var low := wrong.filter(func(l) -> bool: return l.hz[0] < 200.0)
	check("a mistake is two notes going down", low.size() == 2 and low[1].hz[0] < low[0].hz[0] and low[1].at > low[0].at)
	check("not yet is one note that stays where it is", notes.call("refuse").all(func(at) -> bool: return at == 0.0)
		and Sfx.RECIPES.refuse.all(func(l) -> bool: return l.hz[0] == l.hz[1]))


func _test_buttons_click() -> void:
	var button := Button.new()
	_add(button)
	button.pressed.emit()
	check("any button's press clicks", _names() == [&"click"], _names())
	heard.clear()
	await process_frame
	var back: Node3D = BackButton.new()
	_add(back)
	back.pressed.emit()
	check("a mission's Back to menu plate has its own, lower one", _names() == [&"ui_back"], _names())
	heard.clear()
	await process_frame
	var hint: Node3D = preload("res://scripts/ui/hint_button.gd").new()
	_add(hint)
	hint.pressed.emit()
	check("the I'm stuck plate looks the same but goes nowhere, so it clicks", _names() == [&"click"], _names())
	heard.clear()
	var menu := await _menu_on_settings()
	menu.find_button("BackButton").pressed.emit()
	check("and so has a page's Back button", _names() == [&"ui_back"], _names())


func _monitor() -> Node3D:
	var screen: Node3D = MonitorScreen.new()
	screen.name = "MonitorScreen"
	screen.line_seconds = 0.0
	screen.position = Vector3(0, 1.1, -0.5)
	_add(screen)
	return screen


func _test_boot_and_fans() -> void:
	var screen := _monitor()
	await _settle()
	await screen.play_boot(PackedStringArray(["POST... OK", "Desktop"]))
	check("a PC booting plays the boot sound and its fans spinning up, at the monitor",
		_names().has(&"boot") and _names().has(&"fan")
		and heard.all(func(h) -> bool: return h[1] is Vector3 and h[1].is_equal_approx(screen.global_position)), heard)


func _test_the_fans_settle() -> void:
	var screen := _monitor()
	await _settle()
	screen.visible = true
	screen.boot_started.emit(screen)
	check("the fans go on after they've spun up, at the monitor", sfx._hum.stream == sfx.stream_for(&"hum") and sfx._hum.global_position.is_equal_approx(screen.global_position))
	check("fading in under the spin up", sfx._hum.volume_db < -30.0, sfx._hum.volume_db)
	sfx._hum_fade.custom_step(2.0)
	check("until they're at their own level", is_equal_approx(sfx._hum.volume_db, 0.0), sfx._hum.volume_db)
	sfx._hum_fade.custom_step(12.0)
	check("and nearly gone after a while", is_equal_approx(sfx._hum.volume_db, Sfx.HUM_SETTLED_DB), sfx._hum.volume_db)
	screen.visible = false
	check("they stop when the monitor goes off", sfx._hum.stream == null)
	await process_frame
	screen.visible = true
	screen.boot_started.emit(screen)
	sfx._leave_the_room()
	check("and when the player leaves", sfx._hum.stream == null)
	sfx.set_volume(0.0)
	await process_frame
	screen.boot_started.emit(screen)
	check("with the volume at 0 there are none", sfx._hum.stream == null)
	sfx.apply_saved_volume()


func _test_done_after_boot() -> void:
	var manager := root.get_node("TrainingManager")
	check("the Sfx listens to the TrainingManager's module_completed", manager.module_completed.is_connected(sfx._on_module_completed))
	sfx._on_module_completed("build_computer.identify_components", 100, 30)
	await process_frame
	check("a task finished with no boot plays done", _names() == [&"done"], _names())
	await _play_out()
	heard.clear()
	var screen := _monitor()
	await _settle()
	screen.line_seconds = 0.05
	# As a boot mission ends: module_completed, then its monitor boots.
	sfx._on_module_completed("setup_pc.power_on", 100, 30)
	screen.play_boot(PackedStringArray(["POST... OK", "BIOS", "Desktop"]))
	await process_frame
	await process_frame
	check("in a boot mission, done waits while the PC boots", _names().has(&"boot") and not _names().has(&"done"), _names())
	await screen.boot_finished
	await process_frame
	check("and plays when the boot is over", _names().back() == &"done", _names())


## Plays the line out: everything that was waiting its turn.
func _play_out() -> void:
	var until := Time.get_ticks_msec() + 8000
	while sfx.is_processing() and Time.get_ticks_msec() < until:
		await process_frame


## Send packets, with its flow stepped by hand.
func _packets() -> Node3D:
	var mission: Node3D = SendPackets.instantiate()
	_add(mission)
	await _settle()
	heard.clear()
	notes.clear()
	return mission


func _test_packets_are_notes() -> void:
	var mission := await _packets()
	mission.flow.set_process(false)
	mission.flow.next_delays = [0.6, 0.0, 0.9, 0.3]
	var ids: Array = mission.devices.keys().filter(func(id) -> bool: return mission.graph.devices[id] == "pc" or mission.devices[id].screen() != null)
	mission.flow.send(ids[0], ids[-1], 4, "Hi!")
	for i in 400:
		mission.flow.step(0.05)
		if i % 2:
			await process_frame
	await _play_out()
	var tune := notes.filter(func(n) -> bool: return n[0] == &"packet").map(func(n) -> int: return roundi(n[1] * 523.25))
	check("packets are heard in the order they come: 2, 4, 1, 3 is D G C E", tune.slice(0, 4) == [587, 784, 523, 659], tune)
	check("then again in the right order: C D E G", tune.slice(4) == [523, 587, 659, 784], tune)
	var pc: Vector3 = mission.devices[ids[-1]].global_position
	check("from the PC they're sent to", heard.has([&"packet", pc]), heard)
	notes.clear()
	mission.flow.messages.clear()
	mission.flow.stream(ids[0], ids[-1])
	for i in 200:
		mission.flow.step(0.05)
	await _play_out()
	check("a stream of packets is silent", mission.flow.arrived_count(ids[0], ids[-1]) > 4 and notes.is_empty(), [mission.flow.arrived_count(ids[0], ids[-1]), notes])


func _test_link_lights_follow_the_hand() -> void:
	var mission := await _packets()
	var cable = mission.cables[0]
	var end: GrabbablePart = cable.get_node("EndA")
	var port: Area3D = end.installed_zone
	end.grab()
	check("a plug pulled out is heard", _names() == [&"unplug"], _names())
	await _play_out()
	check("then its link going dark, once for both lights", _names() == [&"unplug", &"link_down"], _names())
	heard.clear()
	end.move_middle(port.snap_transform() * end.middle_offset())
	await _settle()
	end.drop()
	check("back in: the clip", end.is_installed and _names() == [&"plug_small"], _names())
	await _play_out()
	check("and the link coming up", _names() == [&"plug_small", &"link_up"], _names())
	heard.clear()
	sfx._hand_ms = -100000
	port.eject_all()
	await _play_out()
	check("a link nobody touched changes in silence", heard.is_empty(), _names())


## What the sounds of an ending would be a heap of, one after another.
func _test_endings_take_turns() -> void:
	sfx._line_up([[0.0, &"packet", null, 1.0, 0.0], [0.1, &"packet", null, 1.2, 0.0]], 0.2)
	sfx._finish(3, false)
	check("the first is heard at once, the finish waits its turn", _names() == [&"packet"], _names())
	await _play_out()
	check("then done, and a ping for each star", _names() == [&"packet", &"packet", &"done", &"star", &"star", &"star"], _names())
	heard.clear()
	sfx._finish(0, true)
	sfx._finish(1, false)
	sfx._leave_the_room()
	await _play_out()
	check("leaving stops what was still to come", _names() == [&"act_done"] and sfx._line.is_empty(), _names())


func _test_a_faulty_pc_beeps() -> void:
	var mission: Node3D = Diagnose.instantiate()
	_add(mission)
	await _settle()
	check("Diagnose a failure opens in silence", heard.is_empty(), _names())
	await create_timer(1.2).timeout
	check("then the PC gives its three long beeps, from the monitor", _names() == [&"post_beep_long"]
		and heard[0][1].is_equal_approx(mission.find_child("MonitorScreen", true, false).global_position), heard)
	heard.clear()
	root.get_node("TrainingManager").note_grab()
	var ram: GrabbablePart = mission.get_node("Ram")
	var slot: Node3D = mission.get_node("RamProblem")
	ram.grab()
	ram.move_middle(slot.snap_transform() * ram.middle_offset())
	await _settle()
	ram.drop()
	check("new memory: its latches, then one short beep", ram.is_installed and _names() == [&"snap_ram", &"post_beep"], _names())
	root.get_node("TrainingManager").leave()


## A boot mission's own ending: the boot, then the results, each heard once.
func _test_results_are_heard_once() -> void:
	var manager := root.get_node("TrainingManager")
	var mission: Node3D = CoolerPaste.instantiate()
	_add(mission)
	await _settle()
	mission.find_child("MonitorScreen", true, false).line_seconds = 0.02
	manager.note_grab()
	manager.complete()
	await mission.result_shown
	await _play_out()
	check("the boot, then done, then three stars", _names() == [&"boot", &"fan", &"done", &"star", &"star", &"star"], _names())
	check("the stars go up", notes.slice(-3).map(func(n) -> float: return n[1]) == Sfx.STAR_PITCH, notes)
	heard.clear()
	mission.result_shown.emit(2, true)
	await _play_out()
	check("the task that ends an act has its own ending", _names() == [&"act_done", &"star", &"star"], _names())
	await _clean()
	heard.clear()
	manager.mission_left.emit("")
	sfx._on_module_completed("", 100, 1)
	await process_frame
	check("a mission that is gone doesn't hold the next one's back", _names() == [&"done"], _names())


func _test_parallel_by_ear() -> void:
	var mission: Node3D = Distribute.instantiate()
	_add(mission)
	await _settle()
	var minis: Array = mission.job_zones.keys()
	for counts in [[4, 4, 4], [3, 3, 3, 3], [6, 3, 3]]:
		heard.clear()
		notes.clear()
		frames.clear()
		mission.job_counts.clear()
		for i in counts.size():
			mission.job_counts[minis[i]] = counts[i]
		mission.jobs_finished.emit(counts)
		var lasts: float = sfx._line_end
		await _play_out()
		var together := []
		for i in range(12, frames.size()):
			if i > 12 and frames[i] == frames[i - 1]:
				together[-1] += 1
			else:
				together.append(1)
		var want := range(counts.max()).map(func(n) -> int: return counts.filter(func(c) -> bool: return c > n).size())
		check("%s jobs: twelve one by one, then side by side %s" % [counts, want], notes.size() == 24
			and notes.slice(0, 12).all(func(n) -> bool: return n[0] == &"tile" and n[1] == 1.0) and together == want, [notes.size(), together])
		check("in under two and a half seconds", lasts < 2.5, lasts)
	heard.clear()
	mission.jobs_finished.emit([4, 4, 4])
	sfx._leave_the_room()
	await _play_out()
	check("leaving early stops it", heard.size() == 1, heard.size())


# ---------------------------------------------------------------- settings

func _menu_on_settings() -> Node3D:
	var menu: Node3D = MenuScene.instantiate()
	_add(menu)
	await physics_frame
	await process_frame
	menu.show_page("settings")
	await process_frame
	await process_frame
	return menu


## The volume slider, scrolled into view (the settings list scrolls).
func _slider(menu: Node3D) -> HSlider:
	var slider := menu.screen.ui_root.find_child("VolumeSlider", true, false) as HSlider
	var list := menu.screen.ui_root.find_child("SettingsList", true, false) as ScrollContainer
	if slider and list:
		list.ensure_control_visible(slider)
		await process_frame
		await process_frame
		check("the slider is in view", list.get_global_rect().has_point(_on_slider(menu, slider, 0.05)) and list.get_global_rect().has_point(_on_slider(menu, slider, 0.95)), [list.get_global_rect(), slider.get_global_rect()])
	return slider


## A UI pixel on the slider at `ratio` of its width, through the screen.
func _on_slider(menu: Node3D, slider: HSlider, ratio: float) -> Vector2:
	var rect := slider.get_global_rect()
	return Vector2(rect.position.x + rect.size.x * ratio, rect.get_center().y)


func _test_settings_volume_slider() -> void:
	saves.set_setting(Sfx.SETTING, "70")
	var menu := await _menu_on_settings()
	var slider := await _slider(menu)
	check("Settings has a Sound volume slider", slider != null and menu.screen.ui_root.find_child("SettingRow_volume", true, false) != null)
	if slider == null:
		return
	check("it starts at the saved volume", is_equal_approx(slider.value, 70.0), slider.value)
	var value_label: Label = menu.screen.ui_root.find_child("VolumeValue", true, false)
	check("and says it", value_label.text == "70%", value_label.text)
	var screen = menu.screen
	screen.pointer_move(_on_slider(menu, slider, 0.7))
	screen.pointer_button(_on_slider(menu, slider, 0.7), true)
	await process_frame
	for ratio in [0.6, 0.45, 0.3]:
		screen.pointer_move(_on_slider(menu, slider, ratio))
		await process_frame
	check("sliding changes the volume live", sfx.volume < 0.5 and is_equal_approx(sfx.volume, slider.value / 100.0), [sfx.volume, slider.value])
	check("but doesn't save on every step", saves.setting(Sfx.SETTING) == "70", saves.setting(Sfx.SETTING))
	heard.clear()
	screen.pointer_button(_on_slider(menu, slider, 0.3), false)
	await process_frame
	check("letting go saves it", saves.setting(Sfx.SETTING) == str(roundi(slider.value)) and slider.value < 50.0,
		[saves.setting(Sfx.SETTING), slider.value])
	check("and clicks at the new level so you hear it", _names().has(&"click"), _names())
	check("the row says it was saved", menu.screen.ui_root.find_child("SettingRow_volume", true, false).find_child("SavedNote", true, false) != null)
	check("the label follows", value_label.text == "%d%%" % roundi(slider.value), value_label.text)
	slider.value = 0
	check("at 0 it says Off, and that is saved", value_label.text == "Off" and saves.setting(Sfx.SETTING) == "0", [value_label.text, saves.setting(Sfx.SETTING)])
	saves.set_setting(Sfx.SETTING, "70")


func _test_slider_lets_go_off_screen() -> void:
	saves.set_setting(Sfx.SETTING, "70")
	var menu := await _menu_on_settings()
	var slider := await _slider(menu)
	var screen = menu.screen
	screen.pointer_move(_on_slider(menu, slider, 0.5))
	screen.pointer_button(_on_slider(menu, slider, 0.5), true)
	await process_frame
	screen.pointer_move(_on_slider(menu, slider, 0.4))
	await process_frame
	var before := slider.value
	# The ray slides off the screen, and the trigger is let go out there.
	screen.pointer_exit()
	await process_frame
	check("leaving the screen mid-slide keeps the volume where it was", is_equal_approx(slider.value, before), [before, slider.value])
	check("and ends the slide, saving it", saves.setting(Sfx.SETTING) == str(roundi(before)), saves.setting(Sfx.SETTING))
	screen.pointer_move(_on_slider(menu, slider, 0.9))
	await process_frame
	check("pointing back at the screen doesn't drag the slider", is_equal_approx(slider.value, before), slider.value)
	saves.set_setting(Sfx.SETTING, "70")
