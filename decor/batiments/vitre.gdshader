shader_type spatial;
// Carreau : le ciel s'y reflète un peu, une lueur derrière. La couleur vient des sommets.

uniform float lueur : hint_range(0.0, 3.0) = 0.35;

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	float rasant = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(c * 0.6, vec3(0.42, 0.48, 0.5), 0.12 + rasant * 0.6);
	EMISSION = c * lueur * (1.0 - rasant * 0.7);
	ROUGHNESS = 0.3;
	SPECULAR = 0.4;
}
