shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://ui/home/panorama/accueil.gdshaderinc"
// Rivières et chutes entre les duchés, dans les tons et le dessin de celles des cartes :
// du profond au clair en paliers, rubans de courant, écume sur les berges.

uniform bool chute = false;
uniform float temps;
uniform vec3 teinte;
uniform float eclat;
// Axe de la rivière : même méandre que ReliefDuche.
uniform float milieu;
uniform float phase;
uniform float rangee_milieu;
uniform float pied_source;
uniform float bord_du_vide;
varying vec3 lieu;

const vec3 FLOTS[5] = vec3[5](vec3(0.010, 0.050, 0.145), vec3(0.018, 0.105, 0.255), vec3(0.035, 0.210, 0.400),
	vec3(0.130, 0.440, 0.620), vec3(0.720, 0.900, 0.960));
const float DEMI_RIVIERE = 0.95;

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float meandre(float rangee) {
	return 0.24 * sin((rangee + rangee_milieu) * 0.62 + phase);
}

vec3 riviere(vec2 pixel, float heure) {
	float large = DEMI_RIVIERE + 0.16 - abs(pixel.x - milieu - meandre(pixel.y));
	vec2 derive = vec2(0.0, heure * 0.5);
	float remous = bruit(pixel * vec2(1.4, 0.7) * 2.2 - derive);
	float ruban = bruit(vec2(pixel.x * 7.5 + remous * 2.4, pixel.y * 1.1) - derive * 2.0);
	float clapot = bruit(pixel * vec2(9.0, 4.0) - derive * 3.0);
	float fond = smoothstep(0.05, 0.75, large + (remous - 0.5) * 0.35);
	vec3 eau = mix(FLOTS[2], FLOTS[1], step(0.34, fond));
	eau = mix(eau, FLOTS[0], step(0.72, fond + (ruban - 0.5) * 0.6));
	eau = mix(eau, FLOTS[2], step(0.62, ruban) * 0.8);
	eau = mix(eau, FLOTS[3], step(0.74, ruban) * step(0.45, clapot));
	float ecume = step(large, 0.13 + (clapot - 0.5) * 0.2 + 0.03 * sin(heure * 1.3 + pixel.y * 1.7));
	// Le bouillon au pied de la cascade.
	float bouillon = pixel.y - pied_source;
	ecume = max(ecume, step(bouillon, 0.35 + clapot * 0.8) * step(0.3, clapot));
	return mix(eau, FLOTS[4], ecume * 0.85);
}

vec3 cascade(vec2 pixel, float heure) {
	float fil = bruit(vec2(pixel.x * 9.0, pixel.y * 0.9 + heure * 3.4));
	float nappe = bruit(vec2(pixel.x * 3.6 + 5.0, pixel.y * 0.5 + heure * 2.2));
	vec3 eau = mix(FLOTS[2], FLOTS[3], step(0.42, fil));
	eau = mix(eau, FLOTS[1], step(nappe, 0.3) * 0.7);
	return mix(eau, FLOTS[4], step(0.66, fil * 0.65 + nappe * 0.45));
}

void fragment() {
	// Le temps avance par paliers, comme les autres animations en pixel art.
	float heure = floor(temps * 10.0) / 10.0;
	vec2 plan = chute ? lieu.xy : lieu.xz;
	vec2 pixel = (floor(plan * 20.0) + 0.5) / 20.0;
	vec3 eau = chute ? cascade(pixel, heure) : riviere(pixel, heure);
	ALBEDO = afficher(eau * mix(vec3(1.15), teinte * 0.9, eclat));
	float ecart = abs(pixel.x - milieu - (chute ? 0.0 : meandre(pixel.y)));
	ALPHA = chute ? smoothstep(-8.5, -3.0, lieu.y) : step(ecart, DEMI_RIVIERE + (pixel.y < bord_du_vide - 0.45 ? 0.3 : -0.08));
	if (chute && ecart > 0.78 + 0.2 * bruit(vec2(pixel.x * 6.0, pixel.y * 1.4 + heure * 3.0))) {
		ALPHA = 0.0;
	}
}
