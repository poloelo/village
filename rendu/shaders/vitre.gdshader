shader_type spatial;
render_mode specular_disabled;
// Carreau : sombre et un peu de ciel le jour, allumé la nuit. La couleur vient des sommets.

global uniform float rendu_lueur;

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float rasant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(c * 0.5, vec3(0.3, 0.38, 0.42), 0.12 + rasant * 0.6);
	EMISSION = mix(c, vec3(1.0, 0.5, 0.16), min(rendu_lueur, 1.0) * 0.8) * rendu_lueur * (1.0 - rasant * 0.5);
	ROUGHNESS = 1.0;
}
