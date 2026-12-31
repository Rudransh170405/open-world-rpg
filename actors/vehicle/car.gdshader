shader_type spatial;
// Every car. What a place on the car is made of comes from COLOR.a (CarModel.Part) and from where
// it is: windows and pillars, seams, lamps, grille and stripes are worked out from the car's own
// measures, so they are sharp at any distance and follow the curves.
global uniform float lamps;
global uniform float wet;
instance uniform float lit = 0.0;       // somebody drives it: lamps on after dark
instance uniform float stop = 0.0;      // brake lights
instance uniform vec4 coat_new = vec4(0.0);   // a new colour being sprayed on (rgb, 1 = on)
instance uniform float coat_to = 0.0;         // from the back up to this z
uniform vec4 cab;                       // z of the rear window's foot and top, the windscreen's top and foot
uniform vec4 size;                      // half length, half width, window line, roof
uniform float hood;
uniform vec3 seams;                     // z of the door edges (100 = none)
uniform vec4 stripe : source_color = vec4(0.0);
varying vec3 at;
varying vec3 out_;

void vertex() {
	at = VERTEX;
	out_ = NORMAL;
}

float line(float d, float half_width) {   // 1 on the line; never thinner than a pixel, but fainter
	float w = max(fwidth(d), 0.0005);
	return (1.0 - smoothstep(half_width, half_width + w, abs(d))) * clamp(half_width * 3.0 / w, 0.0, 1.0);
}

float inside(float d) {
	float w = max(fwidth(d), 0.0005);
	return smoothstep(-w, w, d);
}

float box(vec2 p, vec2 c, vec2 h, float r) {
	vec2 q = abs(p - c) - h + r;
	return inside(-(length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r));
}

void fragment() {
	vec3 col = pow(COLOR.rgb, vec3(2.2));
	int part = int(round(COLOR.a * 10.0));
	if (part < 2 || part == 6) {
		col = mix(col, pow(coat_new.rgb, vec3(2.2)), coat_new.a * smoothstep(0.05, -0.05, at.z - coat_to));
	}
	float rough = 0.42;
	float metal = 0.25;
	float coat = 1.0;
	vec3 glow = vec3(0.0);
	vec3 n = normalize(out_);
	float glass = 0.0;
	float black = 0.0;
	if (part == 0) {
		float side = step(0.55, abs(n.x));
		float ends = 1.0 - step(0.8, abs(n.x));
		float x = abs(at.x);
		// doors, bonnet and boot
		float seam = 0.0;
		for (int i = 0; i < 3; i++) {
			seam = max(seam, side * line(at.z - seams[i], 0.004) * inside(at.y + 0.2));
		}
		seam = max(seam, side * line(at.y + 0.2, 0.004) * inside(at.z - min(seams.x, min(seams.y, seams.z))) * inside(max(seams.x < 50.0 ? seams.x : -50.0, max(seams.y < 50.0 ? seams.y : -50.0, seams.z < 50.0 ? seams.z : -50.0)) - at.z));
		seam = max(seam, (1.0 - side) * line(x - size.y * 0.8, 0.004) * step(0.6, n.y) * step(cab.w, at.z));
		seam = max(seam, side * line(at.y - (size.z - 0.13), 0.003) * 0.5);   // the crease along the side
		// front: lamps, grille, the air below; back: lamps
		float front = step(0.0, at.z) * inside(at.z - (size.x - 0.5));
		float rear = step(at.z, 0.0) * inside(-at.z - (size.x - 0.42));
		vec2 f = vec2(x, at.y);
		float head = front * box(f, vec2(size.y - 0.2, hood - 0.155), vec2(0.22, 0.065), 0.05);
		float tail = rear * box(f, vec2(size.y - 0.17, size.z - 0.17), vec2(0.21, 0.07), 0.03);
		float grille = front * ends * box(f, vec2(0.0, hood - 0.18), vec2(size.y - 0.5, 0.055), 0.03);
		float low = ends * max(front * box(f, vec2(0.0, -0.17), vec2(size.y - 0.25, 0.06), 0.03), rear * box(f, vec2(0.0, -0.24), vec2(size.y - 0.2, 0.07), 0.03));
		black = max(max(grille, low), max(seam, 0.0));
		float bars = 0.5 + 0.5 * sin(at.y * 260.0);
		col = mix(col, stripe.rgb, stripe.a * side * box(vec2(0.0, at.y), vec2(0.0, 0.08), vec2(1.0, 0.08), 0.0));
		col = mix(col, vec3(0.012) + 0.02 * bars * grille, black);
		rough = mix(rough, 0.6, black);
		metal *= 1.0 - black;
		coat *= 1.0 - black;
		// lamp glass with something behind it
		float cell = 0.3 * smoothstep(-0.07, 0.05, at.y - hood + 0.155) + 0.7 * smoothstep(0.055, 0.03, length(vec2(abs(x - size.y + 0.2) - 0.075, at.y - hood + 0.155)));
		col = mix(col, mix(vec3(0.10), vec3(0.85, 0.87, 0.9), cell), head);
		col = mix(col, vec3(0.32, 0.006, 0.006) * (0.6 + 0.4 * sin(x * 180.0)), tail);
		float lens = max(head, tail);
		rough = mix(rough, 0.12, lens);
		metal = mix(metal, 0.0, lens);
		float on = lit * smoothstep(0.1, 0.35, lamps);
		glow += head * vec3(1.0, 0.94, 0.8) * (0.12 * lit + on * 4.0) * (0.4 + 0.6 * cell);
		glow += tail * vec3(1.0, 0.03, 0.02) * (on * 0.9 + stop * 3.0);
	} else if (part == 1) {
		float h = size.w - size.z;
		float t = clamp((at.y - size.z) / h, 0.0, 1.0);
		float zf = mix(cab.w, cab.z, t);
		float zr = mix(cab.x, cab.y, t);
		float slope_f = h / length(vec2(cab.w - cab.z, h));
		float slope_r = h / length(vec2(cab.x - cab.y, h));
		float half_w = size.y * 0.985 * (1.0 - 0.2 * clamp((at.y - size.z) / 0.6, 0.0, 1.0));
		float side = smoothstep(0.62, 0.7, abs(n.x));
		float between = min((zf - at.z) * slope_f - 0.075, (at.z - zr) * slope_r - 0.10);
		float post = seams.y < 50.0 ? abs(at.z - seams.y) - 0.045 : 1.0;
		float up = size.w - 0.075 - at.y;
		float down = at.y - size.z - 0.025;
		float pane = inside(min(min(between, post), min(up, down)));
		float screen = inside(min(min(half_w - 0.075 - abs(at.x), size.w - 0.045 - at.y), down)) * step(n.y, 0.985);
		glass = mix(screen, pane, side);
		float rim = mix(inside(min(min(half_w - 0.05 - abs(at.x), size.w - 0.02 - at.y), down + 0.03)) * step(n.y, 0.985), inside(min(min(between, post), min(up, down)) + 0.022), side);
		black = rim * (1.0 - glass);
		col = mix(col, vec3(0.012), black);
		coat *= 1.0 - black;
		metal *= 1.0 - black;
	} else if (part == 2) {          // plastic and rubber seals
		rough = 0.75; metal = 0.0; coat = 0.0;
	} else if (part == 3) {          // alloy, chrome
		rough = 0.28; metal = 0.9; coat = 0.0;
	} else if (part == 4) {          // tyres
		rough = 0.92; metal = 0.0; coat = 0.0;
		col *= 0.8;
	} else if (part == 5) {          // blue lamps, the taxi's sign
		rough = 0.2; metal = 0.0;
		glow = col * (0.15 + 1.6 * lit * smoothstep(0.1, 0.35, lamps));
	}
	// the glass is dark, and shows the sky; low down one guesses at the seats
	vec3 dark = mix(vec3(0.012, 0.015, 0.018), vec3(0.03, 0.032, 0.034), smoothstep(0.35, 0.0, (at.y - size.z) / max(size.w - size.z, 0.1)));
	col = mix(col, dark, glass);
	rough = mix(rough, 0.04, glass);
	metal = mix(metal, 0.0, glass);
	coat *= 1.0 - glass;
	// road dust along the bottom
	float dust = smoothstep(0.05, -0.32, at.y) * 0.35 * (1.0 - 0.8 * wet) * (part == 0 ? 1.0 : 0.0);
	ALBEDO = mix(col, vec3(0.16, 0.145, 0.125), dust);
	ROUGHNESS = mix(rough, 0.8, dust);
	METALLIC = metal * (1.0 - dust);
	SPECULAR = mix(0.5, 0.75, glass);
	CLEARCOAT = coat * (1.0 - dust);
	CLEARCOAT_ROUGHNESS = 0.06;
	EMISSION = glow;
}
