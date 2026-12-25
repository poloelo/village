shader_type spatial;
render_mode cull_disabled, fog_disabled, depth_draw_always;
// L'eau : profonde vue de haut, elle rend le ciel vue de biais. Écume peinte au bord, traînées de lumière sous les lanternes.

#include "rendu.gdshaderinc"
#include "brume.gdshaderinc"

uniform vec3 fond : source_color = vec3(0.03, 0.13, 0.16);
uniform vec3 bord : source_color = vec3(0.13, 0.34, 0.32);
uniform vec3 ciel : source_color = vec3(0.5, 0.65, 0.68);
uniform vec3 ecume : source_color = vec3(0.8, 0.88, 0.84);
uniform float eclat_ciel : hint_range(0.0, 1.0) = 0.75;
uniform sampler2D bruit : filter_linear_mipmap, repeat_enable;
uniform sampler2D profondeur : hint_depth_texture, filter_nearest, repeat_disable;

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = place.xz;
	float t = TIME;
	if (rendu_pixels > 0.5) { // l'eau en carreaux, qui bouge par à-coups
		p = floor(p * 12.0) / 12.0;
		t = floor(TIME * 9.0) / 9.0;
	}
	float z = texture(profondeur, SCREEN_UV).r;
	vec4 vu = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	vec3 dessous = (INV_VIEW_MATRIX * vec4(vu.xyz / vu.w, 1.0)).xyz;
	float creux = clamp(place.y - dessous.y, 0.0, 6.0);
	float a = texture(bruit, p * 0.06 + vec2(t * 0.006, t * 0.004)).r;
	float b = texture(bruit, p * 0.11 - vec2(t * 0.007, -t * 0.005)).r;
	vec2 pente = vec2(a - texture(bruit, (p + vec2(0.4, 0.0)) * 0.06 + vec2(t * 0.006, t * 0.004)).r, b - texture(bruit, (p + vec2(0.0, 0.4)) * 0.11 - vec2(t * 0.007, -t * 0.005)).r);
	vec3 n = normalize(vec3(pente.x * 1.6, 1.0, pente.y * 1.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float biais = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 c = mix(bord, fond, smoothstep(0.0, 1.8, creux));
	c = mix(c, ciel, biais * eclat_ciel);
	c += ciel * smoothstep(0.62, 0.66, a * 0.5 + b * 0.5) * 0.18; // quelques rides claires, posées au pinceau
	float grain = texture(bruit, p * 0.45 + vec2(t * 0.01, 0.0)).r;
	float onde = 0.5 + 0.5 * sin(creux * 16.0 - t * 1.1 + grain * 7.0);
	float mousse_bord = smoothstep(0.34, 0.0, creux + (grain - 0.5) * 0.3) * step(0.42, onde + (0.3 - creux) * 2.0);
	vec4 br = brume(CAMERA_POSITION_WORLD, place);
	// Tout est en EMISSION sauf la part éclairée : l'eau ne prend du soleil et des lampes que leurs reflets.
	ALBEDO = mix(vec3(0.0), ecume * 0.6, mousse_bord) * (1.0 - br.a);
	EMISSION = mix(mix(c, ecume * dot(ciel, vec3(0.5)), mousse_bord * 0.65), br.rgb, br.a);
	ALPHA = mix(smoothstep(0.0, 0.7, creux) * 0.22 + 0.72, 1.0, max(br.a, mousse_bord));
	ROUGHNESS = 0.25;
	BACKLIGHT = vec3(1.0 - br.a);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * eclat(NORMAL, LIGHT, ATTENUATION, LIGHT_IS_DIRECTIONAL, 0.0);
	vec3 r = reflect(-VIEW, NORMAL);
	float droit = max(dot(r, LIGHT), 0.0);
	if (LIGHT_IS_DIRECTIONAL) {
		SPECULAR_LIGHT += LIGHT_COLOR * marche(pow(droit, 180.0)) * ATTENUATION * 1.2 * BACKLIGHT;
	} else { // une lampe s'étire en traînée vers le regard
		vec3 travers = normalize(cross(VIEW, NORMAL));
		float large = dot(r - LIGHT, travers);
		float force = exp(-large * large * 420.0) * smoothstep(0.55, 0.95, droit);
		SPECULAR_LIGHT += LIGHT_COLOR * marche(force) * min(sqrt(ATTENUATION) * 1.4, 1.0) * BACKLIGHT * 0.6;
	}
}
