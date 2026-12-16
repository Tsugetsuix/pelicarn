shader_type spatial;
// Pelicarn air: one soft cloud puff (a camera-facing quad, drawn many at a time by a
// MultiMesh in scripts/art/look_air.gd). Shaped like a lumpy round puff with a
// sphere-like light (bright sun side, cool soft shade, flatter darker base), soft
// edges where it cuts into land or sea, and it fades away as the camera flies into
// it (the haze pass then draws a white veil instead). Fades into the same layered
// haze as everything else. Colours come from day_night.gd (same as the sky clouds).
// INSTANCE_CUSTOM: x = seed, y = shade bias (lower puffs a bit darker).
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

#include "res://shaders/look_haze.gdshaderinc"

uniform vec3 cloud_light : source_color = vec3(1.0, 0.99, 0.96);
uniform vec3 cloud_shade : source_color = vec3(0.70, 0.76, 0.92);
uniform vec3 glow_color : source_color = vec3(1.0, 0.88, 0.66);
uniform vec3 sun_direction = vec3(0.0, 0.6, 0.8);   // towards the sun (world)
uniform float opacity : hint_range(0.0, 1.0) = 0.92;
uniform float soft_depth = 6.0;     // metres of soft fade where the puff meets land or sea
uniform float flatten : hint_range(0.0, 1.0) = 0.0;  // mist banks: squashed, softer
uniform sampler2D depth_tex : hint_depth_texture, filter_linear, repeat_disable;

varying float density;
varying float seed;
varying float shade_bias;
varying float puff_size;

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

void vertex() {
	density = INSTANCE_CUSTOM.z;
	seed = INSTANCE_CUSTOM.x;
	shade_bias = INSTANCE_CUSTOM.y;
	vec4 centre = MODEL_MATRIX[3];
	puff_size = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	// Face the camera, keep the instance's size.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], centre);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(puff_size, 0.0, 0.0, 0.0), vec4(0.0, sy, 0.0, 0.0),
		vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;           // -1..1, y down
	float r = length(p);
	float ang = atan(p.y, p.x);
	// Lumpy outline: a few big bumps, a few small ones, slowly breathing.
	float t = TIME * 0.05;
	float bump = 0.80 + 0.09 * sin(ang * 3.0 + seed * 31.0 + t) + 0.05 * sin(ang * 7.0 + seed * 11.0 - t * 1.3);
	bump += (vnoise(vec2(ang * 2.2 + seed * 9.0, t)) - 0.5) * 0.12;
	// Flat-ish base (clouds sit on a level bottom).
	float base = smoothstep(0.35, 0.75, p.y) * mix(0.25, 0.5, flatten);
	float edge_r = r + base;
	float a = 1.0 - smoothstep(bump - mix(0.32, 0.6, flatten), bump, edge_r);
	// Soft inner texture so the puff isn't a flat disc.
	float inner = vnoise(p * 2.6 + seed * 17.0 + vec2(t * 2.0, 0.0));
	a *= mix(0.82, 1.0, inner);

	// Sphere-like normal for the lighting.
	vec3 nv = normalize(vec3(p.x, -p.y, sqrt(max(1.0 - min(r * r, 1.0), 0.0)) + 0.25));
	vec3 nw = normalize(mat3(INV_VIEW_MATRIX) * nv);
	vec3 sd = normalize(sun_direction);
	float l = dot(nw, sd) * 0.5 + 0.5;
	float up = nw.y * 0.5 + 0.5;
	float lit = clamp(l * 0.6 + up * 0.55 - shade_bias * 0.25, 0.0, 1.0);
	lit = smoothstep(0.32, 0.78, lit + (inner - 0.5) * 0.15);
	// Shade lifted towards the light: soft and bright, never grey-muddy.
	vec3 col = mix(mix(cloud_shade, cloud_light, 0.3), cloud_light, lit);
	// Silver lining round the edges when looking towards the sun.
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 vdir = normalize(wp - cam);
	float towards = pow(max(dot(vdir, sd), 0.0), 4.0);
	col += glow_color * towards * smoothstep(0.45, 0.95, r) * 0.45;

	// Soft where it cuts into land/sea.
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw * 2.0 - 1.0, 1.0);
#else
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
#endif
	vec4 vp = INV_PROJECTION_MATRIX * ndc;
	vp.xyz /= vp.w;
	a *= clamp((VERTEX.z - vp.z) / max(soft_depth, 0.01), 0.0, 1.0);
	// Fade out as the camera flies into the puff (the haze veil takes over).
	float cd = -VERTEX.z;
	a *= smoothstep(puff_size * 0.15, puff_size * 0.7, cd);
	if (density > 0.0) {
		// Leave space to steer and keep approaching terrain legible.
		a *= density * smoothstep(13.0, 62.0, cd);
		if (raw > 0.00001 && -vp.z < 450.0) {
			a *= 0.32;
		}
	}

	vec4 hz = look_haze(cam, wp);
	col = mix(col, hz.rgb, hz.a);
	ALBEDO = col;
	ALPHA = clamp(a * opacity, 0.0, 1.0);
}
