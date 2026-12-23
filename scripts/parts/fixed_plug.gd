extends Node3D
## A plug that is already in its port and stays there: one end of a cable an
## earlier mission put in (Plug in power and watch it boot, Connect to the
## network). It stands in the port the way a player's plug does, +Y out of the
## port, and wears the same OCS plug (scripts/parts/cable.gd's PLUG_LOOKS). The
## cable names it as its fixed end.

const Cable := preload("res://scripts/parts/cable.gd")

## The kind of plug, one of PLUG_LOOKS: "hdmi", "usb", "power_plug"...
@export var part_type: StringName = &"hdmi"


func _ready() -> void:
	var look: Array = Cable.PLUG_LOOKS.get(String(part_type), [])
	if look.is_empty() or not Cable.put_plug(self, look[0], look[1]):
		push_error('%s: no plug looks like "%s"' % [name, part_type])
