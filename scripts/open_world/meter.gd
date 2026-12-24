extends RefCounted
## What the multimeter says about whatever it's dropped on in Open World.
##
## The readings follow what's really plugged in, through the ports and cables
## (world_power.gd): a part reads its voltage when power gets to it, and 0.0 V
## with the reason when it doesn't. Wall power never gets a reading, only the
## warning: nobody should learn here that you can poke a meter into an outlet.
##
## Every number and sentence is data: `readings` in data/parts_catalog.json.

const WorldPower := preload("res://scripts/open_world/world_power.gd")

## The display with no reading on it.
const BLANK := "--.- V"
## The plugs of the cord that carries wall power.
const MAINS := [&"mains", &"ac"]
## Parts in a motherboard that need a cable of their own from the power supply,
## and the port it goes in: [on which part, the port].
const OWN_CABLE := {&"cpu": ["board", "eps8"], &"gpu": ["part", "power"]}


## {reads ("12.1 V", or "" for no reading), means}, or {} when the meter has
## nothing to say (another tool). `part` is an item, or a cable's plug.
static func read(part: Node, readings: Dictionary) -> Dictionary:
	var type := String(part.part_type)
	var nothing: Dictionary = readings.get("nothing", {})
	if type == "power_strip" or part.part_type in MAINS:
		return {"reads": "", "means": str(nothing.get("mains", ""))}
	if nothing.has(type):
		return {"reads": "", "means": str(nothing[type])}
	var entry := _entry(part, readings)
	if entry.is_empty():
		return {}
	var why := why_off(part)
	if why != "":
		return {"reads": "0.0 V", "means": str(readings.get("off", {}).get(why, ""))}
	return entry


static func _entry(part: Node, readings: Dictionary) -> Dictionary:
	if part.has_meta("cable"):
		return readings.get("plugs", {}).get(String(part.part_type), {})
	var on: Dictionary = readings.get("on", {})
	var kind: String = part.spec.get("ram", part.spec.get("bus", ""))
	return on.get("%s:%s" % [part.part_type, kind], on.get(String(part.part_type), {}))


static func has_power(part: Node) -> bool:
	return why_off(part) == ""


## Why no power gets to a part: one of the `off` names in the data, or "" when
## it does.
static func why_off(part: Node) -> String:
	if part.has_meta("cable"):
		return _supply_off(_cables_supply(part.get_meta("cable")))
	match part.part_type:
		&"psu":
			if not WorldPower.has_mains(part):
				return "psu"
			return "" if WorldPower.board_of(part) else "alone"
		&"motherboard":
			return _supply_off(_supply_at(part, "atx24"))
		&"case":
			var inside: Array = WorldPower.installed(part, "psu")
			return "" if inside.any(has_power) else "case"
		&"storage":
			if part.spec.get("bus") == "sata":
				var supply := _supply_at(part, "sata_power")
				return _supply_off(supply) if supply else "no_cable"
	var board := WorldPower.owner_of(part.installed_zone) if part.get("installed_zone") else null
	if board == null or board.part_type != &"motherboard":
		return "loose"
	var why := why_off(board)
	if why == "" and OWN_CABLE.has(part.part_type):
		var own: Array = OWN_CABLE[part.part_type]
		if not WorldPower.cabled(board if own[0] == "board" else part, own[1], _supply_at(board, "atx24")):
			return "no_cable"
	return why


static func _supply_off(psu: Node) -> String:
	if psu == null:
		return "loose"
	if not WorldPower.has_mains(psu):
		return "unplugged"
	return "" if WorldPower.board_of(psu) else "asleep"


## The power supply a cable from `item`'s port goes to, or null.
static func _supply_at(item: Node, port_id: String) -> Node:
	for zone in WorldPower.ports(item, port_id):
		for far in WorldPower.far_ports(zone):
			var other := WorldPower.owner_of(far)
			if other and other.part_type == &"psu":
				return other
	return null


## The power supply one of a cable's plugs is in, or null.
static func _cables_supply(cable: Node) -> Node:
	for end in cable.get_meta("ends"):
		var host := WorldPower.owner_of(end.installed_zone) if end.is_installed else null
		if host and host.part_type == &"psu":
			return host
	return null
