extends RefCounted
## The little lights on the parts: the keyboard's and the servers' LEDs, the
## monitor's, and the light bar on the high-end memory. Dark until their PC is
## on.
##
##   PartLights.on(node)    the PC under `node` came on
##   PartLights.off(node)   it's off
##
## The pieces are their own meshes in the models (KEEP in tools/model_import.gd).
## Lit, they all wear one flat bright material: no real light, nothing extra to
## draw. As with the fans, a part that only lies there has no power.

const FanSpin := preload("res://scripts/parts/fan_spin.gd")
const MenuTheme := preload("res://scripts/ui/menu_theme.gd")

## The pieces that light up, and the ceiling's panels, which don't.
const LIGHTS := ["*_led", "*_leds", "*_lightbar"]
const NOT_THESE := "room_*"
const DARK := Color(0.05, 0.06, 0.06)

static var _lit: StandardMaterial3D = null
static var _dark: StandardMaterial3D = null


static func on(node: Node) -> void:
	for piece in lights_in(node):
		if FanSpin.is_powered(piece, node):
			piece.material_override = lit_material()


static func off(node: Node) -> void:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = DARK
	for piece in lights_in(node):
		piece.material_override = _dark


static func is_lit(piece: MeshInstance3D) -> bool:
	return piece.material_override != null and piece.material_override == _lit


static func lights_in(node: Node) -> Array:
	return node.find_children("*_l*", "MeshInstance3D", true, false).filter(func(piece: Node) -> bool:
		return LIGHTS.any(func(pattern: String) -> bool: return String(piece.name).match(pattern)) \
			and not String(piece.name).match(NOT_THESE))


static func lit_material() -> StandardMaterial3D:
	if _lit == null:
		_lit = StandardMaterial3D.new()
		_lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lit.albedo_color = MenuTheme.DONE
	return _lit
