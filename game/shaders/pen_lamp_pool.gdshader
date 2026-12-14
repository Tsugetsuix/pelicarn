shader_type spatial;
// The pool of warm light a pen lamp throws on the floor (enclosure.gd).
// Added on top of the floor so it reads by day too; `level` 0 = off.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 glow : source_color = vec4(1.0, 0.72, 0.38, 1.0);
uniform float level = 1.0;
uniform float strength = 0.32;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = length(p);
	float fall = 1.0 - smoothstep(0.0, 1.0, d);
	ALBEDO = glow.rgb * fall * fall * level * strength;
}
