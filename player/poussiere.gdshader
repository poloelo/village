shader_type spatial;
// Grain de poussière face à la caméra, éclairé comme le sol sous lui : ni tache noire de jour, ni lueur la nuit.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled, shadows_disabled;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1]), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * smoothstep(0.5, 0.0, distance(UV, vec2(0.5)));
}
