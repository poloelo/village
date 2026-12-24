shader_type spatial;
render_mode diffuse_lambert_wrap;
// Cinq sols peints qui se fondent, trois variantes chacun, sans répétition visible.
// Couleur de sommet : r = sous-bois, g = forêt profonde, b = berge, a = marais ; le reste est de la prairie. UV2.x = chemin.

uniform sampler2DArray sols : source_color, filter_linear_mipmap_anisotropic, repeat_enable; // 5 sols x 3 variantes
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float taille = 4.0; // m couverts par une image

varying vec3 place;
varying vec4 milieux;
varying float chemin;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	milieux = COLOR;
	chemin = UV2.x;
}

// Une variante, tournée et décalée à sa façon : deux variantes ne se répètent jamais ensemble.
vec3 variante(int sol, int v, vec2 p, vec2 dx, vec2 dy) {
	float a = float(v) * 2.1 + float(sol);
	mat2 tour = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	return textureGrad(sols, vec3(tour * p + float(v) * 0.37, float(sol * 3 + v)), tour * dx, tour * dy).rgb;
}

vec3 un_sol(int sol, vec2 p, vec2 dx, vec2 dy, float choix) {
	float c = clamp(choix, 0.0, 0.999) * 2.0; // de la variante 0 à la 2
	int v = int(c);
	float t = smoothstep(0.3, 0.7, fract(c));
	vec3 un = variante(sol, v, p, dx, dy);
	return t > 0.001 ? mix(un, variante(sol, v + 1, p, dx, dy), t) : un;
}

void fragment() {
	vec2 p = place.xz / taille;
	vec2 dx = dFdx(p);
	vec2 dy = dFdy(p);
	float grand = texture(bruit, place.xz * 0.021).r;
	float moyen = texture(bruit, place.zx * 0.083 + 0.4).r;
	float fin = texture(bruit, place.xz * 0.37).r;
	float choix = clamp((moyen * 0.65 + grand * 0.35 - 0.5) * 2.2 + 0.5, 0.0, 1.0);
	float trouble = (moyen - 0.5) * 0.9 + (fin - 0.5) * 0.45; // des limites en langues, pas en ligne droite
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
	float route = smoothstep(0.4, 0.62, chemin + (fin - 0.5) * 0.5);
	if (route > 0.0) { // terre battue : la litière de sous-bois, pâlie
		vec3 terre = un_sol(1, p, dx, dy, choix);
		c = mix(c, mix(terre, vec3(dot(terre, vec3(0.33))) * vec3(1.25, 1.08, 0.88), 0.7) * 1.25, route);
	}
	ALBEDO = c * (0.82 + grand * 0.36);
	float mouille = milieux.a * (1.0 - route) * smoothstep(0.5, 0.3, moyen); // flaques sombres et luisantes du marais
	ALBEDO *= 1.0 - mouille * 0.35;
	ROUGHNESS = mix(1.0, 0.22, mouille);
	SPECULAR = mouille * 0.5;
}
