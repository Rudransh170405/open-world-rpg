shader_type spatial;
// Everything in the cells that isn't a building: streets, yards, furniture, goods. The colour comes
// from the vertices (sRGB); what it is made of is told from the colour (Venues: WOOD, STEEL, GRASS;
// CellBuilder.ASPHALT), and the grain is laid on in world space, so no mesh needs coordinates.
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://world/wet.gdshaderinc"

uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D meadow : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D paving_n : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D plaster : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D planks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 tone = COLOR.rgb;
	vec3 base = mix(tone / 12.92, pow((tone + 0.055) / 1.055, vec3(2.4)), step(0.04045, tone));
	vec3 a = abs(world_normal);
	vec2 at = a.y > 0.6 ? world_pos.xz : (a.x > a.z ? world_pos.zy : world_pos.xy);
	float most = max(tone.r, max(tone.g, tone.b));
	float least = min(tone.r, min(tone.g, tone.b));
	float grey = most - least;
	bool flat_ = world_normal.y > 0.9;
	float rough = 0.85;
	float metal = 0.0;
	vec3 bump = vec3(0.0, 0.0, 1.0);
	if (flat_ && grey < 0.035 && most < 0.38) {                    // tar: streets, car parks
		vec4 n = texture(asphalt_n, at / 3.5);
		float big = texture(plaster, at / 27.0).r;
		base = texture(asphalt, at / 3.5).rgb * mix(0.8, 1.5, big) * (most / 0.2) * 1.25;
		// patched here and there
		base *= mix(1.0, 0.72, step(0.6, texture(plaster, floor(at / vec2(9.0, 5.0)) * 0.37).g) * step(abs(fract(at.x / 9.0) - 0.5), 0.3) * step(abs(fract(at.y / 5.0) - 0.5), 0.22));
		rough = mix(0.62, 0.95, n.a * 0.6 + big * 0.4);
		bump = n.xyz * 2.0 - 1.0;
	} else if (tone.g > tone.r * 1.15 && tone.g > tone.b * 1.15) { // grass, leaves
		if (flat_) {
			base = texture(meadow, at / 3.2).rgb * mix(0.55, 1.0, texture(plaster, at / 21.0).r * 1.4) * vec3(0.8, 0.8, 0.72);
		} else {
			base *= 0.55 + 0.9 * texture(meadow, at / 1.1).g * 3.0;
		}
		rough = 0.95;
	} else if (tone.r > tone.b * 1.75 && tone.r > tone.g * 1.22 && tone.r < 0.7 && tone.g > tone.r * 0.5) {   // wood
		vec3 p = texture(planks, (a.y > 0.6 ? at.yx : at) / 1.7).rgb;
		base *= clamp(p.g * 5.0, 0.35, 1.7);
		rough = 0.72;
	} else if (flat_ && grey < 0.2 && most < 0.66 && most > 0.3) {  // slabs: pavements, yards
		vec4 n = texture(paving_n, at / 4.0);
		base *= clamp(texture(paving, at / 4.0).r * 3.4, 0.4, 2.0) * mix(0.72, 1.25, texture(plaster, at / 23.0).g);
		bump = n.xyz * 2.0 - 1.0;
		rough = 0.86;
	} else if (tone.b >= tone.r + 0.01 && grey < 0.09 && most > 0.25 && most < 0.75) {   // steel
		metal = 0.55;
		rough = 0.36 + 0.3 * texture(plaster, at / 1.3).r;
		base *= 1.25;
	} else {                                                      // paint, cloth, stone
		float t = texture(plaster, at / 2.6).r;
		base *= mix(0.78, 1.2, t);
		rough = mix(0.5, 0.85, t);
		if (flat_ && (most > 0.75 || tone.r > 0.7 && tone.b < 0.3)) {   // lines on the road wear off
			vec3 tar = texture(asphalt, at / 3.5).rgb;
			base = mix(base * 0.8, tar * 1.3, smoothstep(0.50, 0.62, texture(plaster, at / 1.7).g) * 0.65);
		}
	}
	// rain: everything porous is darker, streets and slabs shine, water stands where it is low
	float open_ = flat_ ? 1.0 : 0.6;
	float pool = 0.0;
	if (wet > 0.01) {
		float green = step(tone.r * 1.15, tone.g) * step(tone.b * 1.15, tone.g);
		if (flat_ && green < 0.5) {
			float low = low_places(at);
			pool = puddle(low);
			vec2 rings = pool > 0.01 && rain > 0.01 ? drop_rings(at) : vec2(0.0);
			bump = mix(bump * mix(1.0, 0.45, wet), vec3(rings * 0.07, 1.0), pool);
			metal *= 1.0 - pool;
		}
		base *= mix(1.0, mix(0.5, 0.82, max(green, metal)), wet * open_);
		base = mix(base, base * 0.55, pool);
		rough = mix(rough, mix(mix(most > 0.38 ? 0.5 : 0.34, 0.7, green), 0.05, pool), wet * open_);
	}
	ALBEDO = base;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = mix(0.4, most > 0.38 ? 0.35 : 0.6, wet * open_);
	vec3 n = world_normal;
	if (flat_) {
		n = normalize(vec3(bump.x * 0.8, 1.0, bump.y * 0.8));
	}
	if (flat_ && wet > 0.03 && lamps > 0.1) {
		EMISSION = lamp_glints(world_pos, normalize(mix(vec3(0.0, 1.0, 0.0), n, 0.5)), normalize(world_pos - CAMERA_POSITION_WORLD), pool);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
}
