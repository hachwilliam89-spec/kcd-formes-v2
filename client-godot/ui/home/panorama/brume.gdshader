shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
#include "res://ui/home/panorama/accueil.gdshaderinc"

uniform vec2 taille;
uniform float temps;
uniform float vitesse;
uniform float densite;
uniform float force;
uniform vec3 clair : source_color = vec3(0.89, 0.78, 0.84);
uniform vec3 sombre : source_color = vec3(0.78, 0.604, 0.69);

float nuee(vec2 p) {
	float somme = 0.0;
	float poids = 0.5;
	for (int i = 0; i < 4; i++) {
		somme += poids * bruit(p);
		p = p * 2.03 + 7.1;
		poids *= 0.5;
	}
	return somme;
}

void fragment() {
	// Aplats de pixels, comme le reste du dessin.
	vec2 grille = taille * 7.0;
	vec2 lieu = floor(vec2(UV.x, 1.0 - UV.y) * grille) / grille;
	float nuage = nuee(lieu * vec2(taille.x / 7.0, 1.6) + temps * vitesse * vec2(1.0, 0.3));
	float bord = smoothstep(0.0, 0.25, lieu.x) * smoothstep(1.0, 0.75, lieu.x)
		* smoothstep(0.0, 0.3, lieu.y) * smoothstep(1.0, 0.55, lieu.y);
	float epaisseur = floor(clamp((nuage - 1.0 + densite) / 0.7 * bord, 0.0, 1.0) * 14.0 + 0.5) / 14.0;
	ALBEDO = mix(sombre, clair, clamp(epaisseur * 1.2, 0.0, 1.0));
	ALPHA = epaisseur * force;
}
