shader_type spatial;
// City buildings without textures: the wall's colour comes from the vertex colour (sRGB), its style
// from the vertex alpha (CityLots.GRID ... BLANK), the windows from the world position
// (3.5 m floors, 3 m bays). Also used by the HLODs, so a building looks the same from afar.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float floor_height = 3.5;
uniform float bay_width = 3.0;
// How dark it is: lamps are lit behind the windows (Daylight).
global uniform float lamps;
uniform vec3 window_color : source_color = vec3(0.16, 0.2, 0.26);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// 1 inside [a, b], with edges as soft as a pixel so far walls don't shimmer.
float span(float x, float a, float b, float px) {
	return smoothstep(a - px, a + px, x) * (1.0 - smoothstep(b - px, b + px, x));
}

void fragment() {
	vec3 base = COLOR.rgb;
	base = mix(base / 12.92, pow((base + 0.055) / 1.055, vec3(2.4)), step(0.04045, base));
	float style = COLOR.a;
	float wall = 1.0 - step(0.5, abs(world_normal.y));
	float along = abs(world_normal.z) > 0.5 ? world_pos.x : world_pos.z;
	vec2 uv = vec2(along / bay_width, world_pos.y / floor_height);
	vec2 px = min(fwidth(uv), vec2(0.5));
	vec2 cell = fract(uv);
	float shop = step(0.75, style) * step(style, 0.85) * step(world_pos.y, floor_height);
	vec2 lo = vec2(0.2, 0.3);
	vec2 hi = vec2(0.8, 0.8);
	float glass = 0.8;
	if (style > 0.95) {                                   // GRID
	} else if (style > 0.85) {                            // CURTAIN: glass from edge to edge
		lo = vec2(0.03, 0.04); hi = vec2(0.97, 0.9); glass = 0.7;
	} else if (style > 0.75) {                            // SHOPFRONT: panes below, windows above
		lo = mix(vec2(0.24, 0.3), vec2(0.04, 0.1), shop); hi = mix(vec2(0.76, 0.82), vec2(0.96, 0.86), shop); glass = 0.85;
	} else if (style > 0.65) {                            // RIBBON: long bands
		lo = vec2(-1.0, 0.36); hi = vec2(2.0, 0.8);
	} else if (style > 0.55) {                            // HALL: a strip under the roof, ribs
		lo = vec2(0.08, 0.35); hi = vec2(0.92, 0.75); glass *= step(4.0, world_pos.y) * step(world_pos.y, 7.5);
		base *= 0.93 + 0.07 * step(0.5, fract(along * 1.6));
	} else if (style > 0.45) {                            // COTTAGE: small windows with white frames
		lo = vec2(0.3, 0.34); hi = vec2(0.7, 0.74);
		float frame = span(cell.x, lo.x - 0.05, hi.x + 0.05, px.x) * span(cell.y, lo.y - 0.05, hi.y + 0.05, px.y);
		base = mix(base, vec3(0.75), frame * wall);
	} else {
		glass = 0.0;
	}
	if (style > 0.6 && style < 0.85 || style > 0.95) {    // ground floor band and a line per floor
		base *= 1.0 - 0.18 * (1.0 - smoothstep(0.03 - px.y, 0.05 + px.y, cell.y)) * wall;
	}
	float win = span(cell.x, lo.x, hi.x, px.x) * span(cell.y, lo.y, hi.y, px.y);
	win *= max(step(1.2, world_pos.y), max(shop, step(0.85, style) * step(style, 0.95)));
	// every window a little different: blinds, a lamp on
	float h = hash(floor(uv) + round(world_normal.xz * 3.0));
	vec3 pane = window_color * (0.6 + 0.9 * h);
	pane = mix(pane, vec3(0.42, 0.4, 0.35), step(0.86, h) * step(style, 0.85));
	pane = mix(pane, mix(base * 0.55, window_color, 0.35) * (0.8 + 0.35 * h), step(0.85, style) * step(style, 0.95));
	pane = mix(pane, vec3(0.3, 0.27, 0.2) * (0.5 + h), shop);
	float w = wall * win * glass;
	ALBEDO = mix(base, pane, w);
	ROUGHNESS = mix(0.9, 0.2, w);
	SPECULAR = mix(0.3, 0.65, w);
	float lit = max(step(0.62, fract(h * 7.31)), shop) * (0.45 + 0.55 * fract(h * 3.7));
	EMISSION = mix(vec3(1.0, 0.66, 0.34), vec3(0.95, 0.86, 0.7), fract(h * 11.0)) * w * lit * lamps * 0.75;
}
