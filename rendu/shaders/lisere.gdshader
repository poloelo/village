shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, fog_disabled, shadows_disabled;
// Liseré des personnages, posé par-dessus leur matière : il les détache du fond la nuit et de loin, et s'efface de près.

uniform vec3 teinte = vec3(0.5, 0.65, 1.0);
uniform float force = 0.5;

void fragment() {
	float bord = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float dessus = 0.55 + 0.45 * dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = teinte * smoothstep(0.6, 0.95, bord) * dessus * force * smoothstep(1.0, 9.0, length(VERTEX)) * smoothstep(80.0, 35.0, length(VERTEX));
}
