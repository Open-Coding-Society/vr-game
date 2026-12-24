extends Node
## The PlayerSession autoload: what the game does about the player rather than
## the mission, in the menu and every scene alike.
##
## - In the headset, where they stand. The play area's middle can be anywhere
##   in a real room, so as a scene opens the XROrigin3D is turned and moved
##   once, putting the player at the scene's standing spot facing the desk (or
##   the menu). Holding the Meta button (recentre) does it again: the headset
##   leaves that to the game, because places are measured from the play area
##   (Stage), which never moves. That is also why the saved desk corners
##   (desk_anchor.gd) stay right. It's never done during play (VR rule 6: no
##   camera motion), and on a lined-up real desk the desk decides instead.
## - In the headset, how often the game steps: as often as the headset draws,
##   so a part in the hand doesn't stutter.
## - On a laptop, how wide the view is: a window narrower than 16:9 still shows
##   the whole desk.
## - Breaks: the headset taken off, the Meta menu open or the app in the
##   background stop the mission's clock, and Open World's desk is saved, as it
##   is when the window closes. The app may never come back from any of them.

## room.gd sets this meta on the XROrigin3D when the real desk places it.
const ON_REAL_DESK := &"on_real_desk"
## The origin's own place in its scene, kept in this meta: the standing spot.
const SPOT := &"standing_spot"
## Quest headsets draw 72 a second unless told otherwise.
const DEFAULT_RATE := 72.0

## The window shape the scenes are laid out for, and the meta a camera's own view
## angle is kept in.
const LAID_OUT_FOR := 16.0 / 9.0
const OWN_FOV := &"own_fov"

var _xr: XRInterface = null


func _ready() -> void:
	# A break can come while the tree is paused too.
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().scene_changed.connect(_place_new_player)
	get_tree().root.size_changed.connect(_show_the_whole_desk)
	follow_headset()


## Listens to the headset, if the game runs in one. Called at the start (and
## by the tests, when they put a stand-in one on).
func follow_headset() -> void:
	var xr := XRServer.find_interface("OpenXR")
	_xr = xr if xr and xr.is_initialized() else null
	if _xr == null:
		return
	_listen("session_begun", _match_refresh_rate)
	_listen("refresh_rate_changed", func(_rate: float) -> void: _match_refresh_rate())
	_listen("pose_recentered", place_player)
	# Focus is lost to the Meta menu, and while the headset is off.
	_listen("session_visible", take_break.bind("focus"))
	_listen("session_stopping", take_break.bind("focus"))
	_listen("session_focussed", end_break.bind("focus"))
	# A new session starts with the headset on, and doesn't say so.
	_listen("session_begun", end_break.bind("headset off"))
	_listen("user_presence_changed", func(there: bool) -> void:
		if there:
			end_break("headset off")
		else:
			take_break("headset off"))
	_match_refresh_rate()
	# With the project's foveation level: less detail at the edges of the view.
	get_viewport().vrs_mode = Viewport.VRS_XR


func _listen(signal_name: String, what: Callable) -> void:
	if _xr.has_signal(signal_name) and not _xr.is_connected(signal_name, what):
		_xr.connect(signal_name, what)


## Physics steps carry the held part and find the slots, so they keep the
## headset's own rate (project.godot's 60 is for the laptop).
func _match_refresh_rate() -> void:
	var rate: float = _xr.get_display_refresh_rate() if _xr.has_method("get_display_refresh_rate") else 0.0
	Engine.physics_ticks_per_second = roundi(rate if rate > 0.0 else DEFAULT_RATE)


# ---------------------------------------------------------------- the player's place

func _process(_delta: float) -> void:
	if _xr:
		_place_new_player()
	else:
		_show_the_whole_desk()


## Keeps the 16:9 width in view in a narrower window (half a screen, an old
## projector), by looking wider: a camera's angle is its height, so ports at the
## sides fell off the window and a mission couldn't be finished.
func _show_the_whole_desk() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera is XRCamera3D:
		return
	var window := get_viewport().get_visible_rect().size
	var narrower := LAID_OUT_FOR * window.y / maxf(window.x, 1.0)
	if not camera.has_meta(OWN_FOV):
		if narrower <= 1.0:
			return
		camera.set_meta(OWN_FOV, camera.fov)
	var own: float = camera.get_meta(OWN_FOV)
	var fov := own if narrower <= 1.0 else rad_to_deg(2.0 * atan(tan(deg_to_rad(own) / 2.0) * narrower))
	if not is_equal_approx(camera.fov, fov):
		camera.fov = fov


## Places the player once per scene, as soon as the head is tracked.
func _place_new_player() -> void:
	var origin := _origin()
	if origin and not origin.has_meta(SPOT):
		place_player()


## Puts the player at the scene's standing spot, facing its desk or menu (-Z).
## Only the turn and the place on the floor change: how high they are is
## theirs, and Comfort's.
func place_player() -> void:
	var origin := _origin()
	var pose := _head_pose()
	if origin == null or pose == null:
		return
	if not origin.has_meta(SPOT):
		origin.set_meta(SPOT, origin.position)
	if origin.get_meta(ON_REAL_DESK, false):
		return
	var spot: Vector3 = origin.get_meta(SPOT)
	var head := pose.get_adjusted_transform()
	var turn := Basis(Vector3.UP, -facing(head.basis))
	var place := spot - turn * head.origin
	origin.transform = Transform3D(turn, Vector3(place.x, origin.position.y, place.z))


## Which way a head faces, as a turn about the vertical (0 = -Z). Looking
## nearly straight down (at the desk) or up, the top of the head says it.
static func facing(head: Basis) -> float:
	var forward := -head.z
	if Vector2(forward.x, forward.z).length() < 0.3:
		forward = head.y if forward.y < 0.0 else -head.y
	return atan2(-forward.x, -forward.z)


## The XROrigin3D of the scene being shown in the headset, or null.
func _origin() -> XROrigin3D:
	var camera := get_viewport().get_camera_3d() as XRCamera3D
	return camera.get_parent() as XROrigin3D if camera and _xr else null


## Where the head is in the play area, or null while it isn't tracked.
func _head_pose() -> XRPose:
	var head := XRServer.get_tracker(&"head") as XRPositionalTracker
	var pose := head.get_pose(&"default") if head else null
	return pose if pose and pose.has_tracking_data else null


# ---------------------------------------------------------------- breaks

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			take_break("app")
		NOTIFICATION_APPLICATION_RESUMED:
			end_break("app")
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			save_desk()


## The player is away, for `why`. The clock waits until every reason is over.
func take_break(why: String) -> void:
	var manager := get_node_or_null("/root/TrainingManager")
	if manager:
		manager.pause_clock(why)
	save_desk()


func end_break(why: String) -> void:
	var manager := get_node_or_null("/root/TrainingManager")
	if manager:
		manager.resume_clock(why)


## Saves the desk of an open Open World (the only scene with one of these). It
## decides whether anything changed: an untouched desk must not replace a newer
## one from the player's account.
const SAVES_A_DESK: Array[StringName] = [&"save_if_changed", &"_save_if_changed", &"save_layout"]


func save_desk() -> void:
	if not is_inside_tree():
		return
	for scene in get_tree().root.get_children():
		var how := SAVES_A_DESK.filter(func(m: StringName) -> bool: return scene.has_method(m))
		if not how.is_empty() and not scene.is_queued_for_deletion():
			scene.call(how[0])
