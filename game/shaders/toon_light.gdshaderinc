// Pelicarn toon lighting, shared by toon_surface.gdshader and foliage.gdshader (and any
// shader that wants to match them). The including shader must declare:
//   band_softness, shade_level, rim_strength, rim_width, glint_strength, glint_size.
// Optional extras (define BEFORE the #include, otherwise the defaults below are used):
//   TOON_BRUSH        float 0..1, painterly noise that wobbles the light/shadow edge (0.5 = none)
//   TOON_LEAFY        float 0..1, how much the surface lets light shine through (foliage backlight)
//   TOON_RAMP_MID     float, middle step of the three-step light ramp
//   TOON_SHADOW_TINT  vec3, cool colour shift of sunlight on the shade side
//   TOON_BACKLIGHT    float, strength of the foliage backlight
//   TOON_SOFT         float, softness of the light/shadow steps (default band_softness)
// e.g. foliage:  #define TOON_LEAFY 1.0   then   #include "res://shaders/toon_light.gdshaderinc"
//
// Two looks, picked by the shader global `pelicarn_look` (project.godot, set by
// scripts/art/look_profile.gd):
//   1 = grounded (default, round 5): soft natural sunlight, wrapped Lambert with a
//       gentle warm/cool shift, soft shadows, a broad soft specular, no rim; foliage
//       still glows when backlit.
//   0 = classic toon: three soft steps, rim light, toon glint.
// A shader that reads pelicarn_look itself declares it and #defines
// PELICARN_LOOK_DECLARED before the include.

#ifndef PELICARN_LOOK_DECLARED
global uniform float pelicarn_look;
#define PELICARN_LOOK_DECLARED
#endif

#ifndef TOON_BRUSH
#define TOON_BRUSH 0.5
#endif
#ifndef TOON_LEAFY
#define TOON_LEAFY 0.0
#endif
#ifndef TOON_RAMP_MID
#define TOON_RAMP_MID 0.62
#endif
#ifndef TOON_SHADOW_TINT
#define TOON_SHADOW_TINT vec3(0.80, 0.80, 1.0)
#endif
#ifndef TOON_BACKLIGHT
#define TOON_BACKLIGHT 0.55
#endif
#ifndef TOON_SOFT
#define TOON_SOFT band_softness
#endif

void light() {
	if (pelicarn_look > 0.5) {
		float ndl_g = dot(NORMAL, LIGHT);
		// Wrapped light: a little sunlight creeps past the terminator, so forms read
		// round and soft; mostly linear (natural), with a slight S for a gentle core shadow.
		float wrap_g = clamp((ndl_g + 0.22) / 1.22, 0.0, 1.0);
		float dif_g = mix(wrap_g, wrap_g * wrap_g * (3.0 - 2.0 * wrap_g), 0.35);
		float att_g = ATTENUATION;
		if (LIGHT_IS_DIRECTIONAL) {
			// Sun shadows soften a touch (never pitch black; the sky fills them).
			att_g = mix(0.08, 1.0, ATTENUATION);
		}
		float lit_g = dif_g * att_g;
		// Warm where the sun is full, a hint cooler towards the shade side.
		vec3 tint_g = mix(vec3(0.86, 0.90, 1.0), vec3(1.03, 1.0, 0.96), smoothstep(0.05, 0.6, lit_g));
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit_g * tint_g;
		float ndv_g = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float leafy_g = TOON_LEAFY;
		if (leafy_g > 0.0) {
			float through_g = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0);
			DIFFUSE_LIGHT += LIGHT_COLOR / PI * vec3(1.1, 1.05, 0.6) * through_g * mix(0.35, 1.0, 1.0 - ndv_g)
				* TOON_BACKLIGHT * 0.55 * leafy_g * att_g;
		}
		// Soft natural specular: wide and faint on rough things, tighter on polished brass.
		vec3 hv_g = normalize(LIGHT + VIEW);
		float nh_g = max(dot(NORMAL, hv_g), 0.0);
		float gloss_g = clamp(1.0 - ROUGHNESS, 0.0, 1.0);
		float spec_g = pow(nh_g, mix(4.0, 70.0, gloss_g * gloss_g)) * mix(0.02, 0.45, gloss_g * gloss_g);
		spec_g += glint_strength * 0.12 * pow(nh_g, mix(30.0, 90.0, 1.0 - glint_size));
		// A soft grazing sheen (cloth, dusty surfaces) instead of a rim line.
		spec_g += pow(1.0 - ndv_g, 4.0) * 0.04 * (1.0 - gloss_g);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * spec_g * att_g * smoothstep(-0.1, 0.25, ndl_g) * mix(vec3(1.0), ALBEDO, METALLIC);
	} else {
	float ndl = dot(NORMAL, LIGHT);
	// Brushy terminator: the light/shadow edge wobbles very slightly (calm, not noisy).
	float ndl_b = ndl + (TOON_BRUSH - 0.5) * 0.06;
	float soft = TOON_SOFT;
	// Three soft steps: shade -> mid -> full.
	float b1 = smoothstep(-soft * 0.3, soft, ndl_b);
	float b2 = smoothstep(0.25, 0.25 + soft * 2.0, ndl_b);
	float ramp = mix(TOON_RAMP_MID * b1, 1.0, b2);
	float att = ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		// ATTENUATION is the shadow here: shadows fall into the same soft dark band.
		ramp *= smoothstep(0.1, 0.6, ATTENUATION);
		att = mix(0.5, 1.0, ATTENUATION);
		// Shade side keeps some light, tinted cool; lit side warm and flat.
		float lit = mix(shade_level, 1.0, ramp);
		vec3 tint = mix(TOON_SHADOW_TINT, vec3(1.0), ramp);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit * tint;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * ramp * ATTENUATION;
	}

	// Rim light on the edges facing away from the camera, a bit stronger on the lit side.
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(1.0 - rim_width, 1.0 - rim_width + 0.18, 1.0 - ndv);
	rim *= mix(0.35, 1.0, smoothstep(-0.3, 0.4, ndl));
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * rim * rim_strength * att;

	// Foliage: light shining through leaves when looking towards the sun.
	float leafy_amt = TOON_LEAFY;
	if (leafy_amt > 0.0) {
		float through = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0);
		float edge = mix(0.35, 1.0, 1.0 - ndv);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * vec3(1.15, 1.1, 0.55) * through * edge * TOON_BACKLIGHT * leafy_amt * att;
	}

	// Toon glint (polished brass etc.) plus a broad soft sheen.
	if (glint_strength > 0.0) {
		vec3 hv = normalize(LIGHT + VIEW);
		float nh = max(dot(NORMAL, hv), 0.0);
		float s = pow(nh, mix(160.0, 12.0, glint_size));
		s = smoothstep(0.45, 0.6, s);
		float sheen = smoothstep(0.55, 0.95, pow(nh, 8.0)) * 0.25;
		SPECULAR_LIGHT += LIGHT_COLOR / PI * (s + sheen) * glint_strength * ATTENUATION;
	}
}
}
