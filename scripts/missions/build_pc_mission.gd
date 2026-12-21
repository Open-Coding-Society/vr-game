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
## Challenges) shows each part's price on its shelf tag and scores the build
## against the budget and target: meeting both earns the challenge's bonus.

const Compatibility := preload("res://scripts/parts/compatibility.gd")
const BuildStats := preload("res://scripts/parts/build_stats.gd")

## The slots that sit on the board, and the board model's empty each goes to
## (the first that the board has).
const ON_BOARD := {
	"Case/CpuSocket": ["snap_cpu"],
	"Case/RamSlots": ["snap_ram_1"],
	"Case/GpuSlot": ["snap_pcie_x16_1"],
}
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
		part.removed.connect(_back_to_shelf_look)
		part.dropped.connect(_aim_storage)
	var screen := _monitor_screen()
	if screen:
		screen.boot_finished.connect(show_stats)
	if config.has("challenge"):
		_price_tags()


## The stats' text size on the monitor, so all five lines fit its screen.
const STATS_SIZE := 30


## Once the PC is on: the monitor shows what this build can do.
func show_stats() -> void:
	var screen := _monitor_screen()
	if screen and not _booted.is_empty():
		screen.body_size = STATS_SIZE
		screen.show_desktop("Desktop ready", BuildStats.monitor_lines(_booted))


## A challenge needs prices: each shelf part's tag says its price too.
func _price_tags() -> void:
	for part in parts:
		var tag := part.get_node_or_null("Name") as Label3D
		if tag and part.spec.has("price"):
			tag.text = "%s · $%d" % [part.spec.name, int(part.spec.price)]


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
				spread = maxf(spread, slot.global_position.distance_to(empty.global_position))
			size.x += spread
		_set_catch(zone.get_node("CollisionShape3D"), middle, size)
		var mark := zone.get_node_or_null("Mesh") as Node3D
		if mark:
			# The board model shows the real slot now.
			mark.visible = false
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


## A part left its slot (sent home): its shelf look again.
func _back_to_shelf_look(part: GrabbablePart, _zone) -> void:
	var model := part.get_node_or_null("OcsModel") as Node3D
	if model and model.has_meta("shelf_pose"):
		model.transform = model.get_meta("shelf_pose")


func _first_empty(model: Node, names: Array) -> Node3D:
	for n in names:
		var found := model.find_child(n, true, false) as Node3D
		if found:
			return found
	return null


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
func _on_snapped(zone: SnapZone, part: GrabbablePart) -> void:
	if manager.state == manager.State.ACTIVE and zone.compat == &"power":
		_booted = build_specs()
		if config.has("challenge"):
			challenge_result = BuildStats.judge(_booted, config.challenge)
			if challenge_result.passed:
				manager.add_bonus(int(config.challenge.get("bonus", 0)))
		elif Compatibility.is_balanced(_booted):
			manager.add_bonus(config.scoring.balanced_bonus)
	super._on_snapped(zone, part)


## A press of the power button that fails a power rule: the reason goes on
## the monitor too, as a PC that won't start would show it.
func _on_rejected(zone: SnapZone, part: GrabbablePart) -> void:
	var counts: bool = manager.state == manager.State.ACTIVE
	super._on_rejected(zone, part)
	var screen := _monitor_screen()
	if counts and screen and zone.compat == &"power" and zone.last_problem != "":
		screen.show_message(PackedStringArray([zone.last_problem]))


## The results card lists the build, and says when it earned the bonus.
func _result_extras() -> PackedStringArray:
	var out := PackedStringArray(["Your build: " + Compatibility.summary(_booted)])
	if not challenge_result.is_empty():
		out.append_array(BuildStats.judge_lines(challenge_result))
		if challenge_result.passed and manager.bonus > 0:
			out.append(say("bonus", {"why": "Challenge met", "points": manager.bonus}))
		return out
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
## help to someone who's stuck: say what's wrong, and which part to swap.
func stuck_step() -> Dictionary:
	for zone in goals:
		if zone.is_filled() or not zone.is_unlocked():
			continue
		var problem := Compatibility.check("power", {}, build_specs()) if zone.compat == &"power" else ""
		if problem == "":
			break
		var swap := _swap_that_powers_on()
		var part: GrabbablePart = swap.get("part")
		return {"id": "power:%s:%d" % [problem, part.get_instance_id() if part else 0], "key": "power_swap" if part else "power_problem", "why": "psu",
			"targets": [part, swap.zone] if part else [],
			"values": {"problem": problem, "part": part.display_name, "side": StuckHints.side_of(part),
				"slot": StuckHints.the(swap.zone.display_name), "old": swap.zone.installed_part.display_name} if part else {"problem": problem}}
	return super.stuck_step()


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
