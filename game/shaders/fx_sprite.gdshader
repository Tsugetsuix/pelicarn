shader_type spatial;
// Pelicarn particle sprites drawn without textures: soft dots, stars, cartoon smoke
// puffs, leaves, snowflakes, birds, butterflies, flames, sand wisps and ripple rings.
// Used by FxKit (scripts/art/fx_kit.gd) on GPUParticles3D quads. Particle COLOR (with
// alpha) tints the sprite; INSTANCE_CUSTOM.x is the particle angle, .y its age (0..1).
// This one glows (unshaded: flames, sparkles, fireflies); fx_sprite_lit is lit.
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/fx_sprite.gdshaderinc"
