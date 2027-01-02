shader_type canvas_item;
#include "res://ui/home/panorama/accueil.gdshaderinc"
// Paysage flou posé derrière une fenêtre. Calculé sur une petite image, il ne coûte presque rien ;
// le même flou en plein écran triplait le temps de la carte graphique.

// Rayon, en part de la hauteur de l'image.
uniform float rayon = 0.0075;
const int PAS = 24;

void fragment() {
	float format = TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y;
	vec3 somme = vec3(0.0);
	float total = 0.0;
	for (int i = 0; i < PAS; i++) {
		float angle = float(i) * 2.39996;
		float part = sqrt((float(i) + 0.5) / float(PAS));
		vec2 pas = vec2(cos(angle) * format, sin(angle)) * part * rayon;
		float poids = exp(-part * part * 1.5);
		somme += lineaire(texture(TEXTURE, UV + pas).rgb) * poids;
		total += poids;
	}
	COLOR = vec4(afficher(somme / total), 1.0);
}
