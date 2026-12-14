shader_type sky;
// Pelicarn stylized sky: painted gradient, three cloud layers (high wisps, soft
// drifting puffs, occasional big cumulus banks on the horizon), soft god rays, sun
// glow + disc, moon with halo and crescent shading, twinkling coloured stars.
// Colours are driven every frame by scripts/world/day_night.gd.

uniform vec3 top_color : source_color = vec3(0.30, 0.58, 0.92);
uniform vec3 horizon_color : source_color = vec3(0.78, 0.90, 1.0);
uniform vec3 ground_color : source_color = vec3(0.32, 0.55, 0.72);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.8);
uniform vec3 glow_color : source_color = vec3(1.0, 0.85, 0.6);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.98, 0.94);
uniform vec3 cloud_shade : source_color = vec3(0.70, 0.74, 0.88);
uniform vec3 sun_direction = vec3(0.0, 0.6, 0.8);   // direction towards the sun
uniform vec3 moon_direction = vec3(0.0, -0.6, -0.8);
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform float star_veil : hint_range(0.0, 1.0) = 0.0;  // cloudy nights hide stars and moon
uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.48;
uniform float cloud_scale = 0.55;
uniform float cloud_speed = 0.004;
uniform float horizon_softness = 3.2;
uniform float cumulus_amount : hint_range(0.0, 1.0) = 0.75;   // big horizon clouds
uniform float wisps_amount : hint_range(0.0, 1.0) = 0.35;     // high thin clouds
uniform float rays_amount : hint_range(0.0, 1.0) = 0.5;       // god rays around the sun

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * a;
		p = p * 2.03 + vec2(17.1, 3.7);
		a *= 0.45;
	}
	return v;
}
float fbm3(vec2 p) {
	float v = vnoise(p) * 0.6;
	p = p * 2.07 + vec2(5.3, 11.9);
	v += vnoise(p) * 0.28;
	p = p * 2.11 + vec2(1.7, 9.2);
	v += vnoise(p) * 0.12;
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;
	vec3 sdir = normalize(sun_direction);

	// Gradient: horizon band that fades into the top colour.
	float h = clamp(up, 0.0, 1.0);
	float t = 1.0 - pow(1.0 - h, horizon_softness);
	vec3 col = mix(horizon_color, top_color, t);
	// Below the horizon (rarely seen past the sea) blend to a hazy sea colour.
	col = mix(col, ground_color, smoothstep(0.0, -0.12, up));

	// Warm glow around the sun: a tight halo plus a broad wash, much wider at dusk.
	float sd = max(dot(dir, sdir), 0.0);
	float day_vis = 1.0 - night * 0.85;
	float glow_amt = (pow(sd, mix(10.0, 3.0, dusk)) * mix(0.25, 0.85, dusk) + pow(sd, 180.0) * 0.6) * day_vis;
	col += glow_color * glow_amt * smoothstep(-0.25, 0.1, up);
	// Horizon-wide warm band at sunrise/sunset on the sun's side of the sky.
	float side = smoothstep(-0.2, 1.0, dot(normalize(dir.xz + vec2(0.0001)), normalize(sdir.xz + vec2(0.0001))));
	col += glow_color * dusk * 0.22 * side * exp(-max(up, 0.0) * 9.0) * day_vis;

	float az = atan(dir.x, dir.z);

	if (!AT_CUBEMAP_PASS) {
		// Stars, only at night and away from the horizon; colour and twinkle vary.
		float starry = night * (1.0 - star_veil);
		if (starry > 0.01 && up > 0.0) {
			vec3 p = dir * 170.0;
			vec3 cell = floor(p);
			float r = hash13(cell);
			if (r > 0.982) {
				vec3 centre = cell + 0.5 + (vec3(hash13(cell + 1.3), hash13(cell + 7.1), hash13(cell + 3.9)) - 0.5) * 0.6;
				float d = length(p - centre);
				float twinkle = 0.6 + 0.4 * sin(TIME * (1.2 + r * 40.0) + r * 600.0);
				float bright = (r - 0.982) / 0.018;
				float star = smoothstep(0.25, 0.0, d) * twinkle * mix(0.4, 1.2, bright);
				vec3 sc = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.88, 0.7), hash13(cell + 5.5));
				col += sc * star * 1.7 * starry * smoothstep(0.0, 0.25, up);
			}
			// A faint milky band across the sky.
			float band = exp(-pow(dot(dir, normalize(vec3(0.6, 0.2, -0.75))) / 0.22, 2.0));
			col += vec3(0.25, 0.28, 0.45) * band * fbm3(dir.xz * 6.0 / (up + 0.3)) * 0.35 * starry * smoothstep(0.0, 0.3, up);
		}

		// Sun disc (soft edged).
		float sun_disc = smoothstep(0.9986, 0.9992, sd);
		col = mix(col, sun_color * 2.4, sun_disc * (1.0 - night));
		// Moon: halo, disc with soft crescent shading.
		vec3 mdir = normalize(moon_direction);
		float md = dot(dir, mdir);
		col += vec3(0.30, 0.38, 0.62) * (pow(max(md, 0.0), 40.0) * 0.5 + pow(max(md, 0.0), 400.0) * 0.6) * starry;
		float moon = smoothstep(0.99905, 0.99945, md);
		vec3 mside = normalize(cross(mdir, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
		float shade = smoothstep(-0.02, 0.025, dot(dir - mdir * md, mside) + 0.012);
		vec3 moon_col = mix(vec3(0.55, 0.62, 0.80), vec3(1.0, 0.98, 0.88), shade) * 1.35;
		col = mix(col, moon_col, moon * starry);
	}

	// God rays: soft radial streaks around the sun, mostly when it is low.
	if (rays_amount > 0.0 && night < 0.95) {
		vec3 rel = dir - sdir * dot(dir, sdir);
		vec3 ax = normalize(cross(sdir, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
		vec3 ay = cross(ax, sdir);
		float ang = atan(dot(rel, ay), dot(rel, ax));
		float streak = vnoise(vec2(ang * 9.0, TIME * 0.05)) * vnoise(vec2(ang * 23.0 + 4.0, TIME * 0.03));
		float rays = smoothstep(0.15, 0.55, streak) * pow(sd, 6.0) * (1.0 - smoothstep(0.995, 1.0, sd));
		col += glow_color * rays * rays_amount * mix(0.10, 0.32, dusk) * day_vis * smoothstep(-0.05, 0.1, up);
	}

	vec2 to_sun = normalize(sdir.xz + vec2(0.0001));

	if (up > 0.0) {
		float fade = smoothstep(0.0, 0.18, up);
		vec2 uv = dir.xz / (up + 0.18) * cloud_scale;
		vec2 drift = vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);

		// High thin wisps (cirrus): long stretched strokes, drifting slowly.
		if (wisps_amount > 0.0) {
			vec2 wuv = uv * vec2(0.6, 2.4) + drift * 0.5;
			float w = fbm3(wuv * 1.3 + vec2(31.0, 7.0));
			float wc = smoothstep(0.55, 0.85, w) * wisps_amount * fade;
			vec3 wcol = mix(cloud_light, glow_color, 0.25 * dusk + 0.2 * pow(sd, 4.0));
			col = mix(col, wcol, wc * 0.55);
		}

		// Main puffs: soft edges, self-shadowed towards the sun.
		float n = fbm(uv * 1.6 + drift);
		float cov = 1.0 - cloud_coverage;
		float c = smoothstep(cov, cov + 0.12, n);
		float n2 = fbm((uv + to_sun * 0.12) * 1.6 + drift);
		float lit = clamp(0.5 + (n - n2) * 4.0, 0.0, 1.0);
		lit = smoothstep(0.3, 0.65, lit);
		// Fluffy bright cores, slightly darker thin edges.
		float core = smoothstep(cov + 0.05, cov + 0.25, n);
		vec3 ccol = mix(cloud_shade, cloud_light, lit * mix(0.7, 1.0, core));
		// Silver lining on edges near the sun.
		ccol += glow_color * pow(sd, 5.0) * (1.0 - core) * 0.8 * (1.0 - night);
		col = mix(col, ccol, c * fade * 0.95);
	}

	// Big cumulus banks rising from the horizon here and there.
	if (cumulus_amount > 0.0 && up > -0.02 && up < 0.35) {
		float bank = smoothstep(0.42, 0.62, vnoise(vec2(az * 1.6 + 3.0, 0.5)));
		if (bank > 0.0) {
			float top_h = 0.04 + 0.16 * bank * fbm3(vec2(az * 5.0, 1.0)) ;
			float billow = fbm3(vec2(az * 22.0, up * 30.0 - TIME * 0.01));
			float edge = top_h + (billow - 0.5) * 0.06;
			float cu = smoothstep(edge, edge - 0.025, up) * bank * cumulus_amount;
			// Lit tops, shaded flat bases; sunward side brighter.
			float height_t = clamp(up / max(top_h, 0.01), 0.0, 1.0);
			float lit_c = mix(0.25, 1.0, smoothstep(0.0, 0.9, height_t)) * mix(0.6, 1.0, side);
			lit_c = clamp(lit_c + (billow - 0.5) * 0.6, 0.0, 1.0);
			vec3 cu_col = mix(cloud_shade, cloud_light, lit_c);
			cu_col += glow_color * pow(sd, 3.0) * 0.5 * (1.0 - night) * (1.0 - height_t * 0.5);
			// Fade the foot into the horizon haze for aerial perspective.
			cu_col = mix(cu_col, horizon_color, smoothstep(0.08, -0.02, up) * 0.55);
			col = mix(col, cu_col, cu * 0.97);
		}
	}

	COLOR = col;
}
