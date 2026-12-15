shader_type spatial;
// Pelicarn foliage: the toon surface look (same lighting as toon_surface.gdshader via
// toon_light.gdshaderinc) plus wind. Trees, bushes, grass, flowers and reeds bend away
// from the wind, more towards the top; each plant has its own phase (from its world
// position) and slow gusts roll across the island as waves, so grass ripples.
// Works on MultiMesh instances (MODEL_MATRIX is the instance transform).
// Made through ArtKit.foliage(color, kind, profile) / ArtKit.apply_wind(node).
// Grounded look (pelicarn_look = 1): soft light, mottled leaves (sunny and shady
// clusters) and bark with vertical furrows on wood; no rim.
render_mode blend_mix, depth_draw_opaque, cull_back;

global uniform float pelicarn_look;
global uniform float pelicarn_detail;
#define PELICARN_LOOK_DECLARED

uniform vec3 albedo : source_color = vec3(0.8);
uniform float noise_strength : hint_range(0.0, 1.0) = 0.0;
uniform float noise_scale = 0.08;
uniform float grain_strength : hint_range(0.0, 1.0) = 0.0;
uniform float instance_tint : hint_range(0.0, 0.5) = 0.08;   // per-plant brightness variation
uniform float band_softness : hint_range(0.01, 1.0) = 0.22;
uniform float shade_level : hint_range(0.0, 1.0) = 0.18;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.25;
uniform float rim_width : hint_range(0.0, 1.0) = 0.35;
uniform float glint_strength : hint_range(0.0, 4.0) = 0.0;
uniform float glint_size : hint_range(0.0, 1.0) = 0.25;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float emission_strength : hint_range(0.0, 16.0) = 0.0;
// Grounded leaves (round 6): how far green leaves are pulled to a warm grey of the
// same brightness, how dark the gaps between leaf clusters get, clusters per metre.
uniform float leaf_calm : hint_range(0.0, 1.0) = 0.25;
uniform float leaf_gaps : hint_range(0.0, 0.5) = 0.2;
uniform float leaf_scale : hint_range(0.2, 6.0) = 1.5;

// Wind.
uniform float sway_height = 5.0;        // metres above the plant's origin where sway is full
uniform float sway_amount = 0.15;       // metres of sway at sway_height
uniform float sway_speed = 1.3;
uniform float flutter = 0.03;           // small fast leaf jitter (metres at full height)
uniform float gust_strength : hint_range(0.0, 2.0) = 0.6;   // rolling gust waves
uniform vec2 wind_dir = vec2(0.93, 0.37);

varying vec3 world_pos;
varying vec3 local_pos;
varying float plant_rand;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x),
			mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x),
			mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	plant_rand = hash12(floor(origin.xz * 3.0) + 0.5);
	float h = max(wp.y - origin.y, 0.0);
	float f = clamp(h / max(sway_height, 0.01), 0.0, 1.6);
	f = f * f;
	vec2 wd = normalize(wind_dir);
	vec2 side = vec2(-wd.y, wd.x);
	float t = TIME * sway_speed;
	float ph = plant_rand * 6.2831;
	// Gust waves roll across the island along the wind (grass ripples).
	float g = dot(origin.xz, wd) * 0.11 - TIME * 1.25;
	float gust = smoothstep(-0.2, 1.0, sin(g) * 0.6 + sin(g * 0.43 + 1.7) * 0.4);
	float along = (0.35 + 0.65 * gust) * gust_strength + sin(t + ph) * 0.55 + sin(t * 2.17 + ph * 1.3) * 0.2;
	float across = sin(t * 0.83 + ph * 2.1) * 0.3;
	vec3 disp = vec3(wd.x * along + side.x * across, 0.0, wd.y * along + side.y * across) * sway_amount * f;
	// Fast leaf flutter, from the vertex position so split (flat-shaded) vertices stay together.
	float fl = sin(TIME * 7.0 + dot(wp, vec3(2.7, 3.1, 1.9))) + 0.5 * sin(TIME * 11.0 + dot(wp, vec3(-3.3, 1.7, 2.9)));
	disp += vec3(wd.x, 0.35, wd.y) * fl * flutter * f * (0.5 + 0.5 * gust);
	// Bending pulls the top down a little so it doesn't stretch.
	disp.y -= dot(disp.xz, disp.xz) * 0.5 / max(h, 0.3);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * disp;
	world_pos = wp + disp;
	local_pos = VERTEX;
}

void fragment() {
	vec3 col = albedo * (1.0 + (plant_rand - 0.5) * 2.0 * instance_tint);
	if (noise_strength > 0.0) {
		float n = vnoise3(world_pos * noise_scale) * 0.65 + vnoise3(world_pos * noise_scale * 3.1) * 0.35;
		col *= 1.0 + (n - 0.5) * 2.0 * noise_strength;
	}
	if (pelicarn_look > 0.5) {
		float k = clamp(pelicarn_detail, 0.0, 2.0);
		float near = 1.0 - smoothstep(15.0, 45.0, length(VERTEX));
		if (grain_strength > 0.0) {
			// Bark: vertical furrows and plates.
			float f = vnoise3(local_pos * vec3(18.0, 1.4, 18.0));
			float plates = vnoise3(local_pos * vec3(5.0, 2.0, 5.0));
			col *= 1.0 - (smoothstep(0.55, 0.85, f) * 0.35 + (plates - 0.5) * 0.15) * k * mix(0.4, 1.0, near);
		} else if (emission_strength <= 0.0) {
			// Leaves: clusters catch the sun unevenly; a little warm/cool variation.
			// Round 6 ("lumps of green modelling clay"): calmer green, deeper gaps
			// between clusters, sunny warm clump tops and olive patches.
			float m = vnoise3(world_pos * leaf_scale) * 0.6 + vnoise3(world_pos * leaf_scale * 2.85 + 4.0) * 0.4;
			float lg = dot(col, vec3(0.299, 0.587, 0.114));
			float greenness = smoothstep(0.02, 0.1, col.g - max(col.r, col.b * 1.15));
			col = mix(col, vec3(lg) * vec3(1.06, 1.0, 0.86), leaf_calm * greenness);
			float shade = mix(0.88 + 0.24 * m, 1.0 - leaf_gaps + 2.0 * leaf_gaps * smoothstep(0.2, 0.8, m), greenness);
			col *= mix(1.0, shade, min(k, 1.0));
			col = mix(col, col * vec3(1.1, 1.05, 0.8), smoothstep(0.6, 0.82, m) * 0.4 * greenness);
			float olive = smoothstep(0.55, 0.8, vnoise3(world_pos * 0.3 + 9.0)) * greenness;
			col = mix(col, col * vec3(1.05, 0.95, 0.72), olive * 0.4);
			col = mix(col, col * vec3(1.08, 1.04, 0.86), smoothstep(0.6, 0.8, vnoise3(world_pos * 0.4)) * 0.5 * k);
		}
	} else if (grain_strength > 0.0) {
		float g = vnoise3(local_pos * vec3(7.0, 0.35, 7.0));
		col *= 1.0 - grain_strength * smoothstep(0.35, 0.75, g);
	}
	ALBEDO = clamp(col, 0.0, 1.0);
	ROUGHNESS = roughness;
	EMISSION = col * emission_strength;
}

#include "res://shaders/toon_light.gdshaderinc"
