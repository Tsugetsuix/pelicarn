shader_type spatial;
// Pelicarn air: drizzle streak (a GPUParticles3D quad made by scripts/art/look_air.gd).
// Each drop is a thin soft streak that stays upright (leaning with the wind) and turns
// to face the camera round that axis. Unshaded but dimmed at night by `brightness`.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 color : source_color = vec3(0.88, 0.93, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.35;
uniform float brightness = 1.0;
uniform vec3 wind = vec3(0.12, 0.0, 0.05);   // lean of the streaks

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(vec3(wind.x, 1.0, wind.z));
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - centre;
	vec3 right = normalize(cross(up, to_cam) + vec3(0.0001));
	vec3 fwd = cross(right, up);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right * sx, 0.0), vec4(up * sy, 0.0), vec4(fwd, 0.0), vec4(centre, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	float x = abs(UV.x - 0.5) * 2.0;
	float a = pow(clamp(1.0 - x, 0.0, 1.0), 1.5);
	a *= smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.55, UV.y);
	// Drops right in front of the lens fade out.
	a *= smoothstep(0.4, 1.6, -VERTEX.z);
	ALBEDO = color * brightness;
	ALPHA = clamp(a * opacity * COLOR.a, 0.0, 1.0);
}
