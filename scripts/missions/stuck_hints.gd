extends RefCounted
## The "I'm stuck" button's words (master issue: AI tutor hints, as in the
## Qikr lesson). No online AI: the hints are built from what the mission
## already knows, the step the player is on, its slot and the part for it,
## and filled into the short templates in data/hints.json.
##
## Each press gets more specific, and a new step starts again at the first:
##   1. Next:  what to do, in plain words ("Put the RAM stick in the RAM slot.")
##   2. Where: the part and the slot by name and where they are; the mission
##             also makes them glow for a moment (scripts/ui/hint_pulse.gd)
##   3. Why:   one sentence on the CSP idea behind the step
## A fourth press shows the third again.
##
## A mission describes its step as a dictionary (mission.gd stuck_step(),
## and the network and Cloud scripts' own):
##   id       names the step; when it changes, the hints start again at 1
##   key      the template in data/hints.json "steps" ("slot", "plug_port"...)
##   values   the words for the template's {blanks} ({part}, {slot}...)
##   why      the topic of the "why" sentence: a part type or "goal.<kind>"
##   why_text what to say for "why" when data/hints.json has no topic for it
##   targets  the nodes to make glow
##   line     the checklist line it is about, for the generic hint
## Anything missing still gives a sentence with no gaps: an unknown key uses
## the generic hint, and a blank with no word is left out.

const DATA_PATH := "res://data/hints.json"

## How a mission writes a checklist line still to do (scripts/ui/info_panel.gd).
const TODO_PREFIX := "[  ] "
const AFTER := "  (after: "

## How many levels a step's hints have.
const LEVELS := 3

## The step the last hint was for, and how many hints it has had.
var step_id := ""
var level := 0
## The last hint's text ("" before any).
var text := ""

static var _data: Dictionary = {}


## data/hints.json, read once.
static func data() -> Dictionary:
	if _data.is_empty():
		var file := FileAccess.open(DATA_PATH, FileAccess.READ)
		var parsed = JSON.parse_string(file.get_as_text()) if file else null
		_data = parsed if typeof(parsed) == TYPE_DICTIONARY else {"levels": [], "steps": {}, "sides": {}, "why": {}}
	return _data


## The next hint for `step`: the first one for a new step, else one level on.
func next(step: Dictionary) -> String:
	var id := str(step.get("id", ""))
	if id != step_id:
		step_id = id
		level = 0
	level = mini(level + 1, LEVELS)
	text = hint(step, level)
	return text


## True while the hint showing is for the step the player is still on.
func is_for(step: Dictionary) -> bool:
	return level > 0 and str(step.get("id", "")) == step_id


## Forgets the last hint (the player moved on).
func clear() -> void:
	step_id = ""
	level = 0
	text = ""


## The hint at `at_level` (1 to 3) for a step.
static func hint(step: Dictionary, at_level: int) -> String:
	var body := ""
	match at_level:
		1:
			body = what(step)
		2:
			body = where(step)
		_:
			body = why(step)
	var formats: Array = data().get("levels", [])
	var frame: String = formats[at_level - 1] if formats.size() >= at_level else "{text}"
	return fill(frame, {"text": body})


## 1: what to do next.
static func what(step: Dictionary) -> String:
	return fill(str(_template(step).get("do", "{line}.")), _values(step))


## 2: where, naming the part and the slot.
static func where(step: Dictionary) -> String:
	return fill(str(_template(step).get("where", "")), _values(step))


## 3: why, tied to the CSP idea: the topic's sentence in data/hints.json,
## else the mission's own words for the step, else the generic one.
static func why(step: Dictionary) -> String:
	var topics: Dictionary = data().get("why", {})
	var topic := str(step.get("why", ""))
	if topics.has(topic):
		return fill(str(topics[topic]), _values(step))
	if str(step.get("why_text", "")) != "":
		return str(step.why_text)
	return str(topics.get("generic", ""))


## Where a node is from the player, in words ("on your left"), by its place
## across the desk.
static func side_of(node: Node3D) -> String:
	var sides: Dictionary = data().get("sides", {})
	if node == null or not node.is_inside_tree():
		return ""
	var x := node.global_position.x
	return str(sides.get("left" if x < -0.15 else "right" if x > 0.15 else "middle", ""))


# --- Steps any mission has ----------------------------------------------------

## The step of filling one of a mission's slots: what goes in, where it is,
## and why. A slot's "stuck" text in data/modules.json says what to do when its
## name alone doesn't ("Undo the four side panel screws.").
static func slot_step(mission: Node, zone: Area3D) -> Dictionary:
	var slot: Dictionary = mission.config.slots.get(str(mission.get_path_to(zone)), {})
	var fits := parts_for(mission, zone)
	var part: Node3D = mission.hint_part(zone, fits)
	var is_tool: bool = zone.required_tool != &""
	var left: int = zone.capacity - zone.installed_parts.size()
	var part_name: String = part.display_name if part else str(zone.accepts).replace("_", " ")
	var values := {
		"part": part_name,
		"the_part": the(part_name),
		"slot": the(zone.display_name),
		"step": zone.display_name,
		"side": side_of(part),
		"more": " (%d more to go)" % left if zone.capacity > 1 else "",
		"left": left,
		"own": str(slot.get("stuck", "")),
	}
	var key := "tool" if is_tool else "pass_through" if zone.pass_through else "slot"
	if values.own != "":
		key = "own_tool" if is_tool else "own"
	elif zone.accepts == &"finger":
		key = "press"
	# Some parts of this type don't work with the ones already in (Build your
	# own PC): say why, using the slot's own compatibility rule.
	var misfit := ""
	for other in fits:
		misfit = zone.compat_problem(other)
		if misfit != "":
			break
	if misfit != "" and part and zone.compat_problem(part) == "" and values.own == "":
		key = "fits"
		values.problem = misfit
		values.kind = kind_of(str(zone.accepts))
	var targets: Array = [zone]
	if part:
		targets.push_front(part)
	# The part itself is in the id (its name isn't enough: every tier has a
	# "Cpu"): with another board in, another CPU fits, and a hint that named
	# the old one is out of date.
	return {"id": "slot:%s:%d:%d" % [mission.get_path_to(zone), zone.installed_parts.size(), part.get_instance_id() if part else 0], "key": key,
		"values": values, "why": str(zone.required_tool if is_tool else zone.accepts),
		"why_text": zone.role if zone.role != "" else zone.hint, "targets": targets}


## The parts that can go in a slot now: free parts of its type (or its
## tool), the ones that work with the parts already in first.
static func parts_for(mission: Node, zone: Area3D) -> Array:
	var want: StringName = zone.required_tool if zone.required_tool != &"" else zone.accepts
	var free: Array = mission.parts.filter(func(p) -> bool: return p.part_type == want and not p.is_installed and p.visible)
	var good := free.filter(func(p) -> bool: return zone.compat_problem(p) == "")
	return good + free.filter(func(p) -> bool: return not good.has(p))


## A step for any mission: the first unticked line on its checklist.
static func generic_step(mission: Node) -> Dictionary:
	var line := ""
	for status in mission._status_lines():
		if status.begins_with(TODO_PREFIX):
			line = status.substr(TODO_PREFIX.length()).get_slice(AFTER, 0)
			break
	return {"id": "generic:" + line, "key": "generic", "line": line, "why": "generic"}


## A name to put in a sentence: "the RAM slot", "your laptop port 1", but
## "server 1", "Switch port 3" and "PC A's Outbox".
static func the(named: String) -> String:
	if named == "":
		return ""
	if named.begins_with("Your "):
		return "your " + named.substr(5)
	# "PC A's Outbox" is PC A's; "job tray on Server 1" is about the tray.
	var whose := named.get_slice("'s ", 0).get_slice(" on ", 0)
	var last := whose.get_slice(" ", whose.get_slice_count(" ") - 1)
	var one_of_many := last.is_valid_int() and last.length() <= 2 or ("'s " in named and last.length() == 1)
	return named if one_of_many else "the " + named


## A part type in words for "a ... that fits" ("memory kit"), from
## data/hints.json "kinds", else the type itself.
static func kind_of(part_type: String) -> String:
	return str(data().get("kinds", {}).get(part_type, part_type.replace("_", " ")))


## Fills a template's {blanks}. A blank with no word is left out, with the
## space before it, so a sentence never shows "{side}" or a double space.
static func fill(template: String, values: Dictionary) -> String:
	var out := template
	for key in values:
		out = out.replace("{%s}" % key, str(values[key]))
	var regex := RegEx.create_from_string(" ?\\{[a-z_]+\\}")
	out = regex.sub(out, "", true)
	out = out.replace("  ", " ").replace(" .", ".").replace(" ,", ",").strip_edges()
	if out != "":
		out = out.left(1).to_upper() + out.substr(1)
	return out


static func _template(step: Dictionary) -> Dictionary:
	var steps: Dictionary = data().get("steps", {})
	var key := str(step.get("key", ""))
	return steps.get(key, steps.get("generic", {}))


static func _values(step: Dictionary) -> Dictionary:
	var values: Dictionary = step.get("values", {}).duplicate()
	if not values.has("line"):
		values.line = str(step.get("line", ""))
	if str(values.line) == "":
		values.line = "Follow the steps on this panel"
	return values
