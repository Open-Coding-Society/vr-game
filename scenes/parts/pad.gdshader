shader_type spatial;
// The mark on the desk where a part goes: a thin rounded outline and a faint
// fill, so it reads as a drawn place and not as a slab lying there. For a
// PlaneMesh of the same `size` (meters).
render_mode unshaded, shadows_disabled;

uniform vec2 size = vec2(0.1, 0.1);
uniform vec4 color : source_color = vec4(0.62, 0.8, 1.0, 1.0);
uniform float line = 0.0025;
uniform float corner = 0.008;
uniform float fill : hint_range(0.0, 1.0) = 0.22;

void fragment() {
	vec2 from_corner = abs(UV - 0.5) * size - size * 0.5 + corner;
	float outside = length(max(from_corner, 0.0)) + min(max(from_corner.x, from_corner.y), 0.0) - corner;
	float soft = max(fwidth(outside), 0.0002);
	float inside = 1.0 - smoothstep(-soft, 0.0, outside);
	float edge = smoothstep(-line - soft, -line, outside);
	ALBEDO = color.rgb;
	ALPHA = inside * mix(fill, 1.0, edge);
}
