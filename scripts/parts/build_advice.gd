extends RefCounted
## What to swap in a PC that starts but misses its Build Challenge, for the
## "I'm stuck" hints. Pure functions over part specs, like compatibility.gd: it
## finds the closest build that does meet the challenge and names one step
## towards it, the part to swap and what the new one should be better at. Which
## part that is, the player works out from the price tags.

const Compatibility := preload("res://scripts/parts/compatibility.gd")
const BuildStats := preload("res://scripts/parts/build_stats.gd")

## The parts in the order they go in, and the rule each has with the board.
const ORDER := ["motherboard", "cpu", "ram", "storage", "gpu", "psu"]
const FITS := {"cpu": "cpu_socket", "ram": "ram_type", "storage": "storage_slot"}
## Another board sends everything on it back to the shelf, so a build that
## keeps the board is always closer.
const NEW_BOARD := 10
## The parts that decide how fast a PC is, and their score.
const SCORES := {"cpu": "cpu_score", "gpu": "gpu_score"}


## The one swap to make next, or {} when no build of these parts would do:
##   type    the part to swap
##   how     "cheaper", "cheaper_for" (it leaves money for a faster `then`),
##           "faster" (for `most` dollars at most) or "board" (one that takes
##           faster parts)
##   socket  the CPU socket a cheaper motherboard should have, when it's this one's
static func swap(build: Array, shelf: Array, challenge: Dictionary) -> Dictionary:
	var goal := closest(build, shelf, challenge)
	if goal.is_empty():
		return {}
	var left := int(challenge.get("budget", 0)) - BuildStats.price(build)
	# The part that saves the most, and the one that adds the most speed.
	var save := ""
	var most_saved := 0
	var speed := ""
	var most_gained := 0
	for type in ORDER:
		var now := Compatibility.of_type(build, type)
		var then := Compatibility.of_type(goal, type)
		if now == then:
			continue
		var saved := int(now.price) - int(then.price)
		if type == "motherboard":
			if saved <= 0:
				return {"type": type, "how": "board"}
			return {"type": type, "how": "cheaper"}.merged({"socket": now.socket} if now.socket == then.socket else {})
		if saved > most_saved:
			most_saved = saved
			save = type
		if SCORES.has(type) and then[SCORES[type]] - now[SCORES[type]] > most_gained:
			most_gained = then[SCORES[type]] - now[SCORES[type]]
			speed = type
	if left < 0 or speed == "":
		return {"type": save, "how": "cheaper"}
	var most := left + int(Compatibility.of_type(build, speed).price)
	if int(Compatibility.of_type(goal, speed).price) > most:
		return {"type": save, "how": "cheaper_for", "then": speed}
	return {"type": speed, "how": "faster", "most": most}


## The build that starts, meets the challenge and changes the fewest parts, the
## cheapest of those ([] when there is none).
static func closest(build: Array, shelf: Array, challenge: Dictionary) -> Array:
	var best := {"changes": INF, "price": INF, "build": []}
	_try(0, [], 0, build, shelf, challenge, best)
	return best.build


static func _try(at: int, chosen: Array, changes: int, build: Array, shelf: Array, challenge: Dictionary, best: Dictionary) -> void:
	var price := BuildStats.price(chosen)
	if price > int(challenge.get("budget", 0)) or changes > best.changes:
		return
	if at == ORDER.size():
		if (changes < best.changes or price < best.price) and Compatibility.check("power", {}, chosen) == "" \
				and BuildStats.judge(chosen, challenge).passed:
			best.merge({"changes": changes, "price": price, "build": chosen}, true)
		return
	var type: String = ORDER[at]
	var now := Compatibility.of_type(build, type)
	for part in shelf:
		if part.type != type or (FITS.has(type) and Compatibility.check(FITS[type], part, chosen) != ""):
			continue
		var cost := 0 if part == now else NEW_BOARD if type == "motherboard" else 1
		_try(at + 1, chosen + [part], changes + cost, build, shelf, challenge, best)
