extends "res://scripts/missions/network_mission.gd"
## Troubleshooting mode, "Fix the network": PC A, PC B and a server, cabled
## to a switch and all working, then one secret fault (scripts/troubleshoot/
## troubleshoot_round.gd picks it from FAULTS with a seeded random, and the
## same random picks which cable).
##
## The round is a network mission with a "reach" goal (PC A reaches the
## server), so it ends the moment the network works again, however the
## player fixes it. Testing is the normal game too: the ping card dropped in
## PC A's Outbox sends a few packets to the server (they wait where the path
## is broken) and the panel says what PC A can reach. The Outbox's `gate`
## turns the card away each time, so it can be dropped again and is never a
## mistake. Port lights show which cables carry a link.

const TroubleshootRound := preload("res://scripts/troubleshoot/troubleshoot_round.gd")

const FAULTS := ["unplugged_link", "bad_cable"]
## The cables on PC A's way to the server: the fault is in one of them.
const SUSPECTS := ["CableA", "ServerCable"]
const OUTBOX := "PcA/Outbox"
const PINGER := "pc_a"
const TARGET := "server"
## Where an unplugged plug lies: this far from its port, towards the player.
const LOOSE_PLUG := Vector3(0.0, 0.0, 0.07)

## Set before the scene is added (tests): the seed, and a fault to use
## instead of the seed's. -1 and "" pick at random.
@export var round_seed := -1
@export var fault_id := ""

var trouble: TroubleshootRound
## The cable the fault is in, and the plug that was pulled (unplugged_link).
var faulty_cable: Node = null
var pulled_plug: GrabbablePart = null
## The broken cable (bad_cable): plugged in, but it never carries a link.
var bad_cable: Node = null


func _ready() -> void:
	super._ready()
	if config.is_empty():
		return
	trouble = TroubleshootRound.new(self, FAULTS, round_seed, fault_id)
	for problem in trouble.problems:
		_problem(problem)
	faulty_cable = get_node(SUSPECTS[trouble.rng.randi_range(0, SUSPECTS.size() - 1)])
	match trouble.fault:
		"unplugged_link":
			pulled_plug = faulty_cable.get_node(["EndA", "EndB"][trouble.rng.randi_range(0, 1)])
			var zone := pulled_plug.installed_zone as SnapZone
			if zone:
				zone.remove(pulled_plug)
			TroubleshootRound.lay_loose(pulled_plug, Transform3D(pulled_plug.global_basis, pulled_plug.global_position + LOOSE_PLUG))
		"bad_cable":
			if faulty_cable.is_plugged():
				_on_cable_unplugged(faulty_cable, faulty_cable.port_a, faulty_cable.port_b)
			bad_cable = faulty_cable
	(get_node(OUTBOX) as SnapZone).gate = ping_test
	panel.show_text(config.title, trouble.intro_lines())


func _process(_delta: float) -> void:
	if trouble and manager.state == manager.State.ACTIVE:
		trouble.update_clock()


## A broken cable joins nothing, however it's plugged in: its port lights stay dark.
func _on_cable_plugged(cable: Node, zone_a: Area3D, zone_b: Area3D) -> void:
	if cable != bad_cable:
		super._on_cable_plugged(cable, zone_a, zone_b)


func _on_cable_unplugged(cable: Node, zone_a: Area3D, zone_b: Area3D) -> void:
	if cable != bad_cable:
		super._on_cable_unplugged(cable, zone_a, zone_b)


## The Outbox's gate: what a ping from PC A to the server gets back. The card
## is always turned away (with this text), so it can be dropped again.
func ping_test(_card) -> String:
	if not graph.path(PINGER, TARGET).is_empty():
		return str(trouble.spec.get("ping_ok", ""))
	var reached := []
	for id in graph.reachable(PINGER):
		if id != PINGER:
			reached.append(id)
	var names := _names(reached) if not reached.is_empty() else str(trouble.spec.get("reached_nothing", ""))
	return str(trouble.spec.get("ping_failed", "")).format({"reached": names})


## The ping card was dropped in the Outbox: the panel says what came back
## (mission.gd), and the ping's packets set off for the server. On a broken
## path they wait at PC A, which says "Connection lost".
func _on_refused(zone: SnapZone, part: GrabbablePart) -> void:
	super._on_refused(zone, part)
	if zone == get_node(OUTBOX) and manager.state == manager.State.ACTIVE and flow:
		var entry: Dictionary = config.parts.get(str(get_path_to(part)), {})
		flow.send(PINGER, TARGET, int(entry.get("packets", 3)), str(entry.get("text", "ping")))


## The goal is met (PC A reaches the server): stop the clock, then end as
## every network mission does.
func _finish() -> void:
	trouble.finish()
	super._finish()


func _status_lines() -> PackedStringArray:
	var out := super._status_lines()
	if trouble:
		out.append("Symptom: " + trouble.text("symptom"))
	return out


## The hint says how to test, never which cable it is.
func _current_hint() -> String:
	return trouble.hint() if trouble else super._current_hint()


## With a cable the player pulled out, "every cable is plugged in" would be wrong.
func stuck_step() -> Dictionary:
	if trouble == null:
		return super.stuck_step()
	var loose := SUSPECTS.any(func(path) -> bool: return not get_node(path).is_plugged())
	return trouble.stuck_step("unplugged_link" if loose else trouble.fault)


func _result_extras() -> PackedStringArray:
	return trouble.result_lines()
