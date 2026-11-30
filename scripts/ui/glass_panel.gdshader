// The menus' frosted glass (Phase 6, docs/MENU_STYLE.md): a tinted,
// see-through rounded panel with a thin light rim, a fine static grain and a
// faint sheen toward the top. Deliberately cheap for the Quest: no blur of
// what's behind it, no extra passes, one small shader on one quad.
// The values come from scripts/ui/menu_theme.gd (menu_screen_3d.gd sets them).
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform vec4 tint : source_color = vec4(0.086, 0.11, 0.157, 0.82);
uniform vec4 rim : source_color = vec4(1.0, 1.0, 1.0, 0.16);
// The panel's size and corner radius in meters, and the rim's width.
uniform vec2 size_m = vec2(1.6, 1.0);
uniform float radius_m = 0.036;
uniform float rim_m = 0.003;
// How strong the frosted grain is, and how bright the top sheen.
uniform float grain = 0.04;
uniform float sheen = 0.035;

// Distance from p to a rounded rectangle of half-size b and corner radius r.
float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = (UV - 0.5) * size_m;
	float d = rounded_box(p, size_m * 0.5, radius_m);
	float aa = max(fwidth(d), 0.0005);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float edge = 1.0 - smoothstep(0.0, rim_m + aa, -d);
	// A fixed grain, about 1 mm across: it reads as frosted, not as noise.
	vec2 cell = floor(UV * size_m * 1000.0);
	float n = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 color = tint.rgb + (n - 0.5) * grain + sheen * (1.0 - UV.y);
	color = mix(color, rim.rgb, edge * rim.a);
	ALBEDO = color;
	ALPHA = inside * max(tint.a, edge * rim.a);
}
