shader_type canvas_item;
#include "res://ui/home/panorama/accueil.gdshaderinc"
// Finition de l'image : flou de maquette en haut et en bas, halo des lumières, rais, vignette,
// et nuages du passage entre le panorama et le plateau des duchés.

uniform float temps;
// Part de l'image floutée en haut et en bas.
uniform float bande_haute = 0.1;
uniform float bande_basse = 0.1;
uniform float flou = 5.0;
uniform float halo = 0.0;
uniform vec3 rais = vec3(1.0, 0.57, 0.25);
uniform float force_rais = 0.10;
// 0 : ciel dégagé ; 1 : l'écran est couvert.
uniform float nuages = 0.0;
uniform vec3 brume = vec3(0.57, 0.32, 0.43);
// 1 : une fenêtre est ouverte, le paysage s'estompe derrière elle.
uniform float retrait = 0.0;
uniform sampler2D paysage_flou : filter_linear, repeat_disable;
const int PAS = 18;
varying vec4 teinte;

void vertex() {
	// Dans fragment(), COLOR contient déjà l'image.
	teinte = COLOR;
}

// Bruit à une dimension : les rais ne varient qu'en travers.
float ondee(float x) {
	float f = fract(x);
	return mix(hasard(vec2(floor(x), 1.0)), hasard(vec2(floor(x) + 1.0, 1.0)), f * f * (3.0 - 2.0 * f));
}

// Les nuages se referment depuis les bords, en aplats de pixels.
vec3 couvrir(vec3 image, vec2 uv, vec2 pixel) {
	vec2 grille = vec2(floor(240.0 * pixel.y / pixel.x), 240.0);
	vec2 lieu = floor(vec2(uv.x, 1.0 - uv.y) * grille) / grille.y;
	float nuee_proche = nuee(lieu * 3.2 + vec2(temps * 0.22, nuages * 0.5));
	float bord = length((uv - 0.5) * vec2(1.0, 0.8)) * 0.9;
	float voile = clamp((nuee_proche + bord + nuages * 2.1 - 1.55) * 3.2, 0.0, 1.0);
	voile = floor(voile * 6.0 + 0.5) / 6.0;
	float relief = floor(smoothstep(0.25, 0.7, nuee(lieu * 6.0 + vec2(temps * 0.3, 3.0))) * 5.0 + 0.5) / 5.0;
	return mix(image, mix(brume * 0.8, mix(brume, vec3(1.0, 0.97, 0.94), 0.75), relief), voile);
}

void fragment() {
	float ecart = max(bande_haute - UV.y, 0.0) / bande_haute + max(UV.y - 1.0 + bande_basse, 0.0) / bande_basse;
	float rayon = flou * smoothstep(0.0, 1.0, ecart) / TEXTURE_PIXEL_SIZE.y / 1080.0;
	vec3 image = lineaire(texture(TEXTURE, UV).rgb);
	if (rayon > 0.4 && retrait < 1.0) {
		float poids = 1.0;
		for (int i = 0; i < PAS; i++) {
			float angle = float(i) * 2.39996;
			vec2 pas = vec2(cos(angle), sin(angle)) * sqrt((float(i) + 0.5) / float(PAS)) * rayon * 2.0;
			vec3 voisin = lineaire(texture(TEXTURE, UV + pas * TEXTURE_PIXEL_SIZE).rgb);
			// Les points clairs s'étalent davantage, comme dans un objectif.
			float clair = 1.0 + 2.0 * smoothstep(0.5, 1.0, max(voisin.r, voisin.g));
			image += voisin * clair;
			poids += clair;
		}
		image /= poids;
	}
	if (retrait > 0.0) {
		image = mix(image, lineaire(texture(paysage_flou, UV).rgb), retrait);
	}
	if (halo > 0.0) {
		// Les portails, les feux et les fenêtres débordent autour d'eux.
		float etendue = 0.045 / TEXTURE_PIXEL_SIZE.y;
		vec3 somme = vec3(0.0);
		float total = 0.0;
		for (int i = 0; i < PAS; i++) {
			float angle = float(i) * 2.39996;
			float part = sqrt((float(i) + 0.5) / float(PAS));
			vec2 pas = vec2(cos(angle), sin(angle)) * part * etendue;
			vec3 voisin = lineaire(texture(TEXTURE, UV + pas * TEXTURE_PIXEL_SIZE).rgb);
			float poids = exp(-part * part * 2.5);
			somme += voisin * smoothstep(0.82, 1.0, max(voisin.r, max(voisin.g, voisin.b))) * poids;
			total += poids;
		}
		image += somme / total * halo;
	}
	float diagonale = UV.x * 1.5 + UV.y * 0.9;
	float faisceau = ondee(diagonale * 9.0 + temps * 0.12) * (0.55 + 0.45 * ondee(diagonale * 24.0 - temps * 0.16));
	image += rais * force_rais * smoothstep(0.18, 0.8, faisceau) * 1.5
		* smoothstep(1.0, 0.0, UV.y) * smoothstep(1.15, 0.1, UV.x);
	float valeur = dot(image, vec3(0.299, 0.587, 0.114));
	image *= mix(vec3(0.95, 0.95, 1.07), vec3(1.04, 1.0, 0.95), smoothstep(0.05, 0.5, valeur));
	vec2 centre = (UV - 0.5) * vec2(1.0, 0.9);
	image *= 1.0 - 0.5 * smoothstep(0.34, 0.8, length(centre));
	image *= 1.0 - 0.5 * retrait;
	if (nuages > 0.0) {
		image = couvrir(image, UV, TEXTURE_PIXEL_SIZE);
	}
	COLOR = vec4(afficher(image), 1.0) * teinte;
}
