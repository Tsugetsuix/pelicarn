shader_type spatial;
// Lit version of fx_sprite.gdshader (smoke, dust, leaves, snow, birds, butterflies):
// flat soft light from the sun/moon plus the sky ambient, so they darken at night.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/fx_sprite.gdshaderinc"

void light() {
	float l = LIGHT_IS_DIRECTIONAL ? mix(0.55, 1.0, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * l;
}
