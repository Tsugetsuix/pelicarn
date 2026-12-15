shader_type spatial;
// Pelicarn wind streams: one soft air ribbon (Sky/Streams/Stream_<id>/Ribbon<n>, a
// PlaneMesh lying along the stream, local +z = the way the wind blows, dressed by
// scripts/art/flight_art.gd). It sways gently, carries a faint body of moving air
// and a few soft streaks bent into chevrons that run downwind, so the helm can
// read both where the stream is and which way it pushes.
// Round 7 (item 5): the streaks read as rows of identical white spirals over the
// sea. Now each ribbon has its own seed (instance uniform), only some streak
// slots light up (streak_chance) at varied lengths, and the whole ribbon fades
// out with distance (fade_far), so a stream is a faint breath of air up close
// and nearly nothing from far away. Shared by every ribbon.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

#include "res://shaders/look_haze.gdshaderinc"

// Colour of the faint body of moving air.
uniform vec3 air_color : source_color = vec3(0.94, 0.98, 1.0);
// Colour of the streaks.
uniform vec3 streak_color : source_color = vec3(1.0, 1.0, 1.0);
// Light of the moment (FlightArtLook copies the cloud light here: dim at night).
uniform vec3 sky_light : source_color = vec3(1.0);
// Opacity of the body of moving air.
uniform float body : hint_range(0.0, 1.0) = 0.08;
// Opacity of a streak at its brightest.
uniform float streaks : hint_range(0.0, 1.0) = 0.6;
// Metres per second the streaks run downwind.
uniform float speed : hint_range(0.0, 30.0) = 9.0;
// Metres between streak slots (each slot may or may not show a streak).
uniform float spacing : hint_range(4.0, 60.0) = 22.0;
// Share of streak slots that show a streak (the rest stay empty, so no rows).
uniform float streak_chance : hint_range(0.0, 1.0) = 0.38;
// Metres from the camera where the ribbon starts to fade, and where it is gone.
uniform float fade_near : hint_range(0.0, 400.0) = 90.0;
uniform float fade_far : hint_range(10.0, 900.0) = 300.0;
// Per ribbon (set by flight_art.gd): seed and how strong this ribbon is.
instance uniform float ribbon_seed = 0.0;
instance uniform float ribbon_alpha = 1.0;

varying float along;
varying vec3 wpos;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void vertex() {
	along = VERTEX.z;
	// A slow sway, a little different per ribbon.
	VERTEX.y += sin(along * 0.025 + TIME * 0.6 + ribbon_seed * 6.28) * 2.2;
	VERTEX.x += sin(along * 0.017 - TIME * 0.4 + ribbon_seed * 12.0) * 1.6;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float seed = ribbon_seed;
	float across = UV.x - 0.5;
	float edge = 1.0 - smoothstep(0.12, 0.5, abs(across));
	float ends = smoothstep(0.0, 0.15, UV.y) * (1.0 - smoothstep(0.85, 1.0, UV.y));
	float t = TIME;
	// Chevrons: the middle runs ahead of the edges.
	float s = along - abs(across) * 5.0 - t * speed * (0.8 + seed * 0.4);
	float slot = floor(s / spacing + seed * 7.0);
	float d = fract(s / spacing + seed * 7.0);
	// Only some slots carry a streak, each its own length and strength.
	float on = step(hash11(slot * 1.37 + seed * 91.0), streak_chance);
	float len = mix(0.12, 0.4, hash11(slot * 3.11 + seed * 17.0));
	float streak = smoothstep(0.0, 0.08, d) * (1.0 - smoothstep(0.06, len, d)) * on
		* mix(0.5, 1.0, hash11(slot * 5.7 + seed));
	// Thin lengthwise strands in the body, broken up along the stream.
	float strand = 0.5 + 0.5 * sin(across * 40.0 + seed * 20.0 + sin(along * 0.05 - t) * 1.5);
	float gaps = 0.5 + 0.5 * sin(along * 0.011 + seed * 30.0 - t * 0.2);
	vec3 col = mix(air_color, streak_color, streak);
	float a = (body * (0.4 + 0.6 * strand) * gaps + streaks * streak) * edge * ends * ribbon_alpha;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float dist = length(wpos - cam);
	a *= smoothstep(3.0, 18.0, dist) * (1.0 - smoothstep(fade_near, fade_far, dist));
	col *= sky_light;
	vec4 hz = look_haze(cam, wpos);
	col = mix(col, hz.rgb, hz.a);
	ALBEDO = col;
	ALPHA = clamp(a * (1.0 - hz.a * 0.6), 0.0, 1.0);
}
