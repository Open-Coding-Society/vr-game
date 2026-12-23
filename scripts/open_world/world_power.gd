extends RefCounted
## Open World's power-on (Phase 8): does the build behind a power supply
## start? It follows what's really snapped and plugged in, through the
## ports (SnapZones, scripts/open_world/world_item.gd) and the cables
## between them.
##
## The checks are data: power_on.checks in data/parts_catalog.json, in the
## order a real PC fails them. The first one missing is what the monitor
## says, as in Diagnose a failure (a symptom, then the part). The last,
## parts_work, is the missions' own power rule (compatibility.gd): the right
## graphics card cable and a big enough power supply.

const Compatibility := preload("res://scripts/parts/compatibility.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")


## The item a zone belongs to: its host (a board's socket), or for a network
## device's port the part around the device.
static func owner_of(zone: Node) -> GrabbablePart:
	if zone == null:
		return null
	if zone.get("host") != null:
		return zone.host
	var at := zone.get_parent()
	while at != null and not at is GrabbablePart:
		at = at.get_parent()
	return at as GrabbablePart


## The ports of `item` itself (not those of parts installed in it), the ones
## whose port_id is `port_id` ("" for all).
## world_item.gd lists them on the item as it's made: this is asked about
## every item after every change, and looking through a whole model each time
## took longer than a frame on a big desk.
static func ports(item: Node, port_id := "") -> Array:
	if port_id == "":
		return item.get_meta("ports", [])
	return item.get_meta("ports_by_id", {}).get(port_id, [])


## The parts installed in `item`'s ports named `port_id`.
static func installed(item: Node, port_id: String) -> Array:
	var out := []
	for zone in ports(item, port_id):
		out.append_array(zone.installed_parts)
	return out


## The ports at the far end of the cables plugged into `zone`.
static func far_ports(zone: Node) -> Array:
	var out := []
	for plug in zone.installed_parts:
		var cable = plug.get_meta("cable", null)
		if cable == null:
			continue
		for end in cable.get_meta("ends", []):
			if end != plug and end.is_installed:
				out.append(end.installed_zone)
	return out


## True when a cable joins one of `item`'s `port_id` ports to one of
## `other`'s ports.
static func cabled(item: Node, port_id: String, other: Node) -> bool:
	for zone in ports(item, port_id):
		for far in far_ports(zone):
			if owner_of(far) == other:
				return true
	return false


## The motherboard a power supply's 24-pin cable goes to, or null.
static func board_of(psu: Node) -> Node:
	for zone in ports(psu, "atx24"):
		for far in far_ports(zone):
			var item := owner_of(far)
			if item and item.part_type == &"motherboard":
				return item
	return null


## Switches on the build behind `psu`: {ok, failed (the check's id, "" when
## it starts), says (what the monitor shows), board}.
static func check(psu: Node, checks: Array) -> Dictionary:
	var board := board_of(psu)
	var cpu: Array = installed(board, "cpu") if board else []
	var gpus: Array = installed(board, "gpu") if board else []
	for c in checks:
		var ok := true
		match str(c.get("id")):
			"board_power":
				ok = board != null
			"cpu":
				ok = not cpu.is_empty()
			"cpu_power":
				ok = cabled(board, "eps8", psu)
			"ram":
				ok = not installed(board, "ram").is_empty()
			"gpu":
				ok = not gpus.is_empty()
			"gpu_power":
				# Every card needs its own cable, a second one too.
				var bare := gpus.filter(func(gpu) -> bool: return not cabled(gpu, "power", psu))
				ok = bare.is_empty()
				# A card this power supply has no cable for: say that, not "plug
				# it in" (the missions' gpu_plug rule).
				for gpu in bare:
					var no_cable := Compatibility.check("gpu_plug", gpu.spec, [psu.spec])
					if no_cable != "":
						return {"ok": false, "failed": "gpu_power", "says": no_cable, "board": board}
			"storage":
				ok = has_boot_drive(board, psu)
			"parts_work":
				if cpu.is_empty() or gpus.is_empty():
					continue
				# All the cards together: the rule knows one, so it gets one that
				# draws what they all do.
				var cards: Dictionary = gpus[0].spec.duplicate()
				cards.watts = gpus.reduce(func(sum: float, gpu) -> float: return sum + float(gpu.spec.watts), 0.0)
				var problem := Compatibility.check("power", {}, [cpu[0].spec, cards, psu.spec])
				if problem != "":
					return {"ok": false, "failed": "parts_work", "says": problem, "board": board}
		if not ok:
			return {"ok": false, "failed": str(c.id), "says": str(c.get("says", "")), "board": board}
	return {"ok": true, "failed": "", "says": "", "board": board}


## An M.2 drive on the board, or a SATA drive cabled to the board (data)
## and to this power supply (power).
static func has_boot_drive(board: Node, psu: Node) -> bool:
	if not installed(board, "m2").is_empty():
		return true
	for zone in ports(board, "sata"):
		for far in far_ports(zone):
			var drive := owner_of(far)
			if drive and drive.part_type == &"storage" and cabled(drive, "sata_power", psu):
				return true
	return false


## True when the power supply's cord goes to a power strip's outlet.
static func has_mains(psu: Node) -> bool:
	for zone in ports(psu, "ac"):
		for far in far_ports(zone):
			var strip := owner_of(far)
			if strip and strip.part_type == &"power_strip":
				return true
	return false
