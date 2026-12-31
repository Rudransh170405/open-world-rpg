shader_type spatial;
// The sea, the lake and the river: one sheet at Land.WATER round the player. How deep the water is
// comes from a map of the island (shore.res), so there is colour and surf at the edge without
// reading the depth buffer.
render_mode specular_schlick_ggx, cull_disabled;

uniform sampler2D shore : filter_linear, repeat_disable;
global uniform float rain;
uniform float half_size = 3072.0;
uniform vec3 deep : source_color = vec3(0.012, 0.075, 0.105);
uniform vec3 shallow : source_color = vec3(0.07, 0.26, 0.25);
uniform sampler2D waves : filter_linear_mipmap, repeat_enable, hint_normal;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float far = 1.0 - smoothstep(60.0, 260.0, distance(at, CAMERA_POSITION_WORLD));
	float swell = sin(at.x * 0.11 + TIME * 0.9) * 0.10 + sin(at.z * 0.17 - TIME * 1.1 + at.x * 0.05) * 0.07;
	VERTEX.y += swell * far;
}

void fragment() {
	vec2 uv = (at.xz + half_size) / (half_size * 2.0);
	float in_map = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
	float d = mix(8.0, texture(shore, uv).r * 10.2 - 2.0, in_map);   // m of water
	vec2 p = at.xz;
	vec3 a = texture(waves, p * 0.055 + vec2(TIME * 0.012, TIME * 0.019)).xyz * 2.0 - 1.0;
	vec3 b = texture(waves, p.yx * 0.021 - vec2(TIME * 0.009, -TIME * 0.006)).xyz * 2.0 - 1.0;
	vec3 c = texture(waves, p * 0.0043 + vec2(-TIME * 0.0011, TIME * 0.0016)).xyz * 2.0 - 1.0;
	float dist = length(VERTEX);
	vec2 slope = a.xy * 0.5 * exp(-dist * 0.012) + b.xy * 0.45 * exp(-dist * 0.003) + c.xy * 0.4;
	vec3 n = normalize(vec3(slope.x * 0.33, 1.0, slope.y * 0.33));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(shallow, deep, smoothstep(0.2, 5.5, d));
	// surf: bands that run up to the shore, broken by the waves
	float band = sin(d * 5.0 - TIME * 1.3 + (a.x + b.y) * 3.0);
	float foam = smoothstep(1.0, 0.0, d) * smoothstep(0.35, 0.95, band + a.y * 0.8) + smoothstep(0.35, 0.0, d + a.x * 0.35);
	foam = clamp(foam, 0.0, 1.0) * exp(-dist * 0.0012);
	ALBEDO = mix(ALBEDO, vec3(0.86, 0.9, 0.9), foam);
	ROUGHNESS = mix(0.07 + 0.22 * smoothstep(40.0, 900.0, dist) + 0.16 * rain, 0.8, foam);
	SPECULAR = 0.55;
	ALPHA = clamp(mix(smoothstep(-0.35, 2.4, d) * 0.55 + 0.42, 1.0, fresnel), 0.0, 1.0) * smoothstep(-0.6, 0.15, d);
	ALPHA = max(ALPHA, foam * 0.9 * step(-0.4, d));
}
