shader_type sky;
// The sky: a gradient from the horizon up, the sun, drifting clouds lit from the sun's side, and
// stars at night. The clouds move with the global value "sky_drift" (Daylight), not with TIME:
// so the sky's light on the world is worked out once per mood and not in every frame.

uniform vec3 top : source_color = vec3(0.12, 0.28, 0.56);
uniform vec3 horizon : source_color = vec3(0.62, 0.74, 0.86);
uniform vec3 ground : source_color = vec3(0.30, 0.31, 0.29);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_dark : source_color = vec3(0.56, 0.62, 0.70);
uniform float cover = 0.5;
uniform float stars = 0.0;
uniform float sun_size = 0.022;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
global uniform float sky_drift;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float puff(vec2 uv) {
	float big = texture(clouds, uv * 0.31 + vec2(sky_drift * 0.35, sky_drift * 0.1)).r;
	float small = texture(clouds, uv * 1.35 + vec2(sky_drift, -sky_drift * 0.2)).r;
	return big * 0.72 + small * 0.28;
}

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 c = mix(horizon, top, pow(up, 0.42));
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float s = max(dot(d, sun), 0.0);
	c += LIGHT0_COLOR * (pow(s, 7.0) * 0.12 + pow(s, 90.0) * 0.28) * (1.0 - stars * 0.75);
	if (stars > 0.01 && d.y > 0.0) {
		vec3 cell = floor(d * 170.0);
		float h = hash(cell);
		float dot_ = smoothstep(0.42, 0.0, length(fract(d * 170.0) - 0.5));
		c += vec3(0.8, 0.88, 1.0) * step(0.9955, h) * dot_ * (0.4 + 1.2 * fract(h * 911.0)) * stars * smoothstep(0.02, 0.25, d.y);
	}
	if (LIGHT0_ENABLED && !AT_CUBEMAP_PASS) {
		c += LIGHT0_COLOR * LIGHT0_ENERGY * smoothstep(cos(sun_size), cos(sun_size * 0.8), dot(d, sun)) * mix(7.0, 1.4, stars);
	}
	if (d.y > 0.015) {
		vec2 uv = d.xz / (d.y + 0.16) * 0.42;
		float n = puff(uv);
		float lo = 1.0 - cover;
		float a = smoothstep(lo, lo + 0.17, n);
		float thick = smoothstep(lo + 0.02, lo + 0.34, n);
		float lit = clamp(0.5 + (n - puff(uv + sun.xz * 0.05)) * 5.5, 0.0, 1.0);
		vec3 cl = mix(cloud_dark, cloud_lit, clamp(lit * 0.75 + (1.0 - thick) * 0.5, 0.0, 1.0));
		cl += LIGHT0_COLOR * pow(s, 16.0) * (1.0 - thick) * 0.5 * (1.0 - stars);
		c = mix(c, cl, a * smoothstep(0.015, 0.16, d.y) * 0.94);
	}
	if (d.y < 0.0) {
		c = mix(horizon, ground, smoothstep(0.0, -0.12, d.y));
	}
	COLOR = c;
}
