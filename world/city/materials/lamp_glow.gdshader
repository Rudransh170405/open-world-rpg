shader_type spatial;
// The light of a street lamp after dark, drawn without a light: a pool on the ground and a halo
// round the lamp's head. UV2.x: 0 = pool, 1 = halo (turned to the camera).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform float lamps;

void vertex() {
	if (lamps < 0.02) {
		VERTEX = vec3(0.0);
	} else if (UV2.x > 0.5) {
		vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 4.86, 1.5, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * vec4(centre + vec3(UV.x - 0.5, UV.y - 0.5, 0.0) * 2.4, 1.0);
	}
	if (lamps < 0.02 || UV2.x <= 0.5) {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	float r = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	float a = UV2.x > 0.5 ? pow(r, 4.0) * 0.9 : r * r * 0.32;
	ALBEDO = vec3(1.0, 0.76, 0.45) * a * lamps;
}
