shader_type spatial;
// The desk's plain-colored small things (wires, link lights, port rims, LEDs),
// all in one draw call (scripts/open_world/desk_drawing.gd). Vertex color: the
// color, and in alpha how rough it is. UV: how much of the color is paint in
// the room's light (x) and how much is glow (y).
varying vec3 color;

void vertex() {
	color = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
}

void fragment() {
	ALBEDO = color * UV.x;
	EMISSION = color * UV.y;
	SPECULAR = 0.5 * UV.x;
	ROUGHNESS = COLOR.a;
}
