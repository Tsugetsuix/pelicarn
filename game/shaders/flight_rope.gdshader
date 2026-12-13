shader_type spatial;
// Pelicarn winch line: a braided three-strand rope on a cylinder that code stretches
// along its y (WinchLine/Rope). The twist keeps its pitch in metres however long
// the rope is (the stretch is read from the model matrix).
uniform vec3 rope_light : source_color = vec3(0.86, 0.75, 0.55);
uniform vec3 rope_dark : source_color = vec3(0.52, 0.40, 0.26);
uniform float twists_per_m = 6.0;

varying float rope_len;

void vertex() {
	rope_len = length(MODEL_MATRIX[1].xyz);
}

void fragment() {
	float y = UV.y * rope_len * twists_per_m;
	float s = fract(UV.x * 3.0 + y);
	float strand = smoothstep(0.0, 0.18, s) * smoothstep(1.0, 0.55, s);
	ALBEDO = mix(rope_dark, rope_light, strand);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	// Strand bulge on the light.
	NORMAL = normalize(NORMAL + (strand - 0.5) * 0.25 * TANGENT);
}
