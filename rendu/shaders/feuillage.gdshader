shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, specular_disabled;
// Découpe franche, sans « alpha to coverage » : Godot le dessinerait avec les objets transparents, après le brouillard et sans tri par profondeur.
// Feuillages et herbes : vent, teinte propre à chaque plante, et lumière qui traverse quand le soleil est derrière.
// Mêmes données que decor/flore/feuillage_peint.gdshader. Couleur de sommet : r = lumière (0 au cœur, 1 au soleil), alpha = souplesse au vent.

#include "rendu.gdshaderinc"
#include "plante.gdshaderinc"

uniform sampler2D dessin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 ombre : source_color = vec3(0.5, 0.56, 0.62); // teinte des parties cachées, froide
uniform vec3 soleil : source_color = vec3(1.0, 0.98, 0.9); // teinte des parties hautes, chaude
uniform float variation : hint_range(0.0, 0.5) = 0.14; // clarté, d'une plante à l'autre
uniform float jaunissement : hint_range(0.0, 1.0) = 0.25; // certaines plantes tirent vers le jaune sec
uniform vec3 transparence : source_color = vec3(0.12, 0.13, 0.06);
uniform float rasant : hint_range(0.0, 1.0) = 1.0; // efface les plans vus par la tranche

void fragment() {
	vec4 c = IN_SHADOW_PASS ? textureLod(dessin, UV, 2.0) : lire(dessin, UV, VERTEX, 1.5); // l'ombre se contente d'une image réduite
	float face = IN_SHADOW_PASS ? 1.0 : abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
	vec2 pas = fwidth(UV) * vec2(textureSize(dessin, 0));
	float niveau = max(0.5 * log2(max(dot(pas, pas) * 0.5, 0.0001)), 0.0);
	// Au loin, les images réduites perdent leurs feuilles : on compense.
	ALPHA = c.a * (1.0 + niveau * 0.22) * mix(1.0, smoothstep(0.16, 0.5, face), rasant);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	// D'un arbre à l'autre : du vert bleuté au vert doré, et quelques-uns qui roussissent.
	vec3 teinte = mix(mix(vec3(0.86, 1.0, 1.02), vec3(1.14, 1.02, 0.72), tirage.x), vec3(1.4, 0.92, 0.55), step(0.9, tirage.y) * jaunissement * 2.0);
	ALBEDO = teinter(c.rgb, rendu_feuille) * mix(ombre, soleil, COLOR.r) * teinte * (1.0 + (tirage.x - 0.5) * 2.0 * variation);
	NORMAL = normalize(dehors);
	ROUGHNESS = 1.0;
	AO = mix(0.55, 1.0, COLOR.r);
	BACKLIGHT = transparence * 3.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * eclat(NORMAL, LIGHT, ATTENUATION, LIGHT_IS_DIRECTIONAL, 0.5);
	if (LIGHT_IS_DIRECTIONAL) {
		float contre = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * BACKLIGHT * marche(contre) * mix(0.35, 1.0, ATTENUATION) * 2.5;
	}
}
