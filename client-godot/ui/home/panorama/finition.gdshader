shader_type canvas_item;
// Finition de l'image : flou de maquette en haut et en bas, rais de lumière et vignette.

uniform float temps;
uniform float bande_nette = 0.1;
uniform float flou = 5.0;
uniform vec3 rais = vec3(1.0, 0.57, 0.25);
uniform float force_rais = 0.10;
const int PAS = 18;
varying vec4 teinte;

void vertex() {
	// Dans fragment(), COLOR contient déjà l'image.
	teinte = COLOR;
}

vec3 lineaire(vec4 couleur) {
	return pow(couleur.rgb, vec3(2.2));
}

void fragment() {
	float ecart = (max(bande_nette - UV.y, 0.0) + max(UV.y - 1.0 + bande_nette, 0.0)) / bande_nette;
	float rayon = flou * smoothstep(0.0, 1.0, ecart) / TEXTURE_PIXEL_SIZE.y / 1080.0;
	vec3 image = lineaire(texture(TEXTURE, UV));
	if (rayon > 0.4) {
		float poids = 1.0;
		for (int i = 0; i < PAS; i++) {
			float angle = float(i) * 2.39996;
			vec2 pas = vec2(cos(angle), sin(angle)) * sqrt((float(i) + 0.5) / float(PAS)) * rayon * 2.0;
			vec3 voisin = lineaire(texture(TEXTURE, UV + pas * TEXTURE_PIXEL_SIZE));
			// Les points clairs s'étalent davantage, comme dans un objectif.
			float clair = 1.0 + 2.0 * smoothstep(0.5, 1.0, max(voisin.r, voisin.g));
			image += voisin * clair;
			poids += clair;
		}
		image /= poids;
	}
	float diagonale = UV.x * 1.5 + UV.y * 0.9;
	float faisceau = sin(diagonale * 13.0 + temps * 0.10) * sin(diagonale * 29.0 - temps * 0.07);
	image += rais * force_rais * smoothstep(0.05, 0.9, faisceau)
		* smoothstep(1.0, 0.0, UV.y) * smoothstep(1.15, 0.1, UV.x);
	float valeur = dot(image, vec3(0.299, 0.587, 0.114));
	image *= mix(vec3(0.95, 0.95, 1.07), vec3(1.04, 1.0, 0.95), smoothstep(0.05, 0.5, valeur));
	vec2 centre = (UV - 0.5) * vec2(1.0, 0.9);
	image *= 1.0 - 0.5 * smoothstep(0.34, 0.8, length(centre));
	COLOR = vec4(pow(image, vec3(1.0 / 2.2)), 1.0) * teinte;
}
