shader_type spatial;
// Pelicarn updrafts (Updrafts/Updraft_*, dressed by scripts/art/flight_art.gd).
// mode 0 = Column: an open tube of warm rising air: a few spiralling streaks climbing
//          it with soft sides (fades where you look along it).
// mode 1 = Swirl: a flat disc at the foot: spiral arms of stirred dust turning in.
// Round 7 (item 6): they read as golden glowing portals at night and from the ship.
// Now thinner streaks, no heat shimmer, dimmed by the light of the moment
// (sky_light, from FlightArtLook) and faded per column by updraft.gd (look_fade:
// night and distance from this machine's camera).
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

#include "res://shaders/look_haze.gdshaderinc"

// 0 = column, 1 = swirl disc at the foot.
uniform int mode = 0;
// Base colour of the stirred air.
uniform vec3 warm : source_color = vec3(1.0, 0.95, 0.82);
// Colour the brightest streaks lean towards.
uniform vec3 glow : source_color = vec3(1.0, 0.86, 0.62);
// Light of the moment (FlightArtLook copies the cloud light here: dim at night).
uniform vec3 sky_light : source_color = vec3(1.0);
// Overall opacity.
uniform float strength : hint_range(0.0, 1.0) = 0.3;
// Spiral streaks round the column.
uniform float streak_count : hint_range(1.0, 8.0) = 3.0;
// Set per column by updraft.gd: 1 near by day, lower at night and far away.
instance uniform float look_fade = 1.0;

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
		float spiral = smoothstep(0.7, 1.0, arms);
		float ring = smoothstep(1.0, 0.75, r) * smoothstep(0.08, 0.35, r);
		a = spiral * ring * strength * 0.6 + smoothstep(1.0, 0.0, r) * 0.03;
		col = mix(warm, glow, spiral * 0.4);
	} else {
		float side = 1.0 - abs(dot(vdir, wnorm));        // 1 at the silhouette
		float soft = smoothstep(0.95, 0.5, side);
		float a1 = UV.x * 6.2832 * streak_count + UV.y * 7.0 + t * 1.4;
		float streak = smoothstep(0.88, 1.0, sin(a1));
		float rise = smoothstep(0.45, 1.0, sin(UV.y * 12.0 - t * 2.6 + UV.x * 25.0) * 0.5 + 0.5);
		float fade = smoothstep(0.0, 0.3, 1.0 - UV.y) * smoothstep(0.0, 0.35, UV.y);
		a = streak * rise * 0.8 * fade * soft * strength;
		col = mix(warm, glow, streak * 0.3);
	}
	col *= sky_light;
	vec4 hz = look_haze(cam, wpos);
	col = mix(col, hz.rgb, hz.a);
	ALBEDO = col;
	ALPHA = clamp(a * look_fade * (1.0 - hz.a * 0.6), 0.0, 1.0);
}
