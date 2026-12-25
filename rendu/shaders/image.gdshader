shader_type canvas_item;
// La touche finale, sur l'image 3D seulement (l'interface est au-dessus) : teintes des ombres et des clairs, contraste,
// vivacité, vignette, grain, et pour le look PS2 des couleurs comptées et tramées.

uniform sampler2D ecran : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec3 teinte_ombres = vec3(0.5); // 0,5 : neutre
uniform vec3 teinte_clairs = vec3(0.5);
uniform float contraste = 1.0;
uniform float vivacite = 1.0;
uniform float vignette = 0.2;
uniform float grain = 0.0;
uniform float couleurs = 0.0; // niveaux par couleur ; 0 : toutes
uniform float trame : hint_range(0.0, 1.0) = 0.0;
uniform float bloc = 1.0; // pixels d'écran pour un pixel d'image

const mat4 BAYER = mat4(vec4(0.0, 8.0, 2.0, 10.0), vec4(12.0, 4.0, 14.0, 6.0), vec4(3.0, 11.0, 1.0, 9.0), vec4(15.0, 7.0, 13.0, 5.0));

void fragment() {
	vec3 c = texture(ecran, SCREEN_UV).rgb;
	float gris = dot(c, vec3(0.3, 0.59, 0.11));
	c += (teinte_ombres - 0.5) * (1.0 - smoothstep(0.0, 0.55, gris)) * 0.7 + (teinte_clairs - 0.5) * smoothstep(0.35, 1.0, gris) * 0.7;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, vivacite);
	c = clamp(c, 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), (contraste - 1.0)); // une courbe en S : ni noirs bouchés, ni blancs brûlés
	vec2 loin = (SCREEN_UV - 0.5) * vec2(1.0, 0.8);
	c *= 1.0 - smoothstep(0.32, 0.78, length(loin)) * vignette;
	vec2 case_ = floor(FRAGCOORD.xy / bloc);
	if (grain > 0.001) {
		c += (fract(sin(dot(case_ + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * grain;
	}
	if (couleurs > 0.5) {
		ivec2 b = ivec2(mod(case_, 4.0));
		c = floor(c * couleurs + mix(0.5, (BAYER[b.x][b.y] + 0.5) / 16.0, trame)) / couleurs;
	}
	COLOR = vec4(c, 1.0);
}
