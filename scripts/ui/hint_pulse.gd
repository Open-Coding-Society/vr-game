extends MeshInstance3D
## A soft glow round a part or a slot for a moment, so the "I'm stuck" hint
## can show *where* (scripts/missions/stuck_hints.gd, the second hint).
##
## Cheap for the Quest: one unshaded, see-through box per target, sized to
## the target's collision shape, with no shadow. It breathes in and out a
## few times, then frees itself. With Reduce motion on it doesn't breathe:
## it shows steadily for the same time, then goes.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

## How long the glow lasts (seconds), and how many times it breathes.
const SECONDS := 2.4
const BREATHS := 3
## How much bigger than its target the box is, each way (meters).
const PAD := 0.012
## The glow's colour: the theme's accent, see-through.
const COLOR := Color(0.498, 0.698, 1.0, 0.45)
const GROUP := &"hint_pulses"
const SCRIPT_PATH := "res://scripts/ui/hint_pulse.gd"


## Makes every target in `targets` glow. Old glows are cleared first, so
## pressing again doesn't stack them. Returns the glows made.
static func show_on(targets: Array, parent: Node) -> Array:
	if parent == null or not parent.is_inside_tree():
		return []
	for old in parent.get_tree().get_nodes_in_group(GROUP):
		old.queue_free()
	var out := []
	for target in targets:
		if target is Node3D and target.is_inside_tree():
			var glow: MeshInstance3D = load(SCRIPT_PATH).new()
			parent.add_child(glow)
			glow.fit(target)
			out.append(glow)
	return out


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
	var shape_node: CollisionShape3D = null
	for child in target.find_children("*", "CollisionShape3D", true, false):
		if child.shape and not child.disabled:
			shape_node = child
			break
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
