shader_type spatial;
// Pelicarn pond surface for flat pond patches (expedition_terrain._patch with UV.x =
// 0 at the centre and 1 at the rim). Deeper colour in the middle, a soft wobbling
// foam/edge line, rings that spread out now and then (rain-drop / fish ripples),
// drifting light streaks and sun glints. Made through ArtKit.material(color, "pond").
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 shallow_color : source_color = vec3(0.35, 0.78, 0.78);
uniform vec3 deep_color : source_color = vec3(0.10, 0.40, 0.48);
uniform vec3 foam_color : source_color = vec3(0.95, 0.97, 0.92);
uniform float edge_foam : hint_range(0.0, 1.0) = 0.8;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.7;
uniform float glitter_strength : hint_range(0.0, 4.0) = 1.4;

varying vec3 world_pos;
varying float glitter;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Expanding ring in a 3 m cell: one ring every few seconds at a random spot.
float ripple(vec2 p, float t) {
	vec2 cell = floor(p / 3.0);
	float r = hash12(cell);
	float period = 3.0 + r * 4.0;
	float k = floor((t + r * 10.0) / period);
	float age = fract((t + r * 10.0) / period) * period;
	vec2 centre = (cell + vec2(hash12(cell + k * 1.7), hash12(cell + k * 2.3 + 5.0)) * 0.7 + 0.15) * 3.0;
	float d = length(p - centre);
	float rad = age * 0.55;
	float ring = 1.0 - smoothstep(0.0, 0.06, abs(d - rad));
	ring += 0.6 * (1.0 - smoothstep(0.0, 0.05, abs(d - rad * 0.6)));
	return ring * (1.0 - smoothstep(0.3, 1.4, age)) * step(0.35, hash12(cell + k));
}

void fragment() {
	float t = TIME;
	float r = clamp(UV.x, 0.0, 1.0);
	float wob = vnoise(world_pos.xz * 0.9 + vec2(t * 0.2, -t * 0.15));
	vec3 col = mix(deep_color, shallow_color, smoothstep(0.1, 0.9, r + (wob - 0.5) * 0.15));
	// Drifting light streaks.
	float s = vnoise(world_pos.xz * vec2(0.35, 0.8) + vec2(t * 0.08, 0.0));
	col = mix(col, shallow_color * 1.12, smoothstep(0.62, 0.7, s) * smoothstep(0.82, 0.7, s) * 0.35);
	// Rings.
	float rip = ripple(world_pos.xz, t) * ripple_strength * (1.0 - smoothstep(0.8, 0.95, r));
	col = mix(col, foam_color, clamp(rip, 0.0, 1.0) * 0.7);
	// Soft edge foam that breathes.
	float edge = smoothstep(0.9 - 0.03 * sin(t * 1.3 + wob * 6.0), 0.97, r + (wob - 0.5) * 0.05);
	col = mix(col, foam_color, edge * edge_foam);
	// Glints.
	vec2 gp = world_pos.xz * 2.2;
	vec2 gc = floor(gp);
	float gr = hash12(gc);
	float dot_ = 1.0 - smoothstep(0.03, 0.08, length(fract(gp) - 0.5 + (vec2(hash12(gc + 3.0), hash12(gc + 9.0)) - 0.5) * 0.5));
	glitter = dot_ * step(0.6, gr) * smoothstep(0.7, 1.0, sin(t * (2.0 + gr * 3.0) + gr * 30.0)) * (1.0 - edge);
	ALBEDO = col;
	ROUGHNESS = 0.75;
	SPECULAR = 0.1;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = mix(0.45, 1.0, smoothstep(-0.1, 0.4, ndl)) * mix(0.6, 1.0, ATTENUATION);
	if (!LIGHT_IS_DIRECTIONAL) {
		lit = smoothstep(-0.1, 0.4, ndl) * ATTENUATION;
	}
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 hv = normalize(LIGHT + VIEW);
		float lobe = smoothstep(0.5, 0.95, max(dot(NORMAL, hv), 0.0));
		SPECULAR_LIGHT += LIGHT_COLOR * glitter * glitter_strength * lobe * ATTENUATION;
	}
}
