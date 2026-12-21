extends Area3D
## A place a part goes: a RAM slot, a CPU socket, a switch port.
##
## Mr. Mortensen's plan: one reusable SnapZone handles drop detection, and
## "that's your whole task system". The zone tells a part when it is over it;
## when the part is dropped, the zone it picks judges it: right type and empty,
## it's installed (`snapped`); wrong type, it's turned away (`rejected`, a failed
## attempt); right type but too early, it's `blocked` (also a failed attempt).
## Missions only listen to the signals.
##
## These options come from the module registry:
## - `prerequisites`: zones that must be filled first ("plug in power last").
## - `pass_through`: the part only passes through. It's placed here and the zone
##   counts as done, but the part stays free to carry on to the next zone, like
##   data moving from storage to memory to the CPU.
## - `capacity`: how many parts it takes before it's full (a job queue takes
##   several, side by side, `stack_spacing` apart along the SnapPoint's x axis).
## - `working`: a part that isn't broken (Diagnose a failure). It never takes a
##   part; anything dropped on it is turned away with its hint.
## - `swappable`: a full zone still takes a part of its type. The part that was
##   in it goes back home, so the player can change their mind (`swapped`).
## - `compat`: the name of a rule in scripts/parts/compatibility.gd. A part of
##   the right type is also checked against the parts in this zone's
##   prerequisites; if the rule fails it's turned away (`rejected`) and
##   `last_problem` says why.
## - `host`: the part this zone is on, for a zone that moves with its part
##   (Open World's motherboard sockets). Its specs are checked by `compat`
##   as well, as if it were in a prerequisite zone. Null in the missions.
## - `removable`: an installed part can be grabbed and pulled out again (a
##   network cable). The zone is empty again and says so (`removed`); pulling a
##   part out is never a mistake.
##
## - `gate`: set by a mission's script, a Callable(part) that returns "" when
##   the zone may take the part now, or a sentence saying why not (a Mac mini
##   that isn't on the network takes no work). The part is turned away
##   (`refused`) and `last_problem` says why; that isn't counted as a mistake.
##
## - `required_tool`: a tool step (Phase 5). The zone takes only that tool
##   (scripts/tools/tool.gd), and only to use it: each drop of the tool is one
##   use (a screw undone), the tool goes back to its rack, and the step is done
##   after `capacity` uses. Anything else dropped here, bare hands included, is
##   turned away with the hint ("Use the screwdriver for that."). A child
##   named "Fasteners" shows what the tool works on: one of its children (a
##   screw) is hidden per use. Children of "Fastens" do the opposite: one
##   appears per use (a screw going in).
##
## - `probe`: what the multimeter reads here (Phase 5, Diagnose a failure).
##   Dropping the multimeter on the zone tests the part under it (`probed`):
##   nothing is installed and it isn't a mistake; the mission shows the
##   reading. Set by the mission from the registry's "probe".
##
## A child named "Replaced" (e.g. the old, faulty part's mesh) is hidden once
## the zone is full, so the new part doesn't sit on top of the old one.

const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const Compatibility := preload("res://scripts/parts/compatibility.gd")

## A part of the right type was dropped here and is now installed.
signal snapped(zone, part)
## A part of the wrong type was dropped here; it went back home.
signal rejected(zone, part)
## A part of the right type came too early (a prerequisite isn't filled yet).
signal blocked(zone, part)
## A swappable zone gave up `old_part` for a new one. Emitted before `snapped`.
signal swapped(zone, old_part)
## A part was pulled out of a removable zone (or sent home by eject_all).
signal removed(zone, part)
## The `gate` turned a part of the right type away; `last_problem` says why.
signal refused(zone, part)
## The multimeter was dropped here to test the part (see `probe`).
signal probed(zone, part)

## The part type this zone takes, e.g. &"ram". Matches GrabbablePart.part_type.
@export var accepts: StringName = &"ram"
## What the zone is called in hints, e.g. "RAM slot".
@export var display_name: String = "RAM slot"
## One sentence on what goes here and why, shown after a wrong drop,
## e.g. "Memory goes here: it holds what the CPU is working on right now."
@export_multiline var hint: String = ""
## What this part does in the computer, shown when it's installed.
@export_multiline var role: String = ""
## See above: the part is placed here and stays free to move on.
@export var pass_through := false

## How many parts fill this zone, and how far apart they sit (meters).
@export var capacity := 1
@export var stack_spacing := 0.05
## See above: a part that works; nothing is installed here.
@export var working := false
## See above: a full zone swaps its part for a new one of the same type.
@export var swappable := false
## See above: the compatibility rule a part must also pass, e.g. &"cpu_socket".
@export var compat: StringName = &""
## See above: an installed part can be pulled out again.
@export var removable := false
## See above: the tool this step needs (&"" for an ordinary slot).
@export var required_tool: StringName = &""
## See above: true when the multimeter can test the part here.
@export var probe := false

## See above: may the zone take this part now? "" for yes, else why not.
var gate: Callable
## See above: the part this zone is on (Open World), or null.
var host: GrabbablePart = null

## Set by the mission once it is over: the zone takes, swaps and turns away
## nothing more, so what is in it stays as it was when the mission ended.
var locked := false
## Why the last part judged was turned away by the `compat` rule ("" if it
## wasn't): the sentence to show the student.
var last_problem := ""

## Zones that must be filled before this one takes its part.
var prerequisites: Array[Area3D] = []
## Parts installed here, oldest first; `installed_part` is the latest.
var installed_parts: Array[GrabbablePart] = []
var installed_part: GrabbablePart = null
## Which place along the stack each installed part took (part -> 0, 1, 2...).
var _places := {}

@onready var _snap_point: Node3D = get_node_or_null("SnapPoint")


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func is_filled() -> bool:
	return installed_parts.size() >= capacity


## Where an installed part's origin goes. A child Marker3D named SnapPoint sets
## it; without one, the zone's own origin is used.
func snap_transform() -> Transform3D:
	return _snap_point.global_transform if _snap_point else global_transform


## True when this zone would install the part right now.
func can_take(part: GrabbablePart) -> bool:
	return not locked and not working and (not is_filled() or swappable) and part.part_type == accepts and is_unlocked()


## True once every prerequisite zone is filled.
func is_unlocked() -> bool:
	return prerequisites.all(func(z) -> bool: return z.is_filled())


## The prerequisites still empty, for "not yet" messages.
func missing_prerequisites() -> Array[Area3D]:
	return prerequisites.filter(func(z) -> bool: return not z.is_filled())


## Decides about a part dropped on this zone: install it, turn it away, or (a
## part of the right type over a slot that's already full) do nothing, so it
## just goes home without counting as a mistake.
func judge(part: GrabbablePart) -> void:
	if part.is_installed or locked:
		return
	last_problem = ""
	if probe and part.get("tool_type") == "multimeter":
		probed.emit(self, part)
	elif working:
		rejected.emit(self, part)
	elif can_take(part) and gate.is_valid() and str(gate.call(part)) != "":
		last_problem = str(gate.call(part))
		refused.emit(self, part)
	elif can_take(part) and compat_problem(part) != "":
		last_problem = compat_problem(part)
		rejected.emit(self, part)
	elif can_take(part) and required_tool != &"":
		# A tool step: the tool is used here, not installed, so it's free to
		# go back to its rack (GrabbablePart.drop sends it home).
		installed_parts.append(part)
		installed_part = part
		_show_fasteners()
		snapped.emit(self, part)
	elif can_take(part):
		if is_filled():
			# Swappable: the newest part makes room for this one.
			var old: GrabbablePart = installed_parts.pop_back()
			installed_part = installed_parts.back() if not installed_parts.is_empty() else null
			old.uninstall()
			swapped.emit(self, old)
		var place := _free_place()
		_places[part] = place
		var at := snap_transform() * Transform3D(Basis(), Vector3(stack_spacing * place, 0, 0))
		installed_parts.append(part)
		installed_part = part
		if pass_through:
			part.move_home(at)
		else:
			part.install(self, at)
		if is_filled() and has_node("Replaced"):
			get_node("Replaced").visible = false
		snapped.emit(self, part)
	elif part.part_type != accepts:
		rejected.emit(self, part)
	elif not is_filled():
		blocked.emit(self, part)


## The first place along the stack no installed part has. With one of two
## plugs pulled out, the next goes where it was, not on top of the other.
func _free_place() -> int:
	var taken := installed_parts.map(func(p) -> int: return _places.get(p, 0))
	var place := 0
	while place in taken:
		place += 1
	return place


## What the `compat` rule says about a part going in here, given the parts in
## the zones this one requires ("" when there's no rule or it passes).
func compat_problem(part: GrabbablePart) -> String:
	if compat == &"":
		return ""
	var others := []
	if host and not host.spec.is_empty():
		others.append(host.spec)
	for zone in prerequisites:
		for other in zone.installed_parts:
			if not other.spec.is_empty():
				others.append(other.spec)
	return Compatibility.check(compat, part.spec, others)


## True when the player may pull this installed part out right now.
func can_remove(part: GrabbablePart) -> bool:
	return removable and not locked and installed_parts.has(part)


## Takes a part out as the player pulls it: the zone gives it up and is
## empty again (or has room again, with capacity over 1).
func remove(part: GrabbablePart) -> void:
	if not installed_parts.has(part):
		return
	installed_parts.erase(part)
	installed_part = installed_parts.back() if not installed_parts.is_empty() else null
	part.pull_out()
	if has_node("Replaced"):
		get_node("Replaced").visible = true
	removed.emit(self, part)


## Sends every installed part back home and leaves the zone empty, e.g. when
## the part they were plugged into has been taken out.
func eject_all() -> void:
	var leaving := installed_parts.duplicate()
	installed_parts.clear()
	installed_part = null
	_show_fasteners()
	for part in leaving:
		part.uninstall()
		removed.emit(self, part)
	if has_node("Replaced"):
		get_node("Replaced").visible = true


## A tool step's fasteners: one child of "Fasteners" is hidden per use, so
## the screws come out one by one, and one child of "Fastens" shows per use
## (screwing in). Undoing the step puts them back as they were.
func _show_fasteners() -> void:
	var uses := installed_parts.size()
	var fasteners := get_node_or_null("Fasteners")
	if fasteners:
		for i in fasteners.get_child_count():
			fasteners.get_child(i).visible = i >= uses
	var fastens := get_node_or_null("Fastens")
	if fastens:
		for i in fastens.get_child_count():
			fastens.get_child(i).visible = i < uses


func _on_body_entered(body: Node) -> void:
	var part := body as GrabbablePart
	# A part's own slots (a rack server's network port) move with it, so they
	# are always "under" it: they never judge the part itself.
	if part and not part.zones_under.has(self) and not part.is_ancestor_of(self):
		part.zones_under.append(self)


func _on_body_exited(body: Node) -> void:
	var part := body as GrabbablePart
	if part:
		part.zones_under.erase(self)
