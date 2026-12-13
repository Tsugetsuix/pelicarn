shader_type spatial;
// Pelicarn chunky stylized surface: soft three-step toon ramp with cool shadows,
// a faint brush-noise along the light/shadow edge (kept calm), rim light, soft backlight
// (subsurface look) on foliage-coloured surfaces, optional top/side colours (grass on
// top, earth on the sides), large-scale noise tint, faceted (low-poly) normals,
// toon glint + sheen for metals and emission for glowing bits.
// Usually made through ArtKit.material(color, kind) or scripts/art/look_toonify.gd.
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 albedo : source_color = vec3(0.8);
uniform vec3 side_color : source_color = vec3(0.6, 0.45, 0.3);
uniform float two_tone : hint_range(0.0, 1.0) = 0.0;     // 1 = top colour on up-facing faces
uniform float use_vertex_color : hint_range(0.0, 1.0) = 0.0;  // 1 = albedo times the mesh's vertex colours (island terrain)
uniform float top_threshold : hint_range(0.0, 1.0) = 0.6;
uniform float noise_strength : hint_range(0.0, 1.0) = 0.0;
uniform float noise_scale = 0.08;                         // world-space frequency
uniform float grain_strength : hint_range(0.0, 1.0) = 0.0;  // wood streaks
uniform float faceted : hint_range(0.0, 1.0) = 0.0;       // 1 = flat-shaded facets (rock)
uniform float side_facets : hint_range(0.0, 1.0) = 0.7;   // two-tone ground/grass: flat facets on the steep sides (cliffs)
uniform float band_softness : hint_range(0.01, 1.0) = 0.22;
uniform float shade_level : hint_range(0.0, 1.0) = 0.18;  // light that still reaches the dark band
uniform float rim_strength : hint_range(0.0, 2.0) = 0.25;
uniform float rim_width : hint_range(0.0, 1.0) = 0.35;
uniform float glint_strength : hint_range(0.0, 4.0) = 0.0;
uniform float glint_size : hint_range(0.0, 1.0) = 0.25;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float emission_strength : hint_range(0.0, 16.0) = 0.0;
// Painterly finish (on by default, subtle):
uniform float brush_strength : hint_range(0.0, 0.5) = 0.02;   // soft strokes in the colour
uniform float brush_scale = 1.4;                              // strokes per metre
uniform float ramp_mid : hint_range(0.0, 1.0) = 0.62;         // middle step of the light ramp
uniform vec3 shadow_tint : source_color = vec3(0.80, 0.80, 1.0); // cool shift of sunlight in the shade
uniform float backlight : hint_range(0.0, 2.0) = 0.55;        // only on foliage-coloured (green) surfaces

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 local_pos;
varying float brush_n;
varying float leafy;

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
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	local_pos = VERTEX;
}

void fragment() {
	vec3 n_world = normalize(world_normal);
	vec3 col = albedo * mix(vec3(1.0), COLOR.rgb, use_vertex_color);
	if (faceted > 0.5) {
		vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = fn;
		n_world = normalize((INV_VIEW_MATRIX * vec4(fn, 0.0)).xyz);
		// Crisp facets: each face orientation gets its own slight tint.
		col *= 1.0 + (hash13(floor(n_world * 3.5 + 0.5) + 2.0) - 0.5) * 0.14;
	}
	if (two_tone > 0.0) {
		float top = smoothstep(top_threshold - 0.08, top_threshold + 0.08, n_world.y);
		col = mix(side_color, col, mix(1.0, top, two_tone));
		// Steep sides (cliffs, banks) read as chunky flat facets; tops stay smooth.
		if (side_facets > 0.0 && faceted < 0.5) {
			vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
			float k = (1.0 - top) * side_facets * two_tone;
			NORMAL = normalize(mix(NORMAL, fn, k));
		}
	}
	if (noise_strength > 0.0) {
		float n = vnoise3(world_pos * noise_scale) * 0.65 + vnoise3(world_pos * noise_scale * 3.1) * 0.35;
		col *= 1.0 + (n - 0.5) * 2.0 * noise_strength;
	}
	if (grain_strength > 0.0) {
		// Long streaks running along the local Y axis (posts, logs, upright planks).
		float g = vnoise3(local_pos * vec3(7.0, 0.35, 7.0));
		col *= 1.0 - grain_strength * smoothstep(0.35, 0.75, g);
	}
	// Brush strokes: stretched world-space noise, faded out with distance so far
	// surfaces stay calm (and don't shimmer).
	brush_n = 0.5;
	float brush_fade = (1.0 - smoothstep(14.0, 45.0, length(VERTEX))) * (1.0 - step(0.5, faceted));
	if (brush_strength > 0.0 && brush_fade > 0.0) {
		vec3 bp = world_pos * brush_scale;
		vec3 stretch = abs(n_world.y) > 0.6 ? vec3(1.0, 1.0, 3.2) : vec3(1.0, 3.2, 1.0);
		float b = vnoise3(bp * stretch) * 0.7 + vnoise3(bp * stretch * 2.3 + 7.0) * 0.3;
		brush_n = mix(0.5, b, brush_fade);
		col *= 1.0 + (brush_n - 0.5) * 2.0 * brush_strength;
	}
	// How "leafy" the colour is (green dominant): drives the soft backlight.
	leafy = smoothstep(0.02, 0.12, col.g - max(col.r, col.b) * 0.92) * step(metallic, 0.2)
		* (1.0 - smoothstep(0.45, 0.85, n_world.y));  // not on flat ground
	ALBEDO = clamp(col, 0.0, 1.0);
	METALLIC = metallic;
	ROUGHNESS = roughness;
	EMISSION = col * emission_strength;
}

// Lighting lives in the shared include (also used by foliage.gdshader).
#define TOON_BRUSH brush_n
#define TOON_LEAFY leafy
#define TOON_RAMP_MID ramp_mid
#define TOON_SHADOW_TINT shadow_tint
#define TOON_BACKLIGHT backlight
// Faceted rock gets crisper light/shadow steps.
#define TOON_SOFT (faceted > 0.5 ? band_softness * 0.45 : band_softness)
#include "res://shaders/toon_light.gdshaderinc"
