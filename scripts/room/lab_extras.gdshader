shader_type spatial;
// Everything the lab's extras are made of (scripts/room/lab_extras.gd), so a
// whole wall of them is one draw call. Vertex color: r is which thing a
// corner belongs to, and things not in `shown` fold away to nothing; g is how
// much it glows (little lights and screens).
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic;
// Shade, roughness and metal, as the models' own maps.
uniform sampler2D surface : hint_default_white, filter_linear_mipmap;
uniform float metal = 0.0;
uniform float rough = 0.75;
uniform int shown = 1;
varying float glow;

void vertex() {
	int thing = int(COLOR.r * 255.0 + 0.5);
	if (((shown >> thing) & 1) == 0) {
		VERTEX = vec3(0.0);
	}
	glow = COLOR.g;
}

void fragment() {
	vec3 color = texture(picture, UV).rgb;
	vec3 orm = texture(surface, UV).rgb;
	ALBEDO = color * (1.0 - glow);
	EMISSION = color * glow;
	AO = orm.r;
	ROUGHNESS = orm.g * rough;
	METALLIC = orm.b * metal;
	SPECULAR = 0.5 * (1.0 - glow);
}
