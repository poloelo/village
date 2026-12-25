shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Une flamme peinte : trois aplats, du rouge au jaune, qui montent. Tournée vers la caméra, debout.

global uniform float rendu_pixels;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform float force = 1.0;

varying float decale;

void vertex() {
	vec3 centre = MODEL_MATRIX[3].xyz;
	vec3 vers = normalize((CAMERA_POSITION_WORLD - centre) * vec3(1.0, 0.0, 1.0));
	vec3 droite = cross(vec3(0.0, 1.0, 0.0), vers);
	float grand = length(MODEL_MATRIX[0].xyz);
	vec3 monde = centre + (droite * VERTEX.x + vec3(0.0, VERTEX.y, 0.0)) * grand + vers * 0.15;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(monde, 1.0);
	decale = fract(centre.x * 0.37 + centre.z * 0.71);
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float t = (rendu_pixels > 0.5 ? floor(TIME * 12.0) / 12.0 : TIME) * 0.8 + decale * 10.0;
	float n = texture(bruit, vec2(p.x * 0.45 + decale, p.y * 0.3 - t * 0.33)).r - 0.5;
	float m = texture(bruit, vec2(p.x * 1.3 - decale, p.y * 0.7 - t * 0.62)).r - 0.5;
	p.x += (n * 0.55 + m * 0.2) * p.y;
	float corps = 1.0 - abs(p.x) / (0.34 * sqrt(clamp(p.y * 6.0, 0.0, 1.0)) * (1.0 - p.y) + 0.001);
	corps += (n + m * 0.7) * 0.9 * p.y;
	if (corps < 0.06) {
		discard;
	}
	vec3 c = mix(vec3(0.95, 0.14, 0.02), vec3(1.0, 0.42, 0.05), step(0.3, corps));
	c = mix(c, vec3(1.0, 0.82, 0.3), step(0.58, corps - p.y * 0.35));
	ALBEDO = c * force * 2.2;
}
