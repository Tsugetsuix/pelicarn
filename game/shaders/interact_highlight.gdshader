shader_type spatial;
// Soft rim glow drawn on top of whatever the player can interact with.
// Used as a material_overlay, so it adds light on the edges of the object
// without replacing its own material. Warm, gently breathing, never garish.

render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.82, 0.45, 1.0);
// How strong the rim is at its brightest.
uniform float strength : hint_range(0.0, 3.0) = 1.3;
// Higher values make the rim thinner.
uniform float rim_power : hint_range(0.5, 8.0) = 2.0;
// A faint even wash over the whole object so flat faces lift a little too.
uniform float fill : hint_range(0.0, 1.0) = 0.12;
// Breathing speed (cycles per second) and depth (0 = steady).
uniform float pulse_speed = 0.9;
uniform float pulse_depth : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	float breathe = 1.0 - pulse_depth * (0.5 + 0.5 * sin(TIME * 6.2831853 * pulse_speed));
	ALBEDO = glow_color.rgb * (rim * strength + fill) * breathe;
}
