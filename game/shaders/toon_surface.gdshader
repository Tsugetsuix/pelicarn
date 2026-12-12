shader_type spatial;
// Pelicarn chunky stylized surface: soft two-band toon light, rim light, optional
// top/side colours (grass on top, earth on the sides), large-scale noise tint,
// faceted (low-poly) normals, toon glint for metals and emission for glowing bits.
// Usually made through ArtKit.material(color, kind).
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec3 albedo : source_color = vec3(0.8);
uniform vec3 side_color : source_color = vec3(0.6, 0.45, 0.3);
uniform float two_tone : hint_range(0.0, 1.0) = 0.0;     // 1 = top colour on up-facing faces
uniform float top_threshold : hint_range(0.0, 1.0) = 0.6;
uniform float noise_strength : hint_range(0.0, 1.0) = 0.0;
uniform float noise_scale = 0.08;                         // world-space frequency
uniform float grain_strength : hint_range(0.0, 1.0) = 0.0;  // wood streaks
uniform float faceted : hint_range(0.0, 1.0) = 0.0;       // 1 = flat-shaded facets
uniform float band_softness : hint_range(0.01, 1.0) = 0.22;
uniform float shade_level : hint_range(0.0, 1.0) = 0.18;  // light that still reaches the dark band
uniform float rim_strength : hint_range(0.0, 2.0) = 0.25;
uniform float rim_width : hint_range(0.0, 1.0) = 0.35;
uniform float glint_strength : hint_range(0.0, 4.0) = 0.0;
uniform float glint_size : hint_range(0.0, 1.0) = 0.25;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float emission_strength : hint_range(0.0, 16.0) = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 local_pos;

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
	if (faceted > 0.5) {
		vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = fn;
		n_world = normalize((INV_VIEW_MATRIX * vec4(fn, 0.0)).xyz);
	}
	vec3 col = albedo;
	if (two_tone > 0.0) {
		float top = smoothstep(top_threshold - 0.08, top_threshold + 0.08, n_world.y);
		col = mix(side_color, albedo, mix(1.0, top, two_tone));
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
	ALBEDO = clamp(col, 0.0, 1.0);
	METALLIC = metallic;
	ROUGHNESS = roughness;
	EMISSION = col * emission_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float soft = band_softness;
	// Two soft bands: shadow side keeps a little light, lit side is flat and bright.
	float band = smoothstep(-soft * 0.3, soft, ndl);
	float lit;
	if (LIGHT_IS_DIRECTIONAL) {
		// ATTENUATION is the shadow here: shadows fall into the same soft dark band.
		lit = mix(shade_level, 1.0, band * smoothstep(0.1, 0.6, ATTENUATION));
		// A gentle falloff inside the lit band keeps round shapes readable.
		lit *= mix(0.78, 1.0, clamp(ndl, 0.0, 1.0));
	} else {
		lit = band * ATTENUATION;
	}
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit;

	// Rim light on the edges facing away from the camera, a bit stronger on the lit side.
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(1.0 - rim_width, 1.0 - rim_width + 0.18, 1.0 - ndv);
	rim *= mix(0.35, 1.0, smoothstep(-0.3, 0.4, ndl));
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * rim * rim_strength * (LIGHT_IS_DIRECTIONAL ? mix(0.5, 1.0, ATTENUATION) : ATTENUATION);

	// Toon glint (polished brass etc.).
	if (glint_strength > 0.0) {
		vec3 hv = normalize(LIGHT + VIEW);
		float s = pow(max(dot(NORMAL, hv), 0.0), mix(160.0, 12.0, glint_size));
		s = smoothstep(0.45, 0.6, s);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * s * glint_strength * ATTENUATION;
	}
}
