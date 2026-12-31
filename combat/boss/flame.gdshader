shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// A small fire on a quad that turns to the camera (BossArena).
uniform vec4 tint : source_color = vec4(1.0, 0.45, 0.12, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	float a = atan(to.x, to.z);
	VERTEX.xz = vec2(VERTEX.x * cos(a), -VERTEX.x * sin(a));
}

void fragment() {
	float up = 1.0 - UV.y;
	float seed = NODE_POSITION_WORLD.x * 3.1 + NODE_POSITION_WORLD.z;
	float n = noise(vec2(UV.x * 5.0 + seed, up * 4.0 - TIME * 3.2)) * 0.65 + noise(vec2(UV.x * 11.0, up * 9.0 - TIME * 5.0 + seed)) * 0.35;
	float side = abs(UV.x - 0.5) * 2.0 + (n - 0.5) * 0.5 * up;
	float body = smoothstep(1.0 - up * 0.9, 0.1, side) * smoothstep(1.0, 0.25, up + (n - 0.5) * 0.9) * smoothstep(0.0, 0.08, up);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.92, 0.7), smoothstep(0.55, 1.0, body) * 0.7) * body * 1.6;
	ALPHA = body;
}
