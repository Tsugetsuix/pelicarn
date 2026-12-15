// Soft additive light beam (lighthouse). Bright near the lantern, fading out
// along its length and towards its edges. Used by scripts/art/ambient_fx.gd.
// Round 7 (item 9): the beam read as a solid tube with hard sides. Now the
// sides fall off over a wide soft band (edge_soft), the beam brightens in
// from the lantern and thins out slowly, and it fades when the camera is
// right inside it.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Colour of the light.
uniform vec4 color : source_color = vec4(1.0, 0.88, 0.55, 1.0);
// Overall brightness.
uniform float strength : hint_range(0.0, 2.0) = 0.36;
// How wide the soft falloff at the beam's sides is (higher = softer edge).
uniform float edge_soft : hint_range(1.0, 6.0) = 3.0;
// Share of the length over which the beam brightens in from the lantern.
uniform float start_fade : hint_range(0.0, 0.3) = 0.05;
// Metres from the camera within which the beam fades away (inside the beam).
uniform float near_fade : hint_range(0.0, 40.0) = 12.0;

// Length of the cone (m), matching ambient_fx.gd lighthouse_beam(): its narrow top
// (local +y) sits at the lantern.
uniform float beam_length = 55.0;

varying vec3 wpos;
varying float along;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	along = clamp(0.5 - VERTEX.y / beam_length, 0.0, 1.0);   // 0 at the lantern, 1 at the open end
}

void fragment() {
	// max(): interpolation can overshoot 1 a hair, and pow() of a negative is NaN
	// (which blooms into white blobs at the beam's ends).
	float a_left = clamp(1.0 - along, 0.0, 1.0);
	float fade = pow(a_left, 1.6) * smoothstep(0.0, start_fade, along) * (1.0 - smoothstep(0.8, 1.0, along));
	// 1 facing the camera, 0 at the silhouette; raised to a power so the sides melt away.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(max(smoothstep(0.0, 1.0, facing), 1e-4), edge_soft);
	float near = smoothstep(0.0, near_fade, length(wpos - INV_VIEW_MATRIX[3].xyz));
	ALBEDO = color.rgb;
	ALPHA = strength * fade * edge * near;
}
