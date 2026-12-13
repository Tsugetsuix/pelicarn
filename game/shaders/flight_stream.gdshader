shader_type spatial;
// Pelicarn wind streams: one soft air ribbon (Sky/Streams/Stream_<id>/Ribbon<n>, a
// PlaneMesh lying along the stream, local +z = the way the wind blows, dressed by
// scripts/art/flight_art.gd). It sways gently, carries a faint body of moving air
// and brighter streaks bent into soft chevrons that run downwind, so the helm can
// read both where the stream is and which way it pushes. Shared by every ribbon
// (the seed comes from where the ribbon is).
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

#include "res://shaders/look_haze.gdshaderinc"

uniform vec3 air_color : source_color = vec3(0.94, 0.98, 1.0);
uniform vec3 streak_color : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 sky_light : source_color = vec3(1.0);
uniform float body = 0.2;
uniform float streaks = 0.85;
uniform float speed = 9.0;        // m/s the streaks run downwind
uniform float spacing = 16.0;     // metres between streaks

varying float along;
varying float seed;
varying vec3 wpos;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void vertex() {
	seed = hash11(dot(NODE_POSITION_WORLD, vec3(0.13, 0.71, 0.37)) + float(INSTANCE_ID));
	along = VERTEX.z;
	// A slow sway, a little different per ribbon.
	VERTEX.y += sin(along * 0.025 + TIME * 0.6 + seed * 6.28) * 2.2;
	VERTEX.x += sin(along * 0.017 - TIME * 0.4 + seed * 12.0) * 1.6;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = UV.x - 0.5;
	float edge = 1.0 - smoothstep(0.18, 0.5, abs(across));
	float ends = smoothstep(0.0, 0.1, UV.y) * smoothstep(1.0, 0.9, UV.y);
	float t = TIME;
	// Chevrons: the middle runs ahead of the edges.
	float s = along - abs(across) * 7.0 - t * speed * (0.8 + seed * 0.4);
	float d = fract(s / spacing + seed);
	float streak = smoothstep(0.0, 0.12, d) * smoothstep(0.4, 0.12, d);
	// Thin lengthwise strands in the body.
	float strand = 0.5 + 0.5 * sin(across * 40.0 + seed * 20.0 + sin(along * 0.05 - t) * 1.5);
	vec3 col = mix(air_color, streak_color, streak);
	float a = (body * (0.6 + 0.4 * strand) + streaks * streak) * edge * ends;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	float dist = length(wpos - cam);
	a *= smoothstep(3.0, 18.0, dist);
	col *= sky_light;
	vec4 hz = look_haze(cam, wpos);
	col = mix(col, hz.rgb, hz.a);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
