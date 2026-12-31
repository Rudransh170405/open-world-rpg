shader_type spatial;
// Trees and bushes: everything on one sheet (oak, birch, fir, bark). The leaves are lit as one
// round crown (the normals point out of it), let some light through and move in the wind.
// COLOR.r = how much it sways, COLOR.g = how open to the sky (inside and below it is darker).
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wind = 1.0;
global uniform float wet;

varying vec3 crown;
varying float hue;
varying float near;   // m from the camera: what hangs right in front of it is left out

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	hue = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5);
	float t = TIME * 1.1 + root.x * 0.05 + root.z * 0.07;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + root.x * 0.011);
	vec3 move = vec3(sin(t) + 0.45 * sin(t * 2.3 + w.y), 0.0, 0.6 * cos(t * 0.8 + w.x * 0.3));
	move += vec3(sin(TIME * 5.0 + w.x * 3.1 + w.y * 2.0), sin(TIME * 4.1 + w.z * 2.7), 0.0) * 0.16;
	near = distance(w, CAMERA_POSITION_WORLD);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * move) * COLOR.r * 0.055 * gust * wind;
	crown = (VIEW_MATRIX * vec4(normalize(normalize(mat3(MODEL_MATRIX) * NORMAL) + vec3(0.0, 0.7 * step(0.01, COLOR.r), 0.0)), 0.0)).xyz;
}

void fragment() {
	vec4 t = texture(sheet, UV);
	vec3 tone = mix(vec3(0.52, 0.60, 0.46), vec3(0.80, 0.74, 0.58), hue);
	ALBEDO = t.rgb * mix(vec3(0.9), tone, step(0.01, COLOR.r)) * mix(0.58, 1.1, COLOR.g) * (1.0 - 0.22 * wet);
	float grain = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))));
	ALPHA = t.a * step(grain, smoothstep(3.0, 5.2, near) + 0.001);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	NORMAL = normalize(crown);
	ROUGHNESS = 0.9;
	BACKLIGHT = t.rgb * step(0.01, COLOR.r) * 0.4;
}
