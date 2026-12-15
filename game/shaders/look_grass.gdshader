shader_type spatial;
// Dense grass for the grounded look (scripts/art/look_grass.gd). One MultiMesh per
// 16 m patch; each instance is a clump of tapered blades (UV.y 0 root .. 1 tip).
// Instance colour: rgb = the ground colour under it (linear), a = dryness
// (0 lush meadow .. 1 dune / sun-dried grass: straw tips).
// Normals are bent towards "up" so the grass lights like a soft carpet (no
// flickering blade facets), with light shining through towards the sun.
// Wind: gusts roll across in waves (like foliage.gdshader). Players push it aside
// (globals pelicarn_push_0..3: xyz position, w radius). Far clumps sink into the
// ground before pelicarn_grass_range, so the edge never pops.
render_mode blend_mix, depth_draw_opaque, cull_disabled;

global uniform float pelicarn_grass_range;
global uniform vec4 pelicarn_push_0;
global uniform vec4 pelicarn_push_1;
global uniform vec4 pelicarn_push_2;
global uniform vec4 pelicarn_push_3;

uniform vec3 dry_tip : source_color = vec3(0.86, 0.78, 0.48);
uniform float root_dark : hint_range(0.0, 1.0) = 0.84;  // root shade (round 6: was 0.68, the dark roots made the carpet noisy)
uniform float tip_light : hint_range(0.5, 2.0) = 1.06;
uniform float calm : hint_range(0.0, 1.0) = 0.5;  // takes the edge off very saturated ground colours (round 5: 0.3 -> 0.42, round 6: 0.5, still "fluorescent")
uniform float blade_contrast : hint_range(0.0, 0.3) = 0.06;  // light/dark difference across one blade (round 6: was 0.12, read as sharp edges)
uniform float sway = 0.09;          // metres at the tip
uniform float gust_strength = 0.8;
uniform vec2 wind_dir = vec2(0.93, 0.37);

varying float hgt;
varying vec4 inst;
varying float side_u;

vec3 push_from(vec4 p, vec3 root, float tipf) {
	vec3 d = root - p.xyz;
	float dd = length(d.xz);
	float k = (1.0 - smoothstep(p.w * 0.3, p.w, dd)) * (1.0 - smoothstep(0.8, 1.8, abs(d.y)));
	vec2 dir = dd > 0.001 ? d.xz / dd : vec2(1.0, 0.0);
	return vec3(dir.x, -0.6, dir.y) * k * 0.28 * tipf;
}

void vertex() {
	hgt = UV.y;
	side_u = UV.x;
	inst = COLOR;
	vec3 root = MODEL_MATRIX[3].xyz;
	float tipf = hgt * hgt;
	// Far edge: shrink into the ground.
	float dist = length(root - CAMERA_POSITION_WORLD);
	float rng = max(pelicarn_grass_range, 10.0);
	float keep = 1.0 - smoothstep(rng * 0.72, rng * 0.98, dist);
	// Thinned far clumps get a little wider so the carpet stays full.
	float widen = 1.0 + smoothstep(15.0, rng, dist) * 0.8;
	VERTEX.xz *= widen;
	// Round 6 (video review): a camera down at grass level (crouching, the
	// first aid close shot) had single blades poking into the lens. Clumps
	// within about a metre of a camera lower than ~0.6 m above them lie flat.
	float low = 1.0 - smoothstep(0.6, 0.9, CAMERA_POSITION_WORLD.y - root.y);
	float near_cam = length((root - CAMERA_POSITION_WORLD).xz);
	keep *= mix(1.0, smoothstep(0.7, 1.3, near_cam), low);
	VERTEX.y *= keep;
	// Wind in world space.
	vec2 wd = normalize(wind_dir);
	float g = dot(root.xz, wd) * 0.16 - TIME * 1.4;
	float gust = smoothstep(-0.3, 1.0, sin(g) * 0.6 + sin(g * 0.47 + 1.3) * 0.4);
	float wob = sin(TIME * 2.4 + root.x * 0.9 + root.z * 0.7) * 0.3;
	float w = (wob + (0.3 + 0.7 * gust) * gust_strength) * sway * tipf * keep;
	vec3 disp = vec3(wd.x * w, -abs(w) * 0.3, wd.y * w);
	disp += push_from(pelicarn_push_0, root, tipf) + push_from(pelicarn_push_1, root, tipf)
		+ push_from(pelicarn_push_2, root, tipf) + push_from(pelicarn_push_3, root, tipf);
	mat3 b = mat3(MODEL_MATRIX);
	VERTEX += inverse(b) * disp;
	// Bend the normal towards (world) up for soft carpet-like light.
	vec3 up_local = normalize(inverse(b) * vec3(0.0, 1.0, 0.0));
	NORMAL = normalize(mix(NORMAL, up_local, 0.75));
}

void fragment() {
	vec3 base = inst.rgb;
	base = mix(base, vec3(dot(base, vec3(0.3, 0.59, 0.11))), calm) * vec3(1.02, 1.0, 0.9);
	vec3 dry_lin = dry_tip * mix(vec3(1.0), base / max(max(base.r, max(base.g, base.b)), 0.01), 0.2);
	vec3 tip = mix(base * tip_light + vec3(0.012, 0.01, 0.0), dry_lin, inst.a * 0.85);
	vec3 root_c = base * mix(root_dark, 0.75, inst.a);
	vec3 c = mix(root_c, tip, smoothstep(0.0, 1.0, hgt));
	// A soft highlight down one side of the blade.
	c *= 1.0 - blade_contrast * 0.5 + blade_contrast * side_u;
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.5;
	// Contact shade towards the roots.
	AO = mix(0.75, 1.0, hgt);
	AO_LIGHT_AFFECT = 0.15;
}
