extends MeshInstance3D
## A soft glow round a part or a slot for a moment, so the "I'm stuck" hint
## can show *where* (scripts/missions/stuck_hints.gd, the second hint).
##
## Cheap for the Quest: one unshaded, see-through box per target, with no
## shadow. A part's box is its collision shape. A slot's is the part that goes
## there, standing on the slot's SnapPoint where the part will sit: a slot's
## own collision shape is its catch area, taller and wider than the slot, so
## it would glow beside the socket rather than on it. A slot with no part to
## measure (or a tool step) gets a flat box on its SnapPoint, as wide as its
## catch area.
##
## It breathes in and out a few times, then frees itself. With Reduce motion
## on it doesn't breathe: it shows steadily for the same time, then goes.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

## How long the glow lasts (seconds), and how many times it breathes.
const SECONDS := 2.4
const BREATHS := 3
## How much bigger than its target the box is, each way (meters).
const PAD := 0.012
## The glow's colour: the theme's accent, see-through.
const COLOR := Color(0.498, 0.698, 1.0, 0.45)
## A slot's flat glow, when there's no part to size it by: how thick, and how
## wide at most (meters).
const FLAT := 0.012
const FLAT_MAX := 0.12
const GROUP := &"hint_pulses"
const SCRIPT_PATH := "res://scripts/ui/hint_pulse.gd"


## Makes every target in `targets` glow. Old glows are cleared first, so
## pressing again doesn't stack them. A slot (a SnapZone) is sized by the
## first part in `targets`. Returns the glows made.
static func show_on(targets: Array, parent: Node) -> Array:
	if parent == null or not parent.is_inside_tree():
		return []
	clear(parent.get_tree())
	var part: Node3D = null
	for target in targets:
		if target is Node3D and target.get("part_type") != null and part == null:
			part = target
	var out := []
	for target in targets:
		if target is Node3D and target.is_inside_tree():
			var glow: MeshInstance3D = load(SCRIPT_PATH).new()
			parent.add_child(glow)
			if target.has_method("snap_transform"):
				glow.fit_slot(target, part)
			else:
				glow.fit(target)
			out.append(glow)
	return out


## Takes the glows away: the step they were for is done.
static func clear(tree: SceneTree) -> void:
	for old in tree.get_nodes_in_group(GROUP):
		old.queue_free()


func _ready() -> void:
	add_to_group(GROUP)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = COLOR
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = true
	material_override = mat
	var tween := create_tween()
	if MenuTheme.reduce_motion:
		tween.tween_interval(SECONDS)
	else:
		var half := SECONDS / BREATHS / 2.0
		for i in BREATHS:
			tween.tween_property(mat, "albedo_color:a", 0.12, half)
			tween.tween_property(mat, "albedo_color:a", COLOR.a, half)
	tween.tween_callback(queue_free)


## Sizes and places the box round `target`: its first collision shape's
## box, or a small cube at its origin if it has none.
func fit(target: Node3D) -> void:
	var shape_node := shape_of(target)
	var box := BoxMesh.new()
	if shape_node:
		var bounds := shape_node.shape.get_debug_mesh().get_aabb()
		box.size = bounds.size * shape_node.global_basis.get_scale() + Vector3.ONE * PAD * 2.0
		global_transform = Transform3D(shape_node.global_basis.orthonormalized(),
			shape_node.global_transform * bounds.get_center())
	else:
		box.size = Vector3.ONE * 0.06
		global_position = target.global_position
	mesh = box


## Places the box on a slot: where `part` will sit once it's in (its
## collision box, moved from the part to the slot's SnapPoint), or a flat box
## on the SnapPoint when there's no part, or the part is a tool.
func fit_slot(zone: Node3D, part: Node3D) -> void:
	var at: Transform3D = zone.snap_transform().orthonormalized()
	var shape_node := shape_of(part) if part and part.get("tool_type") == null else null
	var box := BoxMesh.new()
	if shape_node:
		var bounds := shape_node.shape.get_debug_mesh().get_aabb()
		# The shape as the part holds it, then the part as the slot will hold it.
		var local := part.global_transform.orthonormalized().affine_inverse() * shape_node.global_transform
		box.size = bounds.size * local.basis.get_scale() + Vector3.ONE * PAD * 2.0
		global_transform = Transform3D(at.basis * local.basis.orthonormalized(), at * (local * bounds.get_center()))
	else:
		var catch := shape_of(zone)
		var wide := Vector2(0.05, 0.05)
		if catch:
			var size := catch.shape.get_debug_mesh().get_aabb().size * catch.global_basis.get_scale()
			wide = Vector2(minf(size.x, FLAT_MAX), minf(size.z, FLAT_MAX))
		box.size = Vector3(wide.x, FLAT, wide.y) + Vector3(PAD, 0, PAD) * 2.0
		global_transform = Transform3D(at.basis, at * Vector3(0, FLAT / 2.0, 0))
	mesh = box


## A node's first collision shape that is on, its own before any deeper
## down (a rack server's own box, not its port's). Null if it has none.
static func shape_of(node: Node3D) -> CollisionShape3D:
	if node == null:
		return null
	for child in node.get_children() + node.find_children("*", "CollisionShape3D", true, false):
		if child is CollisionShape3D and child.shape and not child.disabled:
			return child
	return null
