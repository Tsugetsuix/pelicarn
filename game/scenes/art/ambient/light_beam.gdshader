// Soft additive light beam (lighthouse). Bright near the lantern, fading out
// along its length and towards its edges. Used by scripts/art/ambient_fx.gd.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.88, 0.55, 1.0);
uniform float strength = 0.45;

void fragment() {
	float along = clamp(UV.y, 0.0, 1.0);
	float fade = (1.0 - along) * (1.0 - along);
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = color.rgb;
	ALPHA = strength * fade * edge * edge;
}
