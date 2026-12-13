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
