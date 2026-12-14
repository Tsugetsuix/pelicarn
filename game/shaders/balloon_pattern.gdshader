shader_type spatial;
// A painted pattern over the Pelicarn's canvas gasbag (Livery "balloon").
// Drawn as a see-through second pass (next_pass) over the gasbag's own toon
// material, so the canvas keeps its look and only the paint is added.
// Pattern space: along the bag (model z, metres) and around it (angle x radius),
// so stripes and stars keep their shape whatever the bag's scale.
// Set by scripts/ship/ship_look.gd; patterns are numbered as in LiveryDB.BALLOONS.
render_mode blend_mix, depth_draw_never, cull_back, diffuse_lambert, specular_disabled;

uniform int pattern = 0;
uniform vec3 paint_a : source_color = vec3(0.17, 0.56, 0.55);
uniform vec3 paint_b : source_color = vec3(0.89, 0.27, 0.23);
uniform vec3 bag_center = vec3(0.0);
uniform vec3 bag_half = vec3(12.0, 8.0, 26.0);
uniform float strength : hint_range(0.0, 1.0) = 0.92;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Five-pointed star, r = outer radius (distance < 0 inside).
float star(vec2 p, float r) {
	const vec2 k1 = vec2(0.809016994, -0.587785252);
	const vec2 k2 = vec2(-k1.x, k1.y);
	p.x = abs(p.x);
	p -= 2.0 * max(dot(k1, p), 0.0) * k1;
	p -= 2.0 * max(dot(k2, p), 0.0) * k2;
	p.x = abs(p.x);
	p.y -= r;
	vec2 ba = 0.42 * vec2(-k1.y, k1.x) - vec2(0.0, 1.0);
	float h = clamp(dot(p, ba) / dot(ba, ba), 0.0, r);
	return length(p - ba * h) * sign(p.y * ba.x - p.x * ba.y);
}

void fragment() {
	vec3 q = local_pos - bag_center;
	float radius = 0.5 * (bag_half.x + bag_half.y);
	float ang = atan(q.y, q.x);                 // around the bag
	vec2 p = vec2(q.z, ang * radius);            // metres: along, around
	float ny = q.y / max(bag_half.y, 0.01);      // -1 bottom .. 1 top
	float aa = fwidth(p.x) + fwidth(p.y) + 0.001;
	float mask = 0.0;
	vec3 col = paint_a;
	if (pattern == 1) {
		// Stripes: gores running the length of the bag.
		float g = fract(ang / 6.2831853 * 12.0);
		mask = smoothstep(0.0, 0.03, g) * (1.0 - smoothstep(0.47, 0.5, g));
		// Pinched off at the nose and tail like real gores.
		mask *= 1.0 - smoothstep(0.82, 0.97, abs(q.z) / bag_half.z);
	} else if (pattern == 2) {
		// Patches: stitched squares of two colours here and there.
		vec2 cell = floor(p / vec2(5.0, 4.0));
		vec2 f = fract(p / vec2(5.0, 4.0));
		float h = hash(cell);
		float inset = 0.12 + 0.08 * hash(cell + 3.1);
		float box = step(inset, f.x) * step(f.x, 1.0 - inset) * step(inset, f.y) * step(f.y, 1.0 - inset);
		mask = box * step(0.58, h);
		col = h > 0.8 ? paint_b : paint_a;
		// Stitches: a dashed darker line just inside the edge.
		float edge = min(min(f.x - inset, 1.0 - inset - f.x), min(f.y - inset, 1.0 - inset - f.y));
		float dash = step(0.5, fract((f.x + f.y) * 9.0));
		col = mix(col, col * 0.55, step(edge, 0.035) * dash);
	} else if (pattern == 3) {
		// Stars scattered over the canvas.
		vec2 size = vec2(4.2, 4.2);
		vec2 cell = floor(p / size);
		vec2 c = (cell + 0.5 + (vec2(hash(cell), hash(cell + 7.0)) - 0.5) * 0.5) * size;
		float r = mix(0.7, 1.3, hash(cell + 2.0));
		float d = star(p - c, r);
		mask = (1.0 - smoothstep(-aa, aa, d)) * step(0.35, hash(cell + 5.0));
		col = hash(cell + 9.0) > 0.7 ? paint_b : paint_a;
	} else if (pattern == 4) {
		// Waves: the lower part of the bag painted like the sea, with a crest line.
		float w = sin(q.z * 0.55) * 0.09 + sin(q.z * 1.3 + 1.0) * 0.04;
		float edge = -0.15 + w;
		mask = 1.0 - smoothstep(edge - 0.01, edge + 0.01, ny);
		float crest = abs(ny - (edge + 0.16 + w * 0.6));
		float line = 1.0 - smoothstep(0.025, 0.04, crest);
		mask = max(mask, line);
		col = mix(paint_a, paint_b, line);
	} else if (pattern == 5) {
		// Feathers: rows of overlapping scallops, darker tips.
		vec2 size = vec2(2.6, 2.2);
		float row = floor(p.x / size.x);
		vec2 s = vec2(p.x, p.y + mod(row, 2.0) * size.y * 0.5);
		vec2 cell = floor(s / size);
		vec2 f = fract(s / size) - vec2(0.0, 0.5);
		float d = length(vec2(f.x * 0.9, f.y));
		float ring = smoothstep(0.42, 0.46, d) * (1.0 - smoothstep(0.5, 0.54, d));
		float fill = 1.0 - smoothstep(0.45, 0.5, d);
		mask = max(ring, fill * 0.35) * smoothstep(-0.2, 0.25, ny + 0.6);
		col = mix(paint_a, paint_b, ring);
	} else if (pattern == 6) {
		// Sunburst: rays from the nose, a ring around the middle.
		float rays = step(0.5, fract(ang / 6.2831853 * 16.0));
		mask = rays * smoothstep(0.35, 0.4, -q.z / bag_half.z) * (1.0 - smoothstep(0.85, 0.95, -q.z / bag_half.z));
		float ring = 1.0 - smoothstep(0.6, 0.9, abs(q.z));
		mask = max(mask, ring);
		col = mix(paint_a, paint_b, ring);
	}
	ALBEDO = col;
	ROUGHNESS = 0.9;
	ALPHA = clamp(mask * strength, 0.0, 1.0);
}
