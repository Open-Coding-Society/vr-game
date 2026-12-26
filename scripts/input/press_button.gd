extends Node
## Lets the player press a power button themselves. The finger on the desk does
## it too, but a red button is there to be clicked or touched. mission.gd adds
## one for each slot that takes a finger.
##
## Three ways to press it, so the laptop and the headset both work (VR rule 5):
## - laptop: click the button or its word
## - headset: touch it with an empty hand, once everything it waits for is in
## - headset: pull the trigger with a controller on it, which also tells the
##   player what's missing when it's too early
##
## It only emits `pressed`; the mission says what that does.

const GrabbablePart := preload("res://scripts/grabbable_part.gd")
const SnapZone := preload("res://scripts/snap_zone.gd")
const Vibration := preload("res://scripts/input/vibration.gd")

signal pressed

## Every power button, so another button near one can leave it the trigger.
const GROUP := &"press_buttons"

## How close (meters) a hand must come to the button to press it, and how close
## for the trigger. It must go this far away again before the next touch.
const TOUCH := 0.04
const TRIGGER_REACH := 0.08
const TOUCH_AWAY := 0.12
## Something this much nearer to the eye than the button is in front of it
## (meters), so a click there isn't for the button.
const IN_FRONT := 0.04

var _zone: SnapZone
## The camera the mouse looks through, the controllers (none on a laptop) and
## the grab layer in use, from room.gd.
var _camera: Camera3D
var _hands: Array = []
var _grabber: Node
## The hands that are away from the button and empty: their next touch counts.
var _ready_hands := {}


func setup(zone: SnapZone, camera: Camera3D, hands: Array, grabber: Node) -> void:
	add_to_group(GROUP)
	_zone = zone
	_camera = camera
	_hands = hands.filter(func(hand) -> bool: return hand != null)
	_grabber = grabber
	set_physics_process(not _hands.is_empty())
	set_process_unhandled_input(_hands.is_empty())
	for hand in _hands:
		hand.button_pressed.connect(_on_hand_pressed.bind(hand))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and is_under(event.position):
		get_viewport().set_input_as_handled()
		pressed.emit()


## True when a screen position points at the button or its word, with nothing in
## front. Looked up at the button's own height: the slot's box reaches up over
## it, and the parts behind are seen through that.
func is_under(screen_pos: Vector2) -> bool:
	if _camera == null or _grabber.held:
		return false
	var origin := _camera.project_ray_origin(screen_pos)
	var direction := _camera.project_ray_normal(screen_pos)
	var at = Plane(Vector3.UP, place().y).intersects_ray(origin, direction)
	if at == null or _zone.gap_to(at) > 0.0:
		return false
	var query := PhysicsRayQueryParameters3D.create(origin, at)
	var hit := _camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or (hit.position.distance_to(at) <= IN_FRONT and not hit.collider is GrabbablePart)


func _physics_process(_delta: float) -> void:
	for hand in _hands:
		var far: float = hand.global_position.distance_to(place())
		if _grabber.held or far > TOUCH_AWAY:
			# A hand that has just put a part in next to the button isn't pressing
			# it: it has to come back, empty.
			_ready_hands[hand] = not _grabber.held
		elif far <= TOUCH and _ready_hands.get(hand, false) and hand.get_has_tracking_data():
			_ready_hands[hand] = false
			if _zone.is_unlocked():
				_press_with(hand)


func _on_hand_pressed(action: String, hand: XRController3D) -> void:
	if action == "trigger_click" and is_on(hand) and not _grabber.takes(hand, action):
		_press_with(hand)


## True while a controller is on the button: its trigger is for the button.
func is_on(hand: Node3D) -> bool:
	return hand.global_position.distance_to(place()) <= TRIGGER_REACH


func _press_with(hand: XRController3D) -> void:
	Vibration.feel(hand, Vibration.GRAB)
	pressed.emit()


## Where the button is.
func place() -> Vector3:
	return _zone.snap_transform().origin
