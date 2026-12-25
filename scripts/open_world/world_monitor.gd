extends "res://scripts/parts/monitor_screen.gd"
## Open World's desk monitor: a monitor whose start-up can be cut short. A
## mission's PC only ever starts once, at the end. Here the player can pull a
## part out while the start-up lines are still coming, and what the monitor
## shows then must stay: a dead PC doesn't reach the desktop a second later.

## Counts what's been put on the screen; a start-up that isn't the newest
## thing on it any more stops.
var _showing := 0


func show_desktop(new_title: String, new_lines: PackedStringArray) -> void:
	_showing += 1
	is_booting = false
	super(new_title, new_lines)


func show_message(message_lines: PackedStringArray) -> void:
	_showing += 1
	is_booting = false
	super(message_lines)


func turn_off() -> void:
	_showing += 1
	is_booting = false
	is_on = false
	visible = false


func play_boot(boot_lines: PackedStringArray) -> void:
	_showing += 1
	var mine := _showing
	is_on = true
	is_booting = true
	visible = true
	_style.bg_color = BOOT_COLOR
	_tell(&"boot_started", [self])
	var shown := PackedStringArray()
	for i in boot_lines.size() - 1:
		shown.append(boot_lines[i])
		show_text("", shown)
		_tell(&"boot_line_shown", [i, boot_lines.size()])
		if line_seconds > 0.0:
			await get_tree().create_timer(line_seconds).timeout
			if not is_inside_tree() or _showing != mine:
				return
	if not boot_lines.is_empty():
		show_desktop(boot_lines[boot_lines.size() - 1], PackedStringArray())
		_tell(&"boot_line_shown", [boot_lines.size() - 1, boot_lines.size()])
	is_booting = false
	boot_finished.emit()


## Emits one of the missions' monitor signals, if it has it: the sounds of a PC
## starting listen to them.
func _tell(what: StringName, about := []) -> void:
	if has_signal(what):
		callv(&"emit_signal", [what] + about)
