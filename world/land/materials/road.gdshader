shader_type spatial;
// The roads outside the city. UV = metres (across from the middle, along); COLOR.r = 0 highway,
// 0.5 lane, 1 dirt track. Lies on the ground and is pulled a little towards the camera, so the
// ground's coarser far mesh never comes through.
#include "res://world/wet.gdshaderinc"
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D earth_n : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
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
	float pool = 0.0;
	rough = clamp(rough, 0.55, 1.0);
	if (wet > 0.01) {
		// in the ruts of a track and along the wheels water stands first
		float low = low_places(UV) + 0.12 * smoothstep(0.55, 0.0, abs(abs(x - wide * 0.5) - 0.8)) + 0.1 * step(0.75, kind);
		pool = puddle(low) * smoothstep(0.1, 0.5, edge);
		c *= mix(1.0, 0.56, wet) * mix(1.0, 0.6, pool);
		rough = mix(rough, mix(kind > 0.75 ? 0.85 : 0.32, 0.05, pool), wet);
		vec2 rings = pool > 0.01 && rain > 0.01 ? drop_rings(UV) : vec2(0.0);
		n = mix(mix(n, vec3(0.5, 0.5, 1.0), wet * 0.5), vec3(0.5 + rings * 0.05, 1.0), pool);
		EMISSION = lamp_glints(world_pos, vec3(0.0, 1.0, 0.0), normalize(world_pos - CAMERA_POSITION_WORLD), pool);
	}
	ALBEDO = c;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.7;
	ROUGHNESS = rough;
	SPECULAR = mix(0.35, kind > 0.75 ? mix(0.2, 0.5, pool) : 0.6, wet);
}
