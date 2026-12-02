extends Node3D
## The room every mission happens in: light, floor, the work table, the
## standing camera and the grab layer. Missions instance this scene and put
## their own parts and slots on the table.
##
## Two ways in, picked once at start: in a Quest headset (OpenXR is running)
## the player stands at the XROrigin3D and grabs with the controllers
## (VRGrabber); on a laptop the fixed Camera3D and the mouse (MouseGrabber) are
## used. Either way `grabber` has the same signals, so missions don't care.

const MouseGrabber := preload("res://scripts/input/mouse_grabber.gd")
const VRGrabber := preload("res://scripts/input/vr_grabber.gd")
const BackButton := preload("res://scripts/ui/back_button.gd")
const Passthrough := preload("res://scripts/passthrough.gd")

## Standing eye height for the laptop camera (meters). VR rule 2; replace with
## the comfortable height measured in step 0.
const EYE_HEIGHT := 1.6
## Height of the table top (meters). The table mesh is 0.05 m thick at 0.875.
const TABLE_TOP := 0.9

## Settings, Comfort "seated": the headset player sits, so the room is set
## this much lower around them (meters): the desk comes down to a seated
## reach. The laptop's camera doesn't change.
const SEATED_LOWER := 0.2

## Settings, Desk height: how high the desk is above the headset player's
## real floor (meters) when nothing is chosen. 90 cm is where it has always been.
const DEFAULT_DESK_HEIGHT := 0.9

## Where the camera looks: the middle of the work area on the table.
@export var focus := Vector3(0, TABLE_TOP, -0.1)

@onready var camera: Camera3D = $Camera3D
@onready var mouse_grabber: MouseGrabber = $MouseGrabber
@onready var vr_grabber: VRGrabber = $VRGrabber
@onready var xr_origin: XROrigin3D = $XROrigin3D
## The "Back to menu" button (scripts/ui/back_button.gd). Missions connect to
## its `pressed` signal.
@onready var back_button: BackButton = $BackButton

## The grab layer in use: vr_grabber in the headset, mouse_grabber on a laptop.
## Missions connect to its part_grabbed signal.
var grabber: Node
## True when the game is running in a headset.
var in_vr := false


func _ready() -> void:
	# Placed and aimed once, then never moved by the game (VR rule 6).
	camera.position.y = EYE_HEIGHT
	camera.look_at(focus)
	mouse_grabber.camera = camera
	var xr := XRServer.find_interface("OpenXR")
	in_vr = xr != null and xr.is_initialized()
	if in_vr:
		# The headset sets the frame rate, so the window's vsync must not hold it back.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		get_viewport().use_xr = true
		$XROrigin3D/XRCamera3D.make_current()
		mouse_grabber.set_process_unhandled_input(false)
		grabber = vr_grabber
	else:
		camera.make_current()
		xr_origin.visible = false
		vr_grabber.set_physics_process(false)
		grabber = mouse_grabber
	apply_comfort()
	apply_background()
	back_button.setup(camera, [$XROrigin3D/LeftHand, $XROrigin3D/RightHand] if in_vr else [])
	back_button.face(camera.global_position)


## Applies the Background setting (scripts/passthrough.gd): in the headset,
## the real room through its cameras with the walls and floor hidden, and the
## desk and table kept. On a laptop it's always the virtual room.
func apply_background() -> void:
	Passthrough.use_real_room(in_vr and Passthrough.wanted(get_tree()), get_viewport(),
		get_node_or_null("WorldEnvironment") as WorldEnvironment, virtual_room())


## The virtual room's walls and floor, which hide over the real room. Scenes
## built on room.gd keep them all today; any that's missing is skipped.
func virtual_room() -> Array:
	return ["BackWall", "LeftWall", "RightWall", "Floor"].map(func(n: String) -> Node: return get_node_or_null(n)) \
		.filter(func(n: Node) -> bool: return n != null)


## Applies the Comfort and Desk height settings (SaveService).
##
## Desk height `h` (headset only): the worktop stays at TABLE_TOP, where every
## mission puts its parts, and the floor, walls, desk legs and player move to
## TABLE_TOP - h instead. The desk's top slides to meet it, so the desk is `h`
## above the player's real floor. Seated then raises the player's origin by
## SEATED_LOWER, which brings the desk down to them. On a laptop nothing moves.
func apply_comfort() -> void:
	var saves := get_node_or_null("/root/SaveService")
	var comfort: String = saves.setting("comfort", "standing") if saves else "standing"
	var h := desk_height()
	var floor_y := TABLE_TOP - h
	if _room_heights.is_empty():
		for node in virtual_room():
			_room_heights[node] = node.position.y
	for node in _room_heights:
		node.position.y = _room_heights[node] + floor_y
	var desk := get_node_or_null("Desk") as Node3D
	if desk:
		desk.position.y = floor_y
		if "height" in desk:
			desk.height = h
	xr_origin.position.y = floor_y + (SEATED_LOWER if comfort == "seated" else 0.0)


## The Desk height setting in meters: the worktop above the player's real
## floor. Always DEFAULT_DESK_HEIGHT on a laptop (the view doesn't change).
func desk_height() -> float:
	var saves := get_node_or_null("/root/SaveService")
	if not in_vr or saves == null:
		return DEFAULT_DESK_HEIGHT
	return clampf(float(saves.setting("desk_height", str(roundi(DEFAULT_DESK_HEIGHT * 100)))) / 100.0, 0.72, 1.1)


## The walls' and floor's own heights, before Desk height moves them.
var _room_heights := {}
