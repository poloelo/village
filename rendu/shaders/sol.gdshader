shader_type spatial;
render_mode specular_disabled;
// Les sols peints, fondus selon les milieux ; la roche des pentes est plaquée sur trois axes, jamais étirée.
// Mêmes données que decor/flore/sols.gdshader. Couleur : r = sous-bois, g = forêt profonde, b = berge, a = marais. UV2 : chemin, roche nue.

#include "rendu.gdshaderinc"
#include "sols_rendu.gdshaderinc"

varying vec3 place;
varying vec4 milieux;
varying vec2 usure;
varying vec3 haut;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	milieux = COLOR;
	usure = UV2;
	haut = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = place.xz / taille;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float grand = texture(bruit, place.xz * 0.021).r;
	float moyen = texture(bruit, place.zx * 0.083 + 0.4).r;
	float fin = texture(bruit, place.xz * 0.37).r;
	float choix = clamp((moyen * 0.65 + grand * 0.35 - 0.5) * 2.2 + 0.5, 0.0, 1.0);
	float trouble = (moyen - 0.5) * 0.9 + (fin - 0.5) * 0.45;
	float poids[5];
	poids[0] = clamp(1.0 - milieux.r - milieux.g - milieux.b - milieux.a, 0.0, 1.0);
	poids[1] = milieux.r;
	poids[2] = milieux.g;
	poids[3] = milieux.b;
	poids[4] = milieux.a;
	vec3 somme = vec3(0.0);
	float total = 0.0;
	for (int k = 0; k < 5; k++) {
		float f = poids[k];
		if (f < 0.02) {
			continue;
		}
		f = f > 0.98 ? 1.0 : smoothstep(0.25, 0.75, f + trouble * ((k & 1) == 0 ? 1.0 : -1.0) * 0.5) + 0.001;
		somme += un_sol(k, p, dx, dy, choix) * f;
		total += f;
	}
	vec3 c = somme / max(total, 0.001);
	float route = smoothstep(0.4, 0.62, usure.x + (fin - 0.5) * 0.5);
	if (route > 0.0) { // terre battue, ocre plutôt que grise
		vec3 terre = un_sol(1, p, dx, dy, choix);
		c = mix(c, mix(terre, vec3(dot(terre, vec3(0.33))) * vec3(1.4, 1.06, 0.76), 0.7) * 1.3, route);
	}
	float pierre = smoothstep(0.3, 0.6, usure.y + (moyen - 0.5) * 0.5 + (fin - 0.5) * 0.3) * (1.0 - route);
	pierre = max(pierre, smoothstep(0.62, 0.5, haut.y + (moyen - 0.5) * 0.2) * (1.0 - route)); // une pente raide est toujours de la roche
	if (pierre > 0.0) {
		c = mix(c, paroi(place, haut, choix), pierre);
	}
	c = teinter(c, rendu_sol) * (0.78 + grand * 0.44);
	float mouille = milieux.a * (1.0 - route) * smoothstep(0.5, 0.3, moyen);
	ALBEDO = c * (1.0 - mouille * 0.4);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * eclat(NORMAL, LIGHT, ATTENUATION, LIGHT_IS_DIRECTIONAL, 0.15);
}
