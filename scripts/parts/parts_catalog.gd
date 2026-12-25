extends RefCounted
## Reads and checks data/parts_catalog.json: the versions of each PC part the
## player can pick from (three tiers of each), with the specs the
## compatibility rules use (scripts/parts/compatibility.gd).
##
## Like the module registry, bad data is reported with the field that's wrong,
## e.g. `cpu_mid.socket: must be text`.
##
## Open World (Phase 8) also reads the file's world sections: the spawn
## menu's `categories`, the `world_items` it spawns besides the parts (coolers,
## the case, cables, network devices, tools), the `port_sets` (where things
## snap and plug in, at each model's snap_* empties) and what `power_on`
## checks. Every part and world item says its category.

const DEFAULT_PATH := "res://data/parts_catalog.json"
## The three tiers, lowest first, with the name and placeholder colour of each.
const TIERS := ["starter", "mid", "high"]
const TIER_NAMES := {"starter": "Starter", "mid": "Mid", "high": "High-end"}
const TIER_COLORS := {"starter": Color("9AA4B2"), "mid": Color("2F81F7"), "high": Color("3FB950")}
## What each type of part must say about itself, and the JSON type of each
## field (numbers are floats once parsed).
const FIELDS := {
	"cpu": {"socket": TYPE_STRING, "watts": TYPE_FLOAT},
	"motherboard": {"socket": TYPE_STRING, "ram": TYPE_STRING, "m2": TYPE_BOOL},
	"ram": {"ram": TYPE_STRING},
	"gpu": {"watts": TYPE_FLOAT, "plug": TYPE_STRING},
	"storage": {"bus": TYPE_STRING},
	"psu": {"watts": TYPE_FLOAT, "plugs": TYPE_ARRAY},
}
## Fields a type may leave out, checked when they're there: a board's "m2_nvme"
## is false when its M.2 slot takes SATA drives only.
const OPTIONAL_FIELDS := {"motherboard": {"m2_nvme": TYPE_BOOL}}
const FIELD_KINDS := {TYPE_STRING: "text", TYPE_FLOAT: "a number", TYPE_BOOL: "true or false", TYPE_ARRAY: "a list"}

## Every part by its id ("cpu_mid"), each a Dictionary of its specs plus "id".
var parts: Dictionary = {}
## What's wrong with the file. Empty means it loaded cleanly.
var errors: PackedStringArray = []
## Open World: the spawn menu's categories in order, each {id, name}.
var categories: Array = []
## Open World: everything it can spawn by id, the parts first, then the world
## items, each a Dictionary with "id" and "category".
var items: Dictionary = {}
## Open World: port set name -> its ports (see the JSON's _world_comment).
var port_sets: Dictionary = {}
## Open World: {boot_lines, checks} for switching a build on.
var power_on: Dictionary = {}
## Open World: what the multimeter reads, and what that means.
var readings: Dictionary = {}

static var _shared


## The game's catalog, read once.
static func shared():
	if _shared == null:
		_shared = load_from()
		for problem in _shared.errors:
			push_error("parts_catalog.json: " + problem)
	return _shared


static func load_from(path := DEFAULT_PATH):
	var catalog = new()
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		catalog.errors.append("%s: missing, empty or not a JSON object" % path)
		return catalog
	catalog.read(data)
	return catalog


## Fills `parts` from parsed JSON, collecting every problem.
func read(data: Dictionary) -> void:
	var list = data.get("parts")
	if typeof(list) != TYPE_DICTIONARY or list.is_empty():
		errors.append("parts: must map part ids to their specs")
		return
	for id in list:
		_read_part(id, list[id])
	_read_world(data)


## A part's specs, or {} when the catalog has no such part.
func spec(id: String) -> Dictionary:
	return parts.get(id, {})


## The ids of every part of a type ("cpu", "psu"...), in file order.
func of_type(type: String) -> Array:
	return parts.keys().filter(func(id) -> bool: return parts[id].type == type)


## An Open World item by id (a part or a world item), or {}.
func item(id: String) -> Dictionary:
	return items.get(id, {})


## The ids of the items in a category, parts first, in file order.
func in_category(category: String) -> Array:
	return items.keys().filter(func(id) -> bool: return items[id].category == category)


## The name of a category ("Core parts"), or "" for an unknown one.
func category_name(category: String) -> String:
	for c in categories:
		if c.id == category:
			return c.name
	return ""


func _read_world(data: Dictionary) -> void:
	var cats = data.get("categories", [])
	if typeof(cats) != TYPE_ARRAY:
		errors.append("categories: must be a list")
		cats = []
	for c in cats:
		if typeof(c) != TYPE_DICTIONARY or typeof(c.get("id")) != TYPE_STRING or typeof(c.get("name")) != TYPE_STRING:
			errors.append("categories: each must be {id, name}")
			continue
		categories.append(c)
	var sets = data.get("port_sets", {})
	if typeof(sets) == TYPE_DICTIONARY:
		port_sets = sets
		for set_name in sets:
			for port in sets[set_name]:
				for field in ["id", "accepts", "name"]:
					if typeof(port.get(field)) != TYPE_STRING:
						errors.append("port_sets.%s: each port needs %s (text)" % [set_name, field])
				if typeof(port.get("snaps")) != TYPE_ARRAY:
					errors.append("port_sets.%s.%s: snaps must be a list" % [set_name, port.get("id", "?")])
	var world = data.get("world_items", {})
	if typeof(world) != TYPE_DICTIONARY:
		errors.append("world_items: must map item ids to items")
		world = {}
	for id in parts:
		_add_item(id, parts[id])
	for id in world:
		var entry = world[id]
		if typeof(entry) != TYPE_DICTIONARY:
			errors.append("%s: must be an object" % id)
			continue
		if typeof(entry.get("type")) != TYPE_STRING or typeof(entry.get("name")) != TYPE_STRING:
			errors.append("%s: needs a type and a name (text)" % id)
			continue
		if entry.type == "cable" and (typeof(entry.get("cable")) != TYPE_DICTIONARY or typeof(entry.cable.get("ends")) != TYPE_ARRAY or entry.cable.ends.size() != 2):
			errors.append("%s.cable.ends: must name the two plugs' types" % id)
			continue
		if entry.type == "device" and typeof(entry.get("scene")) != TYPE_STRING:
			errors.append("%s.scene: a device needs its scene" % id)
			continue
		var copy: Dictionary = entry.duplicate(true)
		copy.id = id
		_add_item(id, copy)
	var power = data.get("power_on", {})
	power_on = power if typeof(power) == TYPE_DICTIONARY else {}
	var meter = data.get("readings", {})
	readings = meter if typeof(meter) == TYPE_DICTIONARY else {}


func _add_item(id: String, entry: Dictionary) -> void:
	if not entry.has("category"):
		return
	if category_name(str(entry.category)) == "":
		errors.append("%s.category: must be one of the categories" % id)
		return
	if entry.has("ports") and not port_sets.has(entry.ports):
		errors.append("%s.ports: there is no port set named %s" % [id, entry.ports])
		return
	items[id] = entry


func _read_part(id: String, part) -> void:
	if typeof(part) != TYPE_DICTIONARY:
		errors.append("%s: must be an object" % id)
		return
	var before := errors.size()
	if not FIELDS.has(part.get("type")):
		errors.append("%s.type: must be one of %s" % [id, ", ".join(FIELDS.keys())])
	if not part.get("tier") in TIERS:
		errors.append("%s.tier: must be one of %s" % [id, ", ".join(TIERS)])
	if typeof(part.get("name")) != TYPE_STRING or part.name == "":
		errors.append("%s.name: must be text" % id)
	var fields: Dictionary = FIELDS.get(part.get("type"), {})
	for field in fields:
		if typeof(part.get(field)) != fields[field]:
			errors.append("%s.%s: must be %s" % [id, field, FIELD_KINDS[fields[field]]])
	var optional: Dictionary = OPTIONAL_FIELDS.get(part.get("type"), {})
	for field in optional:
		if part.has(field) and typeof(part[field]) != optional[field]:
			errors.append("%s.%s: must be %s" % [id, field, FIELD_KINDS[optional[field]]])
	if errors.size() > before:
		return
	var copy: Dictionary = part.duplicate(true)
	copy.id = id
	parts[id] = copy
