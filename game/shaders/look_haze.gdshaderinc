// Pelicarn air: layered distance haze + low sea mist, shared by the full-screen haze
// pass (look_haze.gdshader), the sea (stylized_water.gdshader) and the cloud puffs
// (look_cloud.gdshader) so they all fade into the same air. The values are pushed every
// frame by scripts/art/look_air.gd (from day_night.gd: time of day, island mood, weather).
//
// Look: far things do not just fade, they settle into a few soft "layers" of haze, so a
// row of distant islands reads as calm stacked silhouettes (paler the farther they are).
// Haze thins with height, and a low mist can lie on the sea (morning mist, drizzle).

uniform bool haze_enabled = false;
uniform vec3 haze_near : source_color = vec3(0.70, 0.82, 0.96);   // colour of the nearest layer
uniform vec3 haze_far : source_color = vec3(0.82, 0.90, 1.0);     // colour of the farthest layer (horizon)
uniform vec3 mist_color : source_color = vec3(0.90, 0.93, 0.98);  // low sea mist
uniform float haze_start = 90.0;          // metres of clear air round the camera
uniform float haze_density = 0.0021;      // per metre
uniform float haze_layers = 4.0;          // how many soft steps
uniform float haze_layering : hint_range(0.0, 1.0) = 0.7;   // 0 = smooth fog, 1 = clear steps
uniform float haze_max : hint_range(0.0, 1.0) = 0.86;       // never fully hide far islands
uniform float haze_height_falloff = 45.0; // haze halves roughly every this many metres up
uniform float sea_level = 0.0;
uniform float low_fog : hint_range(0.0, 1.0) = 0.0;         // mist lying on the sea
uniform float low_fog_height = 7.0;
uniform float low_fog_start = 14.0;
uniform float low_fog_density = 0.012;
uniform float veil : hint_range(0.0, 1.0) = 0.0;        // 1 = deep inside a cloud bank
uniform vec3 veil_color : source_color = vec3(0.95, 0.96, 1.0);
uniform float veil_clear = 7.0;                         // metres that stay clear round the camera

// Inside a cloud: a soft white veil over everything but the closest few metres.
vec4 look_veil(vec4 hz, float dist) {
	if (veil <= 0.0) {
		return hz;
	}
	float vk = veil * (1.0 - exp(-max(dist - veil_clear, 0.0) / 14.0));
	hz.rgb = mix(hz.rgb, veil_color, vk / max(hz.a + vk, 0.001));
	hz.a = 1.0 - (1.0 - hz.a) * (1.0 - vk * 0.85);
	return hz;
}

// rgb = haze colour, a = how much of it covers a surface at world point `wp` seen from `cam`.
vec4 look_haze(vec3 cam, vec3 wp) {
	if (!haze_enabled) {
		return vec4(0.0);
	}
	float dist = length(wp - cam);
	// Average height of the ray above the sea: thinner haze high up.
	float hmean = max(0.5 * (cam.y + wp.y) - sea_level, 0.0);
	float hk = mix(0.3, 1.0, exp(-hmean / max(haze_height_falloff, 1.0)));
	float d = max(dist - haze_start, 0.0);
	float h = 1.0 - exp(-d * haze_density * hk);
	// Soft steps: each layer is nearly flat, with a gentle ramp between them.
	float n = h * haze_layers;
	float stepped = (floor(n) + smoothstep(0.3, 0.7, fract(n))) / haze_layers;
	h = mix(h, stepped, haze_layering);
	vec3 col = mix(haze_near, haze_far, smoothstep(0.0, 1.0, h));
	float a = h * haze_max;
	// Low mist: thick right on the water, gone a few metres up.
	if (low_fog > 0.0) {
		float lowk = exp(-max(wp.y - sea_level, 0.0) / max(low_fog_height, 0.5));
		float camk = mix(1.0, 0.55, smoothstep(low_fog_height, low_fog_height * 6.0, cam.y - sea_level));
		float lm = (1.0 - exp(-max(dist - low_fog_start, 0.0) * low_fog_density)) * lowk * camk * low_fog;
		col = mix(col, mist_color, clamp(lm / max(a + lm, 0.001), 0.0, 1.0));
		a = 1.0 - (1.0 - a) * (1.0 - lm * 0.92);
	}
	return look_veil(vec4(col, clamp(a, 0.0, 1.0)), dist);
}
