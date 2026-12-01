// The menus' frosted glass (Phase 6): a tinted, see-through rounded panel
// with a thin light rim brighter along the top, a soft static frost and a
// faint sheen toward the top, with the menu's UI drawn on it. Cheap on
// purpose for the Quest: no blur of what's behind, one quad, one pass.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

#include "res://scripts/ui/glass_panel.gdshaderinc"

void fragment() {
	vec4 u = texture(ui, UV);
	vec2 shape = panel_shape(UV);
	ALBEDO = panel_color(UV, shape.y, u);
	float glass_alpha = clamp(tint.a + sheen * (1.0 - UV.y), 0.0, 1.0);
	ALPHA = shape.x * max(max(glass_alpha, shape.y), u.a);
}
