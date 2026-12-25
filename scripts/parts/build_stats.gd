extends RefCounted
## What a built PC can do, worked out from its parts' numbers in
## data/parts_catalog.json (Phase 9): its price, the fps in a game, how long a
## video takes to export, how long it takes to boot, its temperatures and its
## power draw. The monitor shows them once the PC starts, and the Build your
## own PC challenges check a build against a budget and a target.
##
## The sums are kept simple on purpose, so each number can be explained:
## - fps: the graphics card draws every frame, and the CPU has to prepare each
##   one. The slower of the two sets the fps (the "bottleneck").
## - Export time: the CPU does most of a video export, and the graphics card
##   helps. Too little memory (under 16 GB) makes it swap to the drive.
## - Boot time: mostly reading the system from the drive, so a faster drive
##   boots faster.
## - Temperatures: a part that draws more power makes more heat.
## - Power draw: what the CPU and graphics card draw at full load, plus the
##   rest of the parts (compatibility.gd's OTHER_PARTS_WATTS).

const Compatibility := preload("res://scripts/parts/compatibility.gd")

## fps per point of score: a graphics card scored 60 draws about 96 fps, and a
## CPU scored 30 can prepare about 60 frames a second.
const FPS_PER_GPU_POINT := 1.6
const FPS_PER_CPU_POINT := 2.0
## A video export's work: seconds = EXPORT_WORK / (cpu_score + gpu_score x
## EXPORT_GPU_SHARE), slowed by EXPORT_LOW_RAM with under EXPORT_RAM_GB.
const EXPORT_WORK := 6000.0
const EXPORT_GPU_SHARE := 0.5
const EXPORT_RAM_GB := 16
const EXPORT_LOW_RAM := 1.5
## Boot: a few seconds of checks, then reading BOOT_READ_MB from the drive.
const BOOT_CHECKS_S := 4.0
const BOOT_READ_MB := 6000.0
## Temperatures under load (degrees C): room-warm plus some for every watt.
const CPU_TEMP_BASE := 35.0
const CPU_TEMP_PER_WATT := 0.25
const GPU_TEMP_BASE := 40.0
const GPU_TEMP_PER_WATT := 0.07

## What a challenge can measure, with how it's named and what's better.
const MEASURES := {
	"fps": {"name": "Game", "unit": " fps", "more_is_better": true},
	"export_s": {"name": "Video export", "unit": " s", "more_is_better": false},
}


## The build's total price (dollars).
static func price(parts: Array) -> int:
	var total := 0
	for part in parts:
		total += int(part.get("price", 0))
	return total


static func fps(parts: Array) -> int:
	var cpu := Compatibility.of_type(parts, "cpu")
	var gpu := Compatibility.of_type(parts, "gpu")
	if cpu.is_empty() or gpu.is_empty():
		return 0
	return roundi(minf(gpu.get("gpu_score", 0) * FPS_PER_GPU_POINT, cpu.get("cpu_score", 0) * FPS_PER_CPU_POINT))


## Which part holds the fps back: "gpu", "cpu", or "" when neither is there.
static func bottleneck(parts: Array) -> String:
	var cpu := Compatibility.of_type(parts, "cpu")
	var gpu := Compatibility.of_type(parts, "gpu")
	if cpu.is_empty() or gpu.is_empty():
		return ""
	return "cpu" if cpu.get("cpu_score", 0) * FPS_PER_CPU_POINT < gpu.get("gpu_score", 0) * FPS_PER_GPU_POINT else "gpu"


static func export_s(parts: Array) -> int:
	var cpu := Compatibility.of_type(parts, "cpu")
	var gpu := Compatibility.of_type(parts, "gpu")
	var work := float(cpu.get("cpu_score", 0)) + float(gpu.get("gpu_score", 0)) * EXPORT_GPU_SHARE
	if work <= 0.0:
		return 0
	var seconds := EXPORT_WORK / work
	if int(Compatibility.of_type(parts, "ram").get("gb", 0)) < EXPORT_RAM_GB:
		seconds *= EXPORT_LOW_RAM
	return roundi(seconds)


static func boot_s(parts: Array) -> int:
	var read := float(Compatibility.of_type(parts, "storage").get("read_mbs", 0))
	if read <= 0.0:
		return 0
	return roundi(BOOT_CHECKS_S + BOOT_READ_MB / read)


static func cpu_temp(parts: Array) -> int:
	return roundi(CPU_TEMP_BASE + Compatibility.of_type(parts, "cpu").get("watts", 0) * CPU_TEMP_PER_WATT)


static func gpu_temp(parts: Array) -> int:
	return roundi(GPU_TEMP_BASE + Compatibility.of_type(parts, "gpu").get("watts", 0) * GPU_TEMP_PER_WATT)


## Watts the build draws at full load.
static func power_draw(parts: Array) -> int:
	return roundi(Compatibility.of_type(parts, "cpu").get("watts", 0) + Compatibility.of_type(parts, "gpu").get("watts", 0)
		+ Compatibility.OTHER_PARTS_WATTS)


## A measure's value for a build (see MEASURES).
static func measure(parts: Array, what: String) -> int:
	match what:
		"fps":
			return fps(parts)
		"export_s":
			return export_s(parts)
	return 0


## What the monitor shows once the PC starts: each number in one short line
## with why, so all five fit the monitor's screen.
static func monitor_lines(parts: Array) -> PackedStringArray:
	var lines := PackedStringArray()
	match bottleneck(parts):
		"cpu":
			lines.append("Game: %d fps, held back by the CPU" % fps(parts))
		"gpu":
			lines.append("Game: %d fps, set by the graphics card" % fps(parts))
	var low_ram := int(Compatibility.of_type(parts, "ram").get("gb", 0)) < EXPORT_RAM_GB
	lines.append("Video export: %d s, %s" % [export_s(parts),
		"slowed by too little memory" if low_ram else "mostly the CPU's work"])
	var drive := "an NVMe drive" if Compatibility.of_type(parts, "storage").get("bus", "") == "m2" else "a SATA drive"
	lines.append("Boot: %d s from %s" % [boot_s(parts), drive])
	lines.append("Under load: CPU %d °C, graphics card %d °C" % [cpu_temp(parts), gpu_temp(parts)])
	lines.append("Power: %d W of the supply's %d W" % [power_draw(parts), int(Compatibility.of_type(parts, "psu").get("watts", 0))])
	return lines


## How a build does on a challenge ({budget, measure, target}): the money
## spent, the measure's value, and whether both are met.
static func judge(parts: Array, challenge: Dictionary) -> Dictionary:
	var spent := price(parts)
	var budget := int(challenge.get("budget", 0))
	var what := str(challenge.get("measure", ""))
	var value := measure(parts, what)
	var target := int(challenge.get("target", 0))
	var target_met := true
	if MEASURES.has(what):
		target_met = value >= target if MEASURES[what].more_is_better else value <= target
	var in_budget := spent <= budget
	return {"spent": spent, "budget": budget, "in_budget": in_budget, "measure": what, "value": value,
		"target": target, "target_met": target_met, "passed": in_budget and target_met}


## The success screen's line for a challenge that was met: the money and the
## target. One line, so the panel has room for what the build taught.
static func judge_lines(result: Dictionary) -> PackedStringArray:
	var line := "Spent $%d of $%d." % [result.spent, result.budget]
	if MEASURES.has(result.measure):
		line += " %s." % _against_target(result)
	return PackedStringArray([line])


## Why a build that boots misses its challenge: the money, then the target
## with the part to look at first.
static func miss_lines(result: Dictionary, parts: Array) -> PackedStringArray:
	var lines := PackedStringArray()
	var over: int = result.spent - result.budget
	lines.append("Spent $%d of $%d: %s." % [result.spent, result.budget, "in budget" if result.in_budget else "$%d over budget" % over])
	if MEASURES.has(result.measure):
		lines.append("%s: %s" % [_against_target(result), "met." if result.target_met else "missed. " + _what_would_help(parts, result.measure)])
	return lines


## "Game: 60 fps (target: 60 or more)".
static func _against_target(result: Dictionary) -> String:
	var m: Dictionary = MEASURES[result.measure]
	return "%s: %d%s (target: %d%s)" % [m.name, result.value, m.unit, result.target, " or more" if m.more_is_better else m.unit + " or less"]


## The part that holds a build's measure back the most.
static func _what_would_help(parts: Array, what: String) -> String:
	if what == "fps":
		return "The CPU holds it back." if bottleneck(parts) == "cpu" else "The graphics card holds it back."
	if int(Compatibility.of_type(parts, "ram").get("gb", 0)) < EXPORT_RAM_GB:
		return "Too little memory slows it down."
	# The CPU counts for the most, until there's no faster one to pick.
	return "A faster graphics card would help." if Compatibility.of_type(parts, "cpu").get("tier", "") == "high" else "A faster CPU would help the most."
