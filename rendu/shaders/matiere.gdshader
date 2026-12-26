shader_type spatial;
render_mode specular_disabled;
// Remplace les matières simples du décor (écorces, bois et métal des objets) pour qu'elles prennent la même lumière que le reste.

#include "rendu.gdshaderinc"

global uniform float rendu_lueur; // le verre des lanternes s'éteint le jour

uniform vec4 couleur : source_color = vec4(1.0);
uniform sampler2D dessin : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 lueur = vec4(0.0); // couleur émise, déjà multipliée par sa force
uniform vec3 echelle = vec3(1.0);
uniform vec3 decalage = vec3(0.0);
uniform bool sommets = false; // la couleur des sommets multiplie
uniform bool sommets_srgb = false;

void vertex() {
	UV = UV * echelle.xy + decalage.xy;
	if (!sommets) {
		COLOR = vec4(1.0);
	} else if (sommets_srgb) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}

void fragment() {
	ALBEDO = couleur.rgb * COLOR.rgb * lire(dessin, UV, VERTEX, 1.5).rgb;
	EMISSION = lueur.rgb * clamp(rendu_lueur * 1.4, 0.06, 1.0);
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * eclat(NORMAL, LIGHT, ATTENUATION, LIGHT_IS_DIRECTIONAL, 0.15);
}
