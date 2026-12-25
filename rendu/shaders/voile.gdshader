shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled, skip_vertex_transform;
// Le brouillard, posé sur tout ce qui est opaque en une passe plein écran. Le ciel a le sien.

#include "brume.gdshaderinc"

uniform sampler2D profondeur : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float z = texture(profondeur, SCREEN_UV).r;
	if (z <= 0.0) {
		discard; // le ciel
	}
	vec4 vu = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec4 b = brume(CAMERA_POSITION_WORLD, (INV_VIEW_MATRIX * vec4(vu.xyz / vu.w, 1.0)).xyz);
	ALBEDO = b.rgb;
	ALPHA = b.a;
}
