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
uniform float grain = 0.015;
uniform float sheen = 0.06;
// How much brighter the rim is along the top edge than along the bottom.
uniform float rim_top = 1.9;
uniform float rim_bottom = 0.5;

// Distance from p to a rounded rectangle of half-size b and corner radius r.
float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * size_m;
	float d = rounded_box(p, size_m * 0.5, radius_m);
	float aa = max(fwidth(d), 0.0005);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float edge = 1.0 - smoothstep(0.0, rim_m + aa, -d);
	// A soft, fixed frost: smooth value noise about 4 mm across, so it reads as
	// frosted glass rather than as grain or static.
	vec2 g = UV * size_m * 250.0;
	vec2 i = floor(g);
	vec2 f = smoothstep(0.0, 1.0, fract(g));
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float e = hash(i + vec2(1.0, 1.0));
	float n = mix(mix(a, b, f.x), mix(c, e, f.x), f.y);
	vec3 color = tint.rgb + (n - 0.5) * grain + sheen * (1.0 - UV.y);
	float rim_a = rim.a * mix(rim_top, rim_bottom, UV.y);
	color = mix(color, rim.rgb, edge * rim_a);
	ALBEDO = color;
	ALPHA = inside * max(tint.a + sheen * (1.0 - UV.y), edge * rim_a);
}
