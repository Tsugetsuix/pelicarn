shader_type sky;
// Pelicarn stylized sky: painted gradient, soft drifting clouds, sun + moon discs and stars.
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
uniform float dusk : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.48;
uniform float cloud_scale = 0.55;
uniform float cloud_speed = 0.004;
uniform float horizon_softness = 3.2;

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

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = dir.y;

	// Gradient: horizon band that fades into the top colour.
	float h = clamp(up, 0.0, 1.0);
	float t = 1.0 - pow(1.0 - h, horizon_softness);
	vec3 col = mix(horizon_color, top_color, t);
	// Below the horizon (rarely seen past the sea) blend to a hazy sea colour.
	col = mix(col, ground_color, smoothstep(0.0, -0.12, up));

	// Warm glow around the sun, much wider at dusk.
	float sd = max(dot(dir, normalize(sun_direction)), 0.0);
	float glow_amt = pow(sd, mix(10.0, 3.0, dusk)) * mix(0.25, 0.85, dusk) * (1.0 - night * 0.8);
	col += glow_color * glow_amt * smoothstep(-0.25, 0.1, up);

	if (!AT_CUBEMAP_PASS) {
		// Stars, only at night and away from the horizon.
		if (night > 0.01 && up > 0.0) {
			vec3 p = dir * 180.0;
			vec3 cell = floor(p);
			float r = hash13(cell);
			if (r > 0.985) {
				vec3 centre = cell + 0.5 + (vec3(hash13(cell + 1.3), hash13(cell + 7.1), hash13(cell + 3.9)) - 0.5) * 0.6;
				float d = length(p - centre);
				float twinkle = 0.75 + 0.25 * sin(TIME * (1.5 + r * 3.0) + r * 60.0);
				float star = smoothstep(0.22, 0.0, d) * twinkle * (r - 0.985) / 0.015;
				col += vec3(1.0, 0.95, 0.85) * star * 1.6 * night * smoothstep(0.0, 0.25, up);
			}
		}

		// Sun disc (soft edged) and moon.
		float sun_disc = smoothstep(0.9988, 0.9993, sd);
		col = mix(col, sun_color * 2.2, sun_disc * (1.0 - night));
		float md = dot(dir, normalize(moon_direction));
		float moon = smoothstep(0.9990, 0.9994, md);
		col += vec3(0.25, 0.3, 0.45) * pow(max(md, 0.0), 60.0) * night * 0.6;
		col = mix(col, vec3(0.95, 0.94, 0.85) * 1.3, moon * night);
	}

	// Painted clouds on a flat dome.
	if (up > 0.0) {
		vec2 uv = dir.xz / (up + 0.18) * cloud_scale;
		vec2 drift = vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float n = fbm(uv * 1.6 + drift);
		float cov = 1.0 - cloud_coverage;
		float c = smoothstep(cov, cov + 0.07, n);
		// Light side faces the sun: sample a little towards it for self-shadow.
		vec2 to_sun = normalize(sun_direction.xz + vec2(0.0001)) * 0.12;
		float n2 = fbm((uv + to_sun) * 1.6 + drift);
		float lit = clamp(0.5 + (n - n2) * 4.0, 0.0, 1.0);
		lit = smoothstep(0.35, 0.6, lit);
		vec3 ccol = mix(cloud_shade, cloud_light, lit);
		// Rim glow on cloud edges near the sun.
		ccol += glow_color * pow(sd, 6.0) * (1.0 - c) * 0.6 * (1.0 - night);
		float fade = smoothstep(0.0, 0.18, up);
		col = mix(col, ccol, c * fade * 0.95);
	}

	COLOR = col;
}
