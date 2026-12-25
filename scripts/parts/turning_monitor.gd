extends Node3D
## A monitor with its back to the player, so they can see the power socket
## there and plug the cable in. Once the cable is in, the monitor turns round
## to face them and they can watch the PC start (Plug in power and watch it
## boot). The plug stays in its socket and turns with it.
##
## A straight wire from the back of a turned monitor would run through its
## screen. So from the turn on, the player's cable ends at CableOut, behind
## the foot, and Tail (a short cable of its own) goes up from there to the plug.

const SnapZone := preload("res://scripts/snap_zone.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

## How long the turn takes (seconds). None with Reduce motion on.
const TURN_S := 0.9

## The socket that starts the turn, where a cable's wire goes in behind the
## foot, and the short cable from there up to the plug.
@export var socket: NodePath = ^"PowerIn"
@export var cable_out: NodePath = ^"CableOut"
@export var tail: NodePath = ^"PowerTail"

@onready var _socket: SnapZone = get_node(socket)
@onready var _tail: Node3D = get_node(tail)

var is_turned := false


func _ready() -> void:
	_tail.visible = false
	_socket.snapped.connect(_on_plugged)


func _on_plugged(_zone: SnapZone, plug: Node3D) -> void:
	if is_turned:
		return
	is_turned = true
	_tail.visible = true
	plug.get_parent().lead_out(plug, get_node(cable_out))
	var from := rotation.y
	var turn := func(angle: float) -> void:
		rotation.y = angle
		plug.global_transform = _socket.snap_transform()
	var seconds := MenuTheme.motion(TURN_S)
	if seconds <= 0.0:
		turn.call(from + PI)
	else:
		var tween := create_tween()
		tween.tween_method(turn, from, from + PI, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
