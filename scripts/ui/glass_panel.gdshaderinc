// Shared by the glass panel's two shaders (Phase 6, docs/MENU_STYLE.md): the
// see-through one (glass_panel.gdshader) and the solid fallback
// (glass_panel_solid.gdshader). One quad draws the panel and the UI on it, so
// there's no second quad to sort and no extra overdraw. Every value comes
// from scripts/ui/menu_theme.gd (menu_screen_3d.gd sets them).
//
// Colors are mixed as the numbers in menu_theme.gd (sRGB, as Godot's 2D does),
// and only the result is made linear for the room. Mixed in linear light, a
// 7% white button added almost nothing and vanished on the glass.

// The menu's UI, drawn on top of the glass.
uniform sampler2D ui : filter_linear, repeat_disable;
// Godot makes Color uniforms linear, so the glass's color comes as numbers in
// tint_rgb; only tint's alpha is used.
uniform vec4 tint;
uniform vec3 tint_rgb;
uniform vec4 rim;
// The panel's size and corner radius in meters, the rim's width, and how far
// the shape sits inside the quad's edge (so the edge is anti-aliased too).
uniform vec2 size_m;
uniform float radius_m;
uniform float rim_m;
uniform float inset_m;
// The frost: how strong and how big its cells are (meters), the top sheen,
// and how much brighter the rim is along the top than along the bottom.
uniform float grain;
uniform float grain_cell_m;
uniform float sheen;
uniform float rim_top;
uniform float rim_bottom;

// Distance from p to a rounded rectangle of half-size b and corner radius r.
float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// A cheap hash; the input is kept small so it stays precise on mobile GPUs.
float hash(vec2 p) {
	p = mod(p, 251.0);
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 4375.85453);
}

// Smooth value noise, so the frost is soft, not grain or static.
float frost(vec2 uv) {
	vec2 g = uv * size_m / grain_cell_m;
	vec2 i = floor(g);
	vec2 f = smoothstep(0.0, 1.0, fract(g));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The panel's color and coverage at uv: x = inside (0-1), y = rim strength.
vec2 panel_shape(vec2 uv) {
	vec2 p = (uv - 0.5) * size_m;
	float d = rounded_box(p, size_m * 0.5 - inset_m, radius_m);
	float aa = max(fwidth(d), 0.0001);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float edge = 1.0 - smoothstep(0.0, rim_m + aa, -d);
	return vec2(inside, edge * rim.a * mix(rim_top, rim_bottom, uv.y));
}

// The glass under the UI, then the UI over it. The UI was drawn onto a
// clear viewport, so its colors are already multiplied by their alpha:
// a see-through white card adds light to the glass, as it should.
vec3 panel_color(vec2 uv, float rim_strength, vec4 ui_color) {
	vec3 color = tint_rgb + (frost(uv) - 0.5) * grain + sheen * (1.0 - uv.y);
	color = mix(color, rim.rgb, rim_strength);
	color = clamp(ui_color.rgb + color * (1.0 - ui_color.a), 0.0, 1.0);
	// sRGB to linear, the usual cheap fit.
	return color * (color * (color * 0.305306011 + 0.682171111) + 0.012522878);
}
