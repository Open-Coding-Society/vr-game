extends "res://scripts/ui/info_panel.gd"
## The picture on a monitor: an InfoPanel the size of the screen, laid over
## it. The screen is off (hidden) until something turns it on.
##
## A mission with "on_complete": "boot" in data/modules.json calls play_boot()
## when its last slot is filled. The mission's "boot_lines" then come up one
## after another, as on a PC that has just been switched on, and the last of
## them is what the screen is left showing: the desktop.
##
## A mission's registry entry can also give "monitor" text: what the screen
## shows from the start (a PC that is already on), and what it shows once a
## status light comes on (link_light), e.g. "Connected" when the network link
## is up. The mission script hands that text over; the light listens to its
## slots, so none of it needs code of its own.

## A boot has begun (the screen goes dark and the first line comes up). The
## Sfx autoload plays the PC starting up and its fans on it.
signal boot_started(screen)
## The boot lines have all been shown.
signal boot_finished

const BOOT_COLOR := Color(0.02, 0.02, 0.03)
const DESKTOP_COLOR := Color(0.09, 0.3, 0.52)

## Seconds each boot line stays up before the next one. Tests set 0.
@export var line_seconds := 0.9
## A status light (scripts/parts/link_light.gd) to watch. When it comes on,
## the screen shows linked_title and linked_lines.
@export var link_light: NodePath

## Set by the mission from the registry's "monitor" text.
var linked_title := ""
var linked_lines: PackedStringArray = []

var is_on := false
var is_booting := false

## The OCS monitor model's own screen surface (models/ocs/ocs_monitor's
## ocs_monitor_screen), when this screen's monitor has one: the picture is
## shown on it, so it sits exactly on the model's glass. Null with no model.
var model_screen: MeshInstance3D
var _model_on: StandardMaterial3D


func _ready() -> void:
	model_screen = _find_model_screen()
	if model_screen:
		# The picture takes the model screen's size, so its text fits it.
		var extent := model_screen.get_aabb().size * model_screen.global_transform.basis.get_scale()
		var dims := [extent.x, extent.y, extent.z]
		dims.sort()
		size = Vector2(dims[2], dims[1])
	super._ready()
	# A screen, not a floating panel: square corners, no border.
	_style.set_border_width_all(0)
	_style.set_corner_radius_all(0)
	if model_screen:
		get_node("Screen").visible = false
		_model_on = StandardMaterial3D.new()
		_model_on.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_model_on.albedo_texture = _viewport.get_texture()
		visibility_changed.connect(_show_on_model)
	visible = false
	_show_on_model()
	var light := get_node_or_null(link_light)
	if light and light.has_signal("lit"):
		light.lit.connect(func() -> void: show_desktop(linked_title, linked_lines))


## The OCS monitor's screen surface next to this screen (in the same monitor
## node), or null.
func _find_model_screen() -> MeshInstance3D:
	var monitor := get_parent()
	return monitor.find_child("ocs_monitor_screen", true, false) as MeshInstance3D if monitor else null


## On: the model's screen shows this screen's picture. Off: its own dark glass.
func _show_on_model() -> void:
	if model_screen:
		model_screen.material_override = _model_on if visible else null


## A screen has its own look (desktop blue, boot black), not the menus' glass.
func uses_glass() -> bool:
	return false


## Turns the screen on with the desktop's colour and this text.
func show_desktop(new_title: String, new_lines: PackedStringArray) -> void:
	is_on = true
	visible = true
	_style.bg_color = DESKTOP_COLOR
	show_text(new_title, new_lines)


## Shows plain lines on a dark screen, as a PC does when it can't start:
## e.g. why the build won't boot.
func show_message(message_lines: PackedStringArray) -> void:
	is_on = true
	visible = true
	_style.bg_color = BOOT_COLOR
	show_text("", message_lines)


## Plays a start-up: every line but the last comes up in turn on a dark
## screen, then the last line is shown as the desktop.
func play_boot(boot_lines: PackedStringArray) -> void:
	is_on = true
	is_booting = true
	visible = true
	_style.bg_color = BOOT_COLOR
	boot_started.emit(self)
	var shown := PackedStringArray()
	for i in boot_lines.size() - 1:
		shown.append(boot_lines[i])
		show_text("", shown)
		if line_seconds > 0.0:
			await get_tree().create_timer(line_seconds).timeout
			if not is_inside_tree():
				# The scene was left mid-boot: nothing more to show.
				is_booting = false
				return
	if not boot_lines.is_empty():
		show_desktop(boot_lines[boot_lines.size() - 1], PackedStringArray())
	is_booting = false
	boot_finished.emit()
