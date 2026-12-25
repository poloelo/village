// Le brouillard du monde, calculé au point vu : distance colorée, plus une nappe dans les creux.
// Partagé par le voile plein écran, l'eau et les halos, pour qu'ils se fondent tous pareil.

global uniform vec4 rendu_soleil; // vers l'astre, w = force de la lueur autour de lui
global uniform vec4 rendu_brume_proche;
global uniform vec4 rendu_brume_loin;
global uniform vec4 rendu_brume_soleil;
global uniform vec4 rendu_brume_mesure; // début (m), portée (m), opacité au plus, courbe
global uniform vec4 rendu_creux; // couleur de la nappe, a = densité par m
global uniform vec4 rendu_creux_mesure; // haut de la nappe (y), épaisseur du fondu (m)

vec4 brume(vec3 oeil, vec3 point) {
	vec3 trajet = point - oeil;
	float loin = length(trajet);
	vec3 sens = trajet / max(loin, 0.001);
	float t = 1.0 - exp(-pow(max(loin - rendu_brume_mesure.x, 0.0) / rendu_brume_mesure.y, rendu_brume_mesure.w));
	vec3 couleur = mix(rendu_brume_proche.rgb, rendu_brume_loin.rgb, t);
	float vers = max(dot(sens, rendu_soleil.xyz), 0.0);
	couleur += rendu_brume_soleil.rgb * rendu_soleil.w * pow(vers, 6.0) * t;
	float voile = t * rendu_brume_mesure.z;
	// La nappe : densité qui double tous les `épaisseur` vers le bas, sommée le long du regard.
	float a = clamp((rendu_creux_mesure.x - oeil.y) / rendu_creux_mesure.y, -20.0, 3.0);
	float b = clamp((rendu_creux_mesure.x - point.y) / rendu_creux_mesure.y, -20.0, 3.0);
	float moyenne = abs(b - a) < 0.01 ? exp(a) : (exp(b) - exp(a)) / (b - a);
	float nappe = 1.0 - exp(-min(moyenne * rendu_creux.a * loin, 30.0));
	float total = 1.0 - (1.0 - voile) * (1.0 - nappe);
	return vec4(mix(couleur, rendu_creux.rgb, nappe / max(voile + nappe, 0.0001)), total);
}
