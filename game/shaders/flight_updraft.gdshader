shader_type spatial;
// Pelicarn updrafts (Updrafts/Updraft_*, dressed by scripts/art/flight_art.gd).
// mode 0 = Column: an open tube of warm rising air: spiralling streaks climbing it,
//          a faint heat shimmer, and soft sides (fades where you look along it).
// mode 1 = Swirl: a flat disc at the foot: spiral arms of stirred dust turning in.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

#include "res://shaders/look_haze.gdshaderinc"

uniform int mode = 0;
uniform vec3 warm : source_color = vec3(1.0, 0.93, 0.74);
uniform vec3 glow : source_color = vec3(1.0, 0.8, 0.5);
uniform float strength = 0.5;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 vdir = normalize(cam - wpos);
	float t = TIME;
	vec3 col;
	float a;
	if (mode == 1) {
		vec2 p = (UV - 0.5) * 2.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		float arms = sin(ang * 3.0 + r * 9.0 - t * 2.2);
		float spiral = smoothstep(0.55, 1.0, arms);
		float ring = smoothstep(1.0, 0.75, r) * smoothstep(0.08, 0.35, r);
		a = spiral * ring * strength * 0.8 + smoothstep(1.0, 0.0, r) * 0.08;
		col = mix(warm, glow, spiral * 0.5);
	} else {
		float side = 1.0 - abs(dot(vdir, wnorm));        // 1 at the silhouette
		float soft = smoothstep(0.98, 0.55, side);
		float a1 = UV.x * 6.2832 * 4.0 + UV.y * 7.0 + t * 1.4;
		float streak = smoothstep(0.78, 1.0, sin(a1));
		float rise = smoothstep(0.35, 1.0, sin(UV.y * 16.0 - t * 2.6 + UV.x * 25.0) * 0.5 + 0.5);
		float shimmer = 0.5 + 0.5 * sin(UV.y * 90.0 - t * 5.0 + UV.x * 60.0);
		float fade = smoothstep(0.0, 0.25, 1.0 - UV.y) * smoothstep(0.0, 0.35, UV.y);
		a = (streak * rise * 0.85 + shimmer * 0.06) * fade * soft * strength;
		col = mix(warm, glow, streak * 0.4);
	}
	vec4 hz = look_haze(cam, wpos);
	col = mix(col, hz.rgb, hz.a);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
