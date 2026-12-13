// Shared body of fx_sprite.gdshader (glowing, unshaded) and fx_sprite_lit.gdshader
// (lit by the sun/moon like the world). See fx_sprite.gdshader.

// 0 dot, 1 star, 2 puff, 3 leaf, 4 flake, 5 bird, 6 butterfly, 7 flame, 8 wisp, 9 ring
uniform int shape = 0;
uniform bool billboard = true;
uniform float glow = 1.0;          // >1 brightens (fireflies, embers, sparkles)
uniform float wander = 0.0;        // metres each sprite meanders round its path (no turbulence needed)
uniform float near_fade = 0.6;     // metres: fade sprites right in front of the camera
uniform float soft_fade = 0.0;     // metres: fade where the sprite cuts into the ground (mist, smoke)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying float age;
varying float seed;
varying float angle;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	angle = INSTANCE_CUSTOM.x;
	vec4 centre = MODEL_MATRIX[3];
	if (wander > 0.0) {
		float ws = 1.0 + seed;
		centre.xyz += vec3(sin(TIME * ws + seed * 20.0), 0.6 * sin(TIME * ws * 1.37 + seed * 7.0),
			cos(TIME * ws * 0.83 + seed * 13.0)) * wander;
	}
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], centre);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
		if (shape == 3 || shape == 4 || shape == 2) {
			float a = angle;
			MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0),
				vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		}
		MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	}
}

float wing(vec2 p, float flap) {
	// One wing: a curved stroke from the body outwards, raised by flap.
	float x = abs(p.x);
	float y = p.y - flap * x * 1.4 + x * x * 0.9;
	float w = 0.07 * (1.0 - x * 1.6);
	return (1.0 - smoothstep(w, w + 0.03, abs(y))) * step(x, 0.48);
}

void fragment() {
	vec2 p = UV - 0.5;      // -0.5 .. 0.5
	float d = length(p) * 2.0;
	vec3 col = COLOR.rgb;
	float a = 0.0;
	if (shape == 0) {
		a = pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
		col *= 1.0 + 0.6 * (1.0 - smoothstep(0.0, 0.35, d));
	} else if (shape == 1) {
		float ax = abs(p.x) * 2.0, ay = abs(p.y) * 2.0;
		float star = max(1.0 - smoothstep(0.0, 0.08 + 0.5 * (1.0 - ay), ax * 3.0), 1.0 - smoothstep(0.0, 0.08 + 0.5 * (1.0 - ax), ay * 3.0));
		star *= step(ax, 1.0) * step(ay, 1.0) * (1.0 - smoothstep(0.6, 1.0, max(ax, ay)));
		float core = 1.0 - smoothstep(0.1, 0.35, d);
		a = max(star, core);
		col = mix(col, vec3(1.0), core * 0.6);
	} else if (shape == 2) {
		// Chunky cartoon puff: bumpy edge, light top-left, darker bottom-right.
		float ang = atan(p.y, p.x);
		float bump = 0.9 + 0.08 * sin(ang * 5.0 + seed * 20.0);
		a = 1.0 - smoothstep(bump - 0.06, bump, d);
		float shade = dot(normalize(p + vec2(0.0001)), vec2(-0.6, -0.8)) * smoothstep(0.2, 0.9, d);
		col *= 1.0 + 0.18 * shade;
		col *= mix(1.0, 0.82, smoothstep(0.55, 0.9, d) * step(0.0, p.x + p.y));
	} else if (shape == 3) {
		// Leaf: almond with a darker middle vein.
		vec2 q = p * vec2(2.0, 1.0);
		float leaf = 1.0 - smoothstep(0.42, 0.47, length(vec2(q.x * 1.0, 0.0)) + abs(q.y) * abs(q.y) * 1.6 + abs(q.x) * 0.0);
		float edge = abs(q.x) - 0.36 * (1.0 - pow(abs(p.y) * 2.0, 2.0));
		a = 1.0 - smoothstep(-0.02, 0.02, edge);
		a *= step(abs(p.y), 0.48);
		col *= mix(0.8, 1.0, smoothstep(0.0, 0.04, abs(p.x)));
	} else if (shape == 4) {
		a = 1.0 - smoothstep(0.45, 0.75, d);
		col = mix(col, vec3(1.0), 1.0 - smoothstep(0.0, 0.4, d));
	} else if (shape == 5) {
		float flap = sin(TIME * (9.0 + seed * 4.0) + seed * 30.0);
		vec2 q = p * vec2(1.0, 1.0) + vec2(0.0, 0.05);
		a = max(wing(q, flap * 0.5), 1.0 - smoothstep(0.04, 0.07, length(q * vec2(1.0, 1.6))));
	} else if (shape == 6) {
		float flap = abs(sin(TIME * (13.0 + seed * 6.0) + seed * 40.0));
		vec2 q = vec2(p.x / max(flap, 0.15), p.y);
		float up = length((vec2(abs(q.x), q.y) - vec2(0.2, -0.1)) * vec2(1.0, 1.1));
		float lo = length((vec2(abs(q.x), q.y) - vec2(0.14, 0.14)) * vec2(1.2, 1.2));
		float wings = max(1.0 - smoothstep(0.17, 0.2, up), 1.0 - smoothstep(0.1, 0.13, lo));
		float body = 1.0 - smoothstep(0.025, 0.04, abs(p.x)) ;
		body *= step(abs(p.y), 0.22);
		a = max(wings, body);
		col = mix(col, col * 0.35, body);
		col = mix(col, vec3(1.0), (1.0 - smoothstep(0.04, 0.08, up)) * 0.5);
	} else if (shape == 7) {
		// Flame: a teardrop (round bottom, pointed flickering tip) with a bright core;
		// turns red as it ages.
		float v = -p.y;                       // up
		float x = p.x + sin(TIME * 9.0 + seed * 20.0 + v * 6.0) * 0.04 * (v + 0.2);
		float cy = -0.12;
		float R = 0.26;
		float tip = 0.46;
		float outer = v <= cy ? length(vec2(x, v - cy)) - R : abs(x) - R * (1.0 - (v - cy) / (tip - cy));
		float inner = v <= cy ? length(vec2(x, v - cy)) - R * 0.55 : abs(x) - R * 0.55 * (1.0 - (v - cy) / (tip * 0.75 - cy));
		a = 1.0 - smoothstep(-0.015, 0.015, outer);
		float core = 1.0 - smoothstep(-0.015, 0.015, inner);
		col = mix(col, vec3(1.0, 0.95, 0.6), core);
		col = mix(col, vec3(0.9, 0.25, 0.1), smoothstep(0.5, 1.0, age) * (1.0 - core));
	} else if (shape == 8) {
		float s = 1.0 - smoothstep(0.0, 0.5, abs(p.y) * 6.0 + pow(abs(p.x) * 2.0, 2.0));
		a = s;
	} else if (shape == 9) {
		a = 1.0 - smoothstep(0.03, 0.09, abs(d - 0.82));
		a = max(a, (1.0 - smoothstep(0.02, 0.07, abs(d - 0.55))) * 0.6);
	}
	if (soft_fade > 0.0) {
		float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
#else
		vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
#endif
		vec4 vp = INV_PROJECTION_MATRIX * ndc;
		vp.xyz /= vp.w;
		a *= clamp((VERTEX.z - vp.z) / soft_fade, 0.0, 1.0);
	}
	a *= smoothstep(near_fade * 0.4, near_fade, -VERTEX.z);
	ALBEDO = col * glow;
	ALPHA = clamp(a * COLOR.a, 0.0, 1.0);
}
