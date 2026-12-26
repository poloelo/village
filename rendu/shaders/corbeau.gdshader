shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Un corbeau de loin : deux ailes noires qui battent, tournées vers la caméra. Peint après la brume : il reste noir sur le ciel.

varying float decale;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	float grand = max(length(MODEL_MATRIX[0].xyz), distance(centre, CAMERA_POSITION_WORLD) * 0.024); // se voit encore depuis la place
	POSITION = PROJECTION_MATRIX * vec4((VIEW_MATRIX * vec4(centre, 1.0)).xyz + VERTEX * grand, 1.0);
	decale = float(INSTANCE_ID) * 1.7;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, 1.2);
	float aile = sin(TIME * 11.0 + decale) * 0.5 + 0.1;
	float cote = abs(p.x);
	float ligne = -p.y - aile * (cote - cote * cote * 0.45);
	if (abs(ligne) > 0.15 * (1.0 - cote) + 0.03 && !(cote < 0.13 && abs(p.y) < 0.18)) {
		discard;
	}
	ALBEDO = vec3(0.02, 0.02, 0.035);
	ALPHA = 0.92;
}
