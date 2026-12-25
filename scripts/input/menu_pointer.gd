extends Node3D
## The menus' one pointer (VR rule 5): the mouse on a laptop, a ray from the
## right controller in the headset. It aims at MenuScreen3D quads and passes
## moves, clicks and scrolls to their UI. Nothing else knows which is in use.
##
## Headset: point with the right controller, pull the trigger to click, push
## the thumbstick up or down to scroll. A thin blue ray shows where it points;
## it goes away while the hand is on a part, because the trigger is for the
## part then (vr_grabber.gd).

const VRGrabber := preload("res://scripts/input/vr_grabber.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const Vibration := preload("res://scripts/input/vibration.gd")

## The camera the mouse looks through (laptop).
@export var camera: Camera3D
## The controller that points (headset). Left empty on a laptop.
@export var hand: XRController3D
## How far the pointer reaches (meters).
@export var reach := 6.0
## Controller actions that click.
@export var click_actions: PackedStringArray = ["trigger_click", "select_button"]

var in_vr := false
var _screen = null
var _pixel := Vector2(-1, -1)
var _ray: MeshInstance3D
var _scroll_cooldown := 0.0
## The screen the button went down on, until it comes up again.
var _pressed_screen = null


func _ready() -> void:
	_ray = MeshInstance3D.new()
	_ray.name = "Ray"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.002
	mesh.bottom_radius = 0.002
	mesh.height = 1.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# The menus' blue, so the thin ray shows on their dark panels.
	mat.albedo_color = MenuTheme.ACCENT
	mesh.material = mat
	_ray.mesh = mesh
	_ray.visible = false
	add_child(_ray)


## Switches to the controller (headset) or the mouse (laptop).
func use_vr(on: bool) -> void:
	_vr_wanted = on
	in_vr = on and hand != null
	_ray.visible = in_vr
	if in_vr and not hand.button_pressed.is_connected(_on_hand_pressed):
		hand.button_pressed.connect(_on_hand_pressed)
		hand.button_released.connect(_on_hand_released)


## Points with another controller (Settings: the menu pointer's hand). The
## old one stops clicking.
func set_hand(new_hand: XRController3D) -> void:
	if new_hand == hand:
		return
	if hand and hand.button_pressed.is_connected(_on_hand_pressed):
		hand.button_pressed.disconnect(_on_hand_pressed)
		hand.button_released.disconnect(_on_hand_released)
	hand = new_hand
	if hand:
		hand.pose = &"aim"
	use_vr(_vr_wanted)


## What use_vr() was last asked for, kept for set_hand().
var _vr_wanted := false


func _physics_process(delta: float) -> void:
	if not in_vr:
		return
	var grabber := _grabber()
	_ray.visible = grabber == null or not grabber.wants(hand)
	if not _ray.visible:
		_aim({})
		return
	var from := hand.global_position
	var forward := -hand.global_transform.basis.z
	var hit := _cast(from, forward)
	var length := reach
	if hit:
		length = from.distance_to(hit.position)
	_ray.global_transform = _ray_transform(from, forward, length)
	_aim(hit)
	_scroll_cooldown = maxf(0.0, _scroll_cooldown - delta)
	var stick := hand.get_vector2("primary")
	if absf(stick.y) > 0.6 and _scroll_cooldown == 0.0 and _screen:
		_screen.pointer_scroll(_pixel, -1 if stick.y > 0 else 1)
		_scroll_cooldown = 0.12


func _unhandled_input(event: InputEvent) -> void:
	if in_vr or camera == null:
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var from := camera.project_ray_origin(event.position)
		_aim(_cast(from, camera.project_ray_normal(event.position)))
		if event is InputEventMouseButton and _screen:
			_screen.pointer_button(_pixel, event.pressed, event.button_index)


## Points at whatever `hit` is: tells the screen under it, and the one it left.
func _aim(hit: Dictionary) -> void:
	var screen = hit.collider.get_meta("menu_screen") if hit and hit.collider.has_meta("menu_screen") else null
	if screen != _screen and _screen:
		_screen.pointer_exit()
	_screen = screen
	if _screen:
		_pixel = _screen.world_to_pixel(hit.position)
		_screen.pointer_move(_pixel)
	if in_vr:
		_feel_for_buttons()


## The button the ray is on (its instance id, 0 for none).
var _on_button := 0


## A faint tick as the ray lands on a button that can be pressed. No sound:
## sweeping over a page of tiles would rattle.
func _feel_for_buttons() -> void:
	var button := _screen.viewport.gui_get_hovered_control() as BaseButton if _screen else null
	var on := button.get_instance_id() if button and not button.disabled else 0
	if on != 0 and on != _on_button:
		Vibration.feel(hand, Vibration.MENU)
	_on_button = on


## The ray mesh is a 1 m cylinder along its y axis: stretch y to `length` along
## `forward`, starting at `from`.
static func _ray_transform(from: Vector3, forward: Vector3, length: float) -> Transform3D:
	var y := forward.normalized()
	var x := y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x, y * length, z), from + y * length / 2.0)


func _cast(from: Vector3, direction: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * reach)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _on_hand_pressed(action: String) -> void:
	if not action in click_actions or _screen == null:
		return
	var grabber := _grabber()
	if grabber and grabber.takes(hand, action):
		return
	_pressed_screen = _screen
	_screen.pointer_button(_pixel, true)


## Only a press that went down on a screen comes up on it. Let go anywhere
## else, it comes up off the screen's edge, so nothing is clicked.
func _on_hand_released(action: String) -> void:
	if not action in click_actions or not is_instance_valid(_pressed_screen):
		return
	_pressed_screen.pointer_button(_pixel if _pressed_screen == _screen else Vector2(-100, -100), false)
	_pressed_screen = null


## True when this controller is pointing at a screen, so its trigger is a click.
func is_on_screen(controller: XRController3D) -> bool:
	return in_vr and controller == hand and _screen != null


## The grab layer working this hand, or null (the menu room has none).
func _grabber() -> Node:
	for g in get_tree().get_nodes_in_group(VRGrabber.GROUP):
		if hand in [g.left_hand, g.right_hand]:
			return g
	return null


## Clicks a point on a screen, as the pointer would (tests and scripted demos).
func click_world(point: Vector3) -> bool:
	_aim(_cast(point + Vector3(0, 0, 0.5), Vector3(0, 0, -1)))
	if _screen == null:
		return false
	_screen.pointer_button(_pixel, true)
	_screen.pointer_button(_pixel, false)
	return true
