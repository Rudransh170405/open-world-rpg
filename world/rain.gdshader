shader_type spatial;
// The drops and their splashes (Rain). Every one has its own place in the world by its number; the
// box of 28 m they fill goes with the camera, and what leaves it on one side comes in on the other.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, ambient_light_disabled;

uniform sampler2D roofs : filter_nearest, repeat_enable;   // height of what is overhead, 16 x 16 places of 1.75 m
uniform float splash = 0.0;
uniform float clock = 0.0;
uniform float slant = 0.1;
global uniform float lamps;
const float BOX = 28.0;
const float HIGH = 18.0;
varying float seen;
varying float age;

float h1(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float roof(vec2 at) {
	ivec2 c = ivec2(mod(floor(at / 1.75), 16.0));
	return texelFetch(roofs, c, 0).r;
}

void vertex() {
	float id = float(INSTANCE_ID) + 1.0;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 w;
	seen = 0.0;
	age = 0.0;
	if (splash < 0.5) {
		vec2 at = vec2(h1(id), h1(id + 511.7)) * BOX;
		float y = mod(h1(id + 97.3) * HIGH - clock * (11.0 + 4.0 * h1(id + 31.0)) - eye.y, HIGH) - 8.0;
		at = eye.xz + mod(at - eye.xz, BOX) - BOX * 0.5;
		at.x += slant * -y;
		w = vec3(at.x, eye.y + y, at.y);
		float d = distance(w, eye);
		float wide = max(0.009, d * 0.0019);
		vec3 along = normalize(vec3(-slant, 1.0, 0.0));
		seen = step(roof(at), w.y) * smoothstep(0.5, 1.6, d) * smoothstep(BOX * 0.5, BOX * 0.42, length(at - eye.xz));
		w += (right * VERTEX.x * wide + along * VERTEX.y * 0.62) * step(0.001, seen);
	} else {
		float turn = clock * 2.6 + h1(id);
		age = fract(turn);
		float n = id + floor(turn) * 17.31;
		vec2 at = vec2(h1(n), h1(n + 211.3)) * 20.0;
		at = eye.xz + mod(at - eye.xz, 20.0) - 10.0;
		float y = roof(at);
		w = vec3(at.x, y + 0.01, at.y);
		seen = step(-900.0, y) * step(y, eye.y) * smoothstep(10.0, 7.0, length(at - eye.xz)) * (1.0 - age);
		float s = mix(0.03, 0.11, age);
		w += (right * VERTEX.x * s * 1.5 + vec3(0.0, 1.0, 0.0) * (VERTEX.y + 0.5) * s) * step(0.001, seen);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(w, 1.0);
}

void fragment() {
	vec3 c = mix(vec3(0.74, 0.79, 0.86), vec3(0.30, 0.34, 0.42), lamps);
	float a;
	if (splash < 0.5) {
		a = (1.0 - abs(UV.x - 0.5) * 2.0) * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.7, UV.y) * 0.6;
	} else {   // a little crown
		vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
		float rim = abs(length(p * vec2(1.0, 1.1)) - 0.72);
		a = smoothstep(0.2, 0.0, rim) * step(0.35, fract(UV.x * 6.0 + age)) * 0.5;
	}
	ALBEDO = c;
	ALPHA = a * seen;
}
