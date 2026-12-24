extends RefCounted
## Open World's floating words: the name over the part that's pointed at, and
## the notes. Keeps them on the laptop's screen, whose camera can't turn, and
## puts a dark plate behind a note, so it reads over a white power strip too.

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

const PLATE := "Plate"
## How much bigger a note is than a part's name: it's a sentence or two.
const NOTE_SCALE := 1.3
const PLATE_ALPHA := 0.82
## Room around the words on the plate, and between them and the edge of the
## laptop's view (meters).
const MARGIN := Vector2(0.014, 0.009)
## A label on the laptop is never nearer the eye than this (meters): over a case
## at the front of the desk it would fill the window.
const NEAREST := 0.7


static func note() -> Label3D:
	var label := MenuTheme.room_label(true)
	label.pixel_size *= NOTE_SCALE
	var plate := MeshInstance3D.new()
	plate.name = PLATE
	plate.mesh = QuadMesh.new()
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	paint.no_depth_test = true
	paint.albedo_color = Color(MenuTheme.GLASS_TINT, PLATE_ALPHA)
	plate.material_override = paint
	label.add_child(plate)
	return label


## How big a label's words are in the room (meters).
static func size_of(label: Label3D) -> Vector2:
	var font := label.font if label.font else ThemeDB.fallback_font
	return font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, label.width, label.font_size) * label.pixel_size


## Puts a label at a point. `camera` is the laptop's, or null in the headset,
## where the player can look round.
static func place(label: Label3D, at: Vector3, camera: Camera3D) -> void:
	var size := size_of(label)
	var plate := label.get_node_or_null(PLATE) as MeshInstance3D
	if plate:
		size += MARGIN * 2.0
		(plate.mesh as QuadMesh).size = size
	label.global_position = at if camera == null else _in_view(at, size * 0.5 + MARGIN, camera)


## The nearest point where all of the label is on screen.
static func _in_view(at: Vector3, half: Vector2, camera: Camera3D) -> Vector3:
	var seen: Vector3 = camera.global_transform.affine_inverse() * at
	if seen.z >= 0.0:
		return at
	seen *= maxf(1.0, NEAREST / -seen.z)
	var window := camera.get_viewport().get_visible_rect().size
	var high := -seen.z * tan(deg_to_rad(camera.fov * 0.5))
	var wide := high * window.x / window.y
	seen.x = clampf(seen.x, minf(0.0, half.x - wide), maxf(0.0, wide - half.x))
	seen.y = clampf(seen.y, minf(0.0, half.y - high), maxf(0.0, high - half.y))
	return camera.global_transform * seen


## True when two labels cover each other, seen from `camera`.
static func overlap(a: Label3D, b: Label3D, camera: Camera3D) -> bool:
	var boxes := [a, b].map(func(label: Label3D) -> Rect2:
		var seen: Vector3 = camera.global_transform.affine_inverse() * label.global_position
		var far := maxf(-seen.z, 0.1)
		var size := size_of(label) / far
		return Rect2(Vector2(seen.x, seen.y) / far - size * 0.5, size))
	return boxes[0].intersects(boxes[1])
