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
## The success panel's lines and the score-saving status under them. Either
## can arrive first: a fast server can answer before the panel is drawn.
var _result_lines := PackedStringArray()
## The success panel's numbers: [[name, value], ...] (score, time, mistakes).
var _result_stats: Array = []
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
	_apply_monitor_text()
	$Room.grabber.part_grabbed.connect(_on_part_grabbed)
	$Room.back_button.pressed.connect(leave_early)
	for zone in zones:
		zone.snapped.connect(_on_snapped)
		zone.rejected.connect(_on_rejected)
		zone.blocked.connect(_on_blocked)
		zone.swapped.connect(_on_swapped)
		zone.removed.connect(_on_removed)
		zone.refused.connect(_on_refused)
		zone.probed.connect(_on_probed)
	manager.module_completed.connect(_on_module_completed)
	var reporter := get_node_or_null("/root/ScoreReporter")
	if reporter:
		reporter.report_finished.connect(_on_report_finished)
	panel.set_header(str(config.get("module_title", "")), str(config.get("image", "")))
	panel.show_text(config.title, PackedStringArray(config.intro))
	_add_hint_button()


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


func _on_part_grabbed(part: GrabbablePart) -> void:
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
		_show_checklist(say("wrong_part", {"part": part.display_name, "hint": zone.hint}), true)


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


## A slot's gate turned a part away for now (a machine that isn't on the
## network yet). Not the player's mistake: the panel just says why.
func _on_refused(zone: SnapZone, _part: GrabbablePart) -> void:
	if manager.state == manager.State.ACTIVE:
		_show_checklist(zone.last_problem)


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
	_show_checklist(say("probe", {"slot": zone.display_name, "reads": reading.reads, "means": reading.means}))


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
	var first := zone.missing_prerequisites().map(func(z) -> String: return z.display_name)
	_show_checklist(say("too_early", {"first": name_list(first), "hint": zone.hint}), true)


func _on_module_completed(_module_id: String, score: int, duration_s: int) -> void:
	if config.get("on_complete", "") == "boot":
		var screen := _monitor_screen()
		if screen:
			await screen.play_boot(PackedStringArray(config.boot_lines))
		if not is_inside_tree() or manager.mission.get("full_id", "") != mission_id:
			return
	# Every mode's success panel in the same order: the score, time and
	# mistakes, what the mission taught, anything the mission adds (a
	# bonus), then where the game goes next, and last the saving status.
	_result_lines = PackedStringArray([say("result_score", {"score": score, "time": _clock(duration_s), "mistakes": manager.mistakes})])
	_result_stats = [[say("stat_score"), str(score)], [say("stat_time"), _clock(duration_s)], [say("stat_mistakes"), str(manager.mistakes)]]
	_result_lines.append_array(PackedStringArray(config.success))
	_result_lines.append_array(_result_extras())
	next_mission = manager.next_mission_id(mission_id)
	if manager.return_scene != "":
		_result_lines.append(say("back_to", {"label": manager.return_label, "seconds": roundi(manager.advance_delay_s)}))
		get_tree().create_timer(manager.advance_delay_s).timeout.connect(_return_to_menu)
	elif next_mission != "" and manager.auto_advance:
		_result_lines.append(say("next_mission", {"title": manager.registry.mission(next_mission).title, "seconds": roundi(manager.advance_delay_s)}))
		get_tree().create_timer(manager.advance_delay_s).timeout.connect(_open_next)
	_show_result()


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
	if text.has("linked"):
		screen.linked_title = text.linked[0]
		screen.linked_lines = PackedStringArray(text.linked.slice(1))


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


func _on_report_finished(_ok: bool, message: String) -> void:
	_save_message = message
	if not _result_lines.is_empty() and is_inside_tree():
		_show_result()


func _show_result() -> void:
	var out := _result_lines.duplicate()
	if not config.practice:
		out.append(_save_message if _save_message != "" else say("saving"))
	panel.set_tone(panel.TONE_DONE)
	panel.show_result(say("result_title"), out, _result_stats)


## One line per slot, ticked once its part is in, then any feedback.
## A slot still waiting on another says so. `missed` marks the feedback as
## a mistake: the panel shows it for a moment with its icon (Phase 7).
func _show_checklist(feedback: String, missed := false) -> void:
	panel.show_steps(config.title, _status_lines(), feedback, missed, _panel_hint())


## The hint box: the "I'm stuck" hint while the player is still on its step,
## else the step's own hint.
func _panel_hint() -> String:
	if stuck.level > 0 and not stuck.is_for(stuck_step()):
		stuck.clear()
	return stuck.text if stuck.level > 0 else _current_hint()


## The hint for the step the player is on: the first slot still to fill that
## can be filled now. A mission with a goal of its own lists the goal, so it
## has none.
func _current_hint() -> String:
	if config.has("goal"):
		return ""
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


## Puts the "I'm stuck" button just right of the panel, level with its top,
## or just left of it when a mission has moved Back to menu there.
func _add_hint_button() -> void:
	hint_button = HintButton.new()
	hint_button.name = "HintButton"
	panel.add_child(hint_button)
	var room := $Room
	var back: Vector3 = panel.to_local(room.back_button.global_position)
	var side := -1.0 if back.x > 0.0 and absf(back.y) < panel.size.y else 1.0
	hint_button.position = Vector3(side * (panel.size.x / 2.0 + HINT_GAP + HintButton.SIZE.x / 2.0),
		panel.size.y / 2.0 - HintButton.SIZE.y / 2.0, 0.0)
	hint_button.setup(room.camera, [room.get_node("XROrigin3D/LeftHand"), room.get_node("XROrigin3D/RightHand")] if room.in_vr else [])
	hint_button.grabber = room.grabber
	hint_button.pressed.connect(ask_hint)


## "I'm stuck": the next hint for the step the player is on, in the panel's
## hint box. From the second press on, the part and the slot glow. Each press
## is counted (TrainingManager.hints). Returns the hint ("" when the mission
## isn't being played).
func ask_hint() -> String:
	if manager.state != manager.State.INTRO and manager.state != manager.State.ACTIVE:
		return ""
	var step := stuck_step()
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
