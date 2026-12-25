extends StaticBody3D
## Something in the room the player presses with a finger: the power strip's
## switch, the keyboard's Enter key. The same three ways as the Back to menu
## plate (scripts/ui/back_button.gd), without a plate of its own:
## - laptop: click it, or press `key` if it has one (the real Enter key)
## - headset: touch it with a controller and pull the trigger

signal pressed

const POKE_REACH := 0.1
const POKE_ACTIONS: PackedStringArray = ["trigger_click", "grip_click"]

## The size of what can be clicked (meters).
@export var size := Vector3(0.05, 0.04, 0.05)
## An input action that presses it too, on a laptop ("" for none).
@export var key := &""

## Off, it takes no presses.
var listening := true
var _camera: Camera3D
var _grabber: Node


func _ready() -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	add_child(shape)


## `room` is the scene's room (scripts/room.gd).
func setup(room: Node) -> void:
	_camera = room.camera
	if room.in_vr:
		_grabber = room.vr_grabber
		for hand in [_grabber.left_hand, _grabber.right_hand]:
			hand.button_pressed.connect(_on_hand_pressed.bind(hand))


func press() -> void:
	if listening:
		pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not listening:
		return
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and is_under(event.position)
	if clicked or (key != &"" and event.is_action_pressed(key) and not event.is_echo()):
		get_viewport().set_input_as_handled()
		press()


## True when a place on a laptop's window points at it.
func is_under(screen_pos: Vector2) -> bool:
	if _camera == null or not is_inside_tree():
		return false
	var from := _camera.project_ray_origin(screen_pos)
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from + _camera.project_ray_normal(screen_pos) * 5.0))
	return not hit.is_empty() and hit.collider == self


func _on_hand_pressed(action: String, hand: Node3D) -> void:
	if action in POKE_ACTIONS and hand.global_position.distance_to(global_position) <= POKE_REACH and not _grabber.takes(hand, action):
		press()
