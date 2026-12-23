extends Node3D
## The room every mission happens in: light, floor, the work table, the
## standing camera and the grab layer. Missions instance this scene and put
## their own parts and slots on the table.
##
## Phase 10: a real computer lab from the OCS room kit (models/ocs/room_*),
## 2.4 m modules tiled to ROOM_SIZE with a 3 m ceiling:
## - walls with a window (left, beside the desk) and a door (behind you)
## - a suspended ceiling, its two LED panels over the desk lit
##   (CeilingLights), and the window's light as the one shadow light (Sun)
## - the rack corner with the server rack (back left), a wall shelf (right
##   wall), the Ethernet wall jack behind the desk and a power strip under it
## - the parts shelf beside the desk, and the tool board (the pegboard) on
##   the back wall to its right. The missions' tools stay on their tray on
##   the desk, in reach standing or seated; the board is on the wall rather
##   than the desk's back edge so it can't run into a mission's monitor.
## All of it is in room.tscn, so every mission and Open World get it.
##
## Phase 11, Real desk: with Background on "Real desk" in the headset and the
## desk lined up (scripts/desk_anchor.gd), the player's origin is moved so the
## virtual desk sits on the real one, and the virtual desk itself hides: the
## parts, panels and tools are on the player's own desk.
##
## Two ways in, picked once at start: in a Quest headset (OpenXR is running)
## the player stands at the XROrigin3D and grabs with the controllers
## (VRGrabber); on a laptop the fixed Camera3D and the mouse (MouseGrabber) are
## used. Either way `grabber` has the same signals, so missions don't care.
## In the headset the XROrigin3D's place in room.tscn is the standing spot:
## wherever the player really is, scripts/player_session.gd puts them there,
## facing the desk, as the scene opens and when they recentre.

const MouseGrabber := preload("res://scripts/input/mouse_grabber.gd")
const VRGrabber := preload("res://scripts/input/vr_grabber.gd")
const BackButton := preload("res://scripts/ui/back_button.gd")
const Passthrough := preload("res://scripts/passthrough.gd")
const DeskAnchor := preload("res://scripts/desk_anchor.gd")
const Session := preload("res://scripts/player_session.gd")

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

## The room's inside (meters, x by z): 3 by 2 room kit modules of 2.4 m. The
## back wall is BACK_WALL_Z behind the desk's middle, and the room runs from
## -x/2 to +x/2 across.
const ROOM_SIZE := Vector2(7.2, 4.8)
const BACK_WALL_Z := -1.2
const CEILING := 3.0
## The window's glass: a light grey-blue tint you can see through.
const GLASS_COLOR := Color(0.78, 0.86, 0.92, 0.18)
## The virtual room: what the real room (passthrough) hides and what Desk
## height moves with the floor. The desk, the table and the lights stay.
const VIRTUAL_ROOM := ["Floor", "Ceiling", "BackWall", "LeftWall", "RightWall", "FrontWall",
	"RackCorner", "WallShelf", "WallJack", "PartsShelf", "ToolBoard", "PowerStrip"]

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
## True when the game is lined up on the player's real desk (Phase 11).
var on_real_desk := false
## The XROrigin3D's place in the scene, before anything moves it.
var _origin_home := Transform3D()


func _ready() -> void:
	_origin_home = xr_origin.transform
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
	_see_through_glass()
	_wall_mount_tool_board()
	_shell_casts_no_shadows()
	apply_comfort()
	apply_background()
	back_button.setup(camera, [$XROrigin3D/LeftHand, $XROrigin3D/RightHand] if in_vr else [], vr_grabber if in_vr else null)
	back_button.face(camera.global_position)


## Applies the Background setting (scripts/passthrough.gd): in the headset,
## the real room through its cameras with the walls and floor hidden, and the
## desk and table kept. On a laptop it's always the virtual room.
func apply_background() -> void:
	var real := Passthrough.use_real_room(in_vr and Passthrough.wanted(get_tree()), get_viewport(),
		get_node_or_null("WorldEnvironment") as WorldEnvironment, virtual_room())
	apply_desk_anchor(real)


## Real desk (Phase 11): when the real room shows (`real`) and the desk has
## been lined up, the player's origin moves so the virtual desk's front edge
## is on the real desk's, and the virtual desk hides. Otherwise the origin is
## where Comfort and Desk height put it, and the desk shows. It's a single
## change to the player's place (once, as a level loads), not camera motion.
func apply_desk_anchor(real: bool) -> void:
	var saves := get_node_or_null("/root/SaveService")
	var corners: Array = DeskAnchor.corners(saves.setting(DeskAnchor.SETTING)) if saves else []
	on_real_desk = real and corners.size() == 2
	# The desk says where the player is, not where they happen to stand.
	xr_origin.set_meta(Session.ON_REAL_DESK, on_real_desk)
	var desk := get_node_or_null("Desk") as Node3D
	if desk:
		desk.visible = not on_real_desk
	if on_real_desk:
		xr_origin.transform = DeskAnchor.origin_for(corners[0], corners[1])
	else:
		xr_origin.transform = _origin_home
		apply_comfort()


## The virtual room's walls, floor, ceiling and furniture (VIRTUAL_ROOM),
## which hide over the real room. Any that's missing is skipped.
func virtual_room() -> Array:
	return VIRTUAL_ROOM.map(func(n: String) -> Node: return get_node_or_null(n)) \
		.filter(func(n: Node) -> bool: return n != null)


## Everything that makes the workshop, for a scene that hides it (the Cloud):
## the virtual room, plus the desk, the tool board and the ceiling lights.
func workshop() -> Array:
	var out := virtual_room()
	for n in ["Desk", "CeilingLights"]:
		var node := get_node_or_null(n)
		if node:
			out.append(node)
	return out


## The room's shell (walls, floor, ceiling) and the far furniture cast no
## shadows: only the desk and what's on it do, which keeps the one shadow light
## cheap for the Quest (its shadow only reaches 4 m, the work area).
const NO_SHADOW := ["Floor", "Ceiling", "BackWall", "LeftWall", "RightWall", "FrontWall", "RackCorner", "WallShelf", "WallJack", "ToolBoard"]


func _shell_casts_no_shadows() -> void:
	for n in NO_SHADOW:
		var node := get_node_or_null(n)
		if node:
			for mesh in node.find_children("*", "GeometryInstance3D", true, false):
				(mesh as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The tool board hangs on the wall: its desk clamps are hidden.
func _wall_mount_tool_board() -> void:
	for clamp in find_children("tool_rack_brackets", "Node3D", true, false):
		clamp.visible = false


## The window's panes get a glass material, so the sky shows through.
func _see_through_glass() -> void:
	for pane in find_children("*window_glass*", "MeshInstance3D", true, false):
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = GLASS_COLOR
		glass.roughness = 0.05
		glass.metallic_specular = 0.6
		(pane as MeshInstance3D).material_override = glass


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
	# On the real desk the desk anchor places the player instead.
	if not on_real_desk:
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
