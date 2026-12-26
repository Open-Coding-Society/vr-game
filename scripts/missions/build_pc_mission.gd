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
const BuildAdvice := preload("res://scripts/parts/build_advice.gd")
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
## The catch box over each slot on the board (meters, for a board at 0.7 of its
## real size): the socket, the memory slots side by side (plus their spread),
## the PCIe slot, the M.2 card. Sized to the real slots so no two overlap.
const CATCH := {
	"Case/CpuSocket": Vector3(0.06, 0.12, 0.06),
	"Case/RamSlots": Vector3(0.018, 0.12, 0.096),
	"Case/GpuSlot": Vector3(0.175, 0.12, 0.036),
	"M2Catch": Vector3(0.06, 0.12, 0.036),
}
## A catch box's middle sits this far out from its slot, so a part held just
## over the board is caught. The case leans back, and the boxes lean with it.
const CATCH_RISE := 0.05
## How far along the M.2 card its middle is from the socket (model meters).
const M2_HALF := 0.04
## Where an M.2 drive goes on the board; the storage slot catches it there too.
const M2_SNAPS := ["snap_m2_1", "snap_m2"]
## The GTX 1070's water cooler hangs on a hose beside the card. It would lie over
## the drive next to it on the shelf and go through the case's front, so here
## the card is without it.
const LOOSE_COOLER := ["*_tubes", "*_radiator", "*_radiator_fan"]
const STORAGE := "Case/StorageBay"
const TRAY := "Case/BoardTray"
const PSU_BAY := "Case/PsuBay"
const CASE_MODEL := "Case/OcsModel"
## An M.2 drive is a dark stick on a dark board, off the pad it was dropped on:
## this name floats over it while it's in.
const M2_NAME := "SSD"
const M2_NAME_RISE := 0.035
const M2_NAME_FONT := 48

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
		tray.snapped.connect(func(_z, board) -> void:
			_put_on_standoffs(board)
			fit_slots_to(board))
	for part in parts:
		if part.part_type == &"gpu":
			_hide_loose_cooler(part)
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
## motherboard's tag stands at the board's edge, on a plate of its own.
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
		tag.text = part.spec.name + "\n" + " · ".join(said)
		if plate:
			tag.width = BOARD_TAG_WIDTH
			tag.font_size = BOARD_TAG_FONT
			var words := ThemeDB.fallback_font.get_multiline_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tag.font_size).x * tag.pixel_size
			plate.scale.x = maxf(1.0, (words + PLATE_EDGE) / plate.mesh.get_aabb().size.x)


## A motherboard's tag: the most its lines can take and its text size (font pixels),
## and how far its plate reaches past the words, both ends together (meters).
const BOARD_TAG_WIDTH := 460.0
const BOARD_TAG_FONT := 36
const PLATE_EDGE := 0.01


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
		_set_catch(zone.get_node("CollisionShape3D"), middle, size, model)
		zone.uses_mark = false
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
				_set_catch(catch, _m2_at.origin + _m2_at.basis.x * M2_HALF * _board_scale, CATCH["M2Catch"], model)


func _show_m2_cover(board_model: Node, on: bool) -> void:
	var cover := board_model.find_child("*_m2_heatsink_1", true, false) as Node3D
	if cover:
		cover.visible = on


## Gives a slot's catch box its own size and puts its middle out from `middle`,
## square to the board. (A copy of the shape: the scene's shape is shared by
## every copy of it.)
func _set_catch(shape: CollisionShape3D, middle: Vector3, size: Vector3, board: Node3D) -> void:
	var turn := board.global_basis.orthonormalized()
	# Straight above a slot that leans is a little further back along the board.
	var up := turn.inverse() * Vector3.UP
	var drift := CATCH_RISE * up.z / up.y
	var box := BoxShape3D.new()
	box.size = size + Vector3(0, 0, absf(drift))
	shape.shape = box
	shape.global_transform = Transform3D(turn, middle + turn.y * CATCH_RISE + turn.z * drift / 2.0)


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


## The case's standoffs for the starter board are a little further back than the
## other two boards', so its ports line up with the case's back too.
func _put_on_standoffs(board: GrabbablePart) -> void:
	var case := get_node_or_null(CASE_MODEL) as Node3D
	var standoffs := _first_empty(case, ["snap_" + board.variant]) if case else null
	if standoffs:
		board.global_transform = Transform3D(standoffs.global_basis.orthonormalized(), standoffs.global_position)


## A part snapped onto the board or into the power supply's bay: its OCS model
## with no turn of its own, so it stands exactly on the slot.
func _seat_on_board(part: GrabbablePart, zone: Node3D) -> void:
	var slot := String(get_path_to(zone))
	if slot == STORAGE:
		# Put back without being dropped (a click, a grab called off), so the slot
		# may still be aimed for the last drive that was.
		_aim_storage(part)
		part.global_transform = zone.snap_transform()
	var is_m2: bool = slot == STORAGE and part.spec.get("bus", "") == "m2" and _m2_at != null
	var model := part.get_node_or_null("OcsModel") as Node3D
	if model == null or not (is_m2 or slot == PSU_BAY or ON_BOARD.has(slot)):
		return
	if not model.has_meta("shelf_pose"):
		model.set_meta("shelf_pose", model.transform)
	var shelf: Transform3D = model.get_meta("shelf_pose")
	model.transform = Transform3D(Basis().scaled(shelf.basis.get_scale()), Vector3.ZERO)
	# What the player takes hold of turns with what they see.
	var grip := part.get_node("CollisionShape3D") as CollisionShape3D
	if not grip.has_meta("shelf_pose"):
		grip.set_meta("shelf_pose", grip.transform)
	grip.transform = model.transform * shelf.affine_inverse() * grip.get_meta("shelf_pose")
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


func _hide_loose_cooler(card: Node) -> void:
	for piece in LOOSE_COOLER:
		var found := card.find_child(piece, true, false) as Node3D
		if found:
			found.visible = false


## In its slot, a part's tag would lie sideways or upside down across the other
## parts, so it's hidden until the part comes out again. (The slot sees to its
## own name and mark.)
func _tidy_labels(part: GrabbablePart, zone: Node3D) -> void:
	var tag := part.get_node_or_null("Name") as Node3D
	if tag:
		tag.visible = not part.is_installed
	_name_the_m2(part, part.is_installed and String(get_path_to(zone)) == STORAGE and part.spec.get("bus", "") == "m2")


## A part left its slot (sent home): its shelf look again, and for a board
## the M.2 heatsink that came off when it went in.
func _back_to_shelf_look(part: GrabbablePart, _zone) -> void:
	var model := part.get_node_or_null("OcsModel") as Node3D
	if model and model.has_meta("shelf_pose"):
		model.transform = model.get_meta("shelf_pose")
		part.get_node("CollisionShape3D").transform = part.get_node("CollisionShape3D").get_meta("shelf_pose")
	if part.has_node("SecondStick"):
		part.get_node("SecondStick").visible = false
	if model and part.part_type == &"motherboard":
		_show_m2_cover(model, true)


## Turns a seated M.2 drive's tag into its floating name, or back again.
func _name_the_m2(part: GrabbablePart, on: bool) -> void:
	var tag := part.get_node_or_null("Name") as Label3D
	if tag == null or on == tag.has_meta("shelf_tag"):
		return
	var now := {"text": M2_NAME, "font_size": M2_NAME_FONT, "modulate": Color.WHITE, "outline_size": 10,
		"billboard": BaseMaterial3D.BILLBOARD_ENABLED, "position": Vector3(M2_HALF * _board_scale, M2_NAME_RISE, 0), "visible": true}
	if on:
		var before := {}
		for look in now:
			before[look] = tag.get(look)
		tag.set_meta("shelf_tag", before)
	else:
		now = tag.get_meta("shelf_tag")
		now.visible = true
		tag.remove_meta("shelf_tag")
	for look in now:
		tag.set(look, now[look])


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


# --- "I'm stuck" ---------------------------------------------------------------

## The last build plan_build() worked out, and the parts that were in then.
var _plan := {}
var _plan_for := "none"


## A hint names a part from a build that works out: it starts, and it meets the
## challenge (or is balanced, for the bonus). With no such build left, the
## cheapest part that fits.
func hint_part(zone: SnapZone, fits: Array) -> GrabbablePart:
	var planned = plan_build().get(zone)
	if planned in fits:
		return planned
	var by_price := _cheapest_first(fits.filter(func(p) -> bool: return zone.compat_problem(p) == ""))
	return by_price[0] if not by_price.is_empty() else super.hint_part(zone, fits)


## With every part in, a power button that would turn the finger away is no
## help to someone who's stuck: say what's wrong, and which part to swap. Nor is
## one that starts a build that misses the challenge: that costs points too.
func stuck_step() -> Dictionary:
	for zone in goals:
		if zone.is_filled() or not zone.is_unlocked():
			continue
		var problem := Compatibility.check("power", {}, build_specs()) if zone.compat == &"power" else ""
		if problem == "":
			if zone.compat == &"power" and config.has("challenge") and not _meets_goal(build_specs()):
				return _challenge_step()
			break
		var swap := _swap_that_powers_on()
		var part: GrabbablePart = swap.get("part")
		return {"id": "power:%s:%d" % [problem, part.get_instance_id() if part else 0], "key": "power_swap" if part else "power_problem", "why": "psu",
			"targets": [part, swap.zone] if part else [],
			"values": {"problem": problem, "part": part.display_name, "side": StuckHints.side_of(part),
				"slot": StuckHints.the(swap.zone.display_name), "old": swap.zone.installed_part.display_name} if part else {"problem": problem}}
	return super.stuck_step()


## The build starts but misses its challenge: what misses, then what kind of swap
## helps. The part to take out glows; which one to put in is the player's to find.
func _challenge_step() -> Dictionary:
	var build := build_specs()
	var swap := BuildAdvice.swap(build, parts.map(func(p) -> Dictionary: return p.spec).filter(func(s) -> bool: return not s.is_empty()),
		config.challenge)
	var result := BuildStats.judge(build, config.challenge)
	var missed := BuildStats.miss_lines(result, build)
	if result.in_budget:
		missed.remove_at(0)
	elif result.target_met:
		missed.resize(1)
	var old: GrabbablePart = goals.filter(func(z) -> bool: return String(z.accepts) == swap.type)[0].installed_part
	var values := {"problem": " ".join(missed), "old": old.display_name, "kind": StuckHints.kind_of(swap.type)}
	if swap.has("most"):
		values.most = swap.most
	if swap.has("then"):
		values.then = StuckHints.kind_of(swap.then)
	if swap.has("socket"):
		values.merge({"socket": swap.socket, "that_fits": " with the same CPU socket (%s)" % swap.socket})
	elif BuildAdvice.FITS.has(swap.type):
		values.that_fits = " that fits this motherboard"
	# The numbers are in the id: with another part in, a hint with the old ones goes.
	return {"id": "swap:%s:%d:%d:%s" % [swap.how, old.get_instance_id(), result.spent, values.problem], "key": "swap_" + swap.how, "why": "budget", "targets": [old], "values": values}


## The cheapest whole build that keeps the parts already in, starts, and meets
## the mission's goal: slot -> part for every slot still empty ({} for none).
func plan_build() -> Dictionary:
	var slots := goals.filter(func(z) -> bool: return z.compat != &"power")
	var now := str(slots.map(func(z): return z.installed_part.get_instance_id() if z.installed_part else 0))
	if now != _plan_for:
		_plan_for = now
		_plan = {}
		var empty := slots.filter(func(z) -> bool: return not z.is_filled())
		_fill(empty, 0, build_specs(), {})
	return _plan


## Tries every part for slot `at` and the ones after it, cheapest first, and
## stops at the first build that works out.
func _fill(slots: Array, at: int, specs: Array, chosen: Dictionary) -> bool:
	if config.has("challenge") and BuildStats.price(specs) > int(config.challenge.get("budget", 0)):
		return false
	if at == slots.size():
		if Compatibility.check("power", {}, specs) == "" and _meets_goal(specs):
			_plan = chosen.duplicate()
			return true
		return false
	var zone: SnapZone = slots[at]
	for part in _cheapest_first(parts.filter(func(p) -> bool: return p.part_type == zone.accepts and not p.is_installed)):
		if zone.compat != &"" and Compatibility.check(zone.compat, part.spec, specs) != "":
			continue
		chosen[zone] = part
		if _fill(slots, at + 1, specs + [part.spec], chosen):
			return true
		chosen.erase(zone)
	return false


func _meets_goal(specs: Array) -> bool:
	return BuildStats.judge(specs, config.challenge).passed if config.has("challenge") else Compatibility.is_balanced(specs)


## The one part to swap so the finished build starts, best a swap that keeps
## the goal too: {zone, part}, or {} when no single swap does it.
func _swap_that_powers_on() -> Dictionary:
	var second := {}
	for type in [&"psu", &"gpu", &"cpu"]:
		for zone in goals.filter(func(z) -> bool: return z.accepts == type and z.is_filled()):
			var others := build_specs().filter(func(spec) -> bool: return spec.get("type", "") != String(type))
			for part in _cheapest_first(parts.filter(func(p) -> bool: return p.part_type == type and not p.is_installed)):
				if zone.compat_problem(part) != "" or Compatibility.check("power", {}, others + [part.spec]) != "":
					continue
				if _meets_goal(others + [part.spec]):
					return {"zone": zone, "part": part}
				if second.is_empty():
					second = {"zone": zone, "part": part}
	return second


func _cheapest_first(some: Array) -> Array:
	some.sort_custom(func(a, b) -> bool: return a.spec.get("price", 0) < b.spec.get("price", 0))
	return some
