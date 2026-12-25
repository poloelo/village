// La pile des sols peints (sols.webp) : 0 prairie, 1 sous-bois, 2 forêt profonde, 3 berge, 4 marais, 5 roche, trois variantes chacun.
// À inclure après rendu.gdshaderinc.

uniform sampler2DArray sols : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float taille = 4.0; // m couverts par une image

// `metres` : ce que couvre une image
vec3 couche(vec2 p, float n, vec2 dx, vec2 dy, float metres) {
	if (rendu_pixels < 0.5) {
		return textureGrad(sols, vec3(p, n), dx, dy).rgb;
	}
	int cote = textureSize(sols, 0).x;
	float large = float(cote);
	int niveau = int(max(max(log2(large / metres / rendu_pixels), 0.0), 0.5 * log2(max(max(dot(dx, dx), dot(dy, dy)) * large * large, 0.0001))) + 0.5);
	niveau = min(niveau, int(log2(large)));
	int reduite = max(cote >> niveau, 1);
	return texelFetch(sols, ivec3(clamp(ivec2(fract(p) * float(reduite)), ivec2(0), ivec2(reduite - 1)), int(n)), niveau).rgb;
}

vec3 variante(int sol, int v, vec2 p, vec2 dx, vec2 dy) {
	float a = float(v) * 2.1 + float(sol);
	mat2 tour = rendu_pixels > 0.5 ? mat2(1.0) : mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))); // des pixels de travers se verraient
	return couche(tour * p + float(v) * 0.37, float(sol * 3 + v), tour * dx, tour * dy, taille);
}

vec3 un_sol(int sol, vec2 p, vec2 dx, vec2 dy, float choix) {
	float c = clamp(choix, 0.0, 0.999) * 2.0;
	int v = int(c);
	float t = smoothstep(0.3, 0.7, fract(c));
	vec3 un = variante(sol, v, p, dx, dy);
	return t > 0.001 ? mix(un, variante(sol, v + 1, p, dx, dy), t) : un;
}

vec3 paroi(vec3 place, vec3 haut, float choix) {
	vec3 face = pow(abs(haut), vec3(4.0));
	face /= face.x + face.y + face.z;
	vec3 p = place / 5.0;
	p.y += sin(place.x * 0.09) * 0.12 + sin(place.z * 0.11) * 0.12;
	vec3 dx = dFdx(place) / 5.0;
	vec3 dy = dFdy(place) / 5.0;
	float autre = smoothstep(0.55, 0.75, choix);
	vec2 bas = vec2(1.0, -1.0);
	vec3 c = couche(p.xz, 17.0, dx.xz, dy.xz, 5.0) * face.y;
	for (int v = 0; v < 2; v++) {
		float part = v == 0 ? 1.0 - autre : autre;
		if (part > 0.0) {
			c += part * (couche(p.zy * bas, 15.0 + float(v), dx.zy, dy.zy, 5.0) * face.x + couche(p.xy * bas, 15.0 + float(v), dx.xy, dy.xy, 5.0) * face.z);
		}
	}
	return c;
}
