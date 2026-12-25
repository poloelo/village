shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;
// L'herbe en touffes pleines. Le dessin ne donne que la forme et la clarté : la couleur monte du pied, celle du sol, aux pointes.
// Rouge : clarté. Vert : fleur ou épi, bleu : lequel. Couleur de sommet : r = hauteur, alpha = souplesse au vent.

#include "rendu.gdshaderinc"
#include "plante.gdshaderinc"

uniform sampler2D dessin : filter_linear_mipmap, repeat_disable;
uniform vec3 pied : source_color = vec3(0.34, 0.34, 0.2);
uniform vec3 coeur : source_color = vec3(0.42, 0.5, 0.22);
uniform vec3 pointe : source_color = vec3(0.68, 0.7, 0.34);
uniform vec3 fleur_a : source_color = vec3(0.95, 0.8, 0.36);
uniform vec3 fleur_b : source_color = vec3(0.85, 0.76, 0.92);

void fragment() {
	vec4 c = lire(dessin, UV, VERTEX, 2.5);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float h = COLOR.r;
	vec3 vert = mix(coeur, pointe, smoothstep(0.35, 1.0, h));
	vert *= mix(vec3(0.9, 1.0, 0.98), vec3(1.1, 1.02, 0.84), tirage.x); // chaque touffe, un peu bleue ou un peu dorée
	vert = teinter(vert, vec4(rendu_feuille.rgb, mix(1.0, rendu_feuille.a, 0.3))) * mix(0.72, 1.16, c.r);
	vec3 herbe = mix(teinter(pied, rendu_sol) * 0.9, vert, smoothstep(0.0, 0.4, h));
	ALBEDO = mix(herbe, mix(fleur_a, fleur_b, step(0.5, c.b)) * c.r, step(0.5, c.g));
	NORMAL = normalize(dehors); // la même lumière sur tous les plans de la touffe : on ne les distingue plus
	ROUGHNESS = 1.0;
	AO = mix(0.6, 1.0, h);
	BACKLIGHT = vert * h;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * eclat(NORMAL, LIGHT, ATTENUATION, LIGHT_IS_DIRECTIONAL, 0.5);
	if (LIGHT_IS_DIRECTIONAL) { // à contre-jour, les pointes s'allument
		float contre = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * BACKLIGHT * marche(contre) * mix(0.35, 1.0, ATTENUATION) * 2.0;
	}
}
