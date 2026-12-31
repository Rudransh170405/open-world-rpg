shader_type spatial;
// One of Lorne's towers (BossArena): dark glass with a grid of windows, some lit, some red.
varying vec3 at;
varying vec3 side;
varying float seed;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	at = VERTEX;
	side = NORMAL;
	seed = floor(MODEL_MATRIX[3].x * 3.0) + floor(MODEL_MATRIX[3].z * 5.0) * 7.0;
}

void fragment() {
	float u = abs(side.x) > 0.5 ? at.z : at.x;
	vec2 g = vec2(u / 0.3, at.y / 0.42);
	vec2 c = floor(g) + (abs(side.x) > 0.5 ? 40.0 : 0.0) + sign(side.x + side.z) * 9.0;
	vec2 f = fract(g);
	float pane = step(0.16, f.x) * step(f.x, 0.84) * step(0.22, f.y) * step(f.y, 0.86) * step(abs(side.y), 0.5);
	float h = hash(c + mod(seed, 97.0));
	vec3 light = h > 0.88 ? vec3(1.0, 0.16, 0.1) : vec3(1.0, 0.76, 0.42);
	ALBEDO = mix(vec3(0.07, 0.075, 0.1), vec3(0.03, 0.05, 0.09), pane);
	ROUGHNESS = mix(0.8, 0.15, pane);
	EMISSION = light * pane * step(0.52, h) * (0.5 + h * 0.8);
}
