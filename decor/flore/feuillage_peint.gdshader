shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_disabled, alpha_to_coverage;
// Feuillages et herbes peints, sans pixels visibles. Couleur de sommet : r = lumière (0 au cœur, 1 au soleil), alpha = souplesse au vent.

uniform sampler2D dessin : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 ombre : source_color = vec3(0.5, 0.56, 0.62); // teinte des parties cachées, froide
uniform vec3 soleil : source_color = vec3(1.0, 0.98, 0.9); // teinte des parties hautes, chaude
uniform float vent : hint_range(0.0, 1.0) = 0.1; // m
uniform float vitesse = 1.1;
uniform float variation : hint_range(0.0, 0.5) = 0.14; // clarté, d'une plante à l'autre
uniform float jaunissement : hint_range(0.0, 1.0) = 0.25; // certaines plantes tirent vers le jaune sec
uniform vec3 transparence : source_color = vec3(0.12, 0.13, 0.06);
uniform float rasant : hint_range(0.0, 1.0) = 1.0; // efface les plans vus par la tranche

// Qui passe dans l'herbe : xyz = pieds, w = rayon écarté (m). Tenu à jour par grass_bend.gd.
uniform vec4 passants[8];
uniform int nombre_passants = 0;

varying vec3 dehors;
varying vec2 tirage;

void vertex() {
	vec3 origine = MODEL_MATRIX[3].xyz;
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * vitesse;
	float rafale = 0.6 + 0.4 * sin(t * 0.37 + monde.x * 0.11 + monde.z * 0.07);
	vec3 pousse = vec3(sin(t + monde.x * 0.7 + monde.y * 0.5), 0.3 * sin(t * 1.7 + monde.z * 1.3), cos(t * 0.8 + monde.z * 0.7));
	pousse *= vent * rafale * COLOR.a;
	for (int k = 0; k < nombre_passants; k++) { // la touffe entière se couche, du côté opposé
		vec2 ecart = origine.xz - passants[k].xz;
		float loin = length(ecart);
		if (loin < passants[k].w && abs(origine.y - passants[k].y) < 1.5) {
			float couche = smoothstep(passants[k].w, passants[k].w * 0.35, loin);
			float haut = max(monde.y - origine.y, 0.0);
			vec2 sens = loin > 0.02 ? ecart / loin : vec2(1.0, 0.0);
			pousse += vec3(sens.x * 0.75, -0.55, sens.y * 0.75) * haut * couche;
		}
	}
	VERTEX += inverse(mat3(MODEL_MATRIX)) * pousse;
	tirage = fract(sin(vec2(dot(floor(origine.xz * 10.0), vec2(12.9898, 78.233)), dot(floor(origine.xz * 10.0), vec2(39.346, 11.135)))) * 43758.5453);
	dehors = (VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * NORMAL), 0.0)).xyz;
}

void fragment() {
	vec4 c = texture(dessin, UV);
	float face = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
	ALPHA = c.a * mix(1.0, smoothstep(0.16, 0.5, face), rasant);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(dessin, 0));
	vec3 teinte = mix(vec3(1.0), vec3(1.16, 1.0, 0.72), tirage.y * jaunissement);
	ALBEDO = c.rgb * mix(ombre, soleil, COLOR.r) * teinte * (1.0 + (tirage.x - 0.5) * 2.0 * variation);
	NORMAL = normalize(dehors);
	ROUGHNESS = 1.0;
	BACKLIGHT = transparence;
}
