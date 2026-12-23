extends "res://scripts/snap_zone.gd"
## Where the anti-static wrist strap is worn: your wrist.
##
## In the headset it really is your wrist. The zone follows your free hand
## (the one not holding the strap): bring the strap to that wrist and let go,
## and it closes around it and stays there, moving with your arm for the
## rest of the task. Until then a faint ring on that wrist shows where it goes.
##
## On a laptop there's no arm to put it on, so the zone stays where the scene
## put it: the pad on the desk labelled "Your wrist".
##
## Everything else is an ordinary SnapZone (accepts "wrist_strap"), so the
## mission's strap rule (mission.gd is_strap_on) works the same either way.

## How far back from the controller the wrist is (meters, along the
## controller's +Z, towards the elbow).
const WRIST_BACK := 0.07

## In the headset: the hands it can be worn on (left first). Empty on a laptop.
var hands: Array[Node3D] = []
## In the headset: the grabber, to see which hand holds the strap.
var grabber: Node
## The hand it's worn on, once it's on.
var worn_on: Node3D = null

## The hand that last held the strap: it goes on the other one.
var _strap_hand: Node3D = null
var _guide: MeshInstance3D = null


func _ready() -> void:
	super._ready()
	var room := _room()
	if room and room.get("in_vr"):
		follow_hands([room.get_node("XROrigin3D/LeftHand"), room.get_node("XROrigin3D/RightHand")], room.grabber)


## Puts the zone on the player's wrist (the headset). Tests call it with
## stand-in hands.
func follow_hands(the_hands: Array, the_grabber: Node) -> void:
	hands.assign(the_hands)
	grabber = the_grabber
	for pad_part in ["Mesh", "Label"]:
		var node := get_node_or_null(pad_part) as Node3D
		if node:
			node.visible = false
	_guide = _make_guide()
	add_child(_guide)
	follow()


func _physics_process(_delta: float) -> void:
	if not hands.is_empty():
		follow()


## Moves the zone (and the strap, once it's on) to the free wrist.
func follow() -> void:
	var held: Node = grabber.get("held") if grabber else null
	if held is GrabbablePart and held.part_type == accepts and grabber.has_method("hand_holding"):
		_strap_hand = grabber.hand_holding()
	var hand := wrist_hand()
	var shape := get_node_or_null("CollisionShape3D") as Node3D
	global_transform = Transform3D(Basis(), wrist_point(hand) - Vector3(0, shape.position.y if shape else 0.0, 0))
	if installed_part:
		installed_part.global_transform = worn_transform(hand)
	if _guide:
		_guide.visible = installed_part == null
		_guide.global_transform = worn_transform(hand)


## The hand the strap is on, or goes on: the one it was worn on, else the
## one not holding it (the left when neither is).
func wrist_hand() -> Node3D:
	if worn_on:
		return worn_on
	if hands.size() > 1 and _strap_hand == hands[0]:
		return hands[1]
	return hands[0]


## The middle of the wrist of `hand`.
func wrist_point(hand: Node3D) -> Vector3:
	return hand.global_transform * Vector3(0, 0, WRIST_BACK)


## The strap around the wrist of `hand`: the band's axis along the forearm.
func worn_transform(hand: Node3D) -> Transform3D:
	return Transform3D(hand.global_basis.orthonormalized() * Basis(Vector3.RIGHT, PI / 2.0), wrist_point(hand))


func snap_transform() -> Transform3D:
	if hands.is_empty():
		return super.snap_transform()
	return worn_transform(wrist_hand())


func judge(part: GrabbablePart) -> void:
	var hand: Node3D = wrist_hand() if not hands.is_empty() else null
	super.judge(part)
	if hand and installed_part:
		worn_on = hand
	# On the laptop's pad the strap lies where the pad's name was.
	var label := get_node_or_null("Label") as Node3D
	if label and installed_part:
		label.visible = false


## In the headset the zone goes wherever your free hand goes, so whatever else
## you let go near that hand isn't "on your wrist": only the strap counts.
func _on_body_entered(body: Node) -> void:
	if not hands.is_empty() and body is GrabbablePart and body.part_type != accepts:
		return
	super._on_body_entered(body)


## A faint ring on the free wrist: where the strap goes.
func _make_guide() -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.03
	ring.outer_radius = 0.034
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.4, 0.65, 1.0, 0.45)
	ring.material = mat
	var guide := MeshInstance3D.new()
	guide.name = "Guide"
	guide.mesh = ring
	guide.top_level = true
	guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return guide


## The room the mission happens in (a sibling named "Room"), if any.
func _room() -> Node:
	var parent := get_parent()
	while parent:
		var room := parent.get_node_or_null("Room")
		if room:
			return room
		parent = parent.get_parent()
	return null
