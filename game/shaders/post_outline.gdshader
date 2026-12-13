shader_type spatial;
// Pelicarn look: one full-screen post pass (drawn on a 2x2 quad made by
// scripts/art/look_post.gd). It finds edges in the depth buffer (and, on Forward+,
// in the normal buffer) and darkens them with a soft, coloured multiply, so
// outlines come out as a darker shade of whatever is under them, never pure
// black. Outlines fade out with distance and under the sea surface. A gentle
// vignette is folded into the same multiply.
// Compatibility (OpenGL) renderer: depth edges only (no normal buffer there).
// Grounded look (round 5, default): LookProfile sets strength and crease_strength
// to 0, which skips the edge search entirely; only the faint vignette is left.
render_mode unshaded, fog_disabled, blend_mul, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
#endif

uniform vec3 outline_tint : source_color = vec3(0.40, 0.35, 0.48); // multiply colour at full strength
uniform float strength : hint_range(0.0, 1.0) = 0.42;   // faint: a hint of an edge, never a drawn line
uniform float thickness = 1.6;            // in pixels at 1080p (scales with resolution)
uniform float depth_threshold = 0.035;    // relative depth jump that starts an outline
uniform float normal_threshold = 0.35;    // 1 - cos(angle) that starts a crease line
uniform float crease_strength : hint_range(0.0, 1.0) = 0.35;
uniform float fade_start = 25.0;          // metres
uniform float fade_end = 110.0;
uniform float sea_level = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.22;
uniform float night = 0.0;                // softer lines at night (set by day_night.gd)

void vertex() {
	// Clip-space quad; z in the middle of both depth ranges (Vulkan 0..1, GL -1..1).
	POSITION = vec4(VERTEX.xy, 0.5, 1.0);
}

vec3 view_pos(vec2 uv, mat4 inv_proj, sampler2D dt) {
	float d = texture(dt, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return v.xyz / v.w;
}

void fragment() {
	vec2 px = thickness * max(VIEWPORT_SIZE.y / 1080.0, 0.75) / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 mul = vec3(1.0);
	if (strength > 0.001) {

	vec3 pc = view_pos(uv, INV_PROJECTION_MATRIX, depth_tex);
	float dc = -pc.z;
	// Inverse depth is linear across flat surfaces in screen space, so its
	// Laplacian is ~0 on planes (no false lines on slanted ground) and large on
	// silhouettes. Only the nearer side gets the line (neighbours farther away).
	float ic = 1.0 / max(dc, 0.001);
	float il = 1.0 / max(-view_pos(uv + vec2(-px.x, 0.0), INV_PROJECTION_MATRIX, depth_tex).z, 0.001);
	float ir = 1.0 / max(-view_pos(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX, depth_tex).z, 0.001);
	float iu = 1.0 / max(-view_pos(uv + vec2(0.0, -px.y), INV_PROJECTION_MATRIX, depth_tex).z, 0.001);
	float id = 1.0 / max(-view_pos(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX, depth_tex).z, 0.001);
	float lap = (4.0 * ic - (il + ir + iu + id)) / ic;   // > 0: neighbours are farther
	float e = smoothstep(depth_threshold, depth_threshold * 3.0, lap);

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	vec3 nc = texture(normal_tex, uv).xyz * 2.0 - 1.0;
	vec3 nr = texture(normal_tex, uv + vec2(px.x, 0.0)).xyz * 2.0 - 1.0;
	vec3 nd = texture(normal_tex, uv + vec2(0.0, px.y)).xyz * 2.0 - 1.0;
	float crease = max(1.0 - dot(nc, nr), 1.0 - dot(nc, nd));
	e = max(e, smoothstep(normal_threshold, normal_threshold * 2.0, crease) * crease_strength);
#endif

	// Fade with distance, and drop lines on anything under the sea surface.
	e *= 1.0 - smoothstep(fade_start, fade_end, dc);
	vec3 wp = (INV_VIEW_MATRIX * vec4(pc, 1.0)).xyz;
	e *= smoothstep(sea_level - 0.6, sea_level + 0.05, wp.y);
	// Nothing on the sky.
	e *= step(dc, 3000.0);

	mul = mix(vec3(1.0), outline_tint, e * strength * mix(1.0, 0.6, night));
	}

	// Soft vignette (slightly cool), part of the same multiply.
	vec2 q = uv - 0.5;
	float vig = smoothstep(0.35, 0.85, length(q * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0) * 0.85));
	mul *= mix(vec3(1.0), vec3(0.78, 0.78, 0.88), vig * vignette);

	ALBEDO = mul;
}
