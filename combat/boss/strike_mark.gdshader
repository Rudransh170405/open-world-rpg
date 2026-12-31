shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// The mark on the ground before a boss's blow (StrikeMark): an outline, and inside it a glow that
// grows until it is full. kind: 0 circle, 1 line, 2 cone, 3 a running ring.
uniform int kind = 0;
uniform vec4 tint : source_color = vec4(1.0, 0.13, 0.12, 1.0);
uniform float fill = 0.0;
uniform float half_angle = 0.8;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = 0.0;
	float pulse = 0.85 + 0.15 * sin(TIME * 22.0);
	if (kind == 1) {
		float along = 1.0 - UV.y;
		float side = abs(p.x);
		float edge = smoothstep(0.86, 0.95, side) + smoothstep(0.965, 0.985, along) * 0.8;
		a = edge * 0.9 + step(along, fill) * 0.34 + 0.09;
	} else {
		float r = length(p);
		float inside = step(r, 1.0);
		if (kind == 2) {
			float ang = abs(atan(p.x, -p.y));
			inside *= step(ang, half_angle);
			a = inside * smoothstep(half_angle - 0.05, half_angle, ang) * 0.8;
		}
		if (kind == 3) {
			float d = abs(r - fill);
			a = smoothstep(0.055, 0.0, d) * 1.5 * (1.0 - 0.5 * fill);
		} else {
			a += inside * (smoothstep(0.93, 0.965, r) * 0.95 + step(r, fill) * (0.2 + 0.25 * r) + 0.07);
		}
	}
	ALBEDO = tint.rgb * 1.7;
	ALPHA = clamp(a * pulse, 0.0, 1.0);
}
