shader_type spatial;
#include "res://game/hd2d/nature.gdshaderinc"
// Sols : la peinture du duché, l'ombre des nuages, les flaques et ce que le
// vent emporte au ras du sol (sable, neige).

uniform sampler2D motif : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
/** Flaques de la route, de 0 (sec) à 1 (averse). */
uniform float pluie = 0.0;
uniform float nuages = 0.0;
uniform vec3 couleur_souffle : source_color = vec3(1.0);
uniform float souffle = 0.0;
/** Coin du terrain peint, en cases du monde. */
uniform vec2 origine;
const float PEINTURE = 24.0;

varying vec3 lieu;

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Bords nets à toute échelle : seul le joint entre deux pixels peints est adouci.
	vec2 taille = vec2(textureSize(motif, 0));
	vec2 point = (lieu.xz - origine) * PEINTURE;
	vec2 joint = floor(point + 0.5);
	vec2 net = joint + clamp((point - joint) / max(fwidth(point), vec2(0.0001)), -0.5, 0.5);
	vec3 sol = textureGrad(motif, net / taille, dFdx(point) / taille, dFdy(point) / taille).rgb;
	vec2 pixel = en_pixels(lieu.xz);
	sol *= 1.0 - nuages * nuage(lieu.xz);

	if (souffle > 0.0) {
		float temps = TIME * allure;
		// De longues traînées couchées dans le sens du vent, qui passent par rafales.
		float rafale = smoothstep(0.42, 0.62, bruit(lieu.xz * 0.3 - vec2(temps * 0.35, 0.0)));
		float trainee = bruit(vec2(pixel.x * 0.32 - temps * 1.1, pixel.y * 3.4 + sin(pixel.x * 0.9) * 0.35));
		sol = mix(sol, couleur_souffle, step(0.62, trainee) * rafale * souffle);
	}
	if (pluie > 0.0 && abs(lieu.y) < 0.02) {
		float creux = bruit(pixel * vec2(0.5, 0.95) + 9.0) * 0.86 + bruit(pixel * 2.1) * 0.14;
		float niveau = creux - mix(0.85, 0.71, pluie);
		sol *= 1.0 - 0.3 * smoothstep(-0.07, 0.0, niveau) * pluie;
		if (niveau > 0.0) {
			float ciel = bruit(pixel * vec2(0.4, 1.3) + vec2(heure(6.0) * 0.08, 0.0));
			vec3 eau = mix(sol * vec3(0.42, 0.5, 0.56), vec3(0.42, 0.58, 0.66), 0.4 + 0.35 * step(0.52, ciel));
			sol = mix(eau, vec3(0.85, 0.93, 0.95), ronds_de_pluie(pixel) * 0.8 * pluie);
		}
	}
	ALBEDO = sol;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
