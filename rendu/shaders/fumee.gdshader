shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Une colonne de fumée peinte : étroite et dense en bas, large et déchirée en haut, couchée par le vent. Debout, face à la caméra.

#include "brume.gdshaderinc"

global uniform float rendu_pixels;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform vec3 clair : source_color = vec3(0.9, 0.88, 0.82);
uniform vec3 sombre : source_color = vec3(0.45, 0.5, 0.55);
uniform float braise = 0.0; // lueur du four à la base, la nuit

const vec2 VENT = vec2(-0.94, -0.34); // comme les nuages

varying vec3 centre;
varying float penche;

void vertex() {
	centre = MODEL_MATRIX[3].xyz;
	vec3 vers = normalize((CAMERA_POSITION_WORLD - centre) * vec3(1.0, 0.0, 1.0));
	vec3 droite = cross(vec3(0.0, 1.0, 0.0), vers);
	penche = dot(droite.xz, VENT);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(centre + droite * VERTEX.x + vec3(0.0, VERTEX.y, 0.0), 1.0);
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = TIME;
	if (rendu_pixels > 0.5) {
		p = floor(p * vec2(192.0, 208.0)) / vec2(192.0, 208.0); // des carreaux de 25 cm
		t = floor(TIME * 8.0) / 8.0;
	}
	float h = p.y;
	float vent = pow(h, 1.4) * 0.36 * penche;
	float onde = (texture(bruit, vec2(0.2, h * 0.35 - t * 0.012)).r - 0.5) * 0.14 * h;
	float x = p.x - vent - onde;
	float large = 0.01 + 0.1 * pow(h, 0.8);
	float n = texture(bruit, vec2(x * 1.8, h * 1.1 - t * 0.022)).r * 0.65 + texture(bruit, vec2(x * 4.6 + 0.4, h * 2.8 - t * 0.05)).r * 0.35;
	float corps = 1.0 - abs(x) / large + (n - 0.5) * 2.6 * smoothstep(0.0, 0.25, h);
	float force = smoothstep(0.1, 0.55, corps) * (1.0 - smoothstep(0.45, 0.97, h + (n - 0.5) * 0.4)) * smoothstep(0.0, 0.015, h);
	float eclaire = clamp(0.5 - x / large * 0.55 + (n - 0.5) * 1.6, 0.0, 1.0);
	eclaire = floor(eclaire * 3.0 + 0.5) / 3.0; // trois tons
	vec3 c = mix(sombre, clair, eclaire);
	c += vec3(1.0, 0.36, 0.08) * braise * exp(-h * 22.0) * 0.9;
	vec4 br = brume(CAMERA_POSITION_WORLD, centre + vec3(0.0, h * 52.0, 0.0));
	ALBEDO = mix(c, br.rgb, br.a * 0.35 * (1.0 - h * 0.6)); // elle doit se voir de loin : la brume ne la prend qu'à moitié
	ALPHA = force * 0.88;
}
