shader_type spatial;
// Pelicarn ambient critters moved entirely on the GPU (no scripts, no physics):
//   mode 0  seabirds: flapping V billboards circling round each MultiMesh instance's origin
//   mode 1  fish: a little fish mesh that leaps out of the sea now and then
// (fish ripple rings: fx_fish_rings.gdshader, same timing uniforms.)
// Built by FxKit.seabirds() / FxKit.fish().
render_mode cull_disabled, depth_draw_opaque, shadows_disabled;

uniform int mode = 0;
uniform vec3 albedo : source_color = vec3(1.0);
uniform vec3 tip_color : source_color = vec3(0.25, 0.27, 0.32);
uniform float radius = 12.0;        // birds: circle radius (varies per bird)
uniform float speed = 0.25;         // birds: turns per ... (radians per second / radius scale)
uniform float period = 9.0;         // fish: seconds between jumps (varies per fish)
uniform float jump_time = 1.1;      // fish: seconds in the air
uniform float jump_height = 1.4;
uniform float jump_length = 3.2;

varying float seed;

float h1(float n) { return fract(sin(n * 12.9898 + 4.1) * 43758.5453); }

mat3 rot_y(float a) { return mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a))); }

void vertex() {
	seed = h1(float(INSTANCE_ID) + MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.11);
	vec3 origin = MODEL_MATRIX[3].xyz;
	if (mode == 0) {
		float r = radius * (0.6 + 0.8 * seed);
		float dir = seed > 0.5 ? 1.0 : -1.0;
		float a = TIME * speed * dir * (0.8 + 0.4 * h1(seed * 7.0)) + seed * 40.0;
		vec3 c = origin + vec3(cos(a) * r, sin(TIME * 0.4 + seed * 9.0) * 1.6, sin(a) * r);
		// Billboard round the bird's position, tilted a little into the turn.
		float s = length(MODEL_MATRIX[0].xyz);
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		vec3 wp = c + (right * VERTEX.x + up * VERTEX.y) * s;
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
		NORMAL = (inverse(MODEL_MATRIX) * vec4(INV_VIEW_MATRIX[2].xyz, 0.0)).xyz;
	} else {
		float p = period * (0.7 + 0.6 * seed);
		float tt = mod(TIME + seed * 37.0, p);
		float heading = h1(seed * 3.3 + floor((TIME + seed * 37.0) / p)) * 6.2831;
		mat3 r = rot_y(heading);
		float u = tt / jump_time;
		if (mode == 1) {
			vec3 v = VERTEX;
			float y;
			float pitch;
			if (u < 1.0) {
				y = 4.0 * u * (1.0 - u) * jump_height - 0.35;
				pitch = atan(jump_height * 4.0 * (1.0 - 2.0 * u), jump_length);
			} else {
				y = -4.0;
				pitch = 0.0;
			}
			float wig = sin(TIME * 18.0 + seed * 10.0) * 0.25 * v.z * step(u, 1.0);
			v.x += wig * 0.3;
			// The fish mesh points along -Z: pitch nose up/down along the arc.
			float cp = cos(pitch), sp = sin(pitch);
			v = vec3(v.x, v.y * cp - v.z * sp, v.y * sp + v.z * cp);
			v = r * v;
			v += r * vec3(0.0, 0.0, -(min(u, 1.0) - 0.5) * jump_length);
			v.y += y;
			// Out of sight (and not drawn) while it waits under the sea.
			VERTEX = u < 1.0 ? v : vec3(0.0, -10.0, 0.0);
			NORMAL = r * NORMAL;
		}
	}
}

void fragment() {
	if (mode == 0) {
		vec2 p = UV - 0.5;
		float flap = sin(TIME * (7.0 + seed * 3.0) + seed * 30.0);
		float x = abs(p.x);
		float y = -p.y - flap * 0.45 * x * 1.4 + x * x * 0.9 * (0.6 + 0.4 * flap);
		float w = 0.075 * (1.0 - x * 1.7);
		float wing = (1.0 - smoothstep(w, w + 0.03, abs(y))) * step(x, 0.46);
		float body = 1.0 - smoothstep(0.045, 0.075, length(p * vec2(1.0, 1.5)));
		ALPHA = max(wing, body);
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		ALBEDO = mix(albedo, tip_color, smoothstep(0.3, 0.42, x));
	} else if (mode == 1) {
		ALBEDO = albedo * mix(0.75, 1.1, smoothstep(-0.1, 0.1, NORMAL.y));
	}
}

void light() {
	float l = LIGHT_IS_DIRECTIONAL ? mix(0.55, 1.0, ATTENUATION) : ATTENUATION;
	if (mode == 1) {
		l *= mix(0.45, 1.0, smoothstep(-0.2, 0.4, dot(NORMAL, LIGHT)));
	}
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * l;
}
