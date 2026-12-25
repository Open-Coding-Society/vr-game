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
## is up, or "fault" lines for a PC that can't start. The mission script hands that text over; the light listens to its
## slots, so none of it needs code of its own.
##
## A slot can also change the screen when its part goes in, with a "screen"
## field in the registry (Diagnose a failure, Execute a task):
## - a list of text: those lines on a dark screen, as a PC that can't start;
## - "off": the screen goes dark;
## - a picture's path (res://...): the picture fills the screen, and the part
##   that brought it (the photo's file) isn't in front of it any more.

## The PC has just come on: its fans start. The Sfx autoload plays the start-up
## from `screen`.
signal boot_started(screen)
## A boot line came up: which one (from 0) and how many there are, the desktop
## last. The first is the start-up test, when a healthy PC gives one short beep.
signal boot_line_shown(index: int, total: int)
## The boot lines have all been shown.
signal boot_finished
## The PC's little speaker, outside a boot: SHORT_BEEP (one: the start-up test
## passed) or LONG_BEEPS (three: it failed). The panel always says it too.
signal beeped(kind: StringName)

const SHORT_BEEP := &"short"
const LONG_BEEPS := &"long"
const BEEPS := [SHORT_BEEP, LONG_BEEPS]

const PartLights := preload("res://scripts/parts/part_lights.gd")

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

## The picture on the screen, or null.
var picture: Texture2D = null

var is_on := false
var is_booting := false

## The OCS monitor model's own screen surface (models/ocs/ocs_monitor's
## ocs_monitor_screen), when this screen's monitor has one: the picture is
## shown on it, so it sits exactly on the model's glass. Null with no model.
var model_screen: MeshInstance3D
var _model_on: StandardMaterial3D
var _picture_rect: TextureRect
var _page: Control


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
	# The mission has read its registry entry once it is ready.
	if owner and "config" in owner:
		owner.ready.connect(_follow_slots)


## Watches the mission's slots that say what the screen shows.
func _follow_slots() -> void:
	var slots: Dictionary = owner.config.get("slots", {})
	for path in slots:
		var slot := owner.get_node_or_null(path)
		if slot and slots[path].has("screen"):
			slot.snapped.connect(func(_zone, part) -> void: _show_for_slot(slots[path].screen, part))
		if slot and slots[path].has("beeps"):
			slot.snapped.connect(func(_zone, _part) -> void: beep(StringName(slots[path].beeps)))


func _show_for_slot(what, part: Node3D) -> void:
	if typeof(what) == TYPE_ARRAY:
		show_message(PackedStringArray(what))
	elif what == "off":
		turn_off()
	else:
		show_picture(load(what) as Texture2D)
		part.visible = false


## The OCS monitor's screen surface next to this screen (in the same monitor
## node), or null.
func _find_model_screen() -> MeshInstance3D:
	var monitor := get_parent()
	return monitor.find_child("ocs_monitor_screen", true, false) as MeshInstance3D if monitor else null


## On: the model's screen shows this screen's picture. Off: its own dark glass.
## The monitor's own little light goes with it.
func _show_on_model() -> void:
	if model_screen:
		model_screen.material_override = _model_on if visible else null
		if visible:
			PartLights.on(get_parent())
		else:
			PartLights.off(get_parent())


## A screen has its own look (desktop blue, boot black), not the menus' glass.
func uses_glass() -> bool:
	return false


## The PC beeps: `kind` is one of BEEPS.
func beep(kind: StringName) -> void:
	beeped.emit(kind)


## Turns the screen off: the monitor's own dark glass.
func turn_off() -> void:
	is_on = false
	visible = false


## Fills the screen with a picture (an opened photo).
func show_picture(new_picture: Texture2D) -> void:
	if _picture_rect == null:
		_picture_rect = TextureRect.new()
		_picture_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_picture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_picture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_viewport.add_child(_picture_rect)
	_set_picture(new_picture)
	is_on = true
	visible = true


## Fills the screen with a page of a script's own (the web page in the game's
## ending), until something else is shown.
func show_page(page: Control) -> void:
	_set_picture(null)
	_page = page
	if page.get_parent() == null:
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		_viewport.add_child(page)
	page.visible = true
	is_on = true
	visible = true


func _set_picture(new_picture: Texture2D) -> void:
	picture = new_picture
	if _page:
		_page.visible = false
	if _picture_rect:
		_picture_rect.texture = new_picture
		_picture_rect.visible = new_picture != null


## Turns the screen on with the desktop's colour and this text.
func show_desktop(new_title: String, new_lines: PackedStringArray) -> void:
	_set_picture(null)
	is_on = true
	visible = true
	_style.bg_color = DESKTOP_COLOR
	show_text(new_title, new_lines)


## Shows plain lines on a dark screen, as a PC does when it can't start:
## e.g. why the build won't boot.
func show_message(message_lines: PackedStringArray) -> void:
	_set_picture(null)
	is_on = true
	visible = true
	_style.bg_color = BOOT_COLOR
	show_text("", message_lines)


## Plays a start-up: every line but the last comes up in turn on a dark
## screen, then the last line is shown as the desktop.
func play_boot(boot_lines: PackedStringArray) -> void:
	_set_picture(null)
	is_on = true
	is_booting = true
	visible = true
	_style.bg_color = BOOT_COLOR
	boot_started.emit(self)
	var shown := PackedStringArray()
	for i in boot_lines.size() - 1:
		shown.append(boot_lines[i])
		show_text("", shown)
		boot_line_shown.emit(i, boot_lines.size())
		if line_seconds > 0.0:
			await get_tree().create_timer(line_seconds).timeout
			if not is_inside_tree():
				# The scene was left mid-boot: nothing more to show.
				is_booting = false
				return
	if not boot_lines.is_empty():
		show_desktop(boot_lines[boot_lines.size() - 1], PackedStringArray())
		boot_line_shown.emit(boot_lines.size() - 1, boot_lines.size())
	is_booting = false
	boot_finished.emit()
