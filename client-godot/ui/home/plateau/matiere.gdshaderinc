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
#ifdef TERRAIN
/** Le sol du duché, ou ses parois. */
uniform bool paroi = false;
uniform sampler2D terrain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 coin;
#endif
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

const float PEINTURE = 24.0;
// Les sols sont peints pour la lumière des cartes, plus forte que celle de cet écran.
const float ECLAIRCIE = 1.3;
/** Plus longue retombée d'herbe ou de neige, ombre comprise. */
const float FRANGE_MAX = 0.48;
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
		if (distance_feu > feux_place[i].w) {
			continue;
		}
		float portee = clamp(1.0 - pow(distance_feu / feux_place[i].w, 4.0), 0.0, 1.0);
		somme += feux_couleur[i] * max(dot(normale, vers / distance_feu), 0.0)
			* portee * portee / max(pow(distance_feu, 1.55), 0.01);
	}
	return somme;
}

#ifdef TERRAIN
vec2 sur_le_sol(vec2 point) {
	return (point - coin) * PEINTURE / vec2(textureSize(terrain, 0));
}

/** Roche du duché, herbe ou neige qui déborde du replat, et pied dans l'ombre. */
vec3 falaise(float chute, float pied) {
	float cote = abs(normale.z) > abs(normale.x) * 0.8 ? lieu.x : lieu.z + 0.37;
	vec3 roche = pixel_net(dessin, vec2(cote, -lieu.y * 1.25) * PEINTURE / vec2(textureSize(dessin, 0))).rgb;
	roche *= mix(0.55, 1.0, smoothstep(0.0, 0.5, pied));
	// Plus bas, il n'y a que la roche : le reste du calcul ne servirait à rien.
	if (chute > FRANGE_MAX) {
		return roche;
	}
	float fil = floor(cote * PEINTURE) / PEINTURE;
	float palier = floor(chute * PEINTURE) / PEINTURE;
	float frange = 0.06 + 0.36 * max(0.0, bruit(vec2(fil * 2.3, 0.37)) - 0.3) + 0.05 * hasard(vec2(floor(fil * 24.0), 3.0));
	vec2 bord = (floor((lieu.xz - normale.xz * (0.1 + chute * 1.3) - coin) * PEINTURE) + 0.5) / PEINTURE + coin;
	vec3 couverture = lineaire(textureLod(terrain, sur_le_sol(bord), 0.0).rgb);
	roche *= mix(0.5, 1.0, step(frange + 0.07, palier));
	return mix(roche, couverture * mix(0.75, 1.0, step(palier, frange * 0.55)), step(palier, frange));
}

void fragment() {
	float chute = (1.0 - COLOR.a) * 8.0;
	vec3 peinture = paroi ? falaise(chute, COLOR.r * 8.0 - chute) : pixel_net(terrain, sur_le_sol(lieu.xz)).rgb;
	ALBEDO = vec3(1.0);
	eclairs = vec3(0.0);
	feux = eclairer_par_les_feux();
	teinte_sol = peinture * ECLAIRCIE;
}
#else
void fragment() {
	vec4 teinte = pixel_net(dessin, UV);
	ALBEDO = vec3(1.0);
	ALPHA = teinte.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	// Fenêtres et flammes : les pixels vifs et saturés s'allument quand la nuit tombe.
	float vif = max(teinte.r, max(teinte.g, teinte.b));
	float saturation = vif - min(teinte.r, min(teinte.g, teinte.b));
	eclairs = teinte.rgb * smoothstep(0.55, 0.95, vif) * smoothstep(0.35, 0.75, saturation) * eclat;
	feux = eclairer_par_les_feux();
	teinte_sol = teinte.rgb * COLOR.rgb;
}
#endif

void light() {
	float ombre = recoit_ombre ? ATTENUATION : 1.0;
	vec3 lumiere = mix(sol, ciel, normale.y * 0.5 + 0.5) + feux
		+ soleil * max(dot(normale, direction), 0.0) * ombre;
	vec3 rendu = teinte_sol * lumiere / PI + eclairs;
	rendu = mix(rendu, brume, smoothstep(BRUME_DEBUT, BRUME_FIN, recul));
	// Les points trop clairs s'arrondissent au lieu de brûler.
	DIFFUSE_LIGHT += mix(rendu, 1.0 - exp(-rendu * 1.25), smoothstep(0.7, 1.6, clarte(rendu)));
}
