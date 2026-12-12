shader_type spatial;
// Thin warm outline drawn behind the focused object (a slightly grown copy
// with its front faces culled). Chained after interact_highlight as next_pass.

render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(1.0, 0.86, 0.5, 1.0);
// Outline thickness in metres (kept the same whatever the mesh's scale).
uniform float width = 0.022;
uniform float pulse_speed = 0.9;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	VERTEX += normalize(NORMAL) * width / max(s, 0.0001);
}

void fragment() {
	float breathe = 0.8 + 0.2 * sin(TIME * 6.2831853 * pulse_speed);
	ALBEDO = outline_color.rgb * breathe;
}
