shader_type spatial;
// Round 7 (item 8): a soft moonlit edge on animals near this machine's player at
// night, so they separate from the dark ground. Drawn as a material_overlay by
// LookNightRim (scripts/art/look_night_rim.gd): it only adds light on the
// silhouette (and a faint lift over the whole body); the animal's own materials
// and model are untouched.

render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// Colour of the edge light (cool moonlight).
uniform vec4 rim_color : source_color = vec4(0.62, 0.74, 1.0, 1.0);
// Brightness of the edge; LookNightRim scales it by how dark it is.
uniform float strength : hint_range(0.0, 2.0) = 0.0;
// Higher values make the edge thinner.
uniform float rim_power : hint_range(0.5, 8.0) = 3.2;
// A faint even lift over the whole animal, as a share of the edge brightness.
uniform float fill : hint_range(0.0, 0.5) = 0.04;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	ALBEDO = rim_color.rgb * (rim + fill) * strength;
}
