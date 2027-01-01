extends RefCounted
## Reads and checks data/modules.json, the module registry: every module, its
## missions, and each mission's parts, slots, text and scoring.
##
## "Data, not code": a new mission is a scene (where things are) plus an entry
## here (what they are, what the student reads, how it's scored). Same idea as
## the backend's model/dataconfigs/.
##
## Bad data is reported with the field that's wrong, e.g.
## `build_computer.install_ram: slot "Motherboard/RamSlot" accepts "rom", but no
## part has that type`, so a typo shows up when the game starts, not mid-mission.

const Compatibility := preload("res://scripts/parts/compatibility.gd")
const PartsCatalog := preload("res://scripts/parts/parts_catalog.gd")
const Tool := preload("res://scripts/tools/tool.gd")
const BuildStats := preload("res://scripts/parts/build_stats.gd")

const DEFAULT_PATH := "res://data/modules.json"
## Free Play's two lists, and Troubleshooting's own list (its menu page, not
## Free Play). A module says which one its missions go in.
const CATEGORIES := ["computer", "cloud", "troubleshoot"]
## What a mission can ask for once its last slot is filled, before the success
## panel: "boot" plays its boot_lines on the scene's monitor.
const ON_COMPLETE := ["boot"]
## What the PC's speaker can do: one short beep (the start-up test passed) or
## three long ones (it failed). Same names as in scripts/parts/monitor_screen.gd.
const BEEPS := ["short", "long"]
## What a network mission's "goal" can ask for (scripts/missions/
## network_mission.gd has one small check for each). A mission with a goal
## finishes when the goal is met, not when its slots are full.
## "followed" and "rerouted" are the Cloud's (scripts/missions/cloud_mission.gd).
const GOAL_KINDS := ["connected", "reach", "delivered", "cut_then_restore", "survives_any_single_cut", "jobs_done",
	"followed", "rerouted"]

## The text every mission shares (Phase 5's consistency pass): what the panel
## says when a part goes in, when it's turned away, and on the success panel.
## data/modules.json's "messages" can reword any of them; {names} in braces
## are filled in. A mission's own text (intro, hints, roles) stays with it.
const MESSAGE_DEFAULTS := {
	"controls_laptop": "To move a part, press on it, drag it to its place and let go. Esc goes back to the menu. If you're stuck, press H or click I'm stuck: hints are free.",
	"controls_headset": "To move a part, hold the grip near it, carry it to its place and let go. B or Y goes back to the menu. If you're stuck, press A or X, or point at I'm stuck and pull the trigger: hints are free.",
	"installed": "Yes! The {part} goes in the {slot}.",
	"installed_role": "Yes! {role}",
	"next_step": "Yes! On to the next step.",
	"step_progress": "Yes! {done} of {total} done.",
	"step_done": "Yes! That's done.",
	"wrong_part": "The {part} doesn't go there. {hint}",
	"working_part": "Not that one. {hint}",
	"needs_tool": "Not with the {part}. {hint}",
	"too_early": "Not yet. First finish: {first}. {hint}",
	"slot_full": "No room left: the {slot} takes {count}.",
	"strap_first": "Put on the anti-static wrist strap first: a spark of static from your hand can kill a part you touch.",
	"probe": "Multimeter on the {slot}: {reads}. {means}",
	"goal_connected": "{names} can reach each other",
	"goal_reach": "{name} reaches {target}",
	"goal_delivered": "The {message} gets from {from} to {to}",
	"goal_cut": "Pull out the marked {cable}",
	"goal_restored": "Plug it back in, or make another way through",
	"goal_flowing": "Packets flow again",
	"goal_joined": "{names} are connected",
	"goal_survives": "They stay connected when any one {cable} between {between} is cut",
	"goal_jobs": "Jobs done: {done} of {total}",
	"goal_machines": "At least {need} {machines} at work ({used} now)",
	"goal_lookup": "Look up {host} at {dns}",
	"goal_send": "Send the packet from {from}",
	"goal_pass": "Passes {name}",
	"goal_arrive": "Arrives at {name}",
	"goal_path": "A path from {from} to {to}",
	"goal_through": "Packets get through ({done} of {total})",
	"cut_testing": "Testing: cutting each {cable} in turn...",
	"cut_ok": "still connected",
	"cut_lost": "{names} cut off",
	"cut_split": "One cut still splits the network. Add a second path around it.",
	"cut_apart": "{from} can't reach {names} now. Join them up again first.",
	"unplugged": "Unplugged: {names}. Plug the loose {cable} back in.",
	"packet_stuck": "The {message} is stuck at {at}: there's no way through to {to}. {fix}",
	"no_way": "There's no way through from {from} to {to}. {fix}",
	"fix_loose": "Plug the loose {cable} back in.",
	"fix_ports": "Check which ports each {cable} is in.",
	"packet_sent": "The {message} is on its way. Watch where it goes.",
	"off_network": "{name} isn't on the network. Connect it to {host} first, then it can take work.",
	"work_waiting": "{name} is off the network, so its {tiles} are waiting ({count}). Connect it to {host} again.",
	"other_end": "Now plug in the other end.",
	"linked": "Linked! Packets can now hop between {a} and {b}.",
	"same_device": "Both ends are in {name}, so this {cable} joins nothing. Move one end.",
	"dns_answer": "DNS: {host} is at {ip}. Now the routers know where to send it.",
	"board_title": "Time for the job",
	"board_title_part": "Time so far",
	"board_one": "Sequential: {time}",
	"board_split": "Sequential: {time} → Parallel: {split} · Speedup {speedup}×",
	"board_handed": "Handed out: {done} of {total} · {kind}: {used}",
	"bonus_even": "Spread evenly across every {machine}",
	"bonus_share": "Share the {tiles} evenly between all the {machines}",
	"result_title": "Level complete!",
	"result_score": "Score: {score}   Time: {time}   Mistakes: {mistakes}",
	"stat_score": "Score",
	"stat_time": "Time",
	"stat_time_best": "Time (best {time})",
	"stat_time_new_best": "Time, your best yet",
	"stat_mistakes": "Mistakes",
	"bonus": "{why}: +{points}",
	"bonus_missed": "{how} for {points} more points.",
	"back_to": "Back to {label} in {seconds} seconds",
	"back_to_act": "Act {number} complete. Back to {label} in {seconds} seconds",
	"back_to_ending": "{chapter} complete. Next: {title}. Back to {label} in {seconds} seconds",
	"next_mission": "Next: {title} in {seconds} seconds",
	"saving": "Saving your score...",
}

## The words the network missions' shared text uses for what is on the desk. A
## mission with other things in it says so in its "words": the Cloud has links
## and blocks, not cables and tiles.
const WORD_DEFAULTS := {
	"cable": "cable",
	"between": "the switches",
	"message": "message",
	"tiles": "tiles",
	"machine": "machine",
	"machines": "machines",
}

## MESSAGE_DEFAULTS, with any rewording from the file.
var messages: Dictionary = MESSAGE_DEFAULTS.duplicate()

## Every mission by its full id ("module.mission"), each a Dictionary with the
## mission's fields plus "full_id" and "module_title".
var missions: Dictionary = {}
## The modules in file order: [{id, title, category, mission_ids}].
var modules: Array = []
## What's wrong with the file. Empty means it loaded cleanly.
var errors: PackedStringArray = []


static func load_from(path := DEFAULT_PATH):
	var registry = new()
	var text := FileAccess.get_file_as_string(path)
	if text == "":
		registry.errors.append("%s: missing or empty" % path)
		return registry
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		registry.errors.append("%s: not a JSON object" % path)
		return registry
	registry.read(data)
	return registry


## Fills `missions` and `modules` from parsed JSON, collecting every problem.
func read(data: Dictionary) -> void:
	var module_list = data.get("modules")
	if typeof(module_list) != TYPE_ARRAY or module_list.is_empty():
		errors.append("modules: must be a non-empty list")
		return
	for module in module_list:
		_read_module(module)
	_read_messages(data.get("messages", {}))


## The file's "messages": each must be a known key and text, keeping every
## {name} the default has, so no blank ends up on a panel.
func _read_messages(given) -> void:
	if typeof(given) != TYPE_DICTIONARY:
		errors.append("messages: must map message names to text")
		return
	for key in given:
		if not MESSAGE_DEFAULTS.has(key):
			errors.append("messages.%s: not a message the game shows (%s)" % [key, ", ".join(MESSAGE_DEFAULTS.keys())])
		elif typeof(given[key]) != TYPE_STRING or given[key] == "":
			errors.append("messages.%s: must be text" % key)
		else:
			var missing := _placeholders(MESSAGE_DEFAULTS[key]).filter(func(p) -> bool: return not "{%s}" % p in given[key])
			if not missing.is_empty():
				errors.append("messages.%s: must keep %s" % [key, ", ".join(missing.map(func(p) -> String: return "{%s}" % p))])
			else:
				messages[key] = given[key]


## A shared message with its {names} filled in, e.g.
## say("wrong_part", {"part": "RAM stick", "hint": "..."}).
func say(key: String, values := {}) -> String:
	return str(messages.get(key, MESSAGE_DEFAULTS.get(key, key))).format(values)


## A mission's words for its shared text: its own, and the usual ones for the rest.
func words_for(m: Dictionary) -> Dictionary:
	return WORD_DEFAULTS.merged(m.get("words", {}), true)


static func _placeholders(text: String) -> Array:
	var out := []
	for m in RegEx.create_from_string("\\{([a-z_]+)\\}").search_all(text):
		out.append(m.get_string(1))
	return out


func mission(full_id: String) -> Dictionary:
	return missions.get(full_id, {})


## Every mission in a Free Play category ("computer" or "cloud"), in file order.
func missions_in(category: String) -> Array:
	var out := []
	for module in modules:
		if module.category == category:
			for id in module.mission_ids:
				out.append(missions[id])
	return out


## Each mission's own data as read (full id -> its JSON), for "like".
var _raw := {}


## Phase 9: a mission with "like": "<module.mission>" starts from that mission's
## data (an earlier one in the file), and its own fields replace those. So a
## Build your own PC challenge only says what's different (title, scene,
## intro, scoring, challenge), not the whole build again.
func _with_like(module_id: String, m):
	if typeof(m) != TYPE_DICTIONARY:
		return m
	if _is_id(m.get("id")):
		_raw["%s.%s" % [module_id, m.id]] = m
	if not m.has("like"):
		return m
	var base = _raw.get(str(m.like))
	if typeof(base) != TYPE_DICTIONARY:
		errors.append("%s.%s.like: %s isn't a mission earlier in the file" % [module_id, m.get("id", "?"), m.like])
		return m
	var out: Dictionary = base.duplicate(true)
	out.erase("like")
	out.erase("lesson_id")  # a challenge isn't part of the lesson its build is in
	for key in m:
		if key != "like":
			out[key] = m[key]
	if _is_id(m.get("id")):
		_raw["%s.%s" % [module_id, m.id]] = out
	return out


func _read_module(module) -> void:
	if typeof(module) != TYPE_DICTIONARY or not _is_id(module.get("id")):
		errors.append("modules: each module needs an id in lower_snake_case")
		return
	var module_id: String = module.id
	if modules.any(func(m) -> bool: return m.id == module_id):
		errors.append("%s: module id used twice" % module_id)
		return
	var category = module.get("category", "computer")
	if not category in CATEGORIES:
		errors.append("%s.category: must be one of %s" % [module_id, ", ".join(CATEGORIES)])
		category = "computer"
	var entry := {"id": module_id, "title": str(module.get("title", module_id)), "category": category, "mission_ids": []}
	modules.append(entry)
	var mission_list = module.get("missions")
	if typeof(mission_list) != TYPE_ARRAY or mission_list.is_empty():
		errors.append("%s.missions: must be a non-empty list" % module_id)
		return
	for m in mission_list:
		m = _with_like(module_id, m)
		var full_id := _read_mission(module_id, entry.title, m, category)
		if full_id != "":
			entry.mission_ids.append(full_id)


func _read_mission(module_id: String, module_title: String, m, category := "computer") -> String:
	if typeof(m) != TYPE_DICTIONARY or not _is_id(m.get("id")):
		errors.append("%s.missions: each mission needs an id in lower_snake_case" % module_id)
		return ""
	var full_id := "%s.%s" % [module_id, m.id]
	if missions.has(full_id):
		errors.append("%s: mission id used twice" % full_id)
		return ""
	var before := errors.size()
	for field in ["title", "scene"]:
		if typeof(m.get(field)) != TYPE_STRING or m[field] == "":
			errors.append("%s.%s: must be text" % [full_id, field])
	if typeof(m.get("scene")) == TYPE_STRING and not ResourceLoader.exists(m.scene):
		errors.append("%s.scene: %s doesn't exist" % [full_id, m.scene])
	# Free Play's card text and image name: optional, but text when given.
	for field in ["description", "topic", "difficulty", "image"]:
		if m.has(field) and (typeof(m[field]) != TYPE_STRING or m[field] == ""):
			errors.append("%s.%s: must be text" % [full_id, field])
	# The OCS lesson it's a level of: the page's permalink. ScoreReporter sends its
	# results there too.
	if m.has("lesson_id") and (typeof(m.lesson_id) != TYPE_STRING or RegEx.create_from_string("^(/[A-Za-z0-9_.-]+)+$").search(m.lesson_id) == null):
		errors.append("%s.lesson_id: must be the lesson page's permalink, like /csp/unit-4/build-a-pc (no site address, no / at the end)" % full_id)
	for field in ["intro", "success"]:
		if not _is_text_list(m.get(field)):
			errors.append("%s.%s: must be a non-empty list of text" % [full_id, field])
	var scoring = m.get("scoring")
	if typeof(scoring) != TYPE_DICTIONARY or not _is_whole(scoring.get("full"), 1, 1000) \
			or not _is_whole(scoring.get("per_mistake"), 0, 1000):
		errors.append("%s.scoring: needs whole numbers full (1-1000) and per_mistake (0-1000)" % full_id)
	# Optional: extra points for a balanced build (Build your own PC).
	elif scoring.has("balanced_bonus") and not _is_whole(scoring.balanced_bonus, 0, 1000):
		errors.append("%s.scoring.balanced_bonus: must be a whole number from 0 to 1000" % full_id)
	var types := _read_parts(full_id, m.get("parts"))
	# Tools come from the tool rack and describe themselves, so any slot may
	# take one without the mission listing it as a part.
	types.append_array(Tool.TYPES.keys())
	# With catalog_parts, the scene also has parts that take their type from
	# data/parts_catalog.json (a `variant`), so slots can accept those types.
	if m.has("catalog_parts") and typeof(m.catalog_parts) != TYPE_BOOL:
		errors.append("%s.catalog_parts: must be true or false" % full_id)
	elif m.get("catalog_parts", false):
		var catalog = PartsCatalog.shared()
		types.append_array(catalog.parts.values().map(func(part) -> String: return part.type))
	_read_slots(full_id, m.get("slots"), types)
	_read_on_complete(full_id, m)
	_read_monitor(full_id, m)
	_read_goal(full_id, m)
	_read_words(full_id, m)
	# How to reach the goal: the hint box shows it once the intro is gone.
	if m.has("goal_hint") and not _is_text(m.goal_hint):
		errors.append("%s.goal_hint: must be text" % full_id)
	# The links the player adds to reach the goal, for the "I'm stuck" hints.
	if m.has("stuck_links") and (typeof(m.stuck_links) != TYPE_ARRAY or not m.stuck_links.all(
			func(pair) -> bool: return _is_text_list(pair) and pair.size() == 2)):
		errors.append("%s.stuck_links: must be a list of [device, device] pairs" % full_id)
	if m.has("stuck_button") and not m.stuck_button is String or m.get("stuck_button", "under") != "under":
		errors.append('%s.stuck_button: can only be "under" (the panel), or left out' % full_id)
	_read_cloud(full_id, m)
	if m.has("teach_controls") and typeof(m.teach_controls) != TYPE_BOOL:
		errors.append("%s.teach_controls: must be true or false" % full_id)
	# Phase 5: touching a "sensitive" part without the wrist strap on costs a
	# mistake, so the mission needs somewhere to wear the strap.
	if m.has("needs_strap") and typeof(m.needs_strap) != TYPE_BOOL:
		errors.append("%s.needs_strap: must be true or false" % full_id)
	elif m.get("needs_strap", false):
		var slots_in = m.get("slots", {})
		var wears: bool = typeof(slots_in) == TYPE_DICTIONARY and slots_in.values().any(
			func(slot) -> bool: return typeof(slot) == TYPE_DICTIONARY and slot.get("accepts") == "wrist_strap")
		if not wears:
			errors.append('%s.needs_strap: needs a slot that accepts "wrist_strap", where the strap is worn' % full_id)
		var parts_in = m.get("parts", {})
		if typeof(parts_in) != TYPE_DICTIONARY or not parts_in.values().any(
				func(part) -> bool: return typeof(part) == TYPE_DICTIONARY and part.get("sensitive", false) == true):
			errors.append('%s.needs_strap: no part is "sensitive", so the strap would never matter' % full_id)
	_read_challenge(full_id, m)
	if m.has("strap_hint") and (typeof(m.strap_hint) != TYPE_STRING or m.strap_hint == ""):
		errors.append("%s.strap_hint: must be text" % full_id)
	if m.has("stream") and (typeof(m.stream) != TYPE_DICTIONARY or typeof(m.stream.get("from")) != TYPE_STRING
			or typeof(m.stream.get("to")) != TYPE_STRING):
		errors.append("%s.stream: must be {from, to}, the devices packets keep flowing between" % full_id)
	if errors.size() > before:
		return ""
	var copy: Dictionary = m.duplicate(true)
	copy.full_id = full_id
	copy.module_title = module_title
	copy.category = category
	copy.description = str(m.get("description", ""))
	copy.topic = str(m.get("topic", ""))
	copy.difficulty = str(m.get("difficulty", ""))
	# The card's picture in ui/images/ (without .png): task_<mission id> unless
	# the mission names its own (Build a Network's are task_build_network_<id>).
	copy.image = str(m.get("image", "task_" + m.id))
	copy.practice = bool(m.get("practice", false))
	copy.catalog_parts = bool(m.get("catalog_parts", false))
	copy.teach_controls = bool(m.get("teach_controls", false))
	copy.needs_strap = bool(m.get("needs_strap", false))
	copy.scoring = {"full": int(scoring.full), "per_mistake": int(scoring.per_mistake),
		"balanced_bonus": int(scoring.get("balanced_bonus", 0))}
	missions[full_id] = copy
	return full_id


## Optional mission field "challenge" (Phase 9, Build your own PC): a budget in
## dollars, and optionally a measure from build_stats.gd's MEASURES ("fps",
## "export_s") with its target, plus the bonus points for meeting both.
func _read_challenge(full_id: String, m: Dictionary) -> void:
	if not m.has("challenge"):
		return
	var c = m.challenge
	if typeof(c) != TYPE_DICTIONARY:
		errors.append("%s.challenge: must be {budget, measure, target, bonus}" % full_id)
		return
	if not _is_whole(c.get("budget"), 1, 100000):
		errors.append("%s.challenge.budget: must be a whole number of dollars from 1 to 100000" % full_id)
	if not _is_whole(c.get("bonus", 0), 0, 1000):
		errors.append("%s.challenge.bonus: must be a whole number from 0 to 1000" % full_id)
	if c.has("measure"):
		if not c.measure in BuildStats.MEASURES:
			errors.append("%s.challenge.measure: must be one of %s" % [full_id, ", ".join(BuildStats.MEASURES.keys())])
		if not _is_whole(c.get("target"), 1, 100000):
			errors.append("%s.challenge.target: must be a whole number" % full_id)
	if not m.get("catalog_parts", false):
		errors.append("%s.challenge: needs catalog_parts, since the parts' prices are in the catalog" % full_id)


## Optional mission fields: on_complete ("boot") and, with it, boot_lines (the
## lines the monitor shows; the last one is left on the screen).
func _read_on_complete(full_id: String, m: Dictionary) -> void:
	if not m.has("on_complete") and not m.has("boot_lines"):
		return
	if not m.get("on_complete") in ON_COMPLETE:
		errors.append("%s.on_complete: must be one of %s" % [full_id, ", ".join(ON_COMPLETE)])
	if not _is_text_list(m.get("boot_lines")):
		errors.append("%s.boot_lines: must be a non-empty list of text" % full_id)


## Optional mission field "goal": one of GOAL_KINDS and what it needs, e.g.
## {"connected": ["pc_a", "pc_b"]} or {"jobs_done": 12, "min_machines": 3}.
func _read_goal(full_id: String, m: Dictionary) -> void:
	if not m.has("goal"):
		return
	var goal = m.goal
	var kinds: Array = goal.keys().filter(func(k) -> bool: return k in GOAL_KINDS) if typeof(goal) == TYPE_DICTIONARY else []
	if kinds.size() != 1:
		errors.append("%s.goal: must be one of %s" % [full_id, ", ".join(GOAL_KINDS)])
		return
	var kind: String = kinds[0]
	var value = goal[kind]
	var ok := true
	match kind:
		"connected", "survives_any_single_cut":
			ok = _is_text_list(value) and value.size() >= 2 \
				and (not goal.has("between") or (_is_text_list(goal.between) and goal.between.size() >= 2))
		"reach":
			ok = typeof(value) == TYPE_STRING and value != "" and _is_text_list(goal.get("from"))
		"delivered":
			ok = typeof(value) == TYPE_DICTIONARY and typeof(value.get("from")) == TYPE_STRING \
				and typeof(value.get("to")) == TYPE_STRING and _is_whole(value.get("packets"), 1, 20)
		"cut_then_restore":
			ok = _is_text_list(value) and value.size() == 2 and value.all(func(p) -> bool: return p.contains(":"))
		"jobs_done":
			ok = _is_whole(value, 1, 100) and _is_whole(goal.get("min_machines", 1), 1, 100)
		"followed":
			ok = typeof(value) == TYPE_DICTIONARY and _is_text(value.get("from")) and _is_text(value.get("to"))
		"rerouted":
			ok = typeof(value) == TYPE_DICTIONARY and _is_text(value.get("from")) and _is_text(value.get("to")) \
				and _is_whole(value.get("packets", 1), 1, 20)
	if not ok:
		errors.append("%s.goal.%s: %s" % [full_id, kind, GOAL_SHAPES[kind]])


## Optional mission field "words": its own names for WORD_DEFAULTS' things.
func _read_words(full_id: String, m: Dictionary) -> void:
	if not m.has("words"):
		return
	if typeof(m.words) != TYPE_DICTIONARY or not m.words.values().all(_is_text) \
			or not m.words.keys().all(func(w) -> bool: return w in WORD_DEFAULTS):
		errors.append("%s.words: must give text for some of %s" % [full_id, ", ".join(WORD_DEFAULTS.keys())])


## What each goal kind needs, for the error message when it's written wrong.
const GOAL_SHAPES := {
	"connected": "must list two or more device ids",
	"survives_any_single_cut": "must list two or more device ids, and so must \"between\" (the switches that need a second path between them)",
	"reach": "must be a device id, with \"from\": a list of device ids",
	"delivered": "must be {from, to, packets (1-20)}",
	"cut_then_restore": "must be the two ports the cable joins, e.g. [\"switch:port3\", \"server:eth0\"]",
	"jobs_done": "must be a whole number, with \"min_machines\" a whole number too",
	"followed": "must be {from, to}: the devices the packet you follow goes between",
	"rerouted": "must be {from, to, packets (1-20)}: the stream that must get through",
}


## The Cloud's optional mission fields (scripts/missions/cloud_mission.gd):
## "addresses" (device id -> IP address), "dns" (name -> IP address, one the
## addresses give), "broken" (pairs of ports whose link is broken), a slot's
## "lookup" (a DNS server's tray) and a part's "host" (a name DNS looks up).
func _read_cloud(full_id: String, m: Dictionary) -> void:
	var addresses = m.get("addresses", {})
	if typeof(addresses) != TYPE_DICTIONARY or not addresses.values().all(_is_text):
		errors.append("%s.addresses: must map device ids to IP addresses" % full_id)
		addresses = {}
	var dns = m.get("dns", {})
	if typeof(dns) != TYPE_DICTIONARY or not dns.values().all(func(ip) -> bool: return ip in addresses.values()):
		errors.append("%s.dns: must map names to IP addresses that \"addresses\" gives a device" % full_id)
		dns = {}
	var broken = m.get("broken", [])
	if typeof(broken) != TYPE_ARRAY or not broken.all(_is_port_pair):
		errors.append('%s.broken: must be a list of port pairs, e.g. [["router_b:port1", "router_d:port2"]]' % full_id)
	var parts = m.get("parts", {})
	var hosts := []
	if typeof(parts) == TYPE_DICTIONARY:
		for path in parts:
			var part = parts[path]
			if typeof(part) == TYPE_DICTIONARY and part.has("host"):
				if not dns.has(part.host):
					errors.append('%s: part "%s" host "%s" isn\'t a name in "dns"' % [full_id, path, part.host])
				hosts.append(part.host)
	var slots = m.get("slots", {})
	if typeof(slots) == TYPE_DICTIONARY:
		for path in slots:
			var slot = slots[path]
			if typeof(slot) == TYPE_DICTIONARY and slot.has("lookup") and typeof(slot.lookup) != TYPE_BOOL:
				errors.append('%s: slot "%s" lookup must be true or false' % [full_id, path])
			elif typeof(slot) == TYPE_DICTIONARY and slot.get("lookup", false) and hosts.is_empty():
				errors.append('%s: slot "%s" is a DNS lookup, but no part has a "host" to look up' % [full_id, path])


## Optional mission field "monitor": text for the scene's monitor screen.
## "start" is shown from the beginning and "linked" once the screen's link
## light comes on; in each, the first line is the heading. "fault" is instead of
## "start" for a PC that can't start: lines on a dark screen, and "beeps" with it
## is what its speaker does.
func _read_monitor(full_id: String, m: Dictionary) -> void:
	if not m.has("monitor"):
		return
	if typeof(m.monitor) != TYPE_DICTIONARY or m.monitor.is_empty():
		errors.append("%s.monitor: must have start, linked or fault text" % full_id)
		return
	for key in m.monitor:
		if key == "beeps":
			if not m.monitor.beeps in BEEPS:
				errors.append("%s.monitor.beeps: must be one of %s" % [full_id, ", ".join(BEEPS)])
		elif not key in ["start", "linked", "fault"]:
			errors.append("%s.monitor.%s: only start, linked, fault and beeps are known" % [full_id, key])
		elif not _is_text_list(m.monitor[key]):
			errors.append("%s.monitor.%s: must be a non-empty list of text" % [full_id, key])


func _read_parts(full_id: String, parts) -> Array:
	var types := []
	if typeof(parts) != TYPE_DICTIONARY or parts.is_empty():
		errors.append("%s.parts: must map node paths to {type, name}" % full_id)
		return types
	for path in parts:
		var part = parts[path]
		if typeof(part) != TYPE_DICTIONARY or not _is_id(part.get("type")) or typeof(part.get("name")) != TYPE_STRING:
			errors.append('%s: part "%s" needs a type in lower_snake_case and a name' % [full_id, path])
		else:
			types.append(part.type)
			_read_message(full_id, path, part)
			if part.has("sensitive") and typeof(part.sensitive) != TYPE_BOOL:
				errors.append('%s: part "%s" sensitive must be true or false' % [full_id, path])
	return types


## A message card (Build a Network) says who it goes to, and optionally how
## many packets it's split into (1-20) and its text.
func _read_message(full_id: String, path: String, part: Dictionary) -> void:
	if not part.has("to") and not part.has("packets") and not part.has("text"):
		return
	if typeof(part.get("to")) != TYPE_STRING or part.to == "":
		errors.append('%s: part "%s" needs "to", the device the message goes to' % [full_id, path])
	if part.has("packets") and not _is_whole(part.packets, 1, 20):
		errors.append('%s: part "%s" packets must be a whole number from 1 to 20' % [full_id, path])
	if part.has("text") and typeof(part.text) != TYPE_STRING:
		errors.append('%s: part "%s" text must be text' % [full_id, path])


func _read_slots(full_id: String, slots, part_types: Array) -> void:
	if typeof(slots) != TYPE_DICTIONARY or slots.is_empty():
		errors.append("%s.slots: must map node paths to {accepts, name, hint}" % full_id)
		return
	var filled := {}
	for path in slots:
		var slot = slots[path]
		var is_working: bool = typeof(slot) == TYPE_DICTIONARY and typeof(slot.get("working")) == TYPE_BOOL and slot.working
		# A tool step names its tool, which is what it accepts.
		var tool = slot.get("tool") if typeof(slot) == TYPE_DICTIONARY else null
		if tool != null:
			if not tool in Tool.TYPES:
				errors.append('%s: slot "%s" tool must be one of %s' % [full_id, path, ", ".join(Tool.TYPES.keys())])
			elif slot.has("accepts") and slot.accepts != tool:
				errors.append('%s: slot "%s" is a %s step, so it can only accept "%s"' % [full_id, path, tool, tool])
			elif typeof(slot.get("name")) != TYPE_STRING or typeof(slot.get("hint")) != TYPE_STRING:
				errors.append('%s: slot "%s" needs name and hint' % [full_id, path])
			elif not _is_whole(slot.get("capacity", 1), 1, 20):
				errors.append('%s: slot "%s" capacity must be a whole number from 1 to 20' % [full_id, path])
			continue  # the tool is used, not installed, so one tool does every step
		if typeof(slot) != TYPE_DICTIONARY or (not is_working and not _is_id(slot.get("accepts"))) \
				or typeof(slot.get("name")) != TYPE_STRING or typeof(slot.get("hint")) != TYPE_STRING:
			errors.append('%s: slot "%s" needs accepts, name and hint' % [full_id, path])
			continue
		if is_working:
			continue  # a part that isn't broken: it takes nothing, so no part needs to fit
		if not part_types.has(slot.accepts):
			errors.append('%s: slot "%s" accepts "%s", but no part has that type' % [full_id, path, slot.accepts])
		var capacity = slot.get("capacity", 1)
		if not _is_whole(capacity, 1, 20):
			errors.append('%s: slot "%s" capacity must be a whole number from 1 to 20' % [full_id, path])
			capacity = 1
		# An optional slot (any of a switch's ports) doesn't have to be filled.
		if not slot.get("pass_through", false) and not slot.get("optional", false):
			filled[slot.accepts] = filled.get(slot.accepts, 0) + int(capacity)
	_read_slot_options(full_id, slots, part_types)
	# Every slot needs its own part, or the mission could never finish. A
	# pass-through slot doesn't keep its part, so the part can fill several.
	for type in filled:
		if part_types.count(type) < filled[type]:
			errors.append('%s: slots need %d "%s" part(s) but only %d have that type' % [full_id, filled[type], type, part_types.count(type)])


## Optional slot fields: role and stuck (text), pass_through, working, swappable,
## removable and optional (true/false), compat (a rule in scripts/parts/compatibility.gd) and requires
## (other slots of this mission that must be filled first, with no loops).
## "screen" is what the monitor shows when the part goes in, and "beeps" what the
## PC's speaker does then or, in a probe,
## when the multimeter tests it.
func _read_slot_options(full_id: String, slots: Dictionary, part_types: Array) -> void:
	for path in slots:
		var slot = slots[path]
		if typeof(slot) != TYPE_DICTIONARY:
			continue
		if slot.has("role") and typeof(slot.role) != TYPE_STRING:
			errors.append('%s: slot "%s" role must be text' % [full_id, path])
		if slot.has("stuck") and not _is_text(slot.stuck):
			errors.append('%s: slot "%s" stuck must be text' % [full_id, path])
		if slot.has("tool") and (slot.get("pass_through", false) or slot.get("swappable", false) or slot.get("removable", false)):
			errors.append('%s: slot "%s" is a tool step, so it can\'t also be pass_through, swappable or removable' % [full_id, path])
		for flag in ["pass_through", "working", "swappable", "removable", "optional"]:
			if slot.has(flag) and typeof(slot[flag]) != TYPE_BOOL:
				errors.append('%s: slot "%s" %s must be true or false' % [full_id, path, flag])
		for key in ["probe", "probe_fixed"]:
			if slot.has(key) and (typeof(slot[key]) != TYPE_DICTIONARY or not _is_text(slot[key].get("reads"))
					or not _is_text(slot[key].get("means"))):
				errors.append('%s: slot "%s" %s must be {reads, means}: what the multimeter shows and what it tells you' % [full_id, path, key])
		for part_of in [slot, slot.get("probe"), slot.get("probe_fixed")]:
			if typeof(part_of) == TYPE_DICTIONARY and part_of.has("beeps") and not part_of.beeps in BEEPS:
				errors.append('%s: slot "%s" beeps must be one of %s' % [full_id, path, ", ".join(BEEPS)])
		# What the monitor shows as the part goes in (monitor_screen.gd).
		if slot.has("screen") and not (_is_text_list(slot.screen) or slot.screen is String and (slot.screen == "off"
				or slot.screen.get_extension() == "png" and ResourceLoader.exists(slot.screen))):
			errors.append('%s: slot "%s" screen must be a list of text, "off", or a picture (.png) that exists' % [full_id, path])
		# What to say to one kind of part that doesn't go here: {type: text}.
		if slot.has("hints") and not (slot.hints is Dictionary and slot.hints.keys().all(func(type) -> bool:
				return type != slot.get("accepts") and part_types.has(type) and _is_text(slot.hints[type]))):
			errors.append('%s: slot "%s" hints must map a part type that doesn\'t go there to text' % [full_id, path])
		if slot.has("probe_fixed") and not slot.has("probe"):
			errors.append('%s: slot "%s" has probe_fixed but no probe' % [full_id, path])
		if slot.has("compat") and not slot.compat in Compatibility.RULES:
			errors.append('%s: slot "%s" compat must be one of %s' % [full_id, path, ", ".join(Compatibility.RULES)])
		elif slot.has("compat"):
			_read_compat(full_id, slots, path)
		var needs = slot.get("requires", [])
		if typeof(needs) != TYPE_ARRAY:
			errors.append('%s: slot "%s" requires must be a list of slot paths' % [full_id, path])
			continue
		for need in needs:
			if not slots.has(need):
				errors.append('%s: slot "%s" requires "%s", which isn\'t a slot in this mission' % [full_id, path, need])
	# A loop (a needs b, b needs a) could never be finished.
	for path in slots:
		if _requires_loop(slots, path, path, {}):
			errors.append('%s: slot "%s" is in a requires loop' % [full_id, path])


## A compat rule has to be on a slot it can judge: one that takes the rule's
## kind of part, and that requires the slots holding what the rule compares
## it with. Otherwise the rule would pass everything without a word.
func _read_compat(full_id: String, slots: Dictionary, path: String) -> void:
	var slot: Dictionary = slots[path]
	var needs: Dictionary = Compatibility.NEEDS[slot.compat]
	if needs.part != "" and slot.get("accepts") != needs.part:
		errors.append('%s: slot "%s" compat %s is for a slot that accepts %s' % [full_id, path, slot.compat, needs.part])
	var required := []
	var listed = slot.get("requires", [])
	for need in listed if typeof(listed) == TYPE_ARRAY else []:
		if slots.has(need) and typeof(slots[need]) == TYPE_DICTIONARY:
			required.append(slots[need].get("accepts"))
	for type in needs.others:
		if slot.get("accepts") != type and not required.has(type):
			errors.append('%s: slot "%s" compat %s needs a slot that accepts %s in its requires' % [full_id, path, slot.compat, type])


## True when following `requires` from `at` leads back to `start`.
func _requires_loop(slots: Dictionary, start: String, at: String, seen: Dictionary) -> bool:
	if typeof(slots[at]) != TYPE_DICTIONARY or typeof(slots[at].get("requires", [])) != TYPE_ARRAY:
		return false
	for need in slots[at].get("requires", []):
		if need == start:
			return true
		if slots.has(need) and not seen.has(need):
			seen[need] = true
			if _requires_loop(slots, start, need, seen):
				return true
	return false


static func _is_id(value) -> bool:
	return typeof(value) == TYPE_STRING and RegEx.create_from_string("^[a-z0-9_]+$").search(value) != null


static func _is_text(value) -> bool:
	return typeof(value) == TYPE_STRING and value != ""


## Two port ids ("device:port"): the two ends of one link.
static func _is_port_pair(value) -> bool:
	return _is_text_list(value) and value.size() == 2 and value.all(func(p) -> bool: return p.contains(":"))


static func _is_text_list(value) -> bool:
	if typeof(value) != TYPE_ARRAY or value.is_empty():
		return false
	return value.all(func(line) -> bool: return typeof(line) == TYPE_STRING and line != "")


static func _is_whole(value, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and float(value) == floor(float(value)) and low <= value and value <= high
