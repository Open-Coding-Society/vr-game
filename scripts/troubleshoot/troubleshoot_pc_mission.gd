extends "res://scripts/missions/build_pc_mission.gd"
## Troubleshooting mode, "Fix the PC": Build your own PC's desk with the PC
## already built and cabled, and one secret fault (scripts/troubleshoot/
## troubleshoot_round.gd picks it from FAULTS with a seeded random).
##
## Everything the player does is the normal game: the finger on the power
## button tests the PC (it never counts as a mistake: the button's `gate`
## turns the finger away with what the PC does, and the monitor shows it), the
## multimeter tests the power supply, and the fix is a part dropped in its
## slot or a plug pushed into its socket. After every part that goes in, the
## round checks the whole PC (faults_now()): once nothing is wrong, the
## clock stops, the PC boots and the round is scored like any mission.
##
## The build is data: the registry's troubleshoot.build says which shelf
## part starts in which slot.

const TroubleshootRound := preload("res://scripts/troubleshoot/troubleshoot_round.gd")

## Every fault this round can apply, most basic first: when two things are
## wrong (the player broke a second one), the power button tells the first.
const FAULTS := ["pc_power", "dead_psu", "loose_ram", "monitor_power", "hdmi"]
const RAM := "Case/RamSlots"
const PSU := "Case/PsuBay"
const BUTTON := "Case/PowerButton"
const WALL := "Wall/Socket"
const HDMI_IN := "Monitor/HdmiIn"
## Each cable's free plug and where it belongs. A pulled plug lies at its
## home (the cable's end_b_position in the scene), clear of every slot's
## catch box, so it only goes in when the player puts it there.
const PLUGS := {"pc_power": ["PcPower/EndB", WALL], "monitor_power": ["MonitorPower/EndB", WALL],
	"hdmi": ["HdmiCable/EndB", HDMI_IN]}
## A loose RAM kit has come out and lies flat on the desk in front of the case,
## this far from it, clear of every slot's catch box. Its tag is over the sticks
## there: below them it would be over the next row of the shelf.
const LOOSE_RAM := Vector3(0.16, 0.002, 0.173)
const LOOSE_TAG := {"position": Vector3(0.0, 0.05, 0.0), "modulate": Color.WHITE, "outline_modulate": Color.BLACK, "outline_size": 10}
## It's further from the player there than on the shelf, so it's bigger.
const LOOSE_TAG_BIGGER := 1.35

## Set before the scene is added (tests): the seed, and a fault to use
## instead of the seed's. -1 and "" pick at random.
@export var round_seed := -1
@export var fault_id := ""

var trouble: TroubleshootRound
## The power supply that is dead this round (null unless the fault is dead_psu).
var dead_psu: GrabbablePart = null


func _ready() -> void:
	super._ready()
	if config.is_empty():
		return
	trouble = TroubleshootRound.new(self, FAULTS, round_seed, fault_id)
	for problem in trouble.problems:
		_problem(problem)
	_build()
	for cable in find_children("*", "Node3D", true, false):
		if cable.has_method("plug_in_start_ports"):
			cable.plug_in_start_ports()
	_break()
	_label_loose_plugs()
	var button := get_node(BUTTON) as SnapZone
	button.gate = power_test
	panel.show_text(config.title, trouble.intro_lines())


func _process(_delta: float) -> void:
	if trouble and manager.state == manager.State.ACTIVE:
		trouble.update_clock()


## Puts the registry's build together, as if each part had been dropped in
## its slot (a board first, so the slots move onto it). With loose_ram, the
## memory lies beside its slots instead.
func _build() -> void:
	var build: Dictionary = config.troubleshoot.get("build", {})
	for slot in build:
		var zone := get_node_or_null(slot) as SnapZone
		var part := get_node_or_null(build[slot]) as GrabbablePart
		if zone == null or part == null:
			_problem('troubleshoot.build: "%s" -> "%s" isn\'t a slot and a part in the scene' % [slot, build[slot]])
			continue
		if slot == RAM and trouble.fault == "loose_ram":
			_lay_out_the_ram(part)
			continue
		_aim_storage(part)
		part.global_transform = zone.snap_transform()
		zone.judge(part)
		if not part.is_installed:
			part.return_home()
			_problem('troubleshoot.build: %s doesn\'t go in %s ("%s")' % [build[slot], slot, zone.last_problem])


func _lay_out_the_ram(part: GrabbablePart) -> void:
	TroubleshootRound.lay_loose(part, Transform3D(part.global_basis, ($Case as Node3D).global_transform * LOOSE_RAM))
	var tag := part.get_node_or_null("Name") as Label3D
	if tag:
		for look in LOOSE_TAG:
			tag.set(look, LOOSE_TAG[look])
		tag.font_size = roundi(tag.font_size * LOOSE_TAG_BIGGER)


## Applies the round's fault to the working PC.
func _break() -> void:
	match trouble.fault:
		"dead_psu":
			dead_psu = (get_node(PSU) as SnapZone).installed_part
		"pc_power", "monitor_power", "hdmi":
			var plug := get_node(PLUGS[trouble.fault][0]) as GrabbablePart
			var zone := plug.installed_zone as SnapZone
			if zone:
				zone.remove(plug)
			plug.return_home()


## A plug's name shows only while it's out of its socket, as on a network
## mission's cables: a desk of plugged-in cables isn't a pile of labels.
func _label_loose_plugs() -> void:
	for id in PLUGS:
		var plug := get_node(PLUGS[id][0]) as GrabbablePart
		var tag := plug.get_node_or_null("Name") as Label3D
		if tag == null:
			continue
		tag.visible = not plug.is_installed
		plug.installed.connect(func(_p, _z) -> void: tag.visible = false)
		plug.removed.connect(func(_p, _z) -> void: tag.visible = true)


## What's wrong with the PC right now, most basic first (FAULTS' order). Empty
## once it's fixed. The player can break more than the round did (pull out a
## plug), and that counts too.
func faults_now() -> Array:
	var out := []
	for id in FAULTS:
		var wrong := false
		match id:
			"dead_psu":
				var psu: GrabbablePart = (get_node(PSU) as SnapZone).installed_part
				wrong = psu == null or psu == dead_psu
			"loose_ram":
				wrong = not (get_node(RAM) as SnapZone).is_filled()
			_:
				var plug := get_node(PLUGS[id][0]) as GrabbablePart
				wrong = plug.installed_zone != get_node(PLUGS[id][1])
		if wrong:
			out.append(id)
	return out


## What else stops the PC: a slot of the build left empty (a board swapped
## out takes everything with it), or parts that don't power up together.
func build_problem() -> String:
	for slot in config.troubleshoot.get("build", {}):
		if slot != RAM and slot != PSU and not (get_node(slot) as SnapZone).is_filled():
			return str(config.troubleshoot.get("missing", "")).format({"slot": (get_node(slot) as SnapZone).display_name})
	return Compatibility.check("power", {}, build_specs())


func is_fixed() -> bool:
	return faults_now().is_empty() and build_problem() == ""


## The power button's gate: what happens when the player presses it. A PC
## with something wrong turns the finger away with what it does (not a
## mistake); a fixed one lets it in.
func power_test(_finger) -> String:
	var wrong := faults_now()
	if not wrong.is_empty():
		return trouble.text("test", wrong[0])
	return build_problem()


## The power button turned the finger away: the monitor shows what a PC with
## this fault shows (or stays dark).
func _on_refused(zone: SnapZone, part: GrabbablePart) -> void:
	super._on_refused(zone, part)
	if zone != get_node(BUTTON) or manager.state != manager.State.ACTIVE:
		return
	var screen := _monitor_screen()
	var wrong := faults_now()
	var shown := trouble.text("screen", wrong[0]) if not wrong.is_empty() else ""
	if screen and shown != "":
		screen.show_message(PackedStringArray([shown]))
	elif screen:
		screen.visible = false
		screen.is_on = false


## A part went in: if that fixed the PC, the round is over.
func _on_snapped(zone: SnapZone, part: GrabbablePart) -> void:
	if manager.state != manager.State.ACTIVE:
		return
	_show_checklist(_installed_text(zone, part))
	if is_fixed():
		for z in zones:
			z.locked = true
		_booted = build_specs()
		trouble.finish()
		manager.complete()


## The multimeter on the power supply reads what this round's PC gives it.
func _on_probed(zone: SnapZone, meter: GrabbablePart) -> void:
	if zone != get_node(PSU):
		super._on_probed(zone, meter)
		return
	if manager.state == manager.State.INTRO:
		manager.note_grab()
	if manager.state != manager.State.ACTIVE:
		return
	var reading: Dictionary = config.slots[PSU].probe
	var wrong := faults_now()
	if not zone.is_filled():
		reading = trouble.spec.empty_probe
	elif wrong.has("pc_power"):
		reading = trouble.spec.faults.pc_power.probe
	elif wrong.has("dead_psu"):
		reading = trouble.spec.faults.dead_psu.probe
	if meter.has_method("show_reading"):
		meter.show_reading(reading.reads)
	_show_checklist(say("probe", {"slot": zone.display_name, "reads": reading.reads, "means": reading.means}))


func _status_lines() -> PackedStringArray:
	return trouble.status_lines() if trouble else super._status_lines()


## The hint says how to test, never which part it is.
func _current_hint() -> String:
	return trouble.hint() if trouble else super._current_hint()


func stuck_step() -> Dictionary:
	var wrong := faults_now()
	return trouble.stuck_step(wrong[0]) if trouble and not wrong.is_empty() else super.stuck_step()


func _result_extras() -> PackedStringArray:
	return trouble.result_lines()
