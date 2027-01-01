shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never;
#include "res://ui/home/panorama/accueil.gdshaderinc"
// Mer de nuages sous les duchés, en aplats de pixels.

uniform vec2 taille;
uniform float temps;
uniform float vitesse;
uniform float densite;
uniform float force;
uniform vec3 brume;
uniform float nuit;
const float PALIERS = 7.0;

void fragment() {
	vec2 grille = taille * 7.0;
	vec2 lieu = floor(vec2(UV.x, 1.0 - UV.y) * grille) / grille;
	float nuage = nuee(lieu * vec2(taille.x / 9.0, 1.8) + temps * vitesse * vec2(1.0, 0.3));
	float bord = smoothstep(0.0, 0.25, lieu.x) * smoothstep(1.0, 0.75, lieu.x)
		* smoothstep(0.0, 0.3, lieu.y) * smoothstep(1.0, 0.55, lieu.y);
	float epaisseur = floor(clamp((nuage - 1.0 + densite) / 0.42 * bord, 0.0, 1.0) * PALIERS + 0.5) / PALIERS;
	vec3 clair = mix(brume, vec3(1.0), 0.55 * (1.0 - nuit));
	vec3 sombre = brume * (0.8 - 0.25 * nuit);
	ALBEDO = afficher(mix(sombre, clair, clamp(epaisseur * 1.2, 0.0, 1.0)));
	ALPHA = epaisseur * force;
}
