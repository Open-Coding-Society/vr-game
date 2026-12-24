shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// The soft painted shadows under the lab's extras, all in one draw call.
// UV is the place on the shadow and UV2 half its size (meters); vertex color
// is how soft its edge is (r, meters) and how dark it is (g).
void fragment() {
	vec2 past = max(abs(UV) - UV2, vec2(0.0));
	float away = length(past) / COLOR.r;
	float fade = 1.0 - smoothstep(0.0, 1.0, away);
	ALBEDO = vec3(0.05, 0.06, 0.08);
	ALPHA = COLOR.g * fade * fade;
}
