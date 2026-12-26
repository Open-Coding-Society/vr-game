extends Node3D
## The script every mission scene uses. The scene says *where* things are;
## data/modules.json says *what* they are, what the student reads and how the
## mission is scored. So a new mission is a new scene plus a registry entry,
## with no new code (build-plan step 4). One mission, Build your own PC, adds
## a little of its own on top: scripts/missions/build_pc_mission.gd. Network
## missions finish when the network meets a goal rather than when every slot
## is full: scripts/missions/network_mission.gd (a "goal" field).
##
## On load it asks the TrainingManager autoload for its mission, gives each
## part and slot its type, name and hint from the registry, and then turns
## grabs, installs and wrong drops into TrainingManager calls and panel text.

const SnapZone := preload("res://scripts/snap_zone.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const InfoPanel := preload("res://scripts/ui/info_panel.gd")
const StuckHints := preload("res://scripts/missions/stuck_hints.gd")
const HintButton := preload("res://scripts/ui/hint_button.gd")
const HintPulse := preload("res://scripts/ui/hint_pulse.gd")
const FanSpin := preload("res://scripts/parts/fan_spin.gd")
const PartLights := preload("res://scripts/parts/part_lights.gd")
const PressButton := preload("res://scripts/input/press_button.gd")
const Progress := preload("res://scripts/progress/progress.gd")
const StoryMap := preload("res://scripts/menus/story_map.gd")

## The success panel is up, for the sounds: how many stars it shows (0 when the
## player hides them), and whether this run finished an act of the story.
signal result_shown(stars: int, act_done: bool)

## Where "Back to menu" goes when the mission wasn't started from the menu.
const MENU_SCENE := "res://scenes/menus/menu.tscn"
## The registry's shared text (data/modules.json "messages"), filled in.
func say(key: String, values := {}) -> String:
	return manager.registry.say(key, values)

## Full mission id in the registry, e.g. "build_computer.identify_components".
@export var mission_id: String = ""

var config: Dictionary = {}
## Every slot in the mission, and the ones that must be filled to finish it:
## all but `working` slots, which only turn parts away with a hint, and
## `optional` ones, which can be filled or not (any of a switch's 8 ports).
var zones: Array[SnapZone] = []
var goals: Array[SnapZone] = []
var parts: Array[GrabbablePart] = []
## Parts the registry marks "sensitive": with "needs_strap", touching one
## without the wrist strap on is a mistake.
var sensitive_parts: Array[GrabbablePart] = []
## Where the mission's problems go (also printed as errors), for tests.
var problems: PackedStringArray = []
## The success panel's lines, the line that says where the game goes next,
## and the score-saving status under them. The status can arrive first: a fast
## server can answer before the panel is drawn.
var _result_lines := PackedStringArray()
var _next_line := ""
## The success panel's numbers: [[name, value], ...] (score, time, mistakes).
var _result_stats: Array = []
## How many stars this run earned, or -1 with "Stars and streak" on Hide.
var _result_stars := InfoPanel.NO_STARS
var _save_message := ""
## The "I'm stuck" button beside the panel, and its hints so far.
var hint_button: HintButton
var stuck := StuckHints.new()

@onready var panel: InfoPanel = $InfoPanel
@onready var manager: Node = get_node("/root/TrainingManager")


func _ready() -> void:
	config = manager.begin(mission_id)
	if config.is_empty():
		_problem("no mission %s in data/modules.json" % mission_id)
		panel.show_text("Mission not found", PackedStringArray([mission_id]))
		return
	_apply_registry()
	# Phase 12: with their types given, cable ends take their real plugs.
	for cable in find_children("*", "Node3D", true, false):
		if cable.has_method("dress_from_types"):
			cable.dress_from_types()
	if config.get("on_complete", "") == "boot" and _monitor_screen() == null:
		_problem('on_complete is "boot" but the scene has no MonitorScreen (scripts/parts/monitor_screen.gd)')
	PartLights.off(self)
	_apply_monitor_text()
	$Room.grabber.part_grabbed.connect(_on_part_grabbed)
	$Room.grabber.part_dropped.connect(_on_part_dropped)
	$Room.back_button.pressed.connect(leave_early)
	for zone in zones:
		zone.snapped.connect(_on_snapped)
		zone.rejected.connect(_on_rejected)
		zone.blocked.connect(_on_blocked)
		zone.swapped.connect(_on_swapped)
		zone.removed.connect(_on_removed)
		zone.refused.connect(_on_refused)
		zone.probed.connect(_on_probed)
		if zone.accepts == &"finger":
			_let_it_be_pressed(zone)
	manager.module_completed.connect(_on_module_completed)
	var reporter := get_node_or_null("/root/ScoreReporter")
	if reporter:
		reporter.report_finished.connect(_on_report_finished)
	panel.set_header(str(config.get("module_title", "")), str(config.get("image", "")))
	var intro := PackedStringArray(config.intro)
	if config.teach_controls or _is_new_player():
		intro.append(say("controls_headset" if $Room.in_vr else "controls_laptop"))
	panel.show_text(config.title, intro)
	_add_hint_button()


## True until the player has finished a mission: whichever they open first says
## how to hold things and how to leave.
func _is_new_player() -> bool:
	var saves := get_node_or_null("/root/SaveService")
	return saves != null and saves.profile.free_play.is_empty() and saves.profile.story.values().all(
		func(chapter) -> bool: return chapter.completed.is_empty())


## Gives the scene's parts and slots their registry data. The registry is the
## one place types, names and hints live; the scene only places the nodes.
func _apply_registry() -> void:
	for path in config.parts:
		var part := get_node_or_null(path) as GrabbablePart
		if part == null:
			_problem('part "%s" isn\'t a GrabbablePart in %s' % [path, scene_file_path])
			continue
		part.part_type = StringName(config.parts[path].type)
		part.display_name = config.parts[path].name
		if config.parts[path].get("sensitive", false):
			sensitive_parts.append(part)
		var tag := part.get_node_or_null("Name") as Label3D
		if tag:
			tag.text = part.display_name.left(1).to_upper() + part.display_name.substr(1)
		parts.append(part)
	for path in config.slots:
		var zone := get_node_or_null(path) as SnapZone
		if zone == null:
			_problem('slot "%s" isn\'t a SnapZone in %s' % [path, scene_file_path])
			continue
		var slot: Dictionary = config.slots[path]
		zone.accepts = StringName(slot.get("accepts", ""))
		zone.display_name = slot.name
		zone.hint = slot.hint
		zone.role = slot.get("role", "")
		zone.pass_through = slot.get("pass_through", false)
		zone.capacity = int(slot.get("capacity", 1))
		zone.working = slot.get("working", false)
		zone.swappable = slot.get("swappable", false)
		zone.compat = StringName(slot.get("compat", ""))
		zone.removable = slot.get("removable", false)
		zone.required_tool = StringName(slot.get("tool", ""))
		zone.probe = slot.has("probe")
		if zone.probe:
			_probes[zone] = slot
		if zone.required_tool != &"":
			zone.accepts = zone.required_tool
		zones.append(zone)
		if not zone.working and not slot.get("optional", false):
			goals.append(zone)
	# Prerequisites are other slots of this mission, so link them once all exist.
	for path in config.slots:
		var zone := get_node_or_null(path) as SnapZone
		if zone == null:
			continue
		zone.prerequisites.clear()
		for need in config.slots[path].get("requires", []):
			var other := get_node_or_null(need) as SnapZone
			if other:
				zone.prerequisites.append(other)
	# Anything in the scene the registry doesn't list would never be scored.
	# The exception: with catalog_parts, a part with a `variant` gets its type
	# and name from data/parts_catalog.json instead.
	for node in find_children("*", "Node3D", true, false):
		if node is GrabbablePart and not parts.has(node) and node.get("tool_type") != null:
			parts.append(node)  # a tool from the rack: it describes itself
		elif node is GrabbablePart and not parts.has(node) and config.catalog_parts and node.variant != "":
			parts.append(node)
			if node.spec.is_empty():
				_problem('part "%s" has the variant "%s", which isn\'t in data/parts_catalog.json' % [get_path_to(node), node.variant])
		elif (node is SnapZone and not zones.has(node)) or (node is GrabbablePart and not parts.has(node)):
			_problem('"%s" is in the scene but not in the registry' % get_path_to(node))


## A slot for the finger is a button, so a click or a touch presses it too: the
## same as picking the finger up and dropping it there.
func _let_it_be_pressed(zone: SnapZone) -> void:
	var room := $Room
	var button := PressButton.new()
	button.name = "Press" + zone.name
	add_child(button)
	button.setup(zone, room.camera, room.back_button.hands, room.grabber)
	button.pressed.connect(func() -> void:
		for part in parts:
			if part.part_type == zone.accepts and part.can_grab() and not zone.locked:
				_on_part_grabbed(part)
				zone.judge(part)
				return)


## The panel still shows the last mistake.
var _shows_mistake := false
## Something was said since the last part was picked up.
var _spoke := false


## A part let go on nothing: the last mistake was about another drop, so it goes.
func _on_part_dropped(_part: GrabbablePart) -> void:
	if _shows_mistake and not _spoke and manager.state == manager.State.ACTIVE:
		_show_checklist("")


func _on_part_grabbed(part: GrabbablePart) -> void:
	_spoke = false
	var was_intro: bool = manager.state == manager.State.INTRO
	manager.note_grab()
	if config.needs_strap and sensitive_parts.has(part) and not is_strap_on():
		# Hands off until the strap is on: the part stays where it is.
		$Room.grabber.cancel()
		manager.note_mistake()
		_show_checklist(str(config.get("strap_hint", say("strap_first"))), true)
	elif was_intro:
		_show_checklist("")


## True once the wrist strap is worn (its slot is filled), or when the mission
## has no strap at all.
func is_strap_on() -> bool:
	for zone in zones:
		if zone.accepts == &"wrist_strap" and zone.required_tool == &"":
			return zone.is_filled()
	return true


func _on_snapped(zone: SnapZone, part: GrabbablePart) -> void:
	if manager.state != manager.State.ACTIVE:
		return
	if config.has("goal"):
		# A mission with a goal finishes when the goal is met, not when its
		# slots are full (scripts/missions/network_mission.gd checks it).
		_show_checklist(_installed_text(zone, part))
		return
	if goals.all(func(z: SnapZone) -> bool: return z.is_filled()):
		# The mission is over: what is in the slots now is what gets scored and
		# shown, so nothing can be added or swapped while the ending plays.
		for z in zones:
			z.locked = true
		# Something plays before the success panel (the monitor boots): the
		# ticked checklist stays up while it does.
		if config.get("on_complete", "") != "":
			_show_checklist(_installed_text(zone, part))
		manager.complete()
	else:
		_show_checklist(_installed_text(zone, part))


## What the panel says when a part goes in.
func _installed_text(zone: SnapZone, part: GrabbablePart) -> String:
	if zone.required_tool != &"":
		# A tool step: one use at a time (a screw out), then the step is done.
		if not zone.is_filled():
			return say("step_progress", {"done": zone.installed_parts.size(), "total": zone.capacity})
		return say("installed_role", {"role": zone.role}) if zone.role != "" else say("step_done")
	if zone.role != "":
		return say("installed_role", {"role": zone.role})
	if zone.pass_through:
		return say("next_step")
	return say("installed", {"part": part.display_name, "slot": zone.display_name})


func _on_rejected(zone: SnapZone, part: GrabbablePart) -> void:
	if manager.state != manager.State.ACTIVE:
		return
	manager.note_mistake()
	if zone.last_problem != "":
		# The right kind of part, but it doesn't work with the others.
		_show_checklist(zone.last_problem, true)
	elif zone.working:
		_show_checklist(say("working_part", {"hint": zone.hint}), true)
	elif zone.required_tool != &"":
		# A tool step: bare hands (or the wrong tool) can't do it.
		_show_checklist(say("needs_tool", {"part": part.display_name, "hint": zone.hint}), true)
	else:
		# The slot's own words for this kind of part, if it has some.
		var hints: Dictionary = config.slots[str(get_path_to(zone))].get("hints", {})
		_show_checklist(say("wrong_part", {"part": part.display_name, "hint": hints.get(String(part.part_type), zone.hint)}), true)


## A part was swapped out. Whatever was plugged into it can't stay: every slot
## that needed this one filled first is emptied, and so on down the chain, and
## their parts go back home.
func _on_swapped(zone: SnapZone, _old_part: GrabbablePart) -> void:
	_empty_dependents(zone, [zone])


## A part was pulled out of a removable slot (a cable unplugged). That is
## never a mistake; the checklist just shows the slot as empty again.
func _on_removed(_zone: SnapZone, _part: GrabbablePart) -> void:
	if manager.state == manager.State.ACTIVE:
		_show_checklist("")


## A slot turned a part away for now: its gate said no (a machine that isn't on
## the network yet), or it's full. Not the player's mistake: the panel just says
## why.
func _on_refused(zone: SnapZone, _part: GrabbablePart) -> void:
	if manager.state == manager.State.ACTIVE:
		_show_checklist(zone.last_problem if zone.last_problem != "" else say("slot_full", {"slot": zone.display_name, "count": zone.capacity}))


## The slots the multimeter can test, with their registry entries.
var _probes := {}


## The multimeter was dropped on a part: its display shows what it reads and
## the panel says what that means. Not a mistake: testing is how you find the
## broken part. A broken part that has been replaced reads its "probe_fixed".
func _on_probed(zone: SnapZone, meter: GrabbablePart) -> void:
	if manager.state == manager.State.INTRO:
		manager.note_grab()
	if manager.state != manager.State.ACTIVE:
		return
	var slot: Dictionary = _probes.get(zone, {})
	var reading: Dictionary = slot.get("probe_fixed", slot.probe) if zone.is_filled() else slot.probe
	if meter.has_method("show_reading"):
		meter.show_reading(reading.reads)
	if reading.has("beeps") and _monitor_screen():
		_monitor_screen().beep(StringName(reading.beeps))
	_show_checklist(say("probe", {"slot": reading.get("name", zone.display_name), "reads": reading.reads, "means": reading.means}))


func _empty_dependents(zone: SnapZone, seen: Array) -> void:
	for other in zones:
		if other.prerequisites.has(zone) and not seen.has(other):
			seen.append(other)
			other.eject_all()
			_empty_dependents(other, seen)


func _on_blocked(zone: SnapZone, part: GrabbablePart) -> void:
	if manager.state != manager.State.ACTIVE:
		return
	manager.note_mistake()
	# What to do first is about the part's next step, which can be another slot:
	# a side panel that's still screwed on has to come off before it goes back on.
	var step := _next_step_for(part)
	if step == null or zone.missing_prerequisites().has(step):
		step = zone
	var first := [step.display_name] if step != zone and step.is_unlocked() else \
		_to_do_first(step).map(func(z) -> String: return z.display_name)
	_show_checklist(say("too_early", {"first": name_list(first), "hint": step.hint}), true)


## The steps `zone` still waits for. When none of them can be done yet either,
## the ones before those: not "drive screw back in" to a player who hasn't taken
## it out.
func _to_do_first(zone: SnapZone) -> Array:
	var missing: Array = zone.missing_prerequisites()
	if missing.any(func(z) -> bool: return z.is_unlocked()):
		return missing
	var out := []
	for need in missing:
		for step in _to_do_first(need):
			if not out.has(step):
				out.append(step)
	return out


## The first slot still to fill that takes this kind of part, or null.
func _next_step_for(part: GrabbablePart) -> SnapZone:
	for goal in goals:
		if goal.accepts == part.part_type and not goal.is_filled():
			return goal
	return null


func _on_module_completed(_module_id: String, score: int, duration_s: int) -> void:
	# There's nothing left to be stuck on.
	if is_instance_valid(hint_button):
		hint_button.queue_free()
	HintPulse.clear(get_tree())
	# Read before the boot plays: a save from another device can come in while
	# it does.
	var act := _act_just_finished()
	var ending := _ending_just_opened()
	var time_name := _time_name(duration_s)
	if config.get("on_complete", "") == "boot":
		var screen := _monitor_screen()
		if screen:
			wake_up()
			await screen.play_boot(PackedStringArray(config.boot_lines))
		if not is_inside_tree() or manager.mission.get("full_id", "") != mission_id:
			return
	# Every mode's success panel in the same order: the score, time and
	# mistakes, what the mission taught, anything the mission adds (a
	# bonus), then where the game goes next, and last the saving status.
	_result_lines = PackedStringArray([say("result_score", {"score": score, "time": _clock(duration_s), "mistakes": manager.mistakes})])
	_result_stats = [[say("stat_score"), str(score)], [time_name, _clock(duration_s)], [say("stat_mistakes"), str(manager.mistakes)]]
	_result_lines.append_array(PackedStringArray(config.success))
	_result_lines.append_array(_result_extras())
	next_mission = manager.next_mission_id(mission_id)
	var stay := reading_seconds(_result_lines, manager.advance_delay_s)
	if manager.return_scene != "":
		_say_next("back_to_ending" if not ending.is_empty() else "back_to" if act.is_empty() else "back_to_act",
			{"label": manager.return_label, "number": act.get("number", 0),
			"chapter": ending.get("chapter", ""), "title": ending.get("title", "")}, stay)
		get_tree().create_timer(stay).timeout.connect(_return_to_menu)
	elif next_mission != "" and manager.auto_advance:
		_say_next("next_mission", {"title": manager.registry.mission(next_mission).title}, stay)
		get_tree().create_timer(stay).timeout.connect(_open_next)
	_result_stars = Progress.stars({"best_score": score}) if _rewards_shown() else InfoPanel.NO_STARS
	_show_result()
	result_shown.emit(maxi(0, _result_stars), not act.is_empty())


## The line that says where the game goes in `stay` seconds: the message `key`,
## said again as the seconds pass with the time that's left.
func _say_next(key: String, values: Dictionary, stay: float) -> void:
	var goes_at := Time.get_ticks_msec() + roundi(stay * 1000.0)
	var tick := Timer.new()
	tick.name = "CountDown"
	add_child(tick)
	var say_it := func() -> void:
		var left := maxi(1, roundi((goes_at - Time.get_ticks_msec()) / 1000.0))
		_next_line = say(key, values.merged({"seconds": left}))
		if left == 1:
			_next_line = _next_line.replace(" 1 seconds", " 1 second")
			tick.stop()
	say_it.call()
	tick.timeout.connect(func() -> void:
		say_it.call()
		panel.set_footer(_footer()))
	tick.start(0.25)


## "Stars and streak" in Settings: the stars, the best time and an act's end
## show unless the player hides them.
func _rewards_shown() -> bool:
	var saves := get_node_or_null("/root/SaveService")
	return saves == null or saves.setting("rewards", "show") != "hide"


## The name under the time: the player's own best to beat, from before this
## run, or that this is it. Just "Time" on a first run.
func _time_name(duration_s: int) -> String:
	var saves := get_node_or_null("/root/SaveService")
	var best := int(saves.last_before.get("best_time_s", 0)) if saves and _rewards_shown() else 0
	if best <= 0:
		return say("stat_time")
	return say("stat_time_new_best") if duration_s < best else say("stat_time_best", {"time": _clock(best)})


## The act of the story that this run finished: every task of it is done now, and
## this one wasn't before. {} for any other run.
func _act_just_finished() -> Dictionary:
	var saves := get_node_or_null("/root/SaveService")
	if saves == null or not _rewards_shown() or manager.play_mode != "story" or not saves.last_before.is_empty():
		return {}
	var map = StoryMap.load_from(manager.registry)
	var in_chapter: Array = map.chapter(manager.story_chapter).get("acts", [])
	for act in Progress.acts(map, saves.profile):
		if act.done and act.chapter == manager.story_chapter \
				and in_chapter[act.number - 1].tasks.any(func(task) -> bool: return task.id == mission_id):
			return act
	return {}


## The chapter this run finished, when it has an ending to watch: {chapter,
## title}. {} for any other run. The map opens at the ending (menu.gd).
func _ending_just_opened() -> Dictionary:
	var saves := get_node_or_null("/root/SaveService")
	if saves == null or manager.play_mode != "story" or not saves.last_before.is_empty():
		return {}
	var map = StoryMap.load_from(manager.registry)
	var chapter: Dictionary = map.chapter(manager.story_chapter)
	var finale: Dictionary = StoryMap.finale_of(chapter)
	if finale.is_empty() or not map.tasks_of(manager.story_chapter).any(func(task) -> bool: return task.id == mission_id) \
			or not map.chapter_complete(manager.story_chapter,
			func(task: String) -> bool: return saves.is_story_done(manager.story_chapter, task)):
		return {}
	return {"chapter": chapter.title, "title": finale.title}


## How long the success panel stays up (seconds): 4, plus a third of a second
## for each word on it, so a slow reader can finish. Never less than
## `shortest`, the manager's advance_delay_s, which is also the pace: tests
## that make it shorter shorten the reading time with it. "Back to menu"
## goes on at once.
static func reading_seconds(text: PackedStringArray, shortest: float) -> float:
	var words := " ".join(text).split(" ", false).size()
	return shortest * maxf(1.0, (4.0 + words / 3.0) / NORMAL_DELAY_S)


## The manager's usual advance_delay_s, which reading_seconds() is written for.
const NORMAL_DELAY_S := 6.0


## The mission that comes after this one ("" when it's the module's last).
var next_mission := ""


## Hands the registry's "monitor" text to the scene's monitor screen: what it
## shows from the start, and what it shows once its link light comes on.
func _apply_monitor_text() -> void:
	var text: Dictionary = config.get("monitor", {})
	if text.is_empty():
		return
	var screen := _monitor_screen()
	if screen == null:
		_problem("the registry has monitor text but the scene has no MonitorScreen (scripts/parts/monitor_screen.gd)")
		return
	if text.has("start"):
		screen.show_desktop(text.start[0], PackedStringArray(text.start.slice(1)))
		if config.get("on_complete", "") != "boot":
			PartLights.on(self)  # this PC is on from the start
	elif text.has("fault"):
		screen.show_message(PackedStringArray(text.fault))
		if text.has("beeps"):
			get_tree().create_timer(FIRST_BEEPS_S).timeout.connect(_first_beeps)
	if text.has("linked"):
		screen.linked_title = text.linked[0]
		screen.linked_lines = PackedStringArray(text.linked.slice(1))


## A PC that can't start says so a moment after the scene opens, once the player
## has it in front of them.
const FIRST_BEEPS_S := 0.8


func _first_beeps() -> void:
	if is_inside_tree() and not _leaving and manager.state in [manager.State.INTRO, manager.State.ACTIVE] and not zones.any(
			func(z: SnapZone) -> bool: return z.is_filled()):
		_monitor_screen().beep(StringName(config.monitor.beeps))


## The PC in the scene comes on: its fans turn and its little lights are lit.
## Parts that aren't in their slots have no power, so they stay as they are.
func wake_up() -> void:
	FanSpin.start(self)
	PartLights.on(self)


## And off again (a part of it is being changed).
func go_to_sleep() -> void:
	FanSpin.stop(self)
	PartLights.off(self)


## The scene's monitor screen (a node named MonitorScreen with play_boot), for
## missions whose registry entry says "on_complete": "boot". Null without one.
func _monitor_screen() -> Node:
	var screen := find_child("MonitorScreen", true, false)
	return screen if screen and screen.has_method("play_boot") else null


## Lines a mission adds to its success panel, between the registry's success
## text and the score. None by default; a mission script of its own can say more.
func _result_extras() -> PackedStringArray:
	return PackedStringArray()


## "Back to menu": leave now, finished or not. An unfinished mission ends with
## no result (nothing is scored or saved); the menu reopens the page the
## mission was started from (Free Play or the Story roadmap), or the Home page
## for a mission that wasn't started from the menu.
func leave_early() -> void:
	if not is_inside_tree() or _leaving:
		return
	_leaving = true
	for z in zones:
		z.locked = true
	if manager.state != manager.State.SUCCESS:
		manager.leave()
	var target: String = manager.return_scene if manager.return_scene != "" else MENU_SCENE
	manager.open_scene(target)


var _leaving := false


## Started from the menu: go back to it (it reopens manager.return_page).
func _return_to_menu() -> void:
	if is_inside_tree() and not _leaving and manager.state == manager.State.SUCCESS and manager.mission.full_id == mission_id:
		manager.open_scene(manager.return_scene)


func _open_next() -> void:
	if is_inside_tree() and not _leaving and manager.state == manager.State.SUCCESS and manager.mission.full_id == mission_id:
		manager.open_scene(manager.registry.mission(next_mission).scene)


## A score's result can come late, with the player already in the next
## mission: only this mission's own goes on its panel.
func _on_report_finished(ok: bool, message: String, of_mission: String) -> void:
	if of_mission != mission_id:
		return
	_save_message = message
	# Assigned by a teacher: they can see it now, or it's under what they asked.
	# On a line of its own.
	var account := get_node_or_null("/root/OcsAccount")
	if ok and account:
		_save_message = (message + "\n" + account.assignments.result_text(mission_id, manager.score)).strip_edges()
	if not _result_lines.is_empty() and is_inside_tree():
		_show_result()


func _show_result() -> void:
	panel.set_tone(panel.TONE_DONE)
	panel.show_result(say("result_title"), _result_lines, _result_stats, _footer(), _result_stars)


## The success screen's last lines: where the game goes next, and the saving.
func _footer() -> PackedStringArray:
	var footer := PackedStringArray()
	if _next_line != "":
		footer.append(_next_line)
	if _save_message != "":
		footer.append(_save_message)
	elif not config.practice or _is_sent():
		footer.append(say("saving"))
	return footer


## True when somebody is signed in for the score to go to. Without anybody, the
## practice mission says nothing about it.
func _is_sent() -> bool:
	var reporter := get_node_or_null("/root/ScoreReporter")
	return reporter != null and reporter.is_configured()


## One line per slot, ticked once its part is in, then any feedback.
## A slot still waiting on another says so. `missed` marks the feedback as
## a mistake: the panel shows it for a moment with its icon (Phase 7).
func _show_checklist(feedback: String, missed := false) -> void:
	_spoke = true
	_shows_mistake = missed
	panel.show_steps(config.title, _status_lines(), feedback, missed, _panel_hint())


## The hint box: the "I'm stuck" hint while the player is still on its step,
## else the step's own hint.
func _panel_hint() -> String:
	if stuck.level > 0 and not stuck.is_for(stuck_step()):
		stuck.clear()
		HintPulse.clear(get_tree())
	return stuck.text if stuck.level > 0 else _current_hint()


## The hint for the step the player is on: the first slot still to fill that
## can be filled now. A mission with a goal of its own lists the goal, so its
## hint is its own too: "goal_hint" in the registry.
func _current_hint() -> String:
	if config.has("goal"):
		return str(config.get("goal_hint", ""))
	for zone in goals:
		if not zone.is_filled() and zone.is_unlocked():
			return zone.hint
	return ""


## The checklist's lines: one per slot that must be filled. A mission with a
## goal of its own lists what the goal needs instead.
func _status_lines() -> PackedStringArray:
	return _slot_lines()


## One line per slot that must be filled, ticked once it is.
func _slot_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for zone in goals:
		var line := ("[x] " if zone.is_filled() else "[  ] ") + zone.display_name
		if zone.capacity > 1:
			line += " (%d of %d)" % [zone.installed_parts.size(), zone.capacity]
		if not zone.is_filled() and not zone.is_unlocked():
			line += "  (after: %s)" % name_list(zone.missing_prerequisites().map(func(z) -> String: return z.display_name))
		out.append(line)
	return out


## Names for the panel: "a, b, c", or "a, b and 4 more" when the list is long
## enough to push the rest of the panel's text out of sight.
static func name_list(names: Array, most := 3) -> String:
	if names.size() <= most:
		return ", ".join(names)
	return "%s and %d more" % [", ".join(names.slice(0, most - 1)), names.size() - most + 1]


# --- "I'm stuck" ---------------------------------------------------------------

## How far from the panel's edge the "I'm stuck" button sits (meters).
const HINT_GAP := 0.02
## Beside the panel it's this far below the middle, so the clock on the wall shows
## over it to a player who sits as well (meters).
const HINT_LOW := 0.08
## Under the panel it's this far left of the middle, clear of the names of what
## lies there (meters).
const HINT_ASIDE := 0.15
## A hand on the plate is this far in front of it at most (meters): from there no
## power button may be in reach.
const HAND_ROOM := 0.05


## Puts the "I'm stuck" button just right of the panel. When a mission has moved
## Back to menu there it's just left of the panel, level with its top: that's over
## the PC's tower. It's under the panel when the tower's power button would take a
## press meant for it there, or when something stands beside the panel (a monitor,
## the job board): "stuck_button": "under" in the registry says so.
func _add_hint_button() -> void:
	hint_button = HintButton.new()
	hint_button.name = "HintButton"
	panel.add_child(hint_button)
	var room := $Room
	var back: Vector3 = panel.to_local(room.back_button.global_position)
	var beside := panel.size.x / 2.0 + HINT_GAP + HintButton.SIZE.x / 2.0
	if back.x <= 0.0 or absf(back.y) >= panel.size.y:
		hint_button.position = Vector3(beside, -HINT_LOW, 0.0)
	else:
		hint_button.position = Vector3(-beside, panel.size.y / 2.0 - HintButton.SIZE.y / 2.0, 0.0)
	if config.get("stuck_button", "") == "under" or get_children().any(func(node) -> bool: return node is PressButton and hint_button.gap_to(node.place()) < PressButton.TRIGGER_REACH + HAND_ROOM):
		hint_button.position = Vector3(-HINT_ASIDE, -panel.size.y / 2.0 - HINT_GAP - HintButton.SIZE.y / 2.0, 0.0)
	hint_button.setup(room.camera, [room.get_node("XROrigin3D/LeftHand"), room.get_node("XROrigin3D/RightHand")] if room.in_vr else [],
		room.grabber if room.in_vr else null)
	hint_button.pressed.connect(ask_hint)


## "I'm stuck": the next hint for the step the player is on, in the panel's
## hint box. From the second press on, the part and the slot glow. Each press
## is counted (TrainingManager.hints). Returns the hint ("" when the mission
## isn't being played).
func ask_hint() -> String:
	if manager.state != manager.State.INTRO and manager.state != manager.State.ACTIVE:
		return ""
	var step := stuck_step()
	# In this mission's own words: a link in the Cloud where the desk has a cable.
	step.values = manager.registry.words_for(config).merged(step.get("values", {}), true)
	var text := stuck.next(step)
	manager.note_hint()
	if stuck.level >= 2:
		HintPulse.show_on(step.get("targets", []), self)
	_show_checklist("")
	return text


## The step the player is on, for the "I'm stuck" hints (the fields are in
## scripts/missions/stuck_hints.gd): the first slot still to fill that can be
## filled now, with the part for it. The network and Cloud scripts add their
## goals' steps.
func stuck_step() -> Dictionary:
	for zone in goals:
		if not zone.is_filled() and zone.is_unlocked():
			return StuckHints.slot_step(self, zone)
	return StuckHints.generic_step(self)


## Which of the parts that fit a slot a hint names (Build your own PC picks one
## that works out for the whole build). Null when none is free.
func hint_part(_zone: SnapZone, fits: Array) -> GrabbablePart:
	return fits[0] if not fits.is_empty() else null


func _problem(text: String) -> void:
	problems.append(text)
	push_error("Mission %s: %s" % [mission_id, text])


static func _clock(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]
