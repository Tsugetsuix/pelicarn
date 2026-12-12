shader_type spatial;
// Ripple rings for FxKit.fish(): where each leaping fish leaves and re-enters the sea.
// Uses the same timing as fx_critters.gdshader mode 1 (keep the uniforms in step).
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float period = 9.0;
uniform float jump_time = 1.1;
uniform float jump_length = 3.2;

varying float seed;
varying float ring_alpha;

float h1(float n) { return fract(sin(n * 12.9898 + 4.1) * 43758.5453); }
mat3 rot_y(float a) { return mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a))); }

void vertex() {
	seed = h1(float(INSTANCE_ID) + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.11);
	float p = period * (0.7 + 0.6 * seed);
	float tt = mod(TIME + seed * 37.0, p);
	float heading = h1(seed * 3.3 + floor((TIME + seed * 37.0) / p)) * 6.2831;
	// The ring mesh is two flat quads: y = 0 (take-off ring) and y = 1 (landing ring).
	float which = VERTEX.y > 0.5 ? 1.0 : 0.0;
	float age = tt - which * jump_time;
	ring_alpha = (1.0 - smoothstep(0.0, 1.3, age)) * step(0.0, age);
	float sc = 0.4 + age * 1.6;
	vec3 v = vec3(VERTEX.x, 0.0, VERTEX.z) * sc;
	v += vec3(0.0, 0.0, -(which - 0.5) * jump_length);
	v = rot_y(heading) * v;
	v.y += 0.12;
	VERTEX = v;
}

void fragment() {
	vec2 p = UV - 0.5;
	float d = length(p) * 2.0;
	float a = 1.0 - smoothstep(0.0, 0.08, abs(d - 0.8));
	a = max(a, (1.0 - smoothstep(0.0, 0.06, abs(d - 0.5))) * 0.6);
	ALBEDO = vec3(0.95, 0.98, 1.0);
	ALPHA = a * ring_alpha * 0.85;
}
