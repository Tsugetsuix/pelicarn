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
// Grass ground (grounded look, round 6 "less fluorescent"): how far green ground is
// pulled towards a soft warm grey of the same brightness, and how much of it turns
// into slow patches of straw, bare earth and moss (toward the loading picture).
uniform float grass_calm : hint_range(0.0, 1.0) = 0.36;
uniform float grass_patches : hint_range(0.0, 1.0) = 0.45;
uniform vec3 grass_straw : source_color = vec3(0.80, 0.74, 0.47);
uniform vec3 grass_earth : source_color = vec3(0.56, 0.45, 0.32);
uniform vec3 grass_moss : source_color = vec3(0.42, 0.50, 0.25);
// Leaf clusters on green painted shapes (bushes, canopies, turf mounds; round 6):
// 0 = smooth paint as before, 1 = full clusters. leaf_scale = clumps per metre.
// How much steeper than top_threshold a single ground triangle may be and still
// count as turf on islands with rock sides (0 = strict, 0.3 = loose).
uniform float top_face_slack : hint_range(0.0, 0.5) = 0.12;
uniform float leaf_clusters : hint_range(0.0, 1.0) = 1.0;
uniform float leaf_scale : hint_range(0.2, 6.0) = 1.7;
// Island rock palette (per island, set on each node by scripts/art/look_rock.gd as
// linear colours): rock_a / rock_b = the two stone colours the strata swing between
// (rock_a.a = how much the palette replaces the surface's own colour, rock_b.a =
// band contrast), rock_moss = what grows on ledges and up-facing rock (moss, dry
// scrub, snow; a = amount), rock_x = (strata per metre, sea waterline 0/1, crack
// strength, block size). rock_a.a = 0 (the default) keeps the plain stone/earth look.
instance uniform vec4 rock_a = vec4(0.0);
instance uniform vec4 rock_b = vec4(0.0);
instance uniform vec4 rock_moss = vec4(0.0);
instance uniform vec4 rock_x = vec4(0.9, 1.0, 1.0, 1.0);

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

// Layered island rock: tilted strata bands with dark crevices under each ledge and
// a lit lip on top, blocky vertical joints inside the bands (each block its own
// tone), rain streaks, moss/scrub/snow on ledges and up-facing rock, a dark wet band
// with algae at the sea. prop = rock props (keep their own hue when saturated).
vec3 rock_face(vec3 base, vec3 n, float near, float k, float prop, out float h, out float cav) {
	vec3 wp = world_pos;
	// Faces are patterned along x or z (whichever they face across), blended with
	// sharp weights so the pattern never stretches where a coast turns.
	vec2 an = abs(n.xz) + 0.0001;
	vec2 tw = pow(an, vec2(4.0));
	tw /= tw.x + tw.y;
	float freq = max(rock_x.x, 0.15);
	float warp = (fbm2(vec2(wp.x * 0.035 + 3.0, wp.z * 0.035)) - 0.5) * 3.0
		+ (fbm2(wp.xz * 0.22 + 7.0) - 0.5) * 0.45;
	float yy = wp.y * freq + warp;
	float band = floor(yy);
	float f = fract(yy);
	float bh = hash13(vec3(band, 2.0, 9.0));
	float bh2 = hash13(vec3(band, 5.0, 1.0));
	// Palette: swing between the two stone colours per band, now and then a pale band.
	vec3 pal = mix(rock_a.rgb, rock_b.rgb, smoothstep(0.25, 0.75, bh));
	pal = mix(pal, mix(pal, vec3(lum(pal)) * vec3(1.12, 1.08, 1.0), 0.5) * 1.3, step(0.84, bh2));
	float sat = max(base.r, max(base.g, base.b)) - min(base.r, min(base.g, base.b));
	float keep = prop * smoothstep(0.04, 0.16, sat);
	// Props keep some of their own light and dark parts.
	pal *= mix(1.0, clamp(lum(base) / max(lum(pal), 0.02), 0.6, 1.5), 0.5 * prop);
	vec3 c = mix(base, pal, rock_a.a * (1.0 - keep) * mix(1.0, 0.75, prop));
	float contrast = rock_b.a;
	c *= 1.0 + (bh - 0.5) * 0.3 * contrast;
	// Blocks: vertical joints inside each band, offset per band (both projections).
	float bs = max(rock_x.w, 0.2);
	float block = 0.0;
	float joint = 0.0;
	float streak = 0.0;
	for (int i = 0; i < 2; i++) {
		float w = i == 0 ? tw.x : tw.y;
		if (w < 0.02) {
			continue;
		}
		float u = i == 0 ? wp.z : wp.x;
		// Uneven joint spacing, leaning a little, not every joint runs the full band.
		float jx = u / (2.6 * bs) + bh * 5.0 + (vnoise2(vec2(u * 0.17, band * 1.7)) - 0.5) * 1.1 + f * 0.18;
		float jid = floor(jx);
		float jf = fract(jx);
		block += w * hash13(vec3(band, jid, 3.0 + float(i)));
		float jh = hash13(vec3(band, jid, 8.0));
		joint += w * smoothstep(0.93, 0.99, abs(jf * 2.0 - 1.0)) * step(0.55, jh) * step(fract(jh * 7.0) * 0.7, f);
		streak += w * smoothstep(0.55, 0.85, vnoise2(vec2(u * 1.1, wp.y * 0.06 + band * 0.3)));
	}
	joint *= aa_fade(wp, 1.0 / bs) * rock_x.z;
	c *= 0.95 + 0.09 * block;
	// Ledges: crevice at the bottom of each band, lit lip at its top.
	// Not every band boundary is a ledge, so the visible layers are unevenly spaced.
	float crev = (1.0 - smoothstep(0.0, 0.08, f)) * aa_fade(wp, freq * 6.0) * step(0.3, bh);
	float lip = smoothstep(0.86, 0.99, f);
	c *= 1.0 - (crev * 0.42 + joint * 0.32) * k;
	c *= 1.0 + lip * 0.1 * k;
	// Big soft mottling and rain streaks running down from the ledges.
	c *= 0.9 + 0.2 * fbm3(wp * 0.18 + 4.0);
	c *= 1.0 - streak * 0.12 * (1.0 - f) * k;
	// Fine grain close up.
	c *= 1.0 + (vnoise3(wp * 5.0) - 0.5) * 0.1 * near * k;
	// Growth on ledges and up-facing rock (moss, scrub, snow).
	float up = n.y;
	float mp = fbm3(wp * vec3(0.32, 0.5, 0.32) + 21.0);
	float ma = rock_moss.a;
	// Mostly on ledge tops and gentle up-facing rock, a few patches on the faces.
	float ledge = lip * smoothstep(0.4, 0.62, mp);
	float patch = smoothstep(0.7 - ma * 0.12, 0.8 - ma * 0.1, mp + up * 0.3);
	// Props (stacks, peaks, boulders) get only a few patches so their shapes still read.
	float moss = (ledge + patch * mix(0.6, 0.15, prop) + smoothstep(0.25, 0.6, up) * smoothstep(0.45, 0.6, mp)) * ma * 1.4;
	moss *= ma > 0.0 ? smoothstep(-0.3, 0.05, up) : 0.0;
	moss = clamp(moss, 0.0, 1.0);
	vec3 mcol = rock_moss.rgb * (0.82 + 0.3 * vnoise3(wp * 2.2) * (0.5 + 0.5 * near));
	c = mix(c, mcol, moss);
	// Sea: dark wet band with a green-brown algae line just above the water.
	float wl = 0.0;
	if (rock_x.y > 0.5) {
		float wave = (vnoise2(wp.xz * 0.25) - 0.5) * 0.9;
		wl = 1.0 - smoothstep(0.15, 1.1, wp.y + wave);
		float algae = smoothstep(0.1, 0.5, wp.y + wave) * (1.0 - smoothstep(0.5, 0.95, wp.y + wave));
		c = mix(c, c * vec3(0.62, 0.66, 0.62), wl * 0.6);
		c = mix(c, c * vec3(0.55, 0.75, 0.45), algae * 0.4 * (1.0 - moss));
	}
	h = ((1.0 - crev) * 0.5 + lip * 0.3 - joint * 0.6 + block * 0.2) * mix(0.5, 1.0, near);
	cav = crev * 0.7 + joint * 0.5 + streak * 0.1;
	return c;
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
	} else if (kind == 4 && rock_a.a > 0.0) {
		// Island rock props share the island's strata, moss and colours.
		vec3 c = rock_face(col, n_world, near, k, 1.0, h, cav);
		rough = clamp(rough + 0.05, 0.0, 1.0);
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
		if (rock_a.a > 0.0) {
			// Island ground with rock sides: the smooth vertex normals of a ledge bleed
			// turf down the cliff face in long green spikes (round 6 "fluorescent").
			// The triangle's own slope keeps the turf on the ledge.
			vec3 fnw = normalize(cross(dFdx(world_pos), dFdy(world_pos)));
			top = min(top, smoothstep(top_threshold - 0.12, top_threshold + 0.1, abs(fnw.y) + top_face_slack));
		}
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
		vec3 gcol = mix(col, vec3(lum(col)) * vec3(1.06, 1.0, 0.86), grass_calm);
		vec3 lush = gcol * vec3(0.84, 0.97, 0.8);
		vec3 dry = gcol * vec3(1.18, 1.08, 0.74);
		vec3 g = mix(lush, dry, smoothstep(0.42, 0.72, big) * 0.8);
		// Straw, earth and moss patches keep the ground's brightness, change its hue.
		float gl = lum(g);
		float pstraw = smoothstep(0.55, 0.75, fbm2(world_pos.xz * 0.05 + 31.0));
		float pmoss = smoothstep(0.58, 0.78, fbm2(world_pos.xz * 0.09 - 17.0));
		float pearth = smoothstep(0.7, 0.85, fbm2(world_pos.xz * 0.3 + 3.0)) * (0.5 + 0.5 * pstraw);
		g = mix(g, grass_straw * gl / lum(grass_straw) * 1.05, pstraw * 0.6 * grass_patches);
		g = mix(g, grass_moss * gl / lum(grass_moss) * 0.92, pmoss * 0.55 * grass_patches);
		g = mix(g, grass_earth * gl / lum(grass_earth) * 0.85, pearth * 0.5 * grass_patches);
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
		float side_h = strata * 0.5 + stones * 0.6;
		float side_cav = (1.0 - strata) * 0.25;
		if (rock_a.a > 0.0 && top < 0.999) {
			// Island cliffs and banks: layered rock in the island's colours.
			sidec = rock_face(col, n_world, near, k, 0.0, side_h, side_cav);
		}
		vec3 c = mix(sidec, topc, top);
		h = mix(side_h, small * 0.4 + peb * 0.5 * (1.0 - green) + clover * 0.2, top) * near;
		rough = clamp(rough - wet * sand * 0.35 - snow * 0.2, 0.0, 1.0);
		cav = (1.0 - top) * side_cav;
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
		// Round 6 "clay lumps": green painted shapes (bush and tree canopies, turf
		// mounds) get leaf clusters: calmer green, dark gaps between clumps, sunny
		// warm clump tops, olive/moss patches and a stronger bump.
		float leafc = smoothstep(0.03, 0.1, col.g - max(col.r, col.b * 1.15)) * leaf_clusters;  // green, not teal
		if (leafc > 0.0) {
			float cl = vnoise3(world_pos * leaf_scale) * 0.65 + vnoise3(world_pos * leaf_scale * 2.7 + 11.0) * 0.35;
			float fine = vnoise3(world_pos * leaf_scale * 7.0) * aa_fade(world_pos, leaf_scale * 7.0);
			vec3 lc = mix(col, vec3(lum(col)) * vec3(1.06, 1.0, 0.86), grass_calm * 0.8);
			lc *= mix(1.0, 0.7 + 0.42 * smoothstep(0.25, 0.75, cl), k);
			lc *= 1.0 + (fine - 0.5) * 0.12 * near * k;
			float olive = smoothstep(0.55, 0.8, vnoise3(world_pos * 0.3 + 9.0));
			lc = mix(lc, grass_moss * lum(lc) / lum(grass_moss), olive * 0.4);
			lc = mix(lc, lc * vec3(1.1, 1.05, 0.8), smoothstep(0.62, 0.85, cl) * 0.4);
			c = mix(c, lc, leafc);
			h = mix(h, (cl * 0.9 + fine * 0.3 * near) * 3.0, leafc);
			cav = mix(0.0, (1.0 - smoothstep(0.2, 0.55, cl)) * 0.5, leafc);
		}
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
