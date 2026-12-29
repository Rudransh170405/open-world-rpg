shader_type spatial;
// A camp fire: turns to the camera, tongues that climb.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(12.7, 78.2)), dot(i + vec2(1, 0), vec2(12.7, 78.2)), dot(i + vec2(0, 1), vec2(12.7, 78.2)), dot(i + 1.0, vec2(12.7, 78.2)))) * 43758.5);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}
void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec3 z = normalize(vec3(to.x, 0.0, to.z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(z.z, 0.0, -z.x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	float y = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0 + (n(vec2(UV.x * 3.0, y * 3.0 - TIME * 2.6)) - 0.5) * y * 1.2;
	float f = n(vec2(x * 3.0, y * 4.0 - TIME * 3.4)) * 0.7 + 0.5;
	float a = smoothstep(0.0, 0.35, f - abs(x) * 1.25 - y * 0.95) * smoothstep(0.0, 0.08, y + 0.05);
	ALBEDO = mix(vec3(1.0, 0.28, 0.04), vec3(1.0, 0.85, 0.45), clamp(a * 1.4 - y * 0.9, 0.0, 1.0)) * a * 1.9;
}
