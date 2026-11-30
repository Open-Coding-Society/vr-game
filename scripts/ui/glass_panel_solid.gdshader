// The glass panel's solid fallback (MenuTheme.solid, "Reduce transparency"):
// the same panel and UI, fully opaque. It's drawn in the opaque pass and
// writes depth, so the room behind it isn't drawn twice; the rounded corners
// are cut with an alpha scissor rather than blended.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://scripts/ui/glass_panel.gdshaderinc"

void fragment() {
	vec2 shape = panel_shape(UV);
	ALBEDO = panel_color(UV, shape.y, texture(ui, UV));
	ALPHA = shape.x;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
