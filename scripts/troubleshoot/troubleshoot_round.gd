extends RefCounted
## One Troubleshooting round: a setup that works (a built PC, a cabled
## network) gets one secret fault from a pool, and the player tests, finds
## and fixes it against the clock.
##
## The two round scripts (troubleshoot_pc_mission.gd and
## troubleshoot_network_mission.gd) know how to break and check their own
## setup. This is what they share:
## - the fault: picked from the pool by a seeded random, so a seed always
##   gives the same fault (and the same variant, through `rng`);
## - the text: each fault's symptom, what fixed it, the hint, all from the
##   mission's "troubleshoot" entry in data/modules.json;
## - the clock: it starts with the mission's (the first grab), is shown on a
##   small label over the instruction panel, and fixing the fault within
##   `par_s` earns `speed_bonus` points on top of the mission's score.
##
## A mission's "troubleshoot" entry:
##   par_s         seconds to beat for the speed bonus
##   speed_bonus   points for beating it (scoring.full + speed_bonus <= 100)
##   hint          the hint box's text: how to test, not the answer
##   faults        fault id -> {name, symptom, fixed, ...}: every fault the
##                 round script knows, with the round's own fields

## How high the clock's letters are (pixels at pixel_size), and where it sits:
## beside the panel, a little below its top right corner. The corner itself is
## where a mission puts a button, and over the panel is out of the desktop
## camera's view.
const CLOCK_FONT := 56
const CLOCK_PIXEL := 0.0004
const CLOCK_GAP := 0.02
const CLOCK_DROP := 0.085

## The last fault each mission picked on its own, so the next round there is a
## new one to find.
static var _last := {}

## The mission script running the round.
var mission: Node
## The seed the fault came from, and the random it made: a round script picks
## its variant (which cable) from `rng`, so the seed fixes that too.
var round_seed := 0
var rng := RandomNumberGenerator.new()
## The fault this round, and its entry from the registry.
var fault := ""
var info: Dictionary = {}
## The mission's "troubleshoot" entry.
var spec: Dictionary = {}
## What's wrong with the entry (the mission reports them as problems).
var problems := PackedStringArray()
## When the clock started (manager.now_ms), or -1 before the first grab.
var started_ms := -1
## The time it took, once the fault is fixed (-1 until then).
var fixed_in_s := -1
## The clock over the panel.
var clock: Label3D


## `known` is every fault the round script can apply, in a fixed order. A
## `wanted_seed` below 0 picks a fresh one; a `wanted_fault` (tests) skips
## the pick, but the seed still sets `rng`.
func _init(owner: Node, known: Array, wanted_seed := -1, wanted_fault := "") -> void:
	mission = owner
	spec = owner.config.get("troubleshoot", {})
	problems = check(spec, known)
	round_seed = wanted_seed if wanted_seed >= 0 else _fresh_seed(str(owner.mission_id), known)
	rng.seed = round_seed
	fault = pick(rng, known)
	if wanted_fault != "":
		if wanted_fault in known:
			fault = wanted_fault
		else:
			problems.append('there is no fault "%s" (%s)' % [wanted_fault, ", ".join(known)])
	info = spec.get("faults", {}).get(fault, {})
	owner.manager.state_changed.connect(_on_state_changed)
	_add_clock()


## A random seed whose fault isn't the one this mission had last. With only
## two faults that would make every other round's fault known beforehand, so
## those may repeat.
static func _fresh_seed(of: String, known: Array) -> int:
	var out := randi()
	while known.size() > 2 and fault_for(out, known) == _last.get(of, ""):
		out = randi()
	_last[of] = fault_for(out, known)
	return out


## The fault a seeded random picks from `known`. Takes one number from `rng`.
static func pick(from: RandomNumberGenerator, known: Array) -> String:
	return known[from.randi_range(0, known.size() - 1)] if not known.is_empty() else ""


## The fault a seed gives, without a round (the menu and the tests).
static func fault_for(seed_number: int, known: Array) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = seed_number
	return pick(r, known)


## What's wrong with a "troubleshoot" entry: every known fault needs its text,
## and the numbers have to be whole and fit the score's 100.
static func check(entry, known: Array) -> PackedStringArray:
	var out := PackedStringArray()
	if typeof(entry) != TYPE_DICTIONARY:
		out.append("troubleshoot: must be {par_s, speed_bonus, hint, faults}")
		return out
	for key in ["par_s", "speed_bonus"]:
		var v = entry.get(key)
		if not (typeof(v) in [TYPE_INT, TYPE_FLOAT] and float(v) == floor(float(v)) and v >= 0 and v <= 3600):
			out.append("troubleshoot.%s: must be a whole number" % key)
	if typeof(entry.get("hint")) != TYPE_STRING or entry.hint == "":
		out.append("troubleshoot.hint: must be text")
	var faults = entry.get("faults")
	if typeof(faults) != TYPE_DICTIONARY:
		out.append("troubleshoot.faults: must map fault ids to {name, symptom, clue, fixed}")
		return out
	for id in known:
		if not faults.has(id):
			out.append('troubleshoot.faults: no "%s" (the round can apply it, so it needs its text)' % id)
	for id in faults:
		if not id in known:
			out.append('troubleshoot.faults.%s: not a fault this round knows (%s)' % [id, ", ".join(known)])
		elif typeof(faults[id]) != TYPE_DICTIONARY:
			out.append("troubleshoot.faults.%s: must be {name, symptom, clue, fixed}" % id)
		else:
			for key in ["name", "symptom", "clue", "fixed"]:
				if typeof(faults[id].get(key)) != TYPE_STRING or faults[id][key] == "":
					out.append("troubleshoot.faults.%s.%s: must be text" % [id, key])
	return out


## A fault's own text ("" when it has none), e.g. text("symptom").
func text(key: String, of := "") -> String:
	var entry: Dictionary = info if of == "" else spec.get("faults", {}).get(of, {})
	return str(entry.get(key, ""))


## The intro: the symptom first, then the mission's own intro.
func intro_lines() -> PackedStringArray:
	var out := PackedStringArray(["Symptom: " + text("symptom")])
	out.append_array(PackedStringArray(mission.config.intro))
	out.append("Fix it within %s for %d more points." % [clock_text(par_s()), speed_bonus()])
	if mission.config.teach_controls or mission._is_new_player():
		out.append(mission.say("controls_headset" if mission.get_node("Room").in_vr else "controls_laptop"))
	return out


## The checklist under the title while the round runs.
func status_lines() -> PackedStringArray:
	return PackedStringArray(["[  ] Find the fault and fix it", "Symptom: " + text("symptom")])


func hint() -> String:
	return str(spec.get("hint", ""))


## The step for the "I'm stuck" button (scripts/missions/stuck_hints.gd): how to
## test first, then what the symptom points at. Nothing glows: that would be the
## answer. `now` is the fault in the way, which may be one the player made.
func stuck_step(now := fault) -> Dictionary:
	return {"id": "fault." + now, "key": "fault", "values": {"test": hint(), "clue": text("clue", now)}, "why": "troubleshoot"}


func par_s() -> int:
	return int(spec.get("par_s", 0))


func speed_bonus() -> int:
	return int(spec.get("speed_bonus", 0))


## Seconds since the clock started (0 before it does).
func elapsed_s() -> int:
	if fixed_in_s >= 0:
		return fixed_in_s
	if started_ms < 0:
		return 0
	return roundi((mission.manager.now_ms.call() - started_ms) / 1000.0)


## The fault is fixed: stop the clock and give the speed bonus if it was
## beaten. Call it before manager.complete(), while the mission is Active.
func finish() -> void:
	fixed_in_s = elapsed_s()
	if fixed_in_s <= par_s():
		mission.manager.add_bonus(speed_bonus())
	update_clock()


## The success panel's lines from the round: what the fault was, and the
## speed bonus earned or missed.
func result_lines() -> PackedStringArray:
	var out := PackedStringArray(["The fault: %s. %s" % [text("name"), text("fixed")]])
	if speed_bonus() > 0 and fixed_in_s >= 0 and fixed_in_s <= par_s():
		out.append(mission.say("bonus", {"why": "Fixed within " + clock_text(par_s()), "points": speed_bonus()}))
	elif speed_bonus() > 0:
		out.append(mission.say("bonus_missed", {"how": "Fix it within " + clock_text(par_s()), "points": speed_bonus()}))
	return out


static func clock_text(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]


## Lays a part down loose at `at` (a plug pulled out of its socket, a RAM
## stick), and makes that its home, so a drop that misses brings it back there.
static func lay_loose(part: Node3D, at: Transform3D) -> void:
	part.global_transform = at
	part.home_transform = at


func _on_state_changed(state) -> void:
	if state == mission.manager.State.ACTIVE and started_ms < 0:
		started_ms = mission.manager.now_ms.call()
	update_clock()


## The clock: a small label beside the panel. It counts up
## while the round runs (the round script calls update_clock() each frame)
## and keeps the time it was fixed in.
func _add_clock() -> void:
	var panel: Node3D = mission.get_node_or_null("InfoPanel")
	if panel == null:
		return
	clock = Label3D.new()
	clock.name = "RoundClock"
	clock.pixel_size = CLOCK_PIXEL
	clock.font_size = CLOCK_FONT
	clock.outline_size = 12
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var half: Vector2 = panel.size / 2.0
	# The room's own clock hangs over the panel's right side, so this one is
	# halfway down, unless something tall stands there (the case).
	var case: Node = mission.get_node_or_null("Case")
	clock.position = Vector3(half.x + CLOCK_GAP, half.y - CLOCK_DROP if case else 0.0, 0.002)
	panel.add_child(clock)
	update_clock()


func update_clock() -> void:
	if clock:
		clock.text = "Time %s   (par %s)" % [clock_text(elapsed_s()), clock_text(par_s())]
