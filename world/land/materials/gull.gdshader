shader_type spatial;
render_mode cull_disabled, specular_disabled;
void vertex() {
	float t = TIME * 7.0 + MODEL_MATRIX[3].x * 0.05 + float(INSTANCE_ID) * 1.7;
	float glide = smoothstep(-0.2, 0.5, sin(TIME * 0.7 + float(INSTANCE_ID) * 2.3));
	VERTEX.y += (sin(t) * 0.34 * glide + 0.08) * UV.x;
}
void fragment() {
	ALBEDO = mix(vec3(0.85), vec3(0.32, 0.34, 0.38), smoothstep(0.2, 0.9, UV.x));
	BACKLIGHT = vec3(0.25);
	ROUGHNESS = 1.0;
}
