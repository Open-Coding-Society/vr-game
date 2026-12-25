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
## Draw the UI on a frosted-glass panel (Phase 6). Off, the UI floats on its
## own, as a screen with its own background would.
@export var glass := true
## False for a screen that changes only when it's used, or when its script says
## so with wake() (Open World's panels): at rest it isn't drawn at all.
@export var draws_at_rest := true

const MenuTheme := preload("res://scripts/ui/menu_theme.gd")
const GlassShader := preload("res://scripts/ui/glass_panel.gdshader")
const SolidShader := preload("res://scripts/ui/glass_panel_solid.gdshader")

## Every glass screen is in this group, so the solid switch reaches them all.
const GROUP := &"menu_glass_screens"

## The quad the screen is drawn on: with `glass`, the glass panel and the UI
## in one shader (null before _ready).
var glass_mesh: MeshInstance3D

var viewport: SubViewport
## Put the menu's controls under this; it fills the screen. It's the layer
## that's showing (show_layer).
var ui_root: Control
## The layer a screen starts with.
var base_layer: Control
## The body pointers hit (it carries a "menu_screen" meta pointing back here).
var body: StaticBody3D

## A press this soon after the click that changed the page is the rest of a
## double click: it was meant for the old page, so the new one ignores it.
const DOUBLE_CLICK_MS := 400
## One notch of the wheel (or one step of the thumbstick) scrolls this many
## times what Godot does, so long lists don't take a minute.
const SCROLL_FACTOR := 2.5

var _last_pixel := Vector2.ZERO
var _button_down := false
var _clicked_ms := -DOUBLE_CLICK_MS
var _page_is_new := false


func _ready() -> void:
	viewport = SubViewport.new()
	viewport.name = "Viewport"
	viewport.size = Vector2i(size * pixels_per_meter)
	viewport.transparent_bg = true
	viewport.gui_embed_subwindows = true
	add_child(viewport)
	visibility_changed.connect(wake)

	base_layer = new_layer()
	base_layer.name = "UI"
	show_layer(base_layer)

	var quad := QuadMesh.new()
	quad.size = size
	var mesh := MeshInstance3D.new()
	mesh.name = "Screen"
	mesh.mesh = quad
	if glass:
		# One quad, one shader: the glass and the UI on it.
		var glass_material := ShaderMaterial.new()
		mesh.material_override = glass_material
		glass_mesh = mesh
		add_to_group(GROUP)
	else:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_texture = viewport.get_texture()
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mesh.material_override = material
	add_child(mesh)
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


## A screen that nobody is using doesn't have to be drawn 72 times a second:
## drawing it is most of what a menu costs. After anything that moves on it (a
## page, the pointer, a click, scrolling) it's drawn every frame for AWAKE_S,
## longer than any fade or slide. Then it's drawn every REST_S, for a blinking
## caret or a line that changes when the server answers (not with
## `draws_at_rest` off), and not at all while it's hidden.
const AWAKE_S := 0.7
const REST_S := 0.2
## It's awake for this many frames at least: one long frame (a scene opening)
## must not use up AWAKE_S before anything was drawn.
const AWAKE_FRAMES := 4
var _awake_s := 0.0
var _rested_s := 0.0


func wake() -> void:
	_awake_s = AWAKE_S


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	elif _awake_s > 0.0:
		_awake_s -= minf(delta, AWAKE_S / AWAKE_FRAMES)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	else:
		_rested_s += delta
		if (draws_at_rest and _rested_s >= REST_S) or viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			_rested_s = 0.0
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Gives the glass the theme's current values: see-through, or the solid
## fallback (MenuTheme.solid), which is a separate opaque shader so it really
## costs less. MenuTheme.set_solid() calls this on every open screen.
func refresh_glass() -> void:
	if glass_mesh == null:
		return
	var m: ShaderMaterial = glass_mesh.material_override
	m.shader = SolidShader if MenuTheme.solid else GlassShader
	var ppm := float(pixels_per_meter)
	m.set_shader_parameter("ui", viewport.get_texture())
	var glass_color := MenuTheme.glass_color()
	m.set_shader_parameter("tint", glass_color)
	m.set_shader_parameter("tint_rgb", Vector3(glass_color.r, glass_color.g, glass_color.b))
	m.set_shader_parameter("rim", MenuTheme.RIM)
	m.set_shader_parameter("size_m", size)
	m.set_shader_parameter("radius_m", MenuTheme.RADIUS_LG / ppm)
	m.set_shader_parameter("rim_m", MenuTheme.RIM_WIDTH / ppm)
	m.set_shader_parameter("inset_m", MenuTheme.GLASS_INSET / ppm)
	m.set_shader_parameter("grain", 0.0 if MenuTheme.solid else MenuTheme.GLASS_GRAIN)
	m.set_shader_parameter("grain_cell_m", MenuTheme.GLASS_GRAIN_CELL)
	m.set_shader_parameter("sheen", 0.0 if MenuTheme.solid else MenuTheme.GLASS_SHEEN)
	m.set_shader_parameter("rim_top", MenuTheme.RIM_TOP)
	m.set_shader_parameter("rim_bottom", MenuTheme.RIM_BOTTOM)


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


## The pointer moved over the screen. A hand is never quite still, so only what
## can change the picture wakes it: another control under the pointer, or
## something being dragged.
func pointer_move(pixel: Vector2) -> void:
	var was := viewport.gui_get_hovered_control()
	var e := InputEventMouseMotion.new()
	e.position = pixel
	e.global_position = pixel
	e.relative = pixel - _last_pixel
	_last_pixel = pixel
	viewport.push_input(e, true)
	if _button_down or viewport.gui_get_hovered_control() != was:
		wake()


## One more layer of controls, hidden until show_layer(): a page can stay on
## its own while another page shows.
func new_layer() -> Control:
	var layer := Control.new()
	layer.size = Vector2(viewport.size)
	layer.visible = false
	viewport.add_child(layer)
	layer.child_entered_tree.connect(func(_page: Node) -> void: wake())
	return layer


## Shows one layer and hides the one before it.
func show_layer(layer: Control) -> void:
	if ui_root:
		ui_root.visible = false
	ui_root = layer
	ui_root.visible = true
	wake()


## The screen's page was replaced (menu.gd): see DOUBLE_CLICK_MS.
func page_changed() -> void:
	_page_is_new = true


## False for the moment in which a press would be taken for a double click.
func takes_clicks() -> bool:
	return not _page_is_new or Time.get_ticks_msec() - _clicked_ms >= DOUBLE_CLICK_MS


## True while the pointer's button is held down on the screen.
func is_held() -> bool:
	return _button_down


## The pointer's button went down or up over the screen (a click is both).
func pointer_button(pixel: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> void:
	if button == MOUSE_BUTTON_LEFT:
		if pressed and not takes_clicks():
			return
		if pressed:
			_page_is_new = false
		elif not _button_down:
			return
		_button_down = pressed
	wake()
	var e := InputEventMouseButton.new()
	if button in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		e.factor = SCROLL_FACTOR
	e.position = pixel
	e.global_position = pixel
	e.button_index = button
	e.pressed = pressed
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
	viewport.push_input(e, true)
	# After the click has done its work: building a big page takes a while.
	if button == MOUSE_BUTTON_LEFT:
		_clicked_ms = Time.get_ticks_msec()


## Scrolls whatever is under the pointer: positive `steps` scrolls down.
func pointer_scroll(pixel: Vector2, steps: int) -> void:
	var button := MOUSE_BUTTON_WHEEL_DOWN if steps > 0 else MOUSE_BUTTON_WHEEL_UP
	for i in absi(steps):
		pointer_button(pixel, true, button)
		pointer_button(pixel, false, button)


## The pointer left the screen. A button still held comes up out there, so
## nothing is clicked and no card stays pressed.
func pointer_exit() -> void:
	pointer_move(OFF_SCREEN)
	if _button_down:
		pointer_button(OFF_SCREEN, false)


const OFF_SCREEN := Vector2(-100, -100)
