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

void fragment() {
	float r = length(lp.xz) / radius;
	float t = TIME;
	// Slow cross ripples, plus rings from the middle when stirred.
	float calm = sin(lp.x * 23.0 + t * 1.7) * sin(lp.z * 19.0 - t * 1.3);
	float rings = sin(r * 34.0 - t * 7.0) * stir * (1.0 - r);
	float w = (calm * 0.5 + rings) * wet;
	vec3 deep = tint.rgb * 0.72;
	vec3 shallow = mix(tint.rgb, vec3(0.75, 0.95, 1.0), 0.28 * wet);
	vec3 col = mix(shallow, deep, smoothstep(0.0, 1.0, 1.0 - r) * 0.55 * wet);
	col += vec3(0.9, 0.97, 1.0) * smoothstep(0.62, 1.0, w) * 0.35 * wet;
	// A bright rim where the water meets the tub.
	col = mix(col, vec3(0.85, 0.95, 1.0), smoothstep(0.86, 0.99, r) * 0.35 * wet);
	ALBEDO = col;
	ROUGHNESS = mix(0.9, 0.06, wet);
	METALLIC = 0.15 * wet;
	SPECULAR = mix(0.2, 0.8, wet);
	NORMAL_MAP = normalize(vec3(0.5 + w * 0.12, 0.5 + w * 0.08, 1.0));
	NORMAL_MAP_DEPTH = wet;
}
