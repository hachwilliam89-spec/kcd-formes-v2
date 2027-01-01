shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled, specular_disabled;
#include "res://ui/home/panorama/accueil.gdshaderinc"
// Relief et sprites du plateau. Toute la lumière se calcule dans light(), avec l'ombre du
// soleil : en rendu Compatibility, une lumière à ombres est ajoutée après coup en sRGB, et
// une lumière ambiante calculée à part fausserait le mélange.

uniform sampler2D dessin : filter_linear_mipmap_anisotropic, repeat_enable;
// Découpe de la planche, nombre d'images jouées et vitesse.
uniform vec2 grille = vec2(1.0);
uniform float images = 1.0;
uniform float cadence = 0.0;
uniform float temps;
uniform bool debout = false;
uniform bool recoit_ombre = true;

uniform vec3 soleil;
uniform vec3 direction;
uniform vec3 ciel;
uniform vec3 sol;
uniform vec3 brume;
uniform float eclat;
// Portail et cour du château : place et portée, puis couleur.
uniform vec4 feux_place[2];
uniform vec3 feux_couleur[2];

const float BRUME_DEBUT = 60.0;
const float BRUME_FIN = 150.0;
varying vec3 normale;
varying vec3 lieu;
varying float recul;
varying vec3 feux;
varying vec3 eclairs;
varying vec3 teinte_sol;

void vertex() {
	normale = normalize(NORMAL);
	lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	recul = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float image = mod(floor(temps * cadence + INSTANCE_CUSTOM.x), images);
	UV += vec2(mod(image, grille.x), floor(image / grille.x)) / grille;
}

vec3 eclairer_par_les_feux() {
	vec3 somme = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		vec3 vers = feux_place[i].xyz - lieu;
		float distance_feu = length(vers);
		float portee = clamp(1.0 - pow(distance_feu / feux_place[i].w, 4.0), 0.0, 1.0);
		somme += feux_couleur[i] * max(dot(normale, vers / distance_feu), 0.0)
			* portee * portee / max(pow(distance_feu, 1.55), 0.01);
	}
	return somme;
}

void fragment() {
	vec4 teinte = pixel_net(dessin, UV);
	ALBEDO = vec3(1.0);
	if (debout) {
		ALPHA = teinte.a;
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		// Fenêtres et flammes : les pixels vifs et saturés s'allument quand la nuit tombe.
		float vif = max(teinte.r, max(teinte.g, teinte.b));
		float saturation = vif - min(teinte.r, min(teinte.g, teinte.b));
		eclairs = teinte.rgb * smoothstep(0.55, 0.95, vif) * smoothstep(0.35, 0.75, saturation) * eclat;
	} else {
		eclairs = vec3(0.0);
	}
	feux = eclairer_par_les_feux();
	teinte_sol = teinte.rgb * COLOR.rgb;
}

void light() {
	float ombre = recoit_ombre ? ATTENUATION : 1.0;
	vec3 lumiere = mix(sol, ciel, normale.y * 0.5 + 0.5) + feux
		+ soleil * max(dot(normale, direction), 0.0) * ombre;
	vec3 rendu = teinte_sol * lumiere / PI + eclairs;
	rendu = mix(rendu, brume, smoothstep(BRUME_DEBUT, BRUME_FIN, recul));
	// Les points trop clairs s'arrondissent au lieu de brûler.
	DIFFUSE_LIGHT += mix(rendu, 1.0 - exp(-rendu * 1.25), smoothstep(0.7, 1.6, clarte(rendu)));
}
