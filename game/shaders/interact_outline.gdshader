shader_type spatial;
// Thin brass outline drawn behind the focused object (a slightly grown copy
// with its front faces culled), used as its material_overlay. It never
// covers the object itself, so faces and colours stay readable.

render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 outline_color : source_color = vec4(0.86, 0.66, 0.34, 1.0);
// Outline thickness in metres (kept the same whatever the mesh's scale).
uniform float width = 0.016;
uniform float pulse_speed = 0.9;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	VERTEX += normalize(NORMAL) * width / max(s, 0.0001);
}

void fragment() {
	float breathe = 0.9 + 0.1 * sin(TIME * 6.2831853 * pulse_speed);
	ALBEDO = outline_color.rgb * breathe;
}
