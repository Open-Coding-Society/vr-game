extends RefCounted
## Lab notes: true things Open World says once, when the player's own build
## shows them. Which ones, and their words, are data (data/lab_notes.json):
## each note has a `kind`, which is one of the functions here. It gets the
## note's own numbers and answers with the item the note goes over, or null
## when the desk doesn't show it.

const WorldPower := preload("res://scripts/open_world/world_power.gd")
const NetworkGraph := preload("res://scripts/network/network_graph.gd")
const BuildStats := preload("res://scripts/parts/build_stats.gd")

const PATH := "res://data/lab_notes.json"
const COMPUTERS := ["pc", "server"]


## The notes, [{id, kind, text, ...}]. With no file there are none.
static func load_all() -> Array:
	if not FileAccess.file_exists(PATH):
		return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return data.get("notes", []) if typeof(data) == TYPE_DICTIONARY else []


## The item `note` goes over, if the desk of `world` (open_world.gd) earns it.
static func earned(note: Dictionary, world: Node) -> Node3D:
	match str(note.get("kind")):
		"loop":
			return world.loops[0] if not world.loops.is_empty() else null
		"two_ways":
			return _two_ways(note, world)
		"no_router":
			return _no_router(note, world)
		"on_one_switch":
			return _on_one_switch(note, world)
		"cpu_holds_back":
			return _cpu_holds_back(world)
		"running_card":
			return _running_card(note, world)
	return null


## Switches joined so that no single cable between them cuts any computer off.
## The computers' own cables don't count: with one port each, those can't have
## a second way.
static func _two_ways(note: Dictionary, world: Node) -> Node3D:
	for group in _groups(world.graph):
		var switches := _of_kind(world.graph, group, ["switch"])
		var computers := _of_kind(world.graph, group, COMPUTERS)
		var spread := {}
		for link in world.graph.links:
			var a := NetworkGraph.device_of(link.a)
			var b := NetworkGraph.device_of(link.b)
			if a in computers and b in switches:
				spread[b] = true
			elif b in computers and a in switches:
				spread[a] = true
		if switches.size() >= int(note.get("switches", 2)) and spread.size() >= 2 and _outlives_a_cut(world.graph, group, computers):
			return world.item(spread.keys()[0])
	return null


static func _outlives_a_cut(graph: NetworkGraph, group: Array, computers: Array) -> bool:
	for link in graph.links.filter(func(l) -> bool: return l.up):
		var ends := [NetworkGraph.device_of(link.a), NetworkGraph.device_of(link.b)]
		if not ends[0] in group or not ends.all(func(id) -> bool: return graph.devices[id] in NetworkGraph.FORWARDS):
			continue
		link.up = false
		var split := computers.any(func(id) -> bool: return graph.path(computers[0], id).is_empty())
		link.up = true
		if split:
			return false
	return true


static func _no_router(note: Dictionary, world: Node) -> Node3D:
	for group in _groups(world.graph):
		if _of_kind(world.graph, group, COMPUTERS).size() >= int(note.get("computers", 3)) \
				and _of_kind(world.graph, group, ["router"]).is_empty():
			return world.item(_of_kind(world.graph, group, ["switch"])[0])
	return null


static func _on_one_switch(note: Dictionary, world: Node) -> Node3D:
	var count := {}
	for link in world.graph.links:
		for ends in [[link.a, link.b], [link.b, link.a]]:
			var at := NetworkGraph.device_of(ends[1])
			if world.graph.devices.get(at) == "switch" and world.item(NetworkGraph.device_of(ends[0])).get_meta("item") == note.get("item"):
				count[at] = count.get(at, 0) + 1
				if count[at] >= int(note.get("count", 1)):
					return world.item(at)
	return null


## A graphics card, in a PC that runs, that could draw more frames than the
## CPU can prepare (the missions' own sum, build_stats.gd).
static func _cpu_holds_back(world: Node) -> Node3D:
	return _card(world, func(cpu, gpu) -> bool: return BuildStats.bottleneck([cpu.spec, gpu.spec]) == "cpu")


static func _running_card(note: Dictionary, world: Node) -> Node3D:
	return _card(world, func(_cpu, gpu) -> bool: return gpu.get_meta("item") == note.get("item"))


static func _card(world: Node, fits: Callable) -> Node3D:
	for psu in world.powered:
		if not world.powered[psu]:
			continue
		var board := WorldPower.board_of(psu)
		for gpu in WorldPower.installed(board, "gpu"):
			if fits.call(WorldPower.installed(board, "cpu")[0], gpu):
				return gpu
	return null


## Every switch's network: the device ids that reach each other through it.
static func _groups(graph: NetworkGraph) -> Array:
	var out := []
	for id in graph.devices:
		if graph.devices[id] == "switch" and not out.any(func(group) -> bool: return id in group):
			out.append([id] + Array(graph.reachable(id)))
	return out


static func _of_kind(graph: NetworkGraph, ids: Array, kinds: Array) -> Array:
	return ids.filter(func(id) -> bool: return graph.devices[id] in kinds)
