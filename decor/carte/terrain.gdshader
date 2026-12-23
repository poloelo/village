shader_type spatial;
render_mode specular_disabled;
// Sol peint : la couleur vient des sommets, le grain en gros pixels du monde.

uniform float grain : hint_range(0.0, 0.5) = 0.07;
uniform float pixels = 7.0; // par mètre

varying vec3 monde;

float hasard(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float net = 1.0 - smoothstep(12.0, 45.0, length(VERTEX)); // au loin, le grain scintillerait
	vec3 p = vec3(monde.x, 0.0, monde.z);
	float ton = (hasard(floor(p * pixels)) - 0.5) * net + (hasard(floor(p * pixels * 0.31)) - 0.5) * net;
	ALBEDO = pow(COLOR.rgb, vec3(2.2)) * (1.0 + ton * grain * 2.0);
	ROUGHNESS = 1.0;
}
