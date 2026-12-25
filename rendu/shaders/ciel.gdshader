shader_type sky;
render_mode disable_fog;
// Ciel peint : trois couleurs en dégradé, des nuages en touches qui dérivent, le soleil, une grosse lune et des étoiles.

uniform vec3 haut : source_color = vec3(0.2, 0.4, 0.55);
uniform vec3 milieu : source_color = vec3(0.45, 0.6, 0.62);
uniform vec3 horizon : source_color = vec3(0.7, 0.75, 0.68);
uniform vec3 nuage : source_color = vec3(0.95, 0.92, 0.84); // côté éclairé
uniform vec3 nuage_ombre : source_color = vec3(0.45, 0.55, 0.62);
uniform float couvert : hint_range(0.0, 1.0) = 0.45;
uniform float etoiles : hint_range(0.0, 1.0) = 0.0;
uniform vec3 vers_soleil = vec3(0.0, 1.0, 0.0);
uniform vec3 soleil : source_color = vec3(1.0, 0.95, 0.8);
uniform float soleil_force = 1.0;
uniform vec3 vers_lune = vec3(0.0, -1.0, 0.0);
uniform vec3 lune : source_color = vec3(0.85, 0.9, 1.0);
uniform float lune_force = 0.0;
uniform float lune_taille = 0.085; // rayon, en radians environ
uniform float marches = 0.0; // dégradé en bandes, pour le look PS2
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;

float hasard(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float touffes(vec2 p) { // des touches de pinceau : le grain tord les masses
	vec2 tord = vec2(texture(bruit, p * 1.7 + 0.3).r, texture(bruit, p.yx * 1.9).r) - 0.5;
	p += tord * 0.09;
	return texture(bruit, p * 0.33).r * 0.6 + texture(bruit, p + 0.5).r * 0.28 + texture(bruit, p * 3.1).r * 0.12;
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	if (marches > 0.5) {
		h = floor(h * marches + 0.5) / marches;
	}
	float pinceau = AT_CUBEMAP_PASS ? 0.0 : (texture(bruit, vec2(atan(d.x, d.z) * 0.35, d.y * 1.3)).r - 0.5) * 0.12;
	float t = clamp(pow(h, 0.62) + pinceau * smoothstep(0.0, 0.25, h), 0.0, 1.0);
	vec3 c = mix(mix(horizon, milieu, smoothstep(0.0, 0.42, t)), haut, smoothstep(0.35, 0.95, t));
	float au_soleil = max(dot(d, vers_soleil), 0.0);
	c += soleil * soleil_force * (pow(au_soleil, 8.0) * 0.22 + pow(au_soleil, 90.0) * 0.35);
	if (!AT_CUBEMAP_PASS) {
		c = mix(c, soleil * 1.8, smoothstep(0.9988, 0.9992, au_soleil) * min(soleil_force, 1.0));
		if (etoiles > 0.01 && d.y > 0.0) {
			vec3 q = d * 110.0;
			vec3 o = floor(q);
			float tirage = hasard(o);
			float point = smoothstep(0.28, 0.05, length(q - o - 0.5));
			c += vec3(0.8, 0.88, 1.0) * point * step(0.985, tirage) * (0.5 + 0.5 * sin(TIME * (1.0 + fract(tirage * 91.0) * 2.0) + tirage * 600.0)) * etoiles * smoothstep(0.02, 0.3, d.y) * 1.4;
		}
		float cote = acos(clamp(dot(d, vers_lune), -1.0, 1.0));
		if (lune_force > 0.01) {
			vec3 droite = normalize(cross(vec3(0.0, 1.0, 0.0), vers_lune));
			vec2 face = vec2(dot(d, droite), dot(d, cross(vers_lune, droite))) / lune_taille;
			float disque = smoothstep(1.0, 0.96, length(face)) * step(0.0, dot(d, vers_lune));
			float mers = smoothstep(0.42, 0.6, texture(bruit, face * 0.13 + 0.31).r) * 0.24 + smoothstep(0.5, 0.62, texture(bruit, face * 0.31 + 0.7).r) * 0.14;
			float bord = 1.0 - smoothstep(0.55, 1.0, length(face + vec2(0.25, -0.2))) * 0.35;
			c = mix(c, lune * (1.0 - mers) * bord * 1.15, disque * min(lune_force, 1.0));
			c += lune * lune_force * (exp(-cote * 5.0) * 0.16 + exp(-cote * 18.0) * 0.22) * (1.0 - disque);
		}
	}
	if (d.y > 0.005 && couvert > 0.01) {
		vec2 p = d.xz / (d.y + 0.22) * 0.26 + vec2(TIME * 0.0011, TIME * 0.0004);
		float n = AT_CUBEMAP_PASS ? texture(bruit, p * 0.33).r : touffes(p);
		float seuil = mix(0.72, 0.34, couvert);
		float masse = smoothstep(seuil, seuil + 0.09, n);
		if (masse > 0.0) {
			vec3 astre = soleil_force > 0.05 ? vers_soleil : vers_lune;
			float vers = AT_CUBEMAP_PASS ? 0.0 : n - touffes(p + normalize(astre.xz + 0.001) * 0.05);
			float eclaire = smoothstep(-0.05, 0.07, vers) * 0.65 + smoothstep(seuil + 0.24, seuil + 0.04, n) * 0.35;
			eclaire = mix(eclaire, floor(eclaire * 3.0 + 0.5) / 3.0, 0.65); // trois tons, comme à la gouache
			vec3 teinte = mix(nuage_ombre, nuage, eclaire);
			teinte += (soleil * soleil_force * pow(au_soleil, 5.0) + lune * lune_force * pow(max(dot(d, vers_lune), 0.0), 24.0) * 0.5) * 0.45 * (1.0 - masse * 0.6);
			c = mix(c, teinte, masse * smoothstep(0.005, 0.16, d.y) * 0.92);
		}
	}
	COLOR = c;
}
