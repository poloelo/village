shader_type spatial;
render_mode specular_disabled;
// Roche en couches : les bancs suivent la hauteur dans le monde, donc se prolongent d'un bloc à l'autre.

uniform vec3 clair : source_color = vec3(0.5, 0.46, 0.4);
uniform vec3 sombre : source_color = vec3(0.33, 0.31, 0.29);
uniform vec3 mousse : source_color = vec3(0.34, 0.4, 0.21);
uniform float pixels = 7.0; // par mètre

varying vec3 monde;
varying float haut;

float hasard(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haut = normalize(MODEL_NORMAL_MATRIX * NORMAL).y;
}

void fragment() {
	float net = 1.0 - smoothstep(12.0, 45.0, length(VERTEX));
	vec3 p = monde + 0.001;
	float couche = p.y * 0.55 + sin(p.x * 0.11) * 0.5 + sin(p.z * 0.13 + 1.0) * 0.5;
	float banc = hasard(vec3(floor(couche), 1.0, 3.0));
	float joint = 1.0 - smoothstep(0.0, 0.14, fract(couche)) * 0.6 - 0.4;
	vec3 teinte = mix(sombre, clair, 0.25 + 0.75 * banc);
	teinte *= 1.0 - joint * 0.45;
	teinte = mix(teinte, mousse, smoothstep(0.72, 0.9, haut + (hasard(floor(p * 2.0)) - 0.5) * 0.2 * net));
	teinte *= 1.0 + (hasard(floor(p * pixels)) - 0.5) * 0.22 * net;
	ALBEDO = teinte;
	ROUGHNESS = 1.0;
}
