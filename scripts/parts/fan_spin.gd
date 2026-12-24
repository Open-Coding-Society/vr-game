extends Node
## Turns the fans of a PC that is on: they speed up as it starts and slow down
## when it goes off. With Reduce motion on they stay still.
##
##   FanSpin.start(node)   the PC under `node` came on
##   FanSpin.stop(node)    it went off
##
## `node` can be a whole mission: a part that only lies on the desk or the shelf
## has no power, so its fan doesn't turn (is_powered).
##
## A fan's mesh has its origin at the model's origin, so turning the node would
## swing it round the whole part. Each one turns round its own hub instead, which
## the import wrote down (tools/model_import.gd), about its box's thinnest side.
## Only the pieces in FANS are one rotor and nothing else. Others have their
## frame, or several fans, in the same mesh: they stay still.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const GrabbablePart := preload("res://scripts/grabbable_part.gd")

const FANS := ["cooler_*_fan_rotor", "cooler_starter_fan", "gpu_*_fan_1", "gpu_*_fan_2", "gpu_starter_fan",
	"psu_*_fan", "case_fan_rear", "pc_tower_fan_rear"]
## The most that turn at once in one PC.
const MOST := 5
## A quiet fan's speed (turns a second). Seven blades any faster than this
## seem to stand still or go backwards at 60 pictures a second.
const TURNS_PER_S := 3.0
## How long it takes to reach that speed, or to stop (seconds).
const SPIN_UP_S := 1.5

const NODE_NAME := "FanSpin"

## The fans turning: [{mesh, rest, hub, axis}].
var fans: Array = []
var is_on := false
## How fast they turn now, from 0 to 1.
var _speed := 0.0
var _angle := 0.0


static func start(node: Node) -> void:
	stop(node)
	if MenuTheme.reduce_motion:
		return
	var spin: Node = node.get_node_or_null(NODE_NAME)
	if spin == null:
		spin = new()
		spin.name = NODE_NAME
		node.add_child(spin)
	spin._begin(fans_in(node).slice(0, MOST))


static func stop(node: Node) -> void:
	var spin := node.get_node_or_null(NODE_NAME)
	if spin:
		spin.is_on = false


## Every fan under `node` that can turn and has power.
static func fans_in(node: Node) -> Array:
	return node.find_children("*_fan*", "MeshInstance3D", true, false).filter(func(piece: Node) -> bool:
		return FANS.any(func(pattern: String) -> bool: return String(piece.name).match(pattern)) \
			and piece.is_visible_in_tree() and is_powered(piece, node))


## False for a piece of a part that isn't in its slot. `node` itself is on,
## whatever it is.
static func is_powered(piece: Node, node: Node) -> bool:
	while piece != null and piece != node:
		if piece is GrabbablePart and not piece.is_installed:
			return false
		piece = piece.get_parent()
	return true


func _begin(found: Array) -> void:
	is_on = true
	_angle = 0.0
	fans = found.map(func(mesh: MeshInstance3D) -> Dictionary:
		var size := mesh.get_aabb().size
		var axis := Vector3.ZERO
		axis[size.min_axis_index()] = 1.0
		return {"mesh": mesh, "rest": mesh.transform, "hub": mesh.get_meta("hub", mesh.get_aabb().get_center()), "axis": axis})
	set_process(not fans.is_empty())


func _process(delta: float) -> void:
	_speed = move_toward(_speed, 1.0 if is_on else 0.0, delta / SPIN_UP_S)
	turn_to(_angle + _speed * TURNS_PER_S * TAU * delta)
	if _speed == 0.0:
		set_process(false)


## Puts every fan at this angle from where it was when it started.
func turn_to(angle: float) -> void:
	_angle = fmod(angle, TAU)
	for fan in fans:
		if is_instance_valid(fan.mesh):
			var turned := Basis(fan.axis, _angle)
			fan.mesh.transform = fan.rest * Transform3D(turned, fan.hub - turned * fan.hub)
