extends "res://scripts/ui/back_button.gd"
## The "I'm stuck" button beside every mission's instruction panel: each
## press asks the mission for a hint (scripts/missions/stuck_hints.gd). It's
## the Back to menu button's plate with its own words, so it looks the same.
##
## Ways to press it, so the laptop and the headset both work (VR rule 5):
## - laptop: click it with the mouse, or press H
## - headset: point a controller at it and pull the trigger (the plate lights
##   up while a controller points at it), touch it and pull the trigger, or
##   press A or X on either controller
##
## Like the Back button it only emits `pressed`; the mission decides what a
## hint is (scripts/missions/mission.gd, ask_hint()).

const PressButton := preload("res://scripts/input/press_button.gd")

## The plate's words.
const TEXT := "I'm stuck"
## Controller actions that press it from anywhere.
const HINT_ACTIONS: PackedStringArray = ["ax_button"]
## The laptop key that presses it.
const HINT_KEY := KEY_H
## How far a controller can point at it from (meters).
const AIM_REACH := 3.0

## True while a controller or the mouse points at the plate.
var hovered := false

var _plate_material: StandardMaterial3D


func _ready() -> void:
	super._ready()
	($Label as Label3D).text = TEXT
	# The plate's mesh and material are its own (made in super._ready()).
	_plate_material = ($Plate as MeshInstance3D).mesh.material
	set_physics_process(false)


func setup(new_camera: Camera3D, new_hands: Array, new_grabber: Node = null) -> void:
	super.setup(new_camera, new_hands, new_grabber)
	# Pointing only needs checking in the headset: one short ray per hand.
	set_physics_process(not hands.is_empty())


func _physics_process(_delta: float) -> void:
	var aimed := false
	for hand in hands:
		aimed = aimed or aimed_at_by(hand)
	_set_hovered(aimed)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == HINT_KEY:
		get_viewport().set_input_as_handled()
		press()
	elif event is InputEventMouseMotion:
		_set_hovered(is_under(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_under(event.position):
			get_viewport().set_input_as_handled()
			press()


func _on_hand_pressed(action: String, hand: XRController3D) -> void:
	if action in HINT_ACTIONS:
		press()
	elif grabber and grabber.takes(hand, action):
		return
	elif get_tree().get_nodes_in_group(PressButton.GROUP).any(func(button) -> bool: return button.is_on(hand)):
		return  # on the power button, which stands close by in one mission
	elif action in POKE_ACTIONS and (hand.global_position.distance_to(global_position) <= POKE_REACH or aimed_at_by(hand)):
		press()


## True when a controller's pointing ray (its aim pose, the way the menus'
## pointer points) hits the plate.
func aimed_at_by(hand: XRController3D) -> bool:
	if hand == null or not is_inside_tree() or not hand.is_inside_tree():
		return false
	var aim := hand.global_transform
	var tracker := XRServer.get_tracker(hand.tracker) as XRPositionalTracker
	var pose := tracker.get_pose(&"aim") if tracker else null
	if pose and pose.has_tracking_data:
		var origin := hand.get_parent() as Node3D
		aim = (origin.global_transform if origin else Transform3D()) * pose.get_adjusted_transform()
	return aimed_at_from(aim.origin, -aim.basis.z)


## True when a ray from `from` along `direction` hits the plate first.
func aimed_at_from(from: Vector3, direction: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var query := PhysicsRayQueryParameters3D.create(from, from + direction.normalized() * AIM_REACH)
	query.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider == _body


## How far a point is from the plate (meters).
func gap_to(point: Vector3) -> float:
	var half := Vector3(SIZE.x, SIZE.y, 0.0) / 2.0
	return (global_transform * to_local(point).clamp(-half, half)).distance_to(point)


func _set_hovered(on: bool) -> void:
	if on == hovered:
		return
	hovered = on
	if _plate_material:
		_plate_material.albedo_color = MenuTheme.CARD_HOVER if on else MenuTheme.CARD
	scale = Vector3.ONE * (MenuTheme.HOVER_SCALE if on and not MenuTheme.reduce_motion else 1.0)
