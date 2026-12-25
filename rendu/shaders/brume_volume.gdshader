shader_type fog;
// Le brouillard en volume : épais en forêt profonde et au ras de l'eau, presque rien ailleurs. Les rayons du soleil s'y découpent.
// Une seule boîte couvre la carte ; `carte` dit où : r = forêt profonde, g = hauteur du sol, b = eau et marais.

uniform sampler2D carte : filter_linear, repeat_disable;
uniform sampler2D bruit : filter_linear, repeat_enable;
uniform vec4 cadre; // coin et taille de la carte, en m
uniform vec2 hauteurs; // sol le plus bas, écart
uniform vec4 teinte : source_color = vec4(0.7, 0.8, 0.8, 1.0);
uniform float foret = 0.05; // densités
uniform float ailleurs = 0.004;
uniform float eau = 0.05;
uniform float epaisseur = 5.0; // m au-dessus du sol

void fog() {
	vec3 p = WORLD_POSITION;
	vec4 ici = texture(carte, (p.xz - cadre.xy) / cadre.zw);
	float sol = hauteurs.x + ici.g * hauteurs.y;
	float monte = max(p.y - sol, 0.0);
	float n = texture(bruit, p.xz * 0.018 + vec2(TIME * 0.004, 0.0)).r * 0.6 + texture(bruit, vec2(p.x + p.z, p.y * 2.0) * 0.03 - TIME * 0.003).r * 0.4;
	float voile = ici.r * foret * exp(-monte / (epaisseur * 2.2)) + ici.b * eau * exp(-monte / (epaisseur * 0.4)) + ailleurs * exp(-monte / 14.0);
	DENSITY = voile * smoothstep(0.25, 0.7, n) * 1.6;
	ALBEDO = teinte.rgb;
}
