shader_type spatial;
render_mode cull_disabled;
// His clothes in another colour: the weave and folds of the picture, the colour of the shop.

uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bumps : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 second : source_color = vec3(1.0);
uniform float level = 0.5;       // how bright the picture is by itself (linear)
uniform int weave = 0;           // 0 plain, 1 stripes, 2 checks

void fragment() {
	float l = clamp(dot(texture(cloth, UV).rgb, vec3(0.3, 0.59, 0.11)) / level, 0.45, 1.5);
	vec3 c = tint;
	if (weave == 1) {
		c = mix(tint, second, smoothstep(0.62, 0.66, fract(UV.y * 34.0)) - smoothstep(0.96, 1.0, fract(UV.y * 34.0)));
	} else if (weave == 2) {
		float a = step(0.5, fract(UV.x * 30.0));
		float b = step(0.5, fract(UV.y * 30.0));
		c = mix(tint, second, 0.5 * (a + b));
	}
	ALBEDO = c * l;
	NORMAL_MAP = texture(bumps, UV).rgb;
	ROUGHNESS = 0.95;
}
