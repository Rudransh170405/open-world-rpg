shader_type spatial;
// The walls of the flat: the old paint, and the new one spreading from where he rolls it on.

uniform vec3 was : source_color = vec3(0.52, 0.6, 0.5);
uniform vec3 fresh : source_color = vec3(0.52, 0.6, 0.5);
uniform vec3 centre;
uniform float reach = 0.0;       // m from the centre that are done

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = 0.12 * sin(at.y * 9.0 + at.x * 4.0) + 0.08 * sin(at.z * 23.0 - at.y * 5.0);
	float done = reach <= 0.0 ? 0.0 : smoothstep(0.03, -0.03, distance(at, centre) + edge - reach);
	ALBEDO = mix(was, fresh, done);
	ROUGHNESS = mix(0.92, 0.6, done * step(reach, 11.5));
}
