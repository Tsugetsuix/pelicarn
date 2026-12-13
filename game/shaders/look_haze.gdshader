shader_type spatial;
// Pelicarn air: full-screen haze pass (2x2 quad made by scripts/art/look_air.gd).
// Reads the depth buffer and lays the layered distance haze / low sea mist from
// look_haze.gdshaderinc over everything solid. It draws just before the sea
// (render_priority -2), and the sea and cloud puffs add the same haze themselves,
// so sprites and particles drawn later are never washed out.
// On the sky it only softens the horizon band (more in mist), so island silhouettes
// melt into the horizon. `veil` whitens the view while the camera is inside a cloud.
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

#include "res://shaders/look_haze.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float sky_haze : hint_range(0.0, 1.0) = 0.35;   // haze on the horizon band of the sky
uniform float sky_band = 0.09;                          // how high that band reaches (view dir y)

void vertex() {
	// Clip-space quad; z in the middle of both depth ranges (Vulkan 0..1, GL -1..1).
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

void fragment() {
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, raw) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw);
#endif
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 pc = v.xyz / v.w;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = (INV_VIEW_MATRIX * vec4(pc, 1.0)).xyz;
	vec3 dir = normalize(wp - cam);
	vec4 hz;
	if (-pc.z > 3000.0) {
		// Sky: only the horizon band, stronger in mist.
		float band = 1.0 - smoothstep(-0.02, sky_band * (1.0 + low_fog), dir.y);
		hz = vec4(haze_enabled ? haze_far : vec3(0.0), haze_enabled ? band * sky_haze * haze_max : 0.0);
		if (low_fog > 0.0) {
			float mb = (1.0 - smoothstep(-0.02, 0.05, dir.y)) * low_fog * 0.85;
			hz.rgb = mix(hz.rgb, mist_color, mb / max(hz.a + mb, 0.001));
			hz.a = 1.0 - (1.0 - hz.a) * (1.0 - mb);
		}
		hz = look_veil(hz, 4000.0);
	} else {
		hz = look_haze(cam, wp);   // includes the cloud veil
	}
	ALBEDO = hz.rgb;
	ALPHA = clamp(hz.a, 0.0, 1.0);
}
