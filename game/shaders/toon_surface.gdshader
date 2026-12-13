shader_type spatial;
// Pelicarn chunky stylized surface: soft three-step toon ramp with cool shadows,
// a faint brush-noise along the light/shadow edge (kept calm), rim light, soft backlight
// (subsurface look) on foliage-coloured surfaces, optional top/side colours (grass on
// top, earth on the sides), large-scale noise tint, faceted (low-poly) normals,
// toon glint + sheen for metals and emission for glowing bits.
// Usually made through ArtKit.material(color, kind) or scripts/art/look_toonify.gd.
//
// Grounded look (round 5, the default; shader global pelicarn_look = 1, see
// scripts/art/look_profile.gd): soft natural light (toon_light.gdshaderinc) and
// hand-painted-feeling material detail drawn in the shader from position (no
// textures, no UVs): wood grain with boards and knots, brushed brass with patina,
// stone with lichen and cracks, mottled grass ground, sand with a wet band,
// sparkly snow, earth with pebbles, canvas weave, fine paint. Picked by
// `detail_kind` (0 = guess from the other parameters). Fades with distance
// (global pelicarn_detail_far) and scales with pelicarn_detail (0 = flat colour).
// pelicarn_look = 0 gives the classic toon look (ramp, rim, facets, brush).
render_mode blend_mix, depth_draw_opaque, cull_back;

global uniform float pelicarn_look;
global uniform float pelicarn_detail;
global uniform float pelicarn_detail_far;
#define PELICARN_LOOK_DECLARED

uniform vec3 albedo : source_color = vec3(0.8);
uniform vec3 side_color : source_color = vec3(0.6, 0.45, 0.3);
uniform float two_tone : hint_range(0.0, 1.0) = 0.0;     // 1 = top colour on up-facing faces
uniform float use_vertex_color : hint_range(0.0, 1.0) = 0.0;  // 1 = albedo times the mesh's vertex colours (island terrain)
uniform float top_threshold : hint_range(0.0, 1.0) = 0.6;
uniform float noise_strength : hint_range(0.0, 1.0) = 0.0;
uniform float noise_scale = 0.08;                         // world-space frequency
uniform float grain_strength : hint_range(0.0, 1.0) = 0.0;  // wood streaks
uniform float faceted : hint_range(0.0, 1.0) = 0.0;       // 1 = flat-shaded facets (rock)
uniform float side_facets : hint_range(0.0, 1.0) = 0.7;   // two-tone ground/grass: flat facets on the steep sides (cliffs)
uniform float band_softness : hint_range(0.01, 1.0) = 0.22;
uniform float shade_level : hint_range(0.0, 1.0) = 0.18;  // light that still reaches the dark band
uniform float rim_strength : hint_range(0.0, 2.0) = 0.25;
uniform float rim_width : hint_range(0.0, 1.0) = 0.35;
uniform float glint_strength : hint_range(0.0, 4.0) = 0.0;
uniform float glint_size : hint_range(0.0, 1.0) = 0.25;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
uniform float emission_strength : hint_range(0.0, 16.0) = 0.0;
// Painterly finish (on by default, subtle):
uniform float brush_strength : hint_range(0.0, 0.5) = 0.02;   // soft strokes in the colour
uniform float brush_scale = 1.4;                              // strokes per metre
uniform float ramp_mid : hint_range(0.0, 1.0) = 0.62;         // middle step of the light ramp
uniform vec3 shadow_tint : source_color = vec3(0.80, 0.80, 1.0); // cool shift of sunlight in the shade
uniform float backlight : hint_range(0.0, 2.0) = 0.55;        // only on foliage-coloured (green) surfaces
// Grounded material detail: 0 auto, 1 paint, 2 wood, 3 metal, 4 stone, 5 ground, 6 canvas, 7 none.
uniform float detail_kind = 0.0;
uniform float detail_strength : hint_range(0.0, 2.0) = 1.0;

varying vec3 world_pos;
varying vec3 world_normal;
varying vec3 local_pos;
varying float brush_n;
varying float leafy;
varying vec3 local_nrm;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash13(i), hash13(i + vec3(1, 0, 0)), f.x),
			mix(hash13(i + vec3(0, 1, 0)), hash13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0, 0, 1)), hash13(i + vec3(1, 0, 1)), f.x),
			mix(hash13(i + vec3(0, 1, 1)), hash13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}


// ---- Grounded material detail ----------------------------------------------------
float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash13(vec3(i, 7.0));
	float b = hash13(vec3(i + vec2(1.0, 0.0), 7.0));
	float c = hash13(vec3(i + vec2(0.0, 1.0), 7.0));
	float d = hash13(vec3(i + vec2(1.0, 1.0), 7.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm2(vec2 p) {
	return vnoise2(p) * 0.55 + vnoise2(p * 2.07 + 13.1) * 0.3 + vnoise2(p * 4.13 + 29.7) * 0.15;
}
float fbm3(vec3 p) {
	return vnoise3(p) * 0.55 + vnoise3(p * 2.03 + 11.0) * 0.3 + vnoise3(p * 4.1 + 23.0) * 0.15;
}
// Fades a pattern of frequency `freq` (per metre) before it starts to shimmer.
float aa_fade(vec3 p, float freq) {
	float w = length(fwidth(p)) * freq;
	return 1.0 - smoothstep(0.35, 0.9, w);
}
// Bumps the (view-space) normal with a height pattern h, using screen derivatives.
vec3 bump_normal(vec3 n, float h, float k, vec3 vtx) {
	vec3 dpdx = dFdx(vtx);
	vec3 dpdy = dFdy(vtx);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * n - grad * k);
}
float lum(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

int detail_of() {
	if (detail_kind > 0.5) {
		return int(detail_kind + 0.5);
	}
	if (emission_strength > 0.0) {
		return 7;
	}
	if (metallic > 0.2) {
		return 3;
	}
	if (grain_strength > 0.0) {
		return 2;
	}
	if (faceted > 0.5) {
		return 4;
	}
	if (two_tone > 0.0 || use_vertex_color > 0.5) {
		return 5;
	}
	// Hand-made scenes' plain grass (only materials without a detail_kind get here).
	if (albedo.g > albedo.r * 1.25 && albedo.g > albedo.b * 1.4 && roughness > 0.6) {
		return 5;
	}
	if (band_softness >= 0.4) {
		return 6;
	}
	return 1;
}

// Returns the detailed colour; writes the bump height (h), roughness change and cavity (AO).
vec3 grounded_detail(int kind, vec3 col, vec3 n_world, vec3 vtx, out float h, inout float rough, out float cav) {
	float dist = length(vtx);
	float far = max(pelicarn_detail_far, 5.0);
	float near = 1.0 - smoothstep(far * 0.4, far, dist);
	float k = clamp(pelicarn_detail, 0.0, 2.0) * detail_strength;
	h = 0.0;
	cav = 0.0;
	if (kind == 2) {
		// Wood: boards with long grain, growth lines, the odd knot; tops a little sun-bleached.
		vec3 ln = abs(normalize(local_nrm));
		vec3 lp = local_pos;
		// Grain direction: decks and tops along local Z (the ship's planks run fore-aft),
		// sides horizontal along the face.
		vec2 ab = ln.y > 0.6 ? vec2(lp.z, lp.x) : (ln.x > ln.z ? vec2(lp.z, lp.y) : vec2(lp.x, lp.y));
		float depth = ln.y > 0.6 ? lp.y : (ln.x > ln.z ? lp.x : lp.z);
		float warp = fbm2(vec2(ab.x * 0.35, ab.y * 1.7 + depth)) - 0.5;
		float across = ab.y + warp * 0.18;
		float lines = fract(across * 11.0 + vnoise2(vec2(ab.x * 0.2, across * 3.0)) * 1.5);
		float line_aa = aa_fade(world_pos, 22.0);
		float grain = smoothstep(0.72, 0.98, lines) * line_aa;
		float fibre = vnoise2(vec2(ab.x * 1.1, across * 55.0)) * aa_fade(world_pos, 50.0);
		// Boards: a tone per 0.25 m strip (helps where one mesh is many boards).
		float board = hash13(vec3(floor(across * 4.0), floor(ab.x * 0.25 + hash13(vec3(floor(across * 4.0), 3.0, 1.0)) * 3.0), 5.0));
		// Knots: rare dark ovals with rings round them.
		vec2 kc = vec2(ab.x * 0.9, across * 3.0);
		vec2 kcell = floor(kc);
		float kh = hash13(vec3(kcell, 11.0));
		vec2 kp = (fract(kc) - vec2(0.3 + 0.4 * hash13(vec3(kcell, 4.0)), 0.5)) * vec2(1.6, 1.0);
		float kd = length(kp);
		float knot = step(0.86, kh) * (1.0 - smoothstep(0.06, 0.16, kd));
		float knot_ring = step(0.86, kh) * smoothstep(0.1, 0.18, kd) * (1.0 - smoothstep(0.18, 0.34, kd)) * (0.5 + 0.5 * sin(kd * 90.0));
		vec3 c = col * (0.93 + 0.14 * board);
		c *= 1.0 - 0.18 * grain * k;
		c *= 1.0 + (fibre - 0.5) * 0.16 * k;
		c *= 1.0 - 0.45 * knot * k * near - 0.12 * knot_ring * k * near;
		// Sun-bleached, slightly silvery tops and a darker, richer underside.
		float up = n_world.y;
		c = mix(c, mix(c, vec3(lum(c)) * vec3(1.05, 1.0, 0.92), 0.25) * 1.06, smoothstep(0.5, 0.95, up) * 0.4 * k);
		c *= 1.0 - smoothstep(-0.2, -0.9, up) * 0.12;
		// Large, soft weathering patches.
		c *= 0.94 + 0.12 * fbm3(world_pos * 0.45);
		h = (grain * 0.7 + fibre * 0.3 - knot * 0.4) * near;
		rough = clamp(rough + (fibre - 0.5) * 0.1 + 0.05, 0.0, 1.0);
		cav = grain * 0.4 + knot * 0.5;
		return c;
	} else if (kind == 3) {
		// Brass / copper / iron: brushed streaks, soft tarnish, verdigris in patches.
		float warm = smoothstep(0.02, 0.1, col.r - col.b);
		float brushed = vnoise3(world_pos * vec3(3.0, 70.0, 3.0)) * aa_fade(world_pos, 70.0);
		float tarnish = fbm3(world_pos * 1.8);
		vec3 c = col * (0.86 + 0.24 * tarnish);
		// Verdigris: a faint bloom, mostly on undersides and in a few small patches.
		float patina = smoothstep(0.7, 0.84, fbm3(world_pos * 3.1 + 5.0)) * 0.3
			+ smoothstep(0.0, -0.9, n_world.y) * 0.18;
		patina *= warm * k * (0.5 + 0.5 * near);
		c = mix(c, vec3(0.2, 0.36, 0.26), clamp(patina, 0.0, 0.3));
		// Iron: a few warm rust freckles.
		float rust = (1.0 - warm) * smoothstep(0.72, 0.85, vnoise3(world_pos * 6.0)) * near * 0.5 * k;
		c = mix(c, vec3(0.32, 0.14, 0.06), rust);
		rough = clamp(rough + (brushed - 0.5) * 0.18 + patina * 0.5 + rust, 0.05, 1.0);
		h = brushed * 0.25 * near + patina * 0.3;
		cav = patina * 0.3;
		return c;
	} else if (kind == 4) {
		// Stone: broad mottling, soft strata, lichen on top faces, thin dark cracks.
		float m = fbm3(world_pos * 0.55);
		float fine = vnoise3(world_pos * 4.5) * aa_fade(world_pos, 4.5);
		// Thin cracks, only here and there (not a web over the whole rock).
		float crack_n = vnoise3(world_pos * vec3(2.6, 3.4, 2.6) + 3.0);
		float crack = (1.0 - smoothstep(0.0, 0.03, abs(crack_n - 0.5))) * aa_fade(world_pos, 10.0)
			* smoothstep(0.45, 0.7, vnoise3(world_pos * 0.35 + 9.0));
		float strata = vnoise2(vec2(world_pos.y * 2.2, (world_pos.x + world_pos.z) * 0.08));
		vec3 c = col * (0.84 + 0.3 * m) * (0.95 + 0.1 * strata);
		c *= 1.0 + (fine - 0.5) * 0.12 * k;
		// Ice and pale blue stone: no lichen or moss, faint cracks.
		float icy = smoothstep(0.0, 0.08, col.b - col.r) * smoothstep(0.25, 0.5, lum(col));
		crack *= 1.0 - icy * 0.75;
		float lichen = smoothstep(0.58, 0.74, fbm3(world_pos * 0.9 + 17.0)) * smoothstep(0.3, 0.8, n_world.y) * (1.0 - icy);
		c = mix(c, c * vec3(1.12, 1.1, 0.72) + vec3(0.03, 0.04, 0.0), lichen * 0.6 * k);
		float moss = smoothstep(0.7, 0.82, fbm3(world_pos * 1.4 + 40.0)) * smoothstep(0.5, 0.9, n_world.y) * (1.0 - icy);
		c = mix(c, vec3(0.13, 0.22, 0.06), moss * 0.35 * k);
		c *= 1.0 - 0.28 * crack * k * near;
		h = (m * 0.6 + fine * 0.25 - crack * 0.5) * mix(0.4, 1.0, near);
		rough = clamp(rough + 0.05, 0.0, 1.0);
		cav = crack * 0.6 + (1.0 - m) * 0.15;
		return c;
	} else if (kind == 5) {
		// Ground: grass, sand, snow, earth on top; earth and stone layers on the sides.
		float top = smoothstep(top_threshold - 0.12, top_threshold + 0.1, n_world.y);
		vec3 lin_srgb = sqrt(max(col, vec3(0.0)));   // rough sRGB for classifying
		float sat = max(lin_srgb.r, max(lin_srgb.g, lin_srgb.b)) - min(lin_srgb.r, min(lin_srgb.g, lin_srgb.b));
		float v = max(lin_srgb.r, max(lin_srgb.g, lin_srgb.b));
		float green = smoothstep(0.0, 0.08, lin_srgb.g - max(lin_srgb.r, lin_srgb.b) * 0.95);
		float snow = smoothstep(0.82, 0.9, v) * (1.0 - smoothstep(0.08, 0.16, sat));
		float sand = (1.0 - green) * (1.0 - snow) * smoothstep(0.62, 0.75, v) * step(lin_srgb.b, lin_srgb.g);
		float big = fbm2(world_pos.xz * 0.12);
		float mid = fbm2(world_pos.xz * 0.7 + 5.0);
		float small = vnoise2(world_pos.xz * 7.0) * aa_fade(world_pos, 7.0);
		// Grass ground: lush and sun-dried patches, darker under the blades, clover dots.
		vec3 lush = col * vec3(0.84, 0.97, 0.8);
		vec3 dry = col * vec3(1.18, 1.08, 0.74);
		vec3 g = mix(lush, dry, smoothstep(0.42, 0.72, big) * 0.8);
		g *= 0.88 + 0.16 * mid + (small - 0.5) * 0.14 * k;
		float clover = smoothstep(0.78, 0.86, vnoise2(world_pos.xz * 3.1 + 9.0)) * near;
		g = mix(g, g * vec3(0.8, 1.05, 0.78), clover * 0.5 * k);
		// Sand: fine grain, soft wind ripples, a wet dark band at the water line.
		float ripple = sin((world_pos.x * 0.8 + world_pos.z * 0.5) * 6.0 + fbm2(world_pos.xz * 0.6) * 6.0);
		vec3 sd = col * (0.95 + 0.08 * mid + (small - 0.5) * 0.1 * k) * (1.0 + ripple * 0.025 * near * k);
		float wet = 1.0 - smoothstep(0.35, 1.05, world_pos.y + (mid - 0.5) * 0.3);
		sd = mix(sd, sd * vec3(0.72, 0.7, 0.68), wet * sand);
		// Snow: soft blue in dips, cool sparkle.
		vec3 sn = col * mix(vec3(0.9, 0.95, 1.04), vec3(1.0), mid);
		float sparkle = step(0.985, hash13(floor(world_pos * 22.0))) * near * aa_fade(world_pos, 22.0);
		sn += sparkle * 0.35 * k;
		// Earth / paths: pebbles and small stones.
		float peb = smoothstep(0.66, 0.78, vnoise2(world_pos.xz * 4.2)) * near;
		vec3 ea = col * (0.9 + 0.16 * mid) * (1.0 + (small - 0.5) * 0.16 * k);
		ea = mix(ea, ea * vec3(1.18, 1.14, 1.08), peb * 0.6 * k);
		vec3 topc = ea;
		topc = mix(topc, sd, sand);
		topc = mix(topc, g, green);
		topc = mix(topc, sn, snow);
		// Sides: earth with soft layers and stones, roots near the top.
		float strata = vnoise2(vec2(world_pos.y * 3.2, (world_pos.x - world_pos.z) * 0.12));
		float stones = smoothstep(0.62, 0.8, vnoise3(world_pos * 2.6)) * near;
		vec3 sidec = col * (0.82 + 0.26 * strata) * (1.0 + 0.16 * stones * k);
		vec3 c = mix(sidec, topc, top);
		h = mix(strata * 0.5 + stones * 0.6, small * 0.4 + peb * 0.5 * (1.0 - green) + clover * 0.2, top) * near;
		rough = clamp(rough - wet * sand * 0.35 - snow * 0.2, 0.0, 1.0);
		cav = (1.0 - top) * (1.0 - strata) * 0.25;
		return c;
	} else if (kind == 6) {
		// Canvas / cloth: soft weave close up, gentle folds and dust.
		float weave_aa = aa_fade(world_pos, 60.0);
		float weave = (sin(local_pos.x * 377.0) * sin(local_pos.y * 377.0 + local_pos.z * 377.0)) * 0.5 + 0.5;
		float folds = fbm3(world_pos * 1.3);
		vec3 c = col * (0.92 + 0.14 * folds);
		c *= 1.0 + (weave - 0.5) * 0.08 * weave_aa * k;
		c *= 1.0 - smoothstep(0.5, -0.8, n_world.y) * 0.08;
		h = folds * 0.5 + weave * 0.15 * weave_aa;
		cav = (1.0 - folds) * 0.15;
		return c;
	} else if (kind == 1) {
		// Paint / plaster / plain: soft brushy variation, a little wear.
		float w = vnoise3(world_pos * 16.0) * aa_fade(world_pos, 16.0) * 0.6
			+ vnoise3(world_pos * vec3(40.0, 6.0, 40.0)) * aa_fade(world_pos, 40.0) * 0.4;
		vec3 c = col * (1.0 + (w - 0.5) * 0.1 * k * near);
		c *= 0.95 + 0.1 * fbm3(world_pos * 0.6);
		h = w * 0.25 * near;
		return c;
	}
	return col;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	local_pos = VERTEX;
	local_nrm = NORMAL;
}

void fragment() {
	vec3 n_world = normalize(world_normal);
	vec3 col = albedo * mix(vec3(1.0), COLOR.rgb, use_vertex_color);
	bool grounded = pelicarn_look > 0.5;
	if (faceted > 0.5 && !grounded) {
		vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = fn;
		n_world = normalize((INV_VIEW_MATRIX * vec4(fn, 0.0)).xyz);
		// Crisp facets: each face orientation gets its own slight tint.
		col *= 1.0 + (hash13(floor(n_world * 3.5 + 0.5) + 2.0) - 0.5) * 0.14;
	}
	if (two_tone > 0.0) {
		float top = smoothstep(top_threshold - 0.08, top_threshold + 0.08, n_world.y);
		col = mix(side_color, col, mix(1.0, top, two_tone));
		// Steep sides (cliffs, banks) read as chunky flat facets; tops stay smooth.
		if (side_facets > 0.0 && faceted < 0.5 && !grounded) {
			vec3 fn = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
			float k = (1.0 - top) * side_facets * two_tone;
			NORMAL = normalize(mix(NORMAL, fn, k));
		}
	}
	float rough_out = roughness;
	float ao_out = 1.0;
	if (grounded) {
		// Detail replaces the classic noise/grain/brush finish.
		int dk = detail_of();
		if (dk != 7 && pelicarn_detail > 0.0) {
			float h;
			float cav;
			if (dk == 4) {
				// Big rocks read rounder: side facets lean towards the rock's own
				// outward direction (from its pivot), so low-poly faces soften.
				vec3 ln = normalize(local_nrm);
				vec2 rad = local_pos.xz;
				if (dot(rad, rad) > 0.0001) {
					vec2 rn = normalize(rad);
					vec3 soft = vec3(rn.x, 0.0, rn.y);
					vec3 ns = normalize(mix(ln, normalize(vec3(soft.x, ln.y, soft.z)), 0.42 * (1.0 - abs(ln.y))));
					NORMAL = normalize((VIEW_MATRIX * (MODEL_MATRIX * vec4(ns, 0.0))).xyz);
				}
			}
			col = grounded_detail(dk, col, n_world, VERTEX, h, rough_out, cav);
			float bump_k = dk == 4 ? 0.012 : (dk == 5 ? 0.006 : 0.004);
			NORMAL = bump_normal(NORMAL, h, bump_k * clamp(pelicarn_detail, 0.0, 2.0), VERTEX);
			ao_out = 1.0 - clamp(cav, 0.0, 1.0) * 0.5;
		}
	}
	if (noise_strength > 0.0 && !grounded) {
		float n = vnoise3(world_pos * noise_scale) * 0.65 + vnoise3(world_pos * noise_scale * 3.1) * 0.35;
		col *= 1.0 + (n - 0.5) * 2.0 * noise_strength;
	}
	if (grain_strength > 0.0 && !grounded) {
		// Long streaks running along the local Y axis (posts, logs, upright planks).
		float g = vnoise3(local_pos * vec3(7.0, 0.35, 7.0));
		col *= 1.0 - grain_strength * smoothstep(0.35, 0.75, g);
	}
	// Brush strokes: stretched world-space noise, faded out with distance so far
	// surfaces stay calm (and don't shimmer).
	brush_n = 0.5;
	float brush_fade = (1.0 - smoothstep(14.0, 45.0, length(VERTEX))) * (1.0 - step(0.5, faceted));
	if (brush_strength > 0.0 && brush_fade > 0.0 && !grounded) {
		vec3 bp = world_pos * brush_scale;
		vec3 stretch = abs(n_world.y) > 0.6 ? vec3(1.0, 1.0, 3.2) : vec3(1.0, 3.2, 1.0);
		float b = vnoise3(bp * stretch) * 0.7 + vnoise3(bp * stretch * 2.3 + 7.0) * 0.3;
		brush_n = mix(0.5, b, brush_fade);
		col *= 1.0 + (brush_n - 0.5) * 2.0 * brush_strength;
	}
	// How "leafy" the colour is (green dominant): drives the soft backlight.
	leafy = smoothstep(0.02, 0.12, col.g - max(col.r, col.b) * 0.92) * step(metallic, 0.2)
		* (1.0 - smoothstep(0.45, 0.85, n_world.y));  // not on flat ground
	ALBEDO = clamp(col, 0.0, 1.0);
	METALLIC = metallic;
	ROUGHNESS = rough_out;
	AO = ao_out;
	AO_LIGHT_AFFECT = 0.15;
	EMISSION = col * emission_strength;
}

// Lighting lives in the shared include (also used by foliage.gdshader).
#define TOON_BRUSH brush_n
#define TOON_LEAFY leafy
#define TOON_RAMP_MID ramp_mid
#define TOON_SHADOW_TINT shadow_tint
#define TOON_BACKLIGHT backlight
// Faceted rock gets crisper light/shadow steps.
#define TOON_SOFT (faceted > 0.5 ? band_softness * 0.45 : band_softness)
#include "res://shaders/toon_light.gdshaderinc"
