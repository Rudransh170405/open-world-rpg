shader_type spatial;
// City buildings: the wall's tone comes from the vertex colour (sRGB), brick or plaster from the tone, its style
// from the vertex alpha (CityLots.GRID ... BLANK), the windows from the world position
// (3.5 m floors counted from UV.y, the level of its ground; 3 m bays). Also used by the HLODs, so a building looks the same from afar.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float floor_height = 3.5;
uniform float bay_width = 3.0;
// How dark it is: lamps are lit behind the windows (Daylight).
#include "res://world/wet.gdshaderinc"
uniform vec3 window_color : source_color = vec3(0.16, 0.2, 0.26);

uniform sampler2D plaster : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D plaster_n : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D brick : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D brick_n : filter_linear_mipmap, repeat_enable, hint_default_white;

varying vec3 world_pos;
varying vec3 world_normal;
varying float level;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	level = UV.y;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// 1 inside [a, b], with edges as soft as a pixel so far walls don't shimmer.
float span(float x, float a, float b, float px) {
	return smoothstep(a - px, a + px, x) * (1.0 - smoothstep(b - px, b + px, x));
}

// The room behind a pane: where the look goes on through the glass and what it meets there.
// `at` = place on the pane in metres from the room's corner, `d` = the look (along, up, inwards).
vec3 room_behind(vec2 at, vec3 d, vec2 size, float h, float shop) {
	float deep = mix(3.6, 5.0, shop);
	vec3 inv = 1.0 / (abs(d) + vec3(0.0001));
	float tx = (d.x > 0.0 ? size.x - at.x : at.x) * inv.x;
	float ty = (d.y > 0.0 ? size.y - at.y : at.y) * inv.y;
	float tz = deep * inv.z;
	float t = min(tx, min(ty, tz));
	vec3 hit = vec3(at, 0.0) + d * t;
	vec3 paper = mix(mix(vec3(0.62, 0.56, 0.46), vec3(0.42, 0.5, 0.5), step(0.35, h)), vec3(0.6, 0.6, 0.58), step(0.7, h));
	vec3 col;
	if (t == ty) {
		col = d.y > 0.0 ? vec3(0.72) : mix(vec3(0.24, 0.15, 0.08), vec3(0.3, 0.29, 0.28), step(0.5, fract(h * 5.0))) * (0.85 + 0.15 * step(0.08, fract(hit.x * 5.0)));
	} else if (t == tz) {
		col = paper;
		vec2 q = hit.xy;
		float k = fract(h * 23.0);
		// a door, a picture or a cupboard at the back
		col = mix(col, vec3(0.3, 0.2, 0.12), step(abs(q.x - size.x * (0.2 + 0.6 * k)), 0.45) * step(q.y, 2.1) * step(0.4, k));
		col = mix(col, vec3(0.2, 0.28, 0.36) * (0.6 + k), step(abs(q.x - size.x * 0.5), 0.4) * step(abs(q.y - 1.7), 0.28) * step(k, 0.4));
	} else {
		col = paper * 0.86;
	}
	if (t != ty && shop > 0.5) {   // shelves full of goods all round a shop
		vec2 q = t == tz ? hit.xy : vec2(hit.z, hit.y);
		vec2 g = floor(vec2(q.x * 5.0, q.y * 2.4));
		vec3 goods = 0.12 + 0.6 * vec3(hash(g + h), hash(g + h + 3.1), hash(g + h + 7.7));
		col = mix(col, mix(vec3(0.16), goods, step(0.14, fract(q.y * 2.4)) * step(0.1, fract(q.x * 5.0)) * step(fract(q.y * 2.4), 0.5 + 0.45 * hash(g * 1.7))), step(q.y, 2.3) * step(0.3, q.x));
	}
	// a table or a counter standing in the room: where the look passes its front
	float tz2 = (deep * 0.45) * inv.z;
	vec3 p = vec3(at, 0.0) + d * tz2;
	float top = mix(0.78, 1.0, shop);
	float stands = step(tz2, t) * step(p.y, top) * step(abs(p.x - size.x * (0.3 + 0.4 * fract(h * 9.0))), 0.65);
	col = mix(col, mix(vec3(0.26, 0.17, 0.1), vec3(0.34, 0.33, 0.32), step(0.6, fract(h * 31.0))) * (p.y > top - 0.06 ? 1.3 : 0.7), stands);
	float z = min(hit.z, stands > 0.5 ? tz2 * d.z : hit.z);
	return col * mix(0.42, 0.10, clamp(z / deep, 0.0, 1.0));   // daylight doesn't get far
}

void fragment() {
	float high = world_pos.y - level;
	vec3 tone = COLOR.rgb;
	vec3 base = tone;
	base = mix(base / 12.92, pow((base + 0.055) / 1.055, vec3(2.4)), step(0.04045, base));
	float style = COLOR.a;
	float wall = 1.0 - step(0.5, abs(world_normal.y));
	float along = abs(world_normal.z) > 0.5 ? world_pos.x : world_pos.z;
	// what it is made of: red and brown walls are brick, the others plaster; roofs are laid in rows
	float bricks = step(0.13, tone.r - tone.b) * step(dot(tone, vec3(0.333)), 0.56) * step(0.45, style);
	vec2 skin = vec2(along, high);
	float slope = 1.0 - wall;
	float pitched = step(abs(world_normal.y), 0.985) * slope;
	if (slope > 0.5) {
		skin = pitched > 0.5 && abs(world_normal.x) > abs(world_normal.z) ? vec2(world_pos.z, world_pos.x) : world_pos.xz;
	}
	float t = texture(plaster, skin / 4.0).r;
	vec4 tn = texture(plaster_n, skin / 4.0);
	if (bricks * wall + pitched > 0.5) {
		vec2 k = pitched > 0.5 ? skin / vec2(3.4, 4.2) : skin / 1.9;
		t = texture(brick, k).r;
		tn = texture(brick_n, k);
	}
	float stain = texture(plaster, skin / vec2(19.0, 31.0)).g;
	vec2 uv = vec2(along / bay_width, high / floor_height);
	base *= mix(1.0, clamp(t * 2.0, 0.3, 1.8), 0.85) * mix(0.72, 1.24, stain);
	base *= mix(1.0, mix(0.66, 1.0, smoothstep(0.0, 1.6, high)), wall);   // dirt from the street
	vec2 px = min(fwidth(uv), vec2(0.5));
	vec2 cell = fract(uv);
	float shop = step(0.75, style) * step(style, 0.85) * step(high, floor_height);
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
		lo = vec2(0.08, 0.35); hi = vec2(0.92, 0.75); glass *= step(4.0, high) * step(high, 7.5);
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
	win *= max(step(1.2, high), max(shop, step(0.85, style) * step(style, 0.95)));
	// every window a little different: blinds, a lamp on
	float h = hash(floor(uv) + round(world_normal.xz * 3.0));
	vec3 pane = window_color * (0.35 + 0.6 * h);
	pane = mix(pane, vec3(0.42, 0.4, 0.35), step(0.86, h) * step(style, 0.85));
	pane = mix(pane, mix(base * 0.55, window_color, 0.35) * (0.8 + 0.35 * h), step(0.85, style) * step(style, 0.95));
	pane = mix(pane, vec3(0.3, 0.27, 0.2) * (0.5 + h), shop);
	// close by one sees into the rooms: curtains at the sides, then the room itself
	float near = wall * win * smoothstep(0.05, 0.022, max(px.x, px.y));
	vec3 inner = vec3(0.0);
	if (near > 0.01) {
		vec3 look = normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz);
		vec3 along_ = abs(world_normal.z) > 0.5 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
		vec3 d = vec3(dot(look, along_), look.y, max(-dot(look, world_normal), 0.02));
		float wide = mix(bay_width, bay_width * 3.0, shop);   // a shop is three panes wide
		float hr = mix(h, hash(vec2(floor(along / wide), 7.0) + round(world_normal.xz * 3.0)), shop);
		inner = room_behind(vec2(mod(along, wide), cell.y * floor_height), d, vec2(wide, floor_height), hr, shop) * mix(1.0, 0.75, shop);
		float side_ = min(cell.x - lo.x, hi.x - cell.x) / max(hi.x - lo.x, 0.01);
		float cloth = (1.0 - smoothstep(0.0, 0.02, side_ - 0.22 * fract(h * 17.0))) * step(style, 0.85) * (1.0 - shop) * step(0.3, fract(h * 3.3));
		vec3 stuff = mix(vec3(0.5, 0.47, 0.42), vec3(0.32, 0.18, 0.16), step(0.6, fract(h * 41.0)));
		inner = mix(inner, stuff * (0.55 + 0.25 * sin(cell.x * 160.0)) * 0.6, cloth);
		inner = mix(inner, vec3(0.42, 0.4, 0.35) * (0.8 + 0.1 * step(0.3, fract(high * 22.0))), step(0.86, h) * step(style, 0.85) * (1.0 - shop));   // the blind is down
		pane = mix(pane, inner, near * mix(1.0, 0.45, step(0.85, style) * step(style, 0.95)));
	}
	// set back into the wall: shadow under the lintel and on one side, a bar in the middle
	vec2 in_ = (cell - lo) / max(hi - lo, vec2(0.01));
	pane *= mix(0.45, 1.0, smoothstep(0.0, 0.16, 1.0 - in_.y)) * mix(0.7, 1.0, smoothstep(0.0, 0.08, in_.x));
	float bar = (1.0 - smoothstep(0.012, 0.012 + px.x * 2.0, abs(cell.x - 0.5) * 1.0)) * step(shop, 0.5) * step(style, 0.85) * step(px.x, 0.12);
	float w = wall * win * glass * (1.0 - bar * 0.85);
	// the sill below it, lighter and with streaks under it
	float sill = span(cell.x, lo.x - 0.03, hi.x + 0.03, px.x) * span(cell.y, lo.y - 0.045, lo.y, px.y) * wall * glass * step(1.2, high) * step(style, 0.85) * (1.0 - shop);
	base = mix(base, base * 1.35 + 0.03, sill);
	// rain runs down the walls in streaks; roofs are wet all over
	float damp = wet * mix(1.0, 0.45 + 0.55 * smoothstep(0.4, 0.62, texture(plaster, skin / vec2(2.2, 17.0)).r), wall);
	base *= 1.0 - 0.34 * damp;
	ALBEDO = mix(base, pane, w);
	ROUGHNESS = mix(mix(mix(0.92, tn.a, 0.6), 0.42, damp * 0.8), 0.07 + 0.08 * h, w);
	SPECULAR = mix(0.3, 0.85, w);
	// the relief, laid on by hand: these meshes have no tangents
	vec2 bump = (tn.xy * 2.0 - 1.0) * (1.0 - w) * 0.9;
	vec3 side = abs(world_normal.z) > 0.5 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
	vec3 up_ = wall > 0.5 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	side = wall > 0.5 ? side : vec3(1.0, 0.0, 0.0);
	// panes aren't quite plane: each mirrors a slightly different piece of sky
	vec2 warp = (vec2(h, fract(h * 13.7)) - 0.5) * 0.035 * w;
	vec3 n = normalize(world_normal + side * (bump.x + warp.x) + up_ * (bump.y + warp.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float lit = max(step(0.62, fract(h * 7.31)), shop) * (0.45 + 0.55 * fract(h * 3.7));
	EMISSION = mix(vec3(1.0, 0.66, 0.34), vec3(0.95, 0.86, 0.7), fract(h * 11.0)) * w * lit * lamps * 0.75 * mix(vec3(1.0), clamp(inner * 5.5, 0.05, 2.2), near);
}
