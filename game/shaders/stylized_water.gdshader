shader_type spatial;
// Pelicarn stylized sea (also used for ponds via ArtKit.material(color, "water")).
// Gentle rolling waves, shallow-to-deep colour gradient from the depth buffer,
// soft foam where water meets land, toon sun sparkle. Transparent so the sea floor
// / beach shows through in the shallows.
render_mode blend_mix, depth_draw_always, cull_back;

uniform vec3 shallow_color : source_color = vec3(0.30, 0.82, 0.78);
uniform vec3 deep_color : source_color = vec3(0.06, 0.34, 0.58);
uniform vec3 far_color : source_color = vec3(0.10, 0.42, 0.64);   // tint at grazing angles
uniform vec3 foam_color : source_color = vec3(0.97, 0.98, 0.95);
uniform float depth_range = 7.0;          // metres from shallow to deep colour
uniform float foam_width = 0.8;          // metres of foam at the shore line
uniform float shallow_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float wave_height = 0.18;
uniform float wave_scale = 1.0;           // <1 = longer waves
uniform float wave_speed = 0.6;
uniform float sparkle_strength = 1.4;
uniform float streak_strength : hint_range(0.0, 1.0) = 0.12;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

varying vec3 world_pos;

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

// Sum of a few directional sine waves: height and slope.
vec3 waves(vec2 p, float t) {
	vec2 d1 = normalize(vec2(1.0, 0.35));
	vec2 d2 = normalize(vec2(-0.45, 1.0));
	vec2 d3 = normalize(vec2(0.7, -0.8));
	float k1 = 0.16 * wave_scale, k2 = 0.27 * wave_scale, k3 = 0.55 * wave_scale;
	float a1 = 1.0, a2 = 0.55, a3 = 0.25;
	float p1 = dot(d1, p) * k1 + t * 1.0;
	float p2 = dot(d2, p) * k2 + t * 1.3;
	float p3 = dot(d3, p) * k3 + t * 1.9;
	float h = a1 * sin(p1) + a2 * sin(p2) + a3 * sin(p3);
	vec2 g = d1 * (a1 * k1 * cos(p1)) + d2 * (a2 * k2 * cos(p2)) + d3 * (a3 * k3 * cos(p3));
	return vec3(h, g);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 w = waves(world_pos.xz, TIME * wave_speed);
	VERTEX.y += w.x * wave_height;
	world_pos.y += w.x * wave_height;
	vec3 n = normalize(vec3(-w.y * wave_height, 1.0, -w.z * wave_height));
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(n, 0.0)).xyz);
}

void fragment() {
	float t = TIME * wave_speed;
	// Small ripples bend the normal a little (cheap: two scrolling noise samples).
	vec2 q = world_pos.xz * 0.35;
	float r1 = vnoise(q + vec2(t * 0.6, t * 0.2));
	float r2 = vnoise(q * 1.7 - vec2(t * 0.3, t * 0.5));
	vec2 ripple = vec2(r1 - 0.5, r2 - 0.5) * 0.18;
	vec3 wn = vec3(ripple.x, 1.0, ripple.y);
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(normalize(wn), 0.0)).xyz, 0.5));

	// Water depth under this pixel (vertical metres to whatever is behind the surface).
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
#endif
	vec4 vpos = INV_PROJECTION_MATRIX * ndc;
	float depth = 1000.0;
	if (abs(vpos.w) > 1e-7) {
		vpos.xyz /= vpos.w;
		vec3 behind = (INV_VIEW_MATRIX * vec4(vpos.xyz, 1.0)).xyz;
		depth = max(world_pos.y - behind.y, 0.0);
		// Also limit by distance along the view ray, so steep views over a beach stay shallow.
		float ray = max(length(vpos.xyz) - length(VERTEX), 0.0);
		depth = min(depth, ray);
	}

	float dt = clamp(depth / depth_range, 0.0, 1.0);
	vec3 col = mix(shallow_color, deep_color, smoothstep(0.0, 1.0, sqrt(dt)));

	// Grazing angles pick up a lighter, hazier tone (fake reflection of the horizon).
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	col = mix(col, far_color, fres * 0.45);

	// Painterly lighter streaks that drift with the waves.
	float s = vnoise(world_pos.xz * vec2(0.05, 0.12) + vec2(t * 0.05, 0.0));
	s = smoothstep(0.62, 0.7, s) * smoothstep(0.85, 0.7, s);
	col = mix(col, shallow_color * 1.15, s * streak_strength);

	// Shore foam: a soft band plus broken bubbles that pulse with the waves.
	float fn = vnoise(world_pos.xz * 1.3 + vec2(t * 0.4, -t * 0.3));
	float pulse = 0.5 + 0.5 * sin(t * 2.0 + world_pos.x * 0.2 + world_pos.z * 0.15);
	float fw = foam_width * (0.75 + 0.5 * pulse);
	float foam = 1.0 - smoothstep(fw * 0.55, fw, depth + (fn - 0.5) * 0.25);
	float foam_ring = (1.0 - smoothstep(fw * 1.6, fw * 2.2, depth)) * step(0.72, fn) * 0.8;
	foam = clamp(max(foam, foam_ring), 0.0, 1.0);

	col = mix(col, foam_color, foam);
	ALBEDO = col;
	ROUGHNESS = 0.4;
	SPECULAR = 0.25;
	ALPHA = mix(shallow_alpha, 1.0, smoothstep(0.0, 0.5, dt));
	ALPHA = max(ALPHA, foam);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = mix(0.35, 1.0, smoothstep(-0.1, 0.4, ndl)) * mix(0.55, 1.0, ATTENUATION);
	if (!LIGHT_IS_DIRECTIONAL) {
		lit = smoothstep(-0.1, 0.4, ndl) * ATTENUATION;
	}
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit;
	// Toon sparkle where the sun reflects.
	vec3 hv = normalize(LIGHT + VIEW);
	float sp = pow(max(dot(NORMAL, hv), 0.0), 220.0);
	sp = smoothstep(0.35, 0.5, sp);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * sp * sparkle_strength * ATTENUATION;
}
