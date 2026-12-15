shader_type spatial;
// Pelicarn stylized sea (also used for ponds via ArtKit.material(color, "water")).
// Gentle rolling waves, shallow-to-deep colour gradient from the depth buffer,
// soft foam where water meets land plus foam lines that roll in towards the shore,
// small cartoon whitecaps on the wave crests, sun glitter, slow colour patches and a
// toon sun sparkle. Transparent so the sea floor / beach shows through in the shallows.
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
uniform float streak_strength : hint_range(0.0, 1.0) = 0.08;   // round 7: was 0.12
uniform float whitecap_strength : hint_range(0.0, 1.0) = 0.2;    // white crests on the waves (round 6: was 0.75, "broad white streaks"; round 7: was 0.3, "large ocean streaks")
uniform float whitecap_near : hint_range(0.0, 80.0) = 30.0;      // metres: crests fade out closer than this (at swimming height they stretched into huge white bands)
uniform float whitecap_low_cam : hint_range(0.0, 20.0) = 6.0;    // camera height (m above the sea) below which crests fade further
uniform float shore_lines : hint_range(0.0, 1.0) = 0.45;         // foam lines rolling to the shore (round 6: was 1.0; round 7: was 0.6)
uniform float shore_foam : hint_range(0.0, 1.0) = 0.7;           // round 7: opacity of the foam band at the shore (was a solid white rim)
uniform float shore_break : hint_range(0.0, 1.0) = 0.55;         // round 7: how much the band breaks up along the coast (0 = even line)
uniform float waterline_foam : hint_range(0.0, 1.0) = 0.5;       // round 7: thin foam line on steep rock, hulls and bodies (was 0.9)
uniform float depth_wobble : hint_range(0.0, 0.4) = 0.12;        // round 7: noise on the shallow-to-deep blend so its contours aren't drawn lines
uniform float body_clear : hint_range(0.0, 1.0) = 0.85;           // how clear the water stays over a swimmer, hull or rock face just under the surface
uniform float body_depth : hint_range(0.1, 6.0) = 2.0;           // metres: fully clear down to half this, back to the normal sea by this depth (keep under the sea floor depth near islands, ~2.6 m)
uniform float body_alpha : hint_range(0.0, 1.0) = 0.2;           // opacity of the water over such things (the shallows over sand are shallow_alpha)
uniform float glitter_strength : hint_range(0.0, 4.0) = 1.6;     // twinkling sun glints
uniform float tint_strength : hint_range(0.0, 1.0) = 0.35;       // slow teal/blue colour patches
uniform vec3 tint_color : source_color = vec3(0.10, 0.52, 0.60);

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

// Layered distance haze and low sea mist (only on the sea: look_air.gd turns it on).
#include "res://shaders/look_haze.gdshaderinc"

varying vec3 world_pos;
varying float wave_h;
varying float glitter;
varying float haze_keep;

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
	wave_h = w.x;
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
	// How flat the thing behind the water is: 1 on a gentle sea bed or beach,
	// 0 on steep things such as a swimmer's body, a rock face or the hull.
	// Only flat ground gets the wide shore foam; steep things get a thin
	// waterline, so bodies under the surface show tinted, not white.
	float flatness = 1.0;
	if (abs(vpos.w) > 1e-7) {
		vpos.xyz /= vpos.w;
		vec3 behind = (INV_VIEW_MATRIX * vec4(vpos.xyz, 1.0)).xyz;
		vec3 bn = cross(dFdx(behind), dFdy(behind));
		float bl = length(bn);
		flatness = bl > 1e-6 ? smoothstep(0.86, 0.97, abs(bn.y) / bl) : 1.0;
		depth = max(world_pos.y - behind.y, 0.0);
		// Also limit by distance along the view ray, so steep views over a beach stay shallow.
		float ray = max(length(vpos.xyz) - length(VERTEX), 0.0);
		depth = min(depth, ray);
	}

	float dt = clamp(depth / depth_range, 0.0, 1.0);
	float wob = vnoise(world_pos.xz * 0.05 + vec2(t * 0.01, 0.0)) - 0.5;
	vec3 col = mix(shallow_color, deep_color, smoothstep(0.0, 1.0, clamp(sqrt(dt) + wob * depth_wobble * 2.0, 0.0, 1.0)));
	float view_dist = length(VERTEX);

	// Big slow colour patches so open water isn't one flat blue.
	if (tint_strength > 0.0) {
		float cn = vnoise(world_pos.xz * 0.012 + vec2(t * 0.02, -t * 0.015)) * 0.7
			+ vnoise(world_pos.xz * 0.04 - vec2(t * 0.03, 0.0)) * 0.3;
		col = mix(col, tint_color, smoothstep(0.45, 0.8, cn) * tint_strength * dt);
		col *= 1.0 + (cn - 0.5) * 0.12 * dt;
	}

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
	// Round 7: the band breaks up along the coast and never goes solid white.
	float along_coast = smoothstep(0.25, 0.75, vnoise(world_pos.xz * 0.18 + vec2(t * 0.03, -t * 0.02)));
	foam *= shore_foam * mix(1.0 - shore_break, 1.0, along_coast);
	float waterline = (1.0 - smoothstep(0.05, 0.14, depth + (fn - 0.5) * 0.06)) * waterline_foam;
	foam = mix(waterline, foam, flatness);

	// Foam lines that roll in towards the shore and fade as they arrive.
	if (shore_lines > 0.0) {
		float band_w = foam_width * 4.0;
		float lw = vnoise(world_pos.xz * 0.45 + vec2(3.1, t * 0.1));
		float phase = depth / (foam_width * 1.3) + t * 0.55 + lw * 0.6;
		float line = abs(fract(phase) - 0.5) * 2.0;           // 0 at the line centre
		line = 1.0 - smoothstep(0.08, 0.2, line);
		float reach = (1.0 - smoothstep(band_w * 0.4, band_w, depth)) * smoothstep(fw * 0.5, fw * 1.1, depth);
		float broken = smoothstep(0.35, 0.55, vnoise(world_pos.xz * 0.8 - vec2(t * 0.2, t * 0.12)));
		foam = max(foam, line * reach * broken * shore_lines * 0.85 * flatness);
	}

	// Cartoon whitecaps: short broken white dashes riding the crests of the two big
	// wave trains (same phase as waves(), so they move with the swell).
	if (whitecap_strength > 0.0) {
		vec2 d1 = normalize(vec2(1.0, 0.35));
		vec2 d2 = normalize(vec2(-0.45, 1.0));
		float n1 = vnoise(world_pos.xz * 0.2 + vec2(7.0, t * 0.05));
		float n2 = vnoise(world_pos.xz * 0.24 - vec2(t * 0.04, 3.0));
		float p1 = dot(d1, world_pos.xz) * 0.16 * wave_scale + t * 1.0 + (n2 - 0.5) * 1.4;
		float p2 = dot(d2, world_pos.xz) * 0.27 * wave_scale + t * 1.3 + (n1 - 0.5) * 1.4;
		float c1 = smoothstep(0.985, 0.996, sin(p1)) + 0.5 * smoothstep(0.9, 0.93, sin(p1 + 0.35)) * smoothstep(0.995, 0.97, sin(p1 + 0.35));
		float c2 = smoothstep(0.988, 0.997, sin(p2));
		float dash1 = smoothstep(0.6, 0.64, n1);
		float dash2 = smoothstep(0.62, 0.66, n2);
		float cap = max(min(c1, 1.0) * dash1, c2 * dash2 * 0.8);
		cap *= 1.0 - smoothstep(90.0, 220.0, view_dist);
		// Never right in front of the camera, and less of it from swimming height.
		float cam_h = INV_VIEW_MATRIX[3].y - world_pos.y;
		cap *= smoothstep(whitecap_near * 0.4, whitecap_near, view_dist);
		cap *= mix(0.35, 1.0, smoothstep(1.0, whitecap_low_cam, cam_h));
		cap *= smoothstep(0.2, 0.7, dt);
		foam = max(foam, cap * whitecap_strength);
	}

	// Sun glitter: tiny cells that twinkle on and off (lit in light()).
	glitter = 0.0;
	if (glitter_strength > 0.0) {
		vec2 gp = world_pos.xz * 1.1;
		vec2 gc = floor(gp);
		float gr = hash12(gc);
		vec2 gf = fract(gp) - vec2(0.3 + 0.4 * hash12(gc + 7.1), 0.3 + 0.4 * hash12(gc + 3.7));
		float dot_ = 1.0 - smoothstep(0.03, 0.09, length(gf));
		float tw = smoothstep(0.75, 1.0, sin(TIME * (2.0 + gr * 3.0) + gr * 40.0));
		glitter = dot_ * tw * step(0.8, gr) * (1.0 - smoothstep(40.0, 90.0, view_dist)) * (1.0 - foam);
	}

	// Steep things just under the surface (a swimmer's body, the hull, a rock face):
	// clear water with a little deep-blue tint, so a swimmer keeps their colours
	// instead of turning into a pale turquoise ghost.
	float body = (1.0 - flatness) * (1.0 - smoothstep(body_depth * 0.5, body_depth, depth)) * body_clear;
	col = mix(col, mix(deep_color, shallow_color, 0.35), body);
	col = mix(col, foam_color, foam);
	ALBEDO = col;
	ROUGHNESS = 0.4;
	SPECULAR = 0.25;
	ALPHA = mix(shallow_alpha, 1.0, smoothstep(0.0, 0.5, dt));
	ALPHA = mix(ALPHA, body_alpha, body);
	ALPHA = max(ALPHA, foam);
	// Air: the far sea settles into the same haze as the islands.
	haze_keep = 1.0;
	if (haze_enabled) {
		vec4 hz = look_haze(INV_VIEW_MATRIX[3].xyz, world_pos);
		haze_keep = 1.0 - hz.a;
		ALBEDO *= haze_keep;
		EMISSION = hz.rgb * hz.a;
		ALPHA = mix(ALPHA, 1.0, hz.a);
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = mix(0.35, 1.0, smoothstep(-0.1, 0.4, ndl)) * mix(0.55, 1.0, ATTENUATION);
	if (!LIGHT_IS_DIRECTIONAL) {
		lit = smoothstep(-0.1, 0.4, ndl) * ATTENUATION;
	}
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit;
	float sp_keep = haze_keep * haze_keep;
	// Toon sparkle where the sun reflects.
	vec3 hv = normalize(LIGHT + VIEW);
	float sp = pow(max(dot(NORMAL, hv), 0.0), 220.0);
	sp = smoothstep(0.35, 0.5, sp);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * sp * sparkle_strength * ATTENUATION * sp_keep;
	// Glitter shows on the sun side of the view (a wide lobe round the reflection).
	if (LIGHT_IS_DIRECTIONAL && glitter > 0.0) {
		float lobe = smoothstep(0.9, 0.985, max(dot(NORMAL, hv), 0.0));
		SPECULAR_LIGHT += LIGHT_COLOR * glitter * glitter_strength * lobe * ATTENUATION * sp_keep;
	}
}
