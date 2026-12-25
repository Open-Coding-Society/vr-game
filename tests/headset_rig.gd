extends RefCounted
## A stand-in headset for the suites: an OpenXR interface that says it's
## running, a head and two controllers. The game then takes its real headset
## path (room.in_vr is true, VRGrabber is used), and a press goes in through
## the controller's tracker, as it does on a Quest. It draws nothing.
##
##   var rig := HeadsetRig.new(self)
##   rig.start()                     # before the scene is made
##   rig.put(rig.right, rig.aimed(from, forward))
##   rig.press(rig.right, "grip_click")
##   rig.stop()                      # the laptop again

## The parts of OpenXRInterface the game uses, with the same signals.
class FakeOpenXR extends XRInterfaceExtension:
	signal session_begun
	signal session_visible
	signal session_focussed
	signal session_stopping
	signal pose_recentered
	signal refresh_rate_changed(rate: float)
	signal user_presence_changed(present: bool)
	var refresh_rate := 72.0
	## Every vibration asked for: [tracker, amplitude, duration, when it's felt
	## (ms)]. As on a Quest, a delay is ignored: it's felt at once.
	var pulses := []
	## The game's own time (ms), the sum of its frames: what its timers count. The
	## clock on the wall runs ahead of it, or behind, when the laptop is busy.
	var game_ms := 0.0
	func get_display_refresh_rate() -> float: return refresh_rate
	func _get_name() -> StringName: return &"OpenXR"
	func _get_capabilities() -> int: return 0
	func _is_initialized() -> bool: return true
	func _initialize() -> bool: return true
	func _uninitialize() -> void: pass
	func _get_tracking_status() -> int: return 0
	func _get_render_target_size() -> Vector2: return Vector2(64, 64)
	func _get_view_count() -> int: return 2
	func _get_camera_transform() -> Transform3D: return Transform3D()
	func _get_transform_for_view(_view: int, t: Transform3D) -> Transform3D: return t
	func _get_projection_for_view(_view: int, _aspect: float, _near: float, _far: float) -> PackedFloat64Array: return PackedFloat64Array()
	func _process() -> void: pass
	func _pre_render() -> void: pass
	func _pre_draw_viewport(_target: RID) -> bool: return false
	func _get_supported_environment_blend_modes() -> PackedInt32Array: return PackedInt32Array([XRInterface.XR_ENV_BLEND_MODE_OPAQUE])
	func _trigger_haptic_pulse(_action: String, tracker: StringName, _frequency: float, amplitude: float, duration: float, _delay: float) -> void:
		pulses.append([tracker, amplitude, duration, game_ms])

var tree: SceneTree
var xr: FakeOpenXR
var left: XRControllerTracker
var right: XRControllerTracker
var head: XRPositionalTracker
var _real: XRInterface


func _init(the_tree: SceneTree) -> void:
	tree = the_tree


func start() -> void:
	_real = XRServer.find_interface("OpenXR")
	if _real:
		XRServer.remove_interface(_real)
	xr = FakeOpenXR.new()
	XRServer.add_interface(xr)
	tree.process_frame.connect(_count_time)
	left = _controller(&"left_hand", XRPositionalTracker.TRACKER_HAND_LEFT)
	right = _controller(&"right_hand", XRPositionalTracker.TRACKER_HAND_RIGHT)
	head = XRPositionalTracker.new()
	head.type = XRServer.TRACKER_HEAD
	head.name = &"head"
	XRServer.add_tracker(head)
	var session := tree.root.get_node_or_null("PlayerSession")
	if session:
		session.follow_headset()


func _count_time() -> void:
	xr.game_ms += tree.root.get_process_delta_time() * 1000.0


## Takes the headset away: what comes after runs as a laptop again.
func stop() -> void:
	if tree.process_frame.is_connected(_count_time):
		tree.process_frame.disconnect(_count_time)
	for t in [left, right, head]:
		XRServer.remove_tracker(t)
	XRServer.primary_interface = null
	XRServer.remove_interface(xr)
	if _real:
		XRServer.add_interface(_real)
	tree.root.use_xr = false
	tree.root.vrs_mode = Viewport.VRS_DISABLED
	tree.root.transparent_bg = false
	Engine.physics_ticks_per_second = 60


func _controller(tracker_name: StringName, side: int) -> XRControllerTracker:
	var t := XRControllerTracker.new()
	t.type = XRServer.TRACKER_CONTROLLER
	t.name = tracker_name
	t.hand = side
	XRServer.add_tracker(t)
	return t


## The scene's XROrigin3D.
func origin() -> Node3D:
	for scene in tree.root.get_children():
		if not scene.is_queued_for_deletion():
			var found := scene.find_child("XROrigin3D", true, false) as Node3D
			if found:
				return found
	return null


## Puts a controller at a place in the room.
func put(controller: XRControllerTracker, place: Transform3D) -> void:
	var local := origin().global_transform.affine_inverse() * place
	for pose in [&"default", &"aim", &"grip"]:
		controller.set_pose(pose, local, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)


## Puts the head somewhere in the play area (tracking space): (x, height, z),
## turned `turn` degrees to the left.
func put_head(at: Vector3, turn := 0.0) -> void:
	# A tracker only tells the camera about a pose that changed, and a camera
	# made since the last one hasn't heard any (a Quest sends one every frame).
	head.set_pose(&"default", Transform3D(), Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	head.set_pose(&"default", Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), at), Vector3.ZERO, Vector3.ZERO,
		XRPose.XR_TRACKING_CONFIDENCE_HIGH)


## A controller at `from`, pointing along `forward`.
func aimed(from: Vector3, forward := Vector3.FORWARD) -> Transform3D:
	var up := Vector3.UP if absf(forward.normalized().y) < 0.99 else Vector3.FORWARD
	return Transform3D(Basis.looking_at(forward, up), from)


func press(controller: XRControllerTracker, action: String) -> void:
	controller.set_input(action, true)


func let_go(controller: XRControllerTracker, action: String) -> void:
	controller.set_input(action, false)


## How far to the side of straight ahead a point is from the head (degrees).
func turn_to(point: Vector3) -> float:
	var camera := origin().get_node("XRCamera3D") as Node3D
	var seen := camera.global_transform.affine_inverse() * point
	return rad_to_deg(atan2(seen.x, -seen.z))
