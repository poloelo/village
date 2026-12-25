shader_type spatial;
render_mode specular_disabled;
// Rochers et falaises, plaqués sur trois axes, avec de la mousse sur le dessus.

#include "rendu.gdshaderinc"
#include "sols_rendu.gdshaderinc"

uniform float mousse : hint_range(0.0, 1.0) = 0.8;

varying vec3 place;
varying vec3 haut;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haut = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float grand = texture(bruit, place.xz * 0.021 + place.y * 0.013).r;
	float moyen = texture(bruit, place.zx * 0.083 + place.y * 0.05).r;
	float fin = texture(bruit, place.xz * 0.37 + place.y * 0.21).r;
	vec3 n = normalize(haut);
	vec3 c = paroi(place, n, clamp((moyen - 0.5) * 2.2 + 0.5, 0.0, 1.0));
	vec2 p = place.xz / taille;
	float vert = smoothstep(0.62, 0.85, n.y + (moyen - 0.5) * 0.7 + (fin - 0.5) * 0.4) * mousse;
	c = mix(c, un_sol(2, p, dFdx(p), dFdy(p), moyen) * 1.15, vert);
	ALBEDO = teinter(c, rendu_sol) * (0.78 + grand * 0.44);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * eclat(NORMAL, LIGHT, ATTENUATION, LIGHT_IS_DIRECTIONAL, 0.1);
}
