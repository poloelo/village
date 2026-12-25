shader_type spatial;
render_mode specular_disabled;
// Matière d'un bâtiment : l'image donne le dessin, la couleur vient des sommets (alpha = propreté : 0 sale, 1 net).

#include "rendu.gdshaderinc"

uniform sampler2D dessin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float profondeur : hint_range(0.0, 2.0) = 0.8;
uniform float force : hint_range(0.0, 1.5) = 1.0; // présence du dessin
uniform vec3 salissure : source_color = vec3(0.3, 0.29, 0.21); // terre et mousse au pied des murs

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 image = lire(dessin, UV, VERTEX, 1.0).rgb / 0.254; // 0,254 : le gris moyen des images, une fois linéaire
	float grand = texture(bruit, place.xz * 0.07 + place.y * 0.09).r;
	float fin = texture(bruit, vec2(place.x + place.z, place.y) * 0.45).r;
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(1.0), image, force) * (0.86 + grand * 0.28);
	float sale = smoothstep(0.35, 0.75, (1.0 - COLOR.a) + (fin - 0.5) * 0.7);
	c = mix(c, salissure * salissure * (0.6 + 0.4 * image) * 2.2, sale * 0.65);
	ALBEDO = c;
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = rendu_pixels > 0.5 ? 0.0 : profondeur; // en pixels, le dessin suffit
	ROUGHNESS = 1.0;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * eclat(NORMAL, LIGHT, ATTENUATION, LIGHT_IS_DIRECTIONAL, 0.15);
}
