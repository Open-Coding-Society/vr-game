extends Node3D
## A flat screen in the room that shows normal Godot UI (buttons, lists, text).
##
## VR rule 4: screen UI doesn't show in the headset, so the UI is drawn in a
## SubViewport and shown on a quad. A pointer (menu_pointer.gd) aims at the
## quad, and this turns where it hits into mouse events for the UI, so normal
## Buttons and ScrollContainers just work, with the mouse or a controller.

## Screen size in the room (meters).
@export var size := Vector2(1.6, 1.0)
## Pixels per meter for the UI; 1000 means a 1.6 m screen is 1600 px wide.
@export var pixels_per_meter := 1000
## Draw the frosted-glass panel behind the UI (Phase 6). Off, the UI floats
## on its own, as a screen with its own background would.
@export var glass := true

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const GlassShader := preload("res://scripts/ui/glass_panel.gdshader")

## The glass panel behind the UI (null with `glass` off).
var glass_mesh: MeshInstance3D

var viewport: SubViewport
## Put the menu's controls under this; it fills the screen.
var ui_root: Control
## The body pointers hit (it carries a "menu_screen" meta pointing back here).
var body: StaticBody3D

var _last_pixel := Vector2.ZERO


func _ready() -> void:
	viewport = SubViewport.new()
	viewport.name = "Viewport"
	viewport.size = Vector2i(size * pixels_per_meter)
	viewport.transparent_bg = true
	viewport.gui_embed_subwindows = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	ui_root = Control.new()
	ui_root.name = "UI"
	ui_root.size = Vector2(viewport.size)
	viewport.add_child(ui_root)

	var quad := QuadMesh.new()
	quad.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = viewport.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mesh := MeshInstance3D.new()
	mesh.name = "Screen"
	mesh.mesh = quad
	mesh.material_override = material
	add_child(mesh)

	if glass:
		glass_mesh = MeshInstance3D.new()
		glass_mesh.name = "Glass"
		var glass_quad := QuadMesh.new()
		glass_quad.size = size
		glass_mesh.mesh = glass_quad
		glass_mesh.position = Vector3(0, 0, -0.002)
		var glass_material := ShaderMaterial.new()
		glass_material.shader = GlassShader
		glass_mesh.material_override = glass_material
		# Drawn before the UI quad in front of it.
		glass_material.render_priority = -1
		add_child(glass_mesh)
		refresh_glass()

	body = StaticBody3D.new()
	body.name = "Body"
	body.set_meta("menu_screen", self)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, size.y, 0.01)
	shape.shape = box
	body.add_child(shape)
	add_child(body)


## Gives the glass the theme's current values: see-through, or solid with
## the fallback switch (MenuTheme.solid) on. Call it after changing the switch.
func refresh_glass() -> void:
	if glass_mesh == null:
		return
	var m: ShaderMaterial = glass_mesh.material_override
	m.set_shader_parameter("tint", MenuTheme.glass_color())
	m.set_shader_parameter("rim", MenuTheme.RIM)
	m.set_shader_parameter("size_m", size)
	m.set_shader_parameter("radius_m", MenuTheme.RADIUS_LG / float(pixels_per_meter))
	m.set_shader_parameter("rim_m", MenuTheme.BORDER_WIDTH * 1.5 / float(pixels_per_meter))
	m.set_shader_parameter("grain", 0.0 if MenuTheme.solid else MenuTheme.GLASS_GRAIN)


## The UI pixel under a point on the screen (world space), or (-1, -1) when the
## point is off the screen.
func world_to_pixel(world_point: Vector3) -> Vector2:
	var local := to_local(world_point)
	var uv := Vector2(local.x / size.x + 0.5, 0.5 - local.y / size.y)
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		return Vector2(-1, -1)
	return uv * Vector2(viewport.size)


## The world position of a UI pixel on the screen (the inverse of world_to_pixel).
func pixel_to_world(pixel: Vector2) -> Vector3:
	var uv := pixel / Vector2(viewport.size)
	return to_global(Vector3((uv.x - 0.5) * size.x, (0.5 - uv.y) * size.y, 0.0))


## The world position of the middle of a control on this screen.
func control_to_world(control: Control) -> Vector3:
	return pixel_to_world(control.get_global_rect().get_center())


## The pointer moved over the screen.
func pointer_move(pixel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = pixel
	e.global_position = pixel
	e.relative = pixel - _last_pixel
	_last_pixel = pixel
	viewport.push_input(e, true)


## The pointer's button went down or up over the screen (a click is both).
func pointer_button(pixel: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = pixel
	e.global_position = pixel
	e.button_index = button
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	viewport.push_input(e, true)


## Scrolls whatever is under the pointer: positive `steps` scrolls down.
func pointer_scroll(pixel: Vector2, steps: int) -> void:
	var button := MOUSE_BUTTON_WHEEL_DOWN if steps > 0 else MOUSE_BUTTON_WHEEL_UP
	for i in absi(steps):
		pointer_button(pixel, true, button)
		pointer_button(pixel, false, button)


## The pointer left the screen.
func pointer_exit() -> void:
	pointer_move(Vector2(-100, -100))
