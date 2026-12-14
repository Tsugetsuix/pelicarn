shader_type spatial;
// Deck light bulbs, lanterns and glass floats (scripts/ship/ship_look.gd):
// each MultiMesh instance's colour is its glass, and it glows in that colour
// at night (`glow`, set from the time of day).
render_mode diffuse_lambert, specular_schlick_ggx;

uniform float glow = 0.0;

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.45;
	EMISSION = COLOR.rgb * glow;
}
