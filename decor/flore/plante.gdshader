shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_disabled, alpha_to_coverage;
// Feuillages et herbes en plans. Couleur de sommet : r = lumière (0 au cœur, 1 au soleil), alpha = souplesse au vent.
// Bords : découpe franche, adoucie par « alpha to coverage » si l'anticrénelage MSAA est allumé.

uniform sampler2D dessin : source_color, filter_nearest_mipmap, repeat_disable;
uniform vec3 ombre : source_color = vec3(0.6, 0.62, 0.8); // teinte des parties cachées
uniform vec3 soleil : source_color = vec3(1.0, 1.0, 0.94); // teinte des parties hautes
uniform float vent : hint_range(0.0, 1.0) = 0.12; // m
uniform float vitesse = 1.3;
uniform float variation : hint_range(0.0, 0.5) = 0.12; // d'une plante à l'autre
uniform vec3 transparence : source_color = vec3(0.16, 0.2, 0.08);
uniform float rasant : hint_range(0.0, 1.0) = 1.0; // efface les plans vus par la tranche

varying vec3 dehors;
varying float ton;

void vertex() {
	vec3 origine = MODEL_MATRIX[3].xyz;
	vec3 monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * vitesse;
	float rafale = 0.6 + 0.4 * sin(t * 0.37 + monde.x * 0.11 + monde.z * 0.07);
	vec3 pousse = vec3(sin(t + monde.x * 0.7 + monde.y * 0.5), 0.3 * sin(t * 1.7 + monde.z * 1.3), cos(t * 0.8 + monde.z * 0.7));
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * pousse) * vent * rafale * COLOR.a;
	ton = 1.0 + (fract(sin(dot(floor(origine.xz * 10.0), vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 2.0 * variation;
	dehors = (VIEW_MATRIX * vec4(normalize(MODEL_NORMAL_MATRIX * NORMAL), 0.0)).xyz;
}

void fragment() {
	vec4 c = texture(dessin, UV);
	float face = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
	ALPHA = c.a * mix(1.0, smoothstep(0.06, 0.3, face), rasant);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(dessin, 0));
	ALBEDO = c.rgb * mix(ombre, soleil, COLOR.r) * ton;
	NORMAL = normalize(dehors); // la même des deux côtés : le feuillage s'éclaire comme un volume
	ROUGHNESS = 1.0;
	BACKLIGHT = transparence;
}
