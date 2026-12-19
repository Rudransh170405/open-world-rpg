shader_type spatial;
// Greybox city buildings: colour from the vertex colour (sRGB palette), plus a window grid on
// walls worked out from world position (3.5 m floors, 3 m bays). No textures, no extra geometry.
render_mode diffuse_burley, specular_schlick_ggx;

uniform float floor_height = 3.5;
uniform float bay_width = 3.0;
uniform vec3 window_color : source_color = vec3(0.16, 0.2, 0.26);
uniform float window_mix = 0.75;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 base = COLOR.rgb;
	// sRGB palette -> linear (vertex colours arrive as authored).
	base = mix(base / 12.92, pow((base + 0.055) / 1.055, vec3(2.4)), step(0.04045, base));
	float wall = 1.0 - step(0.5, abs(world_normal.y));
	// Along-wall coordinate: x on walls facing z, z on walls facing x.
	float along = abs(world_normal.z) > 0.5 ? world_pos.x : world_pos.z;
	vec2 cell = vec2(fract(along / bay_width), fract(world_pos.y / floor_height));
	float win = step(0.2, cell.x) * step(cell.x, 0.8) * step(0.3, cell.y) * step(cell.y, 0.8);
	win *= step(1.2, world_pos.y);   // no windows at pavement level
	float w = wall * win * window_mix;
	ALBEDO = mix(base, window_color, w);
	ROUGHNESS = mix(0.9, 0.25, w);
	SPECULAR = mix(0.3, 0.6, w);
}
