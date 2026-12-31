shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// The ring of mist round a boss fight (BossArena): thick at the ground, gone at the top.
uniform vec4 tint : source_color = vec4(0.7, 0.4, 1.0, 1.0);
uniform float flash = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = vec2(UV.x * 40.0, UV.y * 4.0);   // (it wraps where nobody looks closely)
	float n = noise(p + vec2(TIME * 0.35, TIME * 0.5)) * 0.6 + noise(p * 2.3 - vec2(TIME * 0.5, -TIME * 0.7)) * 0.4;
	float low = pow(clamp(UV.y * 2.0, 0.0, 1.0), 1.4);
	ALBEDO = mix(tint.rgb * 0.5, tint.rgb * 1.5, n * n + flash * 0.4);
	float near = smoothstep(2.0, 9.0, length(VERTEX));   // never a curtain before the camera
	ALPHA = near * clamp(low * smoothstep(0.25, 0.85, n) * (0.55 + flash * 0.45), 0.0, 0.85);
}
