shader_type spatial;
// Pelicarn sea barriers: the soft weather wall round an island of a locked sea
// (Sky/Barriers/Barrier_<island>/Wall, dressed by scripts/art/flight_art.gd).
// One shader, four moods picked by `style`:
//   0 Mistbank   thick rolling fog, heavy at the bottom, ragged top
//   1 Stillwater flat calm golden haze in long level bands, a faint heat shimmer
//   2 Ice Gate   cold low mist with glints of drifting ice
//   3 Cloudwall  towering dark storm wall, billows rising, now and then a flash
// The cylinder is 260 m tall (local y -130..130). Fades near the camera so flying
// up to it never paints a flat sheet over the screen; fades into the shared haze.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

#include "res://shaders/look_haze.gdshaderinc"

uniform int style = 0;
uniform vec4 tint : source_color = vec4(0.9, 0.92, 0.95, 0.6);
uniform vec3 shade : source_color = vec3(0.6, 0.66, 0.72);
uniform vec3 sky_light : source_color = vec3(1.0);   // cloud light of the moment (day/night)
uniform float strength = 1.0;

varying float h01;
varying float around;
varying vec3 wpos;
varying vec3 wnorm;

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
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * a;
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	h01 = clamp((VERTEX.y + 130.0) / 260.0, 0.0, 1.0);
	around = atan(VERTEX.z, VERTEX.x) / 6.28318 + 0.5;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float t = TIME;
	float u = around * 48.0;          // ~30 m per unit round a 230 m ring
	float h = h01;
	vec3 col;
	float a;
	if (style == 1) {
		// Stillwater: level bands, hardly moving; a slow shimmer runs through them.
		float shimmer = sin(h * 260.0 + t * 1.3 + sin(u * 3.0) * 1.5) * 0.004;
		float bands = fbm(vec2(u * 2.5 + t * 0.01, (h + shimmer) * 38.0));
		float profile = smoothstep(0.5, 0.06, h + (bands - 0.5) * 0.12);
		a = profile * mix(0.55, 1.0, bands) * 0.78;
		col = mix(shade, tint.rgb, smoothstep(0.0, 0.4, h) + bands * 0.3);
		col += vec3(1.0, 0.85, 0.6) * 0.12 * smoothstep(0.6, 0.9, bands);
	} else if (style == 2) {
		// Ice Gate: low cold mist drifting sideways, glints of ice in it.
		float n = fbm(vec2(u * 1.6 - t * 0.03, h * 9.0 - t * 0.02));
		float profile = smoothstep(0.42 + n * 0.12, 0.02, h);
		a = profile * mix(0.5, 1.0, n) * 0.85;
		col = mix(shade, tint.rgb, n * 0.8 + h);
		vec2 cell = floor(vec2(u * 9.0, h * 70.0));
		float g = hash12(cell);
		float tw = sin(t * (1.5 + g * 3.0) + g * 40.0) * 0.5 + 0.5;
		float glint = step(0.93, g) * tw * smoothstep(0.5, 0.05, h);
		col += vec3(0.9, 0.97, 1.0) * glint * 0.8;
		a = max(a, glint * 0.6);
	} else if (style == 3) {
		// Cloudwall: billows rising up the whole height, dark at the foot.
		float n = fbm(vec2(u * 0.9 + t * 0.02, h * 8.0 - t * 0.05));
		float n2 = fbm(vec2(u * 2.0 - t * 0.04, h * 18.0 - t * 0.09));
		float top = 0.82 + (n - 0.5) * 0.3;
		a = smoothstep(top, top - 0.18, h) * mix(0.45, 1.0, n2) * 0.75;
		float lit = clamp(h * 0.8 + n2 * 0.5 - 0.15, 0.0, 1.0);
		col = mix(shade, tint.rgb, lit);
		// Lightning: one sector flickers for a moment every few seconds.
		float slot = floor(t * 1.7);
		float which = floor(hash12(vec2(slot, 3.1)) * 8.0);
		float sector = step(abs(floor(around * 8.0) - which), 0.5);
		float on = step(0.72, hash12(vec2(slot, 7.7))) * step(fract(t * 1.7), 0.16);
		col += vec3(0.85, 0.85, 1.0) * on * sector * smoothstep(0.1, 0.5, h) * n2 * 1.4;
	} else {
		// Mistbank: thick rolling fog, heavy at the bottom, a ragged soft top.
		float n = fbm(vec2(u * 0.8 + t * 0.025, h * 10.0 + t * 0.015));
		float n2 = vnoise(vec2(u * 2.2 - t * 0.05, h * 28.0));
		float top = 0.5 + (n - 0.5) * 0.35;
		a = smoothstep(top, top - 0.25, h) * mix(0.7, 1.0, n2) * 0.92;
		col = mix(shade, tint.rgb, clamp(n * 0.7 + h * 0.8 + 0.15, 0.0, 1.0));
	}
	// Never a hard foot (sea line or the wall's own bottom), never a sheet right over
	// the camera, and soft where the wall is seen edge-on (no glassy silhouettes).
	a *= smoothstep(-2.0, 6.0, wpos.y) * smoothstep(0.0, 0.1, h);
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float d = length(wpos - cam);
	a *= smoothstep(12.0, 90.0, d);
	a *= smoothstep(0.04, 0.5, abs(dot(normalize(cam - wpos), wnorm)));
	col *= sky_light;
	vec4 hz = look_haze(cam, wpos);
	col = mix(col, hz.rgb, hz.a * 0.85);
	ALBEDO = col;
	ALPHA = clamp(a * tint.a * strength, 0.0, 1.0);
}
