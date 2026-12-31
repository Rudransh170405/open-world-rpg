shader_type spatial;
// Grass and corn: four pictures on one strip (INSTANCE_CUSTOM.x says which), lit like the ground
// they stand on, moved by the wind and pushed aside by whoever walks through.
render_mode cull_disabled, specular_disabled, shadows_disabled;
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 walker;
global uniform float wet;
varying float up;
varying float tone;
varying float shade;
void vertex() {
	up = 1.0 - UV.y;
	tone = INSTANCE_CUSTOM.y;
	shade = INSTANCE_CUSTOM.z;   // under trees
	UV.x = (INSTANCE_CUSTOM.x + 0.01 + UV.x * 0.98) * 0.25;
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * 1.3 + root.x * 0.14 + root.z * 0.09) + 0.5 * sin(TIME * 3.1 + root.x * 0.7);
	w.xz += vec2(0.09, 0.05) * gust * up * up;
	vec2 to = root.xz - walker.xz;
	float push = clamp(1.0 - length(to) / 0.9, 0.0, 1.0) * up * step(abs(root.y - walker.y), 1.2);
	w.xz += normalize(to + vec2(0.001)) * push * 0.4;
	w.y -= push * 0.3 * up;
	float far = length(root - CAMERA_POSITION_WORLD);
	w.y -= up * smoothstep(34.0, 50.0, far) * 0.9;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * vec3(0.0, 1.0, 0.0));
}
void fragment() {
	vec4 t = texture(sheet, UV);
	ALBEDO = t.rgb * mix(0.42, 0.92, up) * mix(vec3(0.72, 0.78, 0.62), vec3(0.98, 0.90, 0.72), tone) * mix(vec3(1.0), vec3(0.42, 0.58, 0.45), shade);
	ALBEDO *= 1.0 - 0.2 * wet;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	BACKLIGHT = t.rgb * 0.25 * up;
	ROUGHNESS = 1.0;
}
