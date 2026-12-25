// Commun à toutes les matières du monde : la lumière en paliers, et les textures en pixels nets.
// Les valeurs viennent de WorldLight, par des variables globales (project.godot, « shader_globals »).

global uniform float rendu_paliers; // marches de lumière ; 0 : éclairage normal
global uniform float rendu_fondu; // 0 : marches franches, 1 : fondues
global uniform float rendu_pixels; // pixels de texture par mètre, sans lissage, les mêmes sur tout le décor ; 0 : texture normale
global uniform vec4 rendu_sol; // teinte des sols et des roches, a = vivacité
global uniform vec4 rendu_feuille; // teinte des feuillages, a = vivacité

float marche(float x) {
	if (rendu_paliers < 0.5) {
		return x;
	}
	float v = x * rendu_paliers;
	float bas = floor(v);
	return (bas + smoothstep(0.5 - 0.5 * rendu_fondu, 0.5 + 0.5 * rendu_fondu + 0.001, v - bas)) / rendu_paliers;
}

// Ce qu'une lumière apporte. `tour` : elle déborde un peu de l'autre côté du volume.
// Une lampe en paliers dessine des cercles nets au sol : sa portée se lit.
float eclat(vec3 n, vec3 l, float force, bool astre, float tour) {
	float face = clamp((dot(n, l) + tour) / (1.0 + tour), 0.0, 1.0);
	if (rendu_paliers < 0.5) {
		return face * force;
	}
	if (astre) {
		return marche(face * force);
	}
	float x = marche(min(sqrt(face * force), 1.0));
	return x * x;
}

vec3 teinter(vec3 c, vec4 teinte) {
	return max(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, teinte.a) * teinte.rgb, 0.0);
}

// Lit l'image en pixels nets, au moins réduite `net` fois de moitié ; davantage au loin.
// La taille est calculée, pas demandée : textureSize avec un niveau qui change d'un pixel à l'autre se trompe sur certaines cartes.
vec4 lire_net(sampler2D image, vec2 p, vec2 dx, vec2 dy, float net) {
	ivec2 grand = textureSize(image, 0);
	int niveau = int(max(net, 0.5 * log2(max(max(dot(dx, dx), dot(dy, dy)), 0.0001))) + 0.5);
	niveau = min(niveau, int(log2(float(min(grand.x, grand.y)))));
	ivec2 reduite = max(grand >> niveau, ivec2(1));
	return texelFetch(image, clamp(ivec2(fract(p) * vec2(reduite)), ivec2(0), reduite - 1), niveau);
}

// `lieu` : le point en mètres, pour savoir combien de pixels l'image pose par mètre. `fin` : des pixels n fois plus petits qu'ailleurs.
vec4 lire(sampler2D image, vec2 p, vec3 lieu, float fin) {
	if (rendu_pixels < 0.5) {
		return texture(image, p);
	}
	vec2 large = vec2(textureSize(image, 0));
	vec2 dx = dFdx(p) * large;
	vec2 dy = dFdy(p) * large;
	float aire = length(cross(dFdx(lieu), dFdy(lieu)));
	float par_metre = sqrt(abs(dx.x * dy.y - dx.y * dy.x) / max(aire, 1e-9));
	return lire_net(image, p, dx, dy, max(log2(max(par_metre, 0.01) / (rendu_pixels * fin)), 0.0));
}
