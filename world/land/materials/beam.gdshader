shader_type spatial;
// The lighthouse's beam in the haze: only after dark.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
global uniform float lamps;
void vertex() {
	if (lamps < 0.05) { VERTEX = vec3(0.0); }
}
void fragment() {
	float along = 1.0 - UV.y * 2.0;
	float soft = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	ALBEDO = vec3(1.0, 0.93, 0.75) * 0.16 * soft * clamp(1.0 - UV.y * 1.9, 0.0, 1.0) * lamps;
}
