shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_disabled;
// Feuilles en plans. Couleur de sommet : rgb = teinte, alpha = souplesse au vent.

uniform sampler2D dessin : source_color, filter_nearest_mipmap, repeat_disable;
uniform float vent : hint_range(0.0, 1.0) = 0.12; // m
uniform float vitesse = 1.3;
uniform float variation : hint_range(0.0, 0.5) = 0.16; // d'un arbre à l'autre
uniform vec3 transparence : source_color = vec3(0.2, 0.24, 0.1);

uniform float rasant : hint_range(0.0, 1.0) = 1.0; // efface les plans vus par la tranche

uniform float recul = 3.2; // m, en deçà les feuilles s'effacent devant la caméra

varying vec3 dehors;
varying float ton;

void vertex() {
	vec3 origine = MODEL_MATRIX[3].xyz;
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * vitesse;
	float rafale = 0.6 + 0.4 * sin(t * 0.37 + origine.x * 0.11 + origine.z * 0.07);
	vec3 pousse = vec3(sin(t + monde.x * 0.7 + monde.y * 0.5), 0.35 * sin(t * 1.7 + monde.z * 1.3), cos(t * 0.8 + monde.z * 0.7));
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * pousse) * vent * rafale * COLOR.a;
	ton = 1.0 + (fract(sin(dot(floor(origine.xz * 10.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 2.0 * variation;
	dehors = (VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * NORMAL), 0.0)).xyz;
}

void fragment() {
	vec4 c = texture(dessin, UV);
	// De loin, les petites images perdent leurs feuilles : on compense.
	vec2 pas = max(fwidth(UV) * vec2(textureSize(dessin, 0)), vec2(0.0001));
	float niveau = max(0.0, log2(max(pas.x, pas.y)));
	float face = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
	ALPHA = c.a * (1.0 + niveau * 0.3) * mix(1.0, smoothstep(0.05, 0.24, face), rasant);
	if (!IN_SHADOW_PASS) {
		vec2 gros = floor(UV * vec2(textureSize(dessin, 0)));
		float hasard = fract(sin(dot(gros, vec2(12.9898, 78.233))) * 43758.5453);
		ALPHA *= step(hasard, smoothstep(recul * 0.45, recul, length(VERTEX)));
	}
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = c.rgb * COLOR.rgb * ton;
	NORMAL = normalize(dehors); // la même des deux côtés : le feuillage s'éclaire comme un volume
	ROUGHNESS = 1.0;
	BACKLIGHT = transparence;
}
