extends "res://scripts/model_visual.gd"
## The workshop desk: the OCS VR team's ESD workbench (models/ocs/desk), whose
## top slides up and down on telescoping legs.
##
## This node stands on the floor. `height` is how far the worktop is above it:
## setting it slides the model's `desk_top` (worktop, mat, inner legs) while
## `desk_base` (feet, outer legs) stays put. room.gd moves this node and the
## floor together for the Desk height setting, so the worktop itself never
## leaves Room.TABLE_TOP, where every mission puts its parts.

## The worktop's height in the model as exported (meters).
const MODEL_TOP := 0.74
## The anti-static mat lies this far above the worktop (meters). The top is
## slid down by it and a millimetre more, so the mat sits just under `height`,
## where parts rest: nothing sinks into it or flickers against it.
const MAT := 0.002
const GAP := 0.001
## How far the legs go (meters): the worktop from 72 to 110 cm.
const MIN_TOP := 0.72
const MAX_TOP := 1.1

## The worktop's height above this node (meters).
@export var height := 0.9:
	set(value):
		height = clampf(value, MIN_TOP, MAX_TOP)
		_slide_top()


func _ready() -> void:
	super._ready()
	# The monitor riser would stand in the middle of the missions' parts.
	for riser in find_children("*riser*", "", true, false):
		if riser is Node3D:
			riser.visible = false
	_slide_top()


## The model's moving part (worktop, mat and inner legs), or null.
func top() -> Node3D:
	return find_child("desk_top", true, false) as Node3D


func _slide_top() -> void:
	var moving := top()
	if moving:
		moving.position.y = height - MODEL_TOP - MAT - GAP
