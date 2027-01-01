// Ce que partagent le sol, l'eau, la boue et la brume : le grain, l'heure et la pluie.

uniform sampler2D grain : filter_linear, repeat_enable;
/** 0 fige les mouvements pour les joueurs qui les réduisent. */
uniform float allure = 1.0;
const float PIXELS_PAR_CASE = 20.0;

float bruit(vec2 lieu) {
	return texture(grain, lieu * 0.125).r;
}

/** Le temps avance par paliers, comme les autres animations en pixel art. */
float heure(float cadence) {
	return floor(TIME * allure * cadence) / cadence;
}

vec2 en_pixels(vec2 lieu) {
	return (floor(lieu * PIXELS_PAR_CASE) + 0.5) / PIXELS_PAR_CASE;
}

vec2 hasard(vec2 graine) {
	vec3 melange = fract(vec3(graine.xyx) * vec3(0.1031, 0.1030, 0.0973));
	melange += dot(melange, melange.yzx + 33.33);
	return fract((melange.xx + melange.yz) * melange.zy);
}

/** Ronds laissés par les gouttes : 1 sur l'anneau, 0 ailleurs. */
float ronds_de_pluie(vec2 lieu) {
	vec2 maille = lieu * 1.6;
	vec2 numero = floor(maille);
	float moment = heure(12.0) * 1.5 + hasard(numero).x * 7.0;
	vec2 tirage = hasard(numero + floor(moment) * 17.0);
	float age = fract(moment);
	float distance_centre = length((fract(maille) - 0.3 - tirage * 0.4) * vec2(1.0, 1.25));
	return step(abs(distance_centre - age * 0.3), 0.035) * (1.0 - age);
}

/** Ombre des nuages qui passent, entre 0 et 1. */
float nuage(vec2 lieu) {
	vec2 passage = lieu * 0.15 + vec2(TIME * allure * 0.05, TIME * allure * 0.014);
	return smoothstep(0.46, 0.66, bruit(passage) * 0.82 + bruit(passage * 2.3) * 0.18);
}

/** Une case que le serveur n'a pas envoyée reste sèche : l'arrondi du contour n'y mord
 * que d'un liseré, même dans le creux d'un coude. */
const float LISERE = 0.06;

float borner_au_lisere(float rive, sampler2D humides, vec2 point) {
	ivec2 numero = ivec2(floor(point));
	if (texelFetch(humides, numero, 0).r > 0.25) {
		return rive;
	}
	vec2 place = fract(point);
	float ecart = 1.0;
	ecart = min(ecart, texelFetch(humides, max(numero - ivec2(1, 0), ivec2(0)), 0).r > 0.25 ? place.x : 1.0);
	ecart = min(ecart, texelFetch(humides, max(numero - ivec2(0, 1), ivec2(0)), 0).r > 0.25 ? place.y : 1.0);
	ivec2 dernier = textureSize(humides, 0) - 1;
	ecart = min(ecart, texelFetch(humides, min(numero + ivec2(1, 0), dernier), 0).r > 0.25 ? 1.0 - place.x : 1.0);
	ecart = min(ecart, texelFetch(humides, min(numero + ivec2(0, 1), dernier), 0).r > 0.25 ? 1.0 - place.y : 1.0);
	return min(rive, LISERE * (0.2 + 1.6 * bruit(point * 2.3)) - ecart);
}

/** Les reflets traversent la limite entre le lac et les berges sans changer de phase. */
vec3 courant(vec2 point, float temps, float vague, float clapot) {
	vec2 glissement = vec2(temps * 0.28, -temps * 0.12);
	float ruban = bruit(point * vec2(0.55, 4.2) + glissement + clapot * 0.65);
	vec3 eau = mix(vec3(0.028, 0.20, 0.33), vec3(0.06, 0.37, 0.46), step(0.46, vague));
	eau = mix(eau, vec3(0.18, 0.56, 0.61), step(0.56, ruban) * 0.64);
	return mix(eau, vec3(0.43, 0.76, 0.79), step(0.69, ruban) * smoothstep(0.46, 0.58, vague));
}
