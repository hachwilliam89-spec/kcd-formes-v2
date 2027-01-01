// Pose l'illustration sur un relief : chaque point recule selon sa profondeur supposée.
#include "res://ui/home/panorama/accueil.gdshaderinc"

const float HORIZON = 455.0;
const float LOINTAIN = 96.0;
const float ECHELLE_SOL = 6900.0;
// Ciel et terres débordent du cadre, pour les écrans larges et les mouvements de caméra.
const float MARGE_COTES = 480.0;
const float MARGE_HAUT = 420.0;
// Éléments debout, qui gardent la profondeur de leur pied : gauche, droite, haut, pied.
const vec4 DEBOUT[14] = {
	vec4(285, 400, 575, 735), vec4(670, 825, 625, 715), vec4(1125, 1240, 612, 720), vec4(1535, 1648, 566, 698),
	vec4(0, 165, 600, 815), vec4(95, 235, 690, 790), vec4(1015, 1285, 730, 852), vec4(1555, 1672, 640, 775),
	vec4(870, 1050, 640, 750), vec4(1235, 1385, 620, 745), vec4(120, 170, 515, 605), vec4(520, 575, 530, 612),
	vec4(962, 1018, 535, 615), vec4(1366, 1420, 528, 610)
};

float profondeur(vec2 point) {
	float recul = min(LOINTAIN, ECHELLE_SOL / max(1.0, point.y - HORIZON));
	for (int i = 0; i < 14; i++) {
		vec4 zone = DEBOUT[i];
		float dedans = smoothstep(zone.x - 26.0, zone.x + 10.0, point.x)
			* (1.0 - smoothstep(zone.y - 10.0, zone.y + 26.0, point.x))
			* smoothstep(zone.z - 26.0, zone.z + 6.0, point.y)
			* (1.0 - smoothstep(zone.w, zone.w + 4.0, point.y));
		recul = mix(recul, min(recul, ECHELLE_SOL / (zone.w - HORIZON)), dedans);
	}
	// Relief resserré : la profondeur se voit quand la caméra bouge, sans étirer le dessin.
	return 20.0 + (recul - 20.0) * 0.36;
}

vec2 point_du_panorama(vec2 uv) {
	return vec2(uv.x * (TAILLE.x + 2.0 * MARGE_COTES) - MARGE_COTES,
		uv.y * (TAILLE.y + MARGE_HAUT) - MARGE_HAUT);
}

vec3 poser(vec2 point) {
	float recul = profondeur(point);
	return vec3((point.x - CENTRE.x) * recul / FOCALE, (CENTRE.y - point.y) * recul / FOCALE, -recul);
}
