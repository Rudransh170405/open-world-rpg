shader_type spatial;
// The roads outside the city. UV = metres (across from the middle, along); COLOR.r = 0 highway,
// 0.5 lane, 1 dirt track. Lies on the ground and is pulled a little towards the camera, so the
// ground's coarser far mesh never comes through.
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float d = length(v.xyz);
	v.xyz *= 1.0 - clamp((d - 25.0) * 0.00012, 0.0, 0.035);
	POSITION = PROJECTION_MATRIX * v;
}

float line(float x, float at, float half_wide) {
	float w = fwidth(x);
	return 1.0 - smoothstep(half_wide, half_wide + w, abs(x - at));
}

void fragment() {
	float kind = COLOR.r;
	vec2 uv = UV / 3.5;
	vec3 a = texture(asphalt, uv).rgb * mix(0.8, 1.15, texture(asphalt, UV / 23.0).r * 2.0);
	vec4 an = texture(asphalt_n, uv);
	vec3 e = texture(earth, UV / 4.0).rgb;
	vec4 en = texture(earth_n, UV / 4.0);
	float x = abs(UV.x);
	float worn = texture(asphalt, UV / 9.0).g;
	float wide = kind < 0.25 ? 5.0 : (kind < 0.75 ? 3.5 : 2.25);
	// darker where the wheels go
	float wheels = 1.0 - 0.14 * smoothstep(0.55, 0.0, abs(abs(x - wide * 0.5) - 0.8));
	vec3 c = a * wheels;
	float paint = 0.0;
	if (kind < 0.25) {
		paint = line(x, 4.55, 0.07);
		paint = max(paint, line(x, 0.0, 0.07) * step(fract(UV.y / 12.0), 0.5));
	} else if (kind < 0.75) {
		paint = line(x, 0.0, 0.055) * step(fract(UV.y / 9.0), 0.33);
	}
	c = mix(c, vec3(0.72, 0.72, 0.68), paint * (0.6 + 0.4 * smoothstep(0.1, 0.25, worn)));
	float rough = an.a;
	vec3 n = an.rgb;
	if (kind > 0.75) {
		float grass = smoothstep(0.5, 0.15, x + (e.r - 0.3) * 0.6);
		c = mix(e * 1.05, vec3(0.13, 0.17, 0.05) + e * 0.25, grass * 0.8);
		n = en.rgb;
		rough = en.a;
	}
	// the edge crumbles into the verge
	float edge = wide - x + (texture(earth, UV / 2.3).g - 0.35) * 0.9;
	if (edge < 0.06) discard;
	c = mix(e * 0.9, c, smoothstep(0.06, 0.3, edge));
	ALBEDO = c;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = clamp(rough, 0.55, 1.0);
	SPECULAR = 0.35;
}
