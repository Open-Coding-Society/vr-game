extends "res://scripts/missions/mission.gd"
## Build your own PC: the mission script plus the few things only this mission
## does. What fits where is still data: the slots' `compat` rules are in
## data/modules.json and the parts' specs in data/parts_catalog.json.
##
## Phase 8: parts land on the board's own slots. Once a motherboard is on the
## tray, the CPU socket, the memory slots and the graphics card slot move onto
## that board model's snap_* empties (models/ocs, e.g. snap_cpu), and an M.2
## drive goes on its M.2 slot (a SATA drive still goes in the drive bay). A
## part that snaps onto the board shows its OCS model at the board's own scale
## and turn, standing exactly on the slot, and goes back to its shelf look
## when it goes home.
##
## Phase 9: once the PC starts, the monitor shows what it can do, worked out
## from the parts (scripts/parts/build_stats.gd): fps, export time, boot time,
## temperatures and power draw. A mission with a "challenge" (Build
## Challenges) also shows each part's price on its shelf tag and scores the build
## against the budget and target: meeting both finishes the mission and earns
## the challenge's bonus. A build that boots but misses them doesn't finish it:
## the panel says why, and the player swaps parts and presses power again.

const Compatibility := preload("res://scripts/parts/compatibility.gd")
const BuildStats := preload("res://scripts/parts/build_stats.gd")
const MonitorScreen := preload("res://scripts/parts/monitor_screen.gd")

## The slots that sit on the board, and the board model's empty each goes to
## (the first that the board has).
const ON_BOARD := {
	"Case/CpuSocket": ["snap_cpu"],
	"Case/RamSlots": ["snap_ram_2"],
	"Case/GpuSlot": ["snap_pcie_x16_1"],
}
## Every memory part is a kit of two sticks: the first goes in the second slot
## from the CPU and the other in the fourth, as four-slot boards ask for, or
## in the slot left over on a board with two.
const SECOND_STICK := ["snap_ram_4", "snap_ram_1"]
## The catch box over each slot on the board (meters): the socket, the
## memory slots side by side (plus their spread), the PCIe slot, the M.2
## card. Sized to the real slots so no two overlap.
const CATCH := {
	"Case/CpuSocket": Vector3(0.07, 0.12, 0.07),
	"Case/RamSlots": Vector3(0.02, 0.12, 0.11),
	"Case/GpuSlot": Vector3(0.2, 0.12, 0.04),
	"M2Catch": Vector3(0.07, 0.12, 0.04),
}
## A catch box's middle sits this far above its slot, so a part held just
## over the board is caught.
const CATCH_RISE := 0.05
## How far along the M.2 card its middle is from the socket (model meters).
const M2_HALF := 0.04
## Where an M.2 drive goes on the board; the storage slot catches it there too.
const M2_SNAPS := ["snap_m2_1", "snap_m2"]
## The GTX 1070's water cooler hangs on a hose beside the card. Seated in this
## open case it would land in the motherboards on the stand, so it's hidden
## while the card is in.
const LOOSE_COOLER := ["*_tubes", "*_radiator", "*_radiator_fan"]
const STORAGE := "Case/StorageBay"
const TRAY := "Case/BoardTray"

## Each on-board slot's place before any board came (zone -> transform).
var _slot_home := {}
## The board model's M.2 slot (world), or null with no board on the tray.
var _m2_at = null
var _bay_point := Transform3D()
## The scale of the board model on the tray.
var _board_scale := 1.0


## The build that started the PC, kept for the results card.
var _booted: Array = []
## How the build did on the mission's challenge (BuildStats.judge), or {}.
var challenge_result := {}


func _ready() -> void:
	super._ready()
	if config.is_empty():
		return
	for path in ON_BOARD:
		var zone := get_node_or_null(path) as Node3D
		if zone:
			_slot_home[zone] = zone.transform
	var bay := get_node_or_null(STORAGE) as Node3D
	if bay and bay.has_node("SnapPoint"):
		_bay_point = bay.get_node("SnapPoint").transform
	var tray := get_node_or_null(TRAY)
	if tray:
		tray.snapped.connect(func(_z, board) -> void: fit_slots_to(board))
	for part in parts:
		part.installed.connect(_seat_on_board)
		part.installed.connect(_tidy_labels)
		part.removed.connect(_back_to_shelf_look)
		part.removed.connect(_tidy_labels)
		part.dropped.connect(_aim_storage)
	var screen := _monitor_screen()
	if screen:
		_message_size = screen.body_size
		screen.boot_finished.connect(show_stats)
	_fill_tags()


## The stats' text size on the monitor, so all five lines fit its screen, and
## the size of any other message on it.
const STATS_SIZE := 30
var _message_size := 40


## Once the PC is on: the monitor shows what this build can do.
func show_stats() -> void:
	var screen := _monitor_screen()
	if screen and not _booted.is_empty():
		screen.body_size = STATS_SIZE
		screen.show_desktop("Desktop ready", BuildStats.monitor_lines(_booted))


## A part was changed: the monitor goes off again, so it never shows what was
## wrong with, or what was measured on, a build that isn't in the case now.
func _screen_off() -> void:
	var screen := _monitor_screen()
	if screen and screen.is_on:
		screen.is_on = false
		screen.visible = false
		screen.body_size = _message_size
		go_to_sleep()


## Under a part's name, its tag says what decides whether it fits (the socket,
## the memory type, the watts: the registry's "tag_facts"), unless the name says
## so already. A challenge needs prices, so there it's followed by the price. A
## motherboard's tag is one long line on the board's edge, on a plate as wide.
func _fill_tags() -> void:
	var facts: Dictionary = config.says.tag_facts
	for part in parts:
		var tag := part.get_node_or_null("Name") as Label3D
		if tag == null or part.spec.is_empty():
			continue
		var whole := {}  # 160, not 160.0
		for key in part.spec:
			whole[key] = int(part.spec[key]) if part.spec[key] is float else part.spec[key]
		var fact: String = str(facts.get(part.spec.type, "")).format(whole)
		var said := PackedStringArray([] if fact == "" or fact in part.spec.name else [fact])
		if config.has("challenge"):
			said.append("$%d" % int(part.spec.price))
		if said.is_empty():
			continue
		var plate := tag.get_node_or_null("Plate") as MeshInstance3D
		tag.text = "%s%s%s" % [part.spec.name, " · " if plate else "\n", " · ".join(said)]
		if plate:
			tag.width = BOARD_TAG_WIDTH
			tag.font_size = BOARD_TAG_FONT
			var words := ThemeDB.fallback_font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x * tag.pixel_size
			plate.scale.x = maxf(1.0, (words + PLATE_EDGE) / plate.mesh.get_aabb().size.x)


## A motherboard's tag: its longest line's width and text size (font pixels),
## and how far its plate reaches past the words, both ends together (meters).
const BOARD_TAG_WIDTH := 900.0
const BOARD_TAG_FONT := 36
const PLATE_EDGE := 0.02


## Moves the on-board slots onto `board`'s model: each slot's SnapPoint on
## the model's empty, the slot itself (its catch box, mark and label) with it.
func fit_slots_to(board: Node3D) -> void:
	var model := board.get_node_or_null("OcsModel") as Node3D
	if model == null:
		return
	_board_scale = model.global_basis.get_scale().x
	for path in ON_BOARD:
		var zone := get_node_or_null(path) as Node3D
		var empty := _first_empty(model, ON_BOARD[path])
		if zone == null or empty == null:
			continue
		var point := zone.get_node("SnapPoint") as Node3D
		zone.transform = _slot_home[zone]
		zone.global_position = empty.global_position - zone.global_basis * point.position
		point.global_transform = Transform3D(empty.global_basis.orthonormalized(), empty.global_position)
		var middle := empty.global_position
		var size: Vector3 = CATCH[path]
		if path == "Case/RamSlots":
			# Across every memory slot the board has.
			var slots := model.find_children("snap_ram_*", "Node3D", true, false)
			var spread := 0.0
			middle = Vector3.ZERO
			for slot in slots:
				middle += slot.global_position / slots.size()
				spread = maxf(spread, slot.global_position.distance_to(slots[0].global_position))
			size.x += spread
		_set_catch(zone.get_node("CollisionShape3D"), middle, size)
		var mark := zone.get_node_or_null("Mesh") as Node3D
		if mark:
			# The board model shows the real slot now.
			mark.visible = false
		var label := zone.get_node_or_null("Label") as Node3D
		if label:
			label.visible = false
	# The heatsink over the first M.2 slot comes off, so the drive that goes
	# there can be seen.
	_show_m2_cover(model, false)
	var m2 := _first_empty(model, M2_SNAPS)
	_m2_at = Transform3D(m2.global_basis.orthonormalized(), m2.global_position) if m2 else null
	var bay := get_node_or_null(STORAGE) as Area3D
	if bay:
		var catch := bay.get_node_or_null("M2Catch") as CollisionShape3D
		if catch == null and _m2_at != null:
			catch = CollisionShape3D.new()
			catch.name = "M2Catch"
			bay.add_child(catch)
		if catch:
			catch.disabled = _m2_at == null
			if _m2_at != null:
				_set_catch(catch, _m2_at.origin + _m2_at.basis.x * M2_HALF * _board_scale, CATCH["M2Catch"])


func _show_m2_cover(board_model: Node, on: bool) -> void:
	var cover := board_model.find_child("*_m2_heatsink_1", true, false) as Node3D
	if cover:
		cover.visible = on


## Gives a slot's catch box its own size and puts its middle over `middle`.
## (A copy of the shape: the scene's shape is shared by every copy of it.)
func _set_catch(shape: CollisionShape3D, middle: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.global_transform = Transform3D(Basis(), middle + Vector3(0, CATCH_RISE, 0))


## A drive is let go: an M.2 drive takes the board's M.2 slot, a SATA drive
## the bay. Runs before the slot judges it.
func _aim_storage(part: GrabbablePart) -> void:
	var bay := get_node_or_null(STORAGE) as Node3D
	if bay == null or part.part_type != &"storage":
		return
	var point := bay.get_node("SnapPoint") as Node3D
	if _m2_at != null and part.spec.get("bus", "") == "m2":
		point.global_transform = _m2_at
	else:
		point.transform = _bay_point


## A part snapped onto the board: its OCS model at the board's scale, with no
## turn of its own, so it stands exactly on the slot.
func _seat_on_board(part: GrabbablePart, zone: Node3D) -> void:
	var on_board: bool = ON_BOARD.has(String(get_path_to(zone))) or (String(get_path_to(zone)) == STORAGE and part.spec.get("bus", "") == "m2" and _m2_at != null)
	var model := part.get_node_or_null("OcsModel") as Node3D
	if not on_board or model == null:
		return
	if not model.has_meta("shelf_pose"):
		model.set_meta("shelf_pose", model.transform)
	model.transform = Transform3D(Basis().scaled(Vector3.ONE * _board_scale), Vector3.ZERO)
	if part.part_type == &"gpu":
		_show_loose_cooler(model, false)
	if part.part_type == &"ram":
		_seat_second_stick(part, model)


## A memory kit's other stick: a copy of the first one's model on its own slot,
## shown only while the kit is in.
func _seat_second_stick(part: GrabbablePart, stick: Node3D) -> void:
	var board: Node3D = get_node(TRAY).installed_part.get_node("OcsModel")
	var slot := _first_empty(board, SECOND_STICK)
	if slot == null:
		return
	var second := part.get_node_or_null("SecondStick") as Node3D
	if second == null:
		second = stick.duplicate()
		second.name = "SecondStick"
		part.add_child(second)
	second.visible = true
	second.global_transform = Transform3D(slot.global_basis.orthonormalized().scaled_local(Vector3.ONE * _board_scale), slot.global_position)


func _show_loose_cooler(card: Node, on: bool) -> void:
	for piece in LOOSE_COOLER:
		var found := card.find_child(piece, true, false) as Node3D
		if found:
			found.visible = on


## In its slot, a part's tag would lie sideways or upside down across the other
## parts, so it's hidden until the part comes out again, and so is the label
## of the slot it fills.
func _tidy_labels(part: GrabbablePart, zone: Node3D) -> void:
	var tag := part.get_node_or_null("Name") as Node3D
	if tag:
		tag.visible = not part.is_installed
	var label := zone.get_node_or_null("Label") as Node3D
	if label and not ON_BOARD.has(String(get_path_to(zone))):
		label.visible = not zone.is_filled()


## A part left its slot (sent home): its shelf look again, and for a board
## the M.2 heatsink that came off when it went in.
func _back_to_shelf_look(part: GrabbablePart, _zone) -> void:
	var model := part.get_node_or_null("OcsModel") as Node3D
	if model and model.has_meta("shelf_pose"):
		model.transform = model.get_meta("shelf_pose")
	if model and part.part_type == &"gpu":
		_show_loose_cooler(model, true)
	if part.has_node("SecondStick"):
		part.get_node("SecondStick").visible = false
	if model and part.part_type == &"motherboard":
		_show_m2_cover(model, true)


func _first_empty(model: Node, names: Array) -> Node3D:
	for n in names:
		var found := model.find_child(n, true, false) as Node3D
		if found:
			return found
	return null


## True when swapping the board has just sent the parts on it home, so the
## panel says where they went.
var _parts_sent_back := false


## Every part on the board goes home with it (mission.gd), which the player
## didn't ask for: remember to say so.
func _on_swapped(zone: SnapZone, old_part: GrabbablePart) -> void:
	_parts_sent_back = zones.any(func(z: SnapZone) -> bool: return z.prerequisites.has(zone) and z.is_filled())
	super._on_swapped(zone, old_part)


func _installed_text(zone: SnapZone, part: GrabbablePart) -> String:
	var text := super._installed_text(zone, part)
	if _parts_sent_back:
		_parts_sent_back = false
		text += " " + str(config.says.old_board)
	return text


## The specs of the parts now in the case, in checklist order.
func build_specs() -> Array:
	var specs := []
	for zone in goals:
		for part in zone.installed_parts:
			if not part.spec.is_empty():
				specs.append(part.spec)
	return specs


## The PC started (the finger went onto the power button, so the power rules
## passed). A balanced build, with no part more than one tier from another,
## earns the registry's scoring.balanced_bonus before the mission is scored.
## In a challenge, only a build that meets it finishes the mission.
func _on_snapped(zone: SnapZone, part: GrabbablePart) -> void:
	if manager.state == manager.State.ACTIVE and zone.compat == &"power":
		_booted = build_specs()
		if config.has("challenge"):
			challenge_result = BuildStats.judge(_booted, config.challenge)
			if not challenge_result.passed:
				_missed_challenge(zone)
				return
			manager.add_bonus(int(config.challenge.get("bonus", 0)))
		elif Compatibility.is_balanced(_booted):
			manager.add_bonus(config.scoring.balanced_bonus)
	elif manager.state == manager.State.ACTIVE:
		_screen_off()
	super._on_snapped(zone, part)


## The build boots but misses the challenge. Like any press of the power button
## that fails, it's a mistake, so trying every part in turn costs points. The
## monitor shows what the build can do, the panel says why it missed (it stays
## up until something else happens), and every slot stays open for another try.
func _missed_challenge(button: SnapZone) -> void:
	manager.note_mistake()
	button.eject_all()
	wake_up()
	_monitor_screen().beep(MonitorScreen.SHORT_BEEP)
	show_stats()
	var lines := BuildStats.miss_lines(challenge_result, _booted)
	lines.append(config.says.try_again)
	panel.show_text(config.says.missed, lines)


## A part pulled out of the case: that's another build now.
func _on_removed(zone: SnapZone, part: GrabbablePart) -> void:
	if zone.compat != &"power" and manager.state == manager.State.ACTIVE:
		_screen_off()
	super._on_removed(zone, part)


## A press of the power button that fails a power rule: the reason goes on
## the monitor too, as a PC that won't start would show it.
func _on_rejected(zone: SnapZone, part: GrabbablePart) -> void:
	var counts: bool = manager.state == manager.State.ACTIVE
	super._on_rejected(zone, part)
	var screen := _monitor_screen()
	if counts and screen and zone.compat == &"power" and zone.last_problem != "":
		screen.show_message(PackedStringArray([zone.last_problem]))


## The text size of the results card: it says more than most missions' do, and
## at this size what the build taught, the build and the last lines all fit.
const RESULT_SIZE := 28


func _show_result() -> void:
	panel.body_size = RESULT_SIZE
	super._show_result()


## The results card lists the build, and says when it earned the bonus. A
## challenge's says how the build did on it instead.
func _result_extras() -> PackedStringArray:
	if not challenge_result.is_empty():
		var met := BuildStats.judge_lines(challenge_result)
		if manager.bonus > 0:
			met.append(say("bonus", {"why": "Challenge met", "points": manager.bonus}))
		return met
	var out := PackedStringArray(["Your build: " + Compatibility.summary(_booted)])
	if manager.bonus > 0:
		out.append(say("bonus", {"why": "Balanced build", "points": manager.bonus}))
	elif config.scoring.balanced_bonus > 0:
		out.append(say("bonus_missed", {"how": "Pick parts all within one tier of each other", "points": config.scoring.balanced_bonus}))
	return out
