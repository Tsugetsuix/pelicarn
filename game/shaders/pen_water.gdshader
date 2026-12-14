shader_type spatial;
// Water (or dust, mud, snow) in a pen's basin (enclosure.gd). Watery fills
// ripple gently and catch the light; `stir` (0..1, eased back down by the
// pen) makes rings spread when an animal drinks or splashes in.
render_mode cull_back;

uniform vec4 tint : source_color = vec4(0.1, 0.45, 0.6, 1.0);
// 1 = water (ripples, glossy), 0 = dry fill (dust, mud, snow): matte, still.
uniform float wet = 1.0;
uniform float stir = 0.0;
// Radius of the water disc in its mesh (m).
uniform float radius = 0.62;

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

// Soft wavy height from a few drifting sine waves in different directions.
float waves(vec2 p, float t) {
	float h = sin(dot(p, vec2(9.0, 4.0)) + t * 1.3);
	h += sin(dot(p, vec2(-5.0, 11.0)) - t * 1.1) * 0.8;
	h += sin(dot(p, vec2(13.0, -7.0)) + t * 1.7) * 0.5;
	h += sin(dot(p, vec2(3.0, 17.0)) - t * 0.9) * 0.35;
	return h / 2.65;
}

void fragment() {
	float r = length(lp.xz) / radius;
	float t = TIME;
	float w = waves(lp.xz, t);
	// Rings from the middle when stirred.
	w += sin(r * 30.0 - t * 7.0) * stir * (1.0 - r) * 1.4;
	w *= wet;
	vec3 deep = tint.rgb * 0.62;
	vec3 shallow = mix(tint.rgb, vec3(0.7, 0.92, 1.0), 0.22 * wet);
	vec3 col = mix(shallow, deep, (1.0 - r) * 0.6 * wet);
	// Glints on the crests and a bright line where the water meets the tub.
	col += vec3(0.85, 0.95, 1.0) * smoothstep(0.55, 0.95, w) * 0.22 * wet;
	col = mix(col, vec3(0.82, 0.93, 1.0), smoothstep(0.88, 0.99, r) * 0.3 * wet);
	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.08, wet);
	METALLIC = 0.1 * wet;
	SPECULAR = mix(0.2, 0.7, wet);
	NORMAL_MAP = normalize(vec3(0.5 + w * 0.1, 0.5 + w * 0.07, 1.0));
	NORMAL_MAP_DEPTH = wet;
}
