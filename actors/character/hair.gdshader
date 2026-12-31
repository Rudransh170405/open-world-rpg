shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// His hair, dyed or cut. The strands lie in two rows in the picture, roots at the top.

uniform sampler2D strands : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.4, 0.2, 0.1);
uniform float level = 0.075;
uniform float cut = 1.0;         // how much of its length is left

void fragment() {
	vec4 t = texture(strands, UV);
	float l = clamp(dot(t.rgb, vec3(0.3, 0.59, 0.11)) / level, 0.35, 1.8);
	float v = fract(UV.y);
	float along = v < 0.34 ? v / 0.335 : (v - 0.345) / 0.64;
	ALBEDO = tint * l;
	ALPHA = t.a * (1.0 - smoothstep(cut - 0.08, cut, along));
	NORMAL_MAP = texture(bumps, UV).rgb;
	ROUGHNESS = 0.8;
}
