shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Le halo d'une lampe : il traverse la brume et garde une taille minimale à l'écran, pour se voir de loin.

#include "brume.gdshaderinc"

uniform float force = 1.0;
uniform float taille = 1.0; // m
uniform float petit = 0.012; // rayon au moins, en part de la distance

varying float reste;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	float loin = distance(centre, CAMERA_POSITION_WORLD);
	vec3 vers = (CAMERA_POSITION_WORLD - centre) / max(loin, 0.01);
	centre += vers * min(0.35, loin * 0.5);
	float grand = max(taille * length(MODEL_MATRIX[0].xyz), loin * petit);
	vec3 vu = (VIEW_MATRIX * vec4(centre, 1.0)).xyz + vec3(VERTEX.xy * 2.0 * grand, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(vu, 1.0);
	reste = mix(1.0, 1.0 - brume(CAMERA_POSITION_WORLD, centre).a, 0.72) * smoothstep(0.6, 2.5, loin);
	reste *= 0.9 + 0.1 * sin(TIME * 7.0 + centre.x * 5.0) * sin(TIME * 3.1 + centre.z * 3.0);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float rond = max(1.0 - d, 0.0);
	ALBEDO = COLOR.rgb * (rond * rond * 0.35 + pow(rond, 9.0) * 1.3) * force * reste;
}
