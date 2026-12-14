shader_type spatial;
// The crew's hull paint (Livery "hull"), drawn as a see-through second pass
// over the ship's white feather/hull material: that one material covers both
// the pelican's body and the hull sides, so only the part aft of the chest and
// below the rail is painted. Limits are in the mesh's own space (set by
// scripts/ship/ship_look.gd from ship-space numbers in LiveryDB).
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_disabled;

uniform vec3 paint : source_color = vec3(0.2, 0.56, 0.56);
uniform float from_z = -7.5;      // painted aft of this (mesh space)
uniform float below_y = 9.6;      // and below this
uniform float soft = 0.25;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float m = smoothstep(from_z - soft, from_z + soft, local_pos.z) * (1.0 - smoothstep(below_y - soft, below_y + soft, local_pos.y));
	ALBEDO = paint;
	ROUGHNESS = 0.8;
	ALPHA = m;
}
