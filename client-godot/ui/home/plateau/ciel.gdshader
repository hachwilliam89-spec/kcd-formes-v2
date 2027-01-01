shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
#include "res://ui/home/panorama/accueil.gdshaderinc"
// Le ciel du panorama, prolongé en miroir sous l'horizon et noyé dans la brume.

uniform sampler2D dessin : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float temps;
uniform vec3 teinte;
uniform vec3 brume;
uniform float nuit;

void fragment() {
	float hauteur = 1.0 - UV.y * 2.0;
	vec3 image = pixel_net(dessin, vec2(UV.x, (1.0 - abs(hauteur)) * 0.5)).rgb;
	float lumiere = clarte(image);
	vec3 rendu = mix(image * teinte, (vec3(lumiere) * 0.25 + image * 0.75) * teinte * 0.36, nuit);
	vec2 maille = floor(vec2(UV.x, 1.0 - UV.y) * vec2(560.0, 314.0));
	float etoile = step(0.9975, hasard(maille)) * (0.5 + 0.5 * sin(temps * 2.0 + hasard(maille + 3.0) * 40.0));
	rendu += vec3(0.8, 0.9, 1.2) * etoile * nuit * step(0.0, hauteur) * smoothstep(0.05, 0.01, lumiere);
	ALBEDO = afficher(mix(rendu, brume * mix(0.8, 0.5, nuit), (1.0 - smoothstep(-0.35, 0.12, hauteur)) * 0.82));
}
