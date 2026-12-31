// Wet ground: how wet a place is, puddles, the rings of the drops, and the lamps that are mirrored.
// The lamps come from Daylight (positions; w: 1 street lamp, 2 headlamp, 3 tail lamp): the light
// renderer has no reflections of its own, and a street at night without them doesn't look wet.
global uniform float wet;
global uniform float rain;
global uniform float lamps;
global uniform mat4 glints_a;
global uniform mat4 glints_b;
global uniform mat4 glints_c;

float wet_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Rings where drops fall into standing water (a slope for the normal).
vec2 drop_rings(vec2 at) {
	vec2 sum = vec2(0.0);
	for (int i = 0; i < 2; i++) {
		vec2 p = at * (2.6 + float(i) * 1.3) + float(i) * 7.3;
		vec2 cell = floor(p);
		float h = wet_hash(cell);
		float t = fract(TIME * 1.4 + h);
		vec2 c = vec2(0.3) + 0.4 * vec2(fract(h * 17.0 + floor(TIME * 1.4 + h) * 0.37), fract(h * 31.0 + floor(TIME * 1.4 + h) * 0.61));
		vec2 d = fract(p) - c;
		float r = length(d);
		sum += d / max(r, 0.01) * sin((r - t * 0.35) * 55.0) * smoothstep(0.07, 0.0, abs(r - t * 0.35)) * (1.0 - t);
	}
	return sum * rain;
}

float wet_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(wet_hash(i), wet_hash(i + vec2(1.0, 0.0)), f.x), mix(wet_hash(i + vec2(0.0, 1.0)), wet_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How low a place lies (0..1): where the puddles are.
float low_places(vec2 at) {
	return wet_noise(at * vec2(0.31, 0.24)) * 0.62 + wet_noise(at * 0.83 + 9.7) * 0.3 + wet_noise(at * 2.9) * 0.08;
}

// 0 dry .. 1 water stands here. `low` = noise 0..1 of the place, smooth.
float puddle(float low) {
	return smoothstep(0.62, 0.78, low + wet * 0.2 - 0.06) * smoothstep(0.35, 0.8, wet);
}

vec3 one_glint(vec4 l, vec3 pos, vec2 r_flat, float r_up, float pool) {
	if (l.w < 0.5) {
		return vec3(0.0);
	}
	vec3 to = l.xyz - pos;
	float d = length(to);
	to /= d;
	float side = dot(normalize(to.xz + vec2(1e-5)), vec2(-r_flat.y, r_flat.x));
	float front = step(0.0, dot(to.xz, r_flat));
	float up = to.y - r_up;
	// on a wet street a long streak towards him, in standing water nearly the lamp itself
	vec2 s = mix(vec2(0.075, 0.24), vec2(0.022, 0.05), pool);
	float k = exp(-side * side / (s.x * s.x) - up * up / (s.y * s.y)) * front;
	vec3 c = l.w < 1.5 ? vec3(1.0, 0.74, 0.42) : (l.w < 2.5 ? vec3(1.0, 0.95, 0.85) : vec3(1.0, 0.06, 0.04));
	return c * k * mix(0.5, 1.7, pool) / (1.0 + d * d * 0.0016);
}

// What the lamps throw back towards him. `n` = the ground's normal, `look` = from the eye to pos (both world space).
vec3 lamp_glints(vec3 pos, vec3 n, vec3 look, float pool) {
	vec3 r = reflect(look, n);
	vec2 f = normalize(r.xz + vec2(1e-5));
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		sum += one_glint(glints_a[i], pos, f, r.y, pool) + one_glint(glints_b[i], pos, f, r.y, pool) + one_glint(glints_c[i], pos, f, r.y, pool);
	}
	float fresnel = 0.25 + 0.75 * pow(1.0 - clamp(-look.y, 0.0, 1.0), 3.0);
	return sum * fresnel * smoothstep(0.1, 0.6, lamps) * smoothstep(0.05, 0.5, wet);
}
