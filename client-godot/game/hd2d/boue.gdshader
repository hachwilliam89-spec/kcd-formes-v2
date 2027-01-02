shader_type spatial;
render_mode depth_draw_never;
#include "res://game/hd2d/nature.gdshaderinc"
// Boue d'automne : bourrelet de terre soulevée, creux gorgés d'eau où passe le ciel,
// bulles qui crèvent et feuilles prises dans la vase.

uniform sampler2D masque : filter_linear, repeat_disable;
uniform sampler2D masque_precedent : filter_linear, repeat_disable;
uniform float passage = 1.0;
uniform vec2 taille;
uniform float pluie = 0.0;

varying vec2 lieu;

void vertex() {
	lieu = UV;
}

float epaisseur(vec2 point) {
	float presence = mix(texture(masque_precedent, point / taille).r, texture(masque, point / taille).r, passage);
	// Le seuil rentre dans les cases : les angles s'arrondissent, la rive serpente.
	float bord = presence - 0.52 - (bruit(point * 0.9) - 0.5) * 0.52
		- (bruit(point * 2.9) - 0.5) * 0.26;
	return passage < 0.5 ? borner_au_lisere(bord, masque_precedent, point) : borner_au_lisere(bord, masque, point);
}

/** Une bulle gonfle puis crève : 1 sur la bulle, 2 sur son reflet. */
float bulle(vec2 point) {
	vec2 maille = point * 1.1;
	vec2 numero = floor(maille);
	float moment = heure(8.0) * 0.45 + hasard(numero + 5.0).x * 9.0;
	vec2 tirage = hasard(numero + floor(moment) * 11.0);
	float age = fract(moment) * 3.0;
	vec2 ecart = fract(maille) - 0.25 - tirage * 0.5;
	float rayon = 0.11 * min(age * 1.6, 1.0);
	if (age > 1.0) {
		return 0.0;
	}
	return step(length(ecart), rayon) + step(length(ecart + 0.035), rayon * 0.35);
}

void fragment() {
	if (max(texture(masque, lieu / taille).r, texture(masque_precedent, lieu / taille).r) < 0.2) {
		discard;
	}
	vec2 point = en_pixels(lieu);
	float bord = epaisseur(point);
	float relief = bruit(point * vec2(0.8, 1.15) + 3.0) * 0.62 + bruit(point * vec2(2.2, 3.1)) * 0.38;
	// La lumière vient de la gauche : un côté du bourrelet luit, l'autre s'assombrit.
	float pente = epaisseur(point - vec2(0.09, 0.07)) - bord;

	vec3 vase = mix(vec3(0.17, 0.088, 0.045), vec3(0.25, 0.135, 0.07), step(0.45, relief));
	vase = mix(vase, vec3(0.33, 0.19, 0.1), step(0.55, relief));
	float bourrelet = 1.0 - smoothstep(0.03, 0.16, bord);
	vase = mix(vase, pente < 0.0 ? vec3(0.46, 0.275, 0.15) : vec3(0.19, 0.085, 0.055), step(0.45, bourrelet) * 0.85);

	// Mottes de terre humide et reflets du ciel dans les cuvettes.
	float sillon = bruit(point * vec2(2.4, 3.6) + relief * 1.6);
	vase += vec3(0.1, 0.055, 0.03) * step(0.6, sillon);
	float creux = step(relief + 0.14 * (sillon - 0.5), 0.46) * step(0.10, bord);
	float ciel = bruit(point * vec2(0.6, 1.1) + vec2(heure(6.0) * 0.07, 0.0));
	vec3 miroir = mix(vec3(0.18, 0.125, 0.14), vec3(0.37, 0.28, 0.26), step(0.55, ciel));
	float eclaircie = bruit(point * vec2(1.3, 4.2) + vec2(heure(8.0) * 0.13, ciel));
	miroir = mix(miroir, vec3(0.58, 0.45, 0.34), step(0.66, eclaircie));
	vase = mix(vase, miroir, creux * 0.92);
	float rond = ronds_de_pluie(point) * pluie * step(0.05, bord);
	vase = mix(vase, vec3(0.72, 0.62, 0.55), rond * 0.8);

	float gonfle = bulle(point) * step(0.14, bord);
	vase = mix(vase, vec3(0.36, 0.22, 0.13), min(gonfle, 1.0) * 0.9);
	vase = mix(vase, vec3(0.9, 0.74, 0.58), step(1.5, gonfle));

	vec2 case_feuille = floor(point * 5.0);
	vec2 tirage = hasard(case_feuille + 41.0);
	float feuille = step(0.94, tirage.x) * step(0.03, bord)
		* step(length((fract(point * 5.0) - 0.5) * vec2(1.0, 1.7)), 0.36);
	vase = mix(vase, mix(vec3(0.62, 0.15, 0.03), vec3(0.85, 0.42, 0.07), step(0.5, tirage.y)), feuille);

	ALBEDO = vase * 1.2;
	EMISSION = miroir * creux * step(0.66, ciel) * 0.5;
	float tache = smoothstep(-0.14, 0.0, bord) * 0.38;
	if (bord < 0.0) {
		ALBEDO = vec3(0.14, 0.066, 0.037);
		EMISSION = vec3(0.0);
	}
	ALPHA = bord < 0.0 ? tache : 1.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
