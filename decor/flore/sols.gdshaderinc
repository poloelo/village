// La pile des sols peints (sols.webp) et de quoi y piocher sans répétition visible. Six matières x 3 variantes :
// 0 prairie, 1 sous-bois, 2 forêt profonde, 3 berge, 4 marais, 5 roche.

uniform sampler2DArray sols : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float taille = 4.0; // m couverts par une image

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

// Roche en bancs couchés, plaquée sur les côtés : les strates se prolongent d'un bloc à l'autre.
vec3 paroi(vec3 place, vec3 haut, float choix) {
	vec3 face = pow(abs(haut), vec3(4.0));
	face /= face.x + face.y + face.z;
	vec3 p = place / 5.0;
	p.y += sin(place.x * 0.09) * 0.12 + sin(place.z * 0.11) * 0.12;
	vec3 c = vec3(0.0);
	for (int v = 0; v < 2; v++) { // la première couvre tout, la deuxième par plaques
		float part = v == 0 ? 1.0 - smoothstep(0.55, 0.75, choix) : smoothstep(0.55, 0.75, choix);
		if (part > 0.0) {
			float couche = 15.0 + float(v);
			c += part * (texture(sols, vec3(p.zy * vec2(1.0, -1.0), couche)).rgb * face.x + texture(sols, vec3(p.xy * vec2(1.0, -1.0), couche)).rgb * face.z
				+ texture(sols, vec3(p.xz, 17.0)).rgb * face.y);
		}
	}
	return c;
}
