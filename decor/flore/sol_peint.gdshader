shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// Sol peint : mousse, feuilles mortes sous les arbres, terre du chemin. Couleur de sommet : r = feuilles, g = chemin.

uniform sampler2D mousse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D feuilles : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float taille = 4.0; // m couverts par une image

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = place.xz / taille;
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 0.37; // deuxième passage, tourné et plus grand : casse la répétition
	float n = texture(bruit, place.xz * 0.045).r;
	float fin = texture(bruit, place.xz * 0.4).r;
	vec3 herbe = mix(texture(mousse, p).rgb, texture(mousse, q).rgb, 0.45);
	vec3 litiere = mix(texture(feuilles, p).rgb, texture(feuilles, q).rgb, 0.3);
	float sous = smoothstep(0.35, 0.65, COLOR.r + (n - 0.5) * 1.1 + (fin - 0.5) * 0.4);
	vec3 terre = mix(litiere, vec3(dot(litiere, vec3(0.33))) * vec3(1.25, 1.08, 0.88), 0.7) * 1.25;
	float route = smoothstep(0.4, 0.62, COLOR.g + (fin - 0.5) * 0.5);
	ALBEDO = mix(mix(herbe, litiere, sous), terre, route) * (0.82 + n * 0.36);
	ROUGHNESS = 1.0;
}
