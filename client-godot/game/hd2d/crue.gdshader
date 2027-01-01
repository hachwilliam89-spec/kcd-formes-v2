shader_type spatial;
render_mode depth_draw_never;
#include "res://game/hd2d/nature.gdshaderinc"
// Crue : l'eau quitte le lac, gagne les berges noyées par le serveur et s'arrête
// à leur contour. Peu profonde, elle laisse deviner l'herbe près de la rive.

/** IntemperiesHd.masque_humide : case noyée, direction du lac, distance au lac. */
uniform sampler2D masque : filter_linear, repeat_disable;
uniform sampler2D lac : filter_linear, repeat_disable;
uniform vec2 taille;
uniform float portee = 1.0;
uniform float montee = 0.0;

const vec3 FOND = vec3(0.055, 0.30, 0.42);
const vec3 HAUT_FOND = vec3(0.16, 0.44, 0.46);
const vec3 ECUME = vec3(0.80, 0.93, 0.93);

varying vec2 lieu;

void vertex() {
	lieu = UV;
}

/** Part de montée à partir de laquelle l'eau atteint ce point. */
float attente(vec2 point) {
	vec4 repere = texelFetch(masque, ivec2(floor(point)), 0);
	vec2 vers_lac = round(repere.gb * 2.0 - 1.0);
	float dans_la_case = 0.5 - dot(fract(point) - 0.5, vers_lac);
	return (repere.a * 255.0 - 1.0 + dans_la_case) / portee;
}

void fragment() {
	vec2 point = en_pixels(lieu);
	float temps = heure(8.0);
	float clapot = bruit(point * 1.7 + vec2(temps * 0.12, -temps * 0.09));
	float humide = texture(masque, point / taille).r + texture(lac, point / taille).r;
	float rive = humide - 0.44 - (clapot - 0.5) * 0.16;
	rive = max(borner_au_lisere(rive, masque, point), borner_au_lisere(rive, lac, point));
	float front = montee * 1.25 - attente(point) - clapot * 0.22;
	float bord = min(rive, front);

	float vague = bruit(point * vec2(0.9, 2.6) + vec2(temps * 0.16, temps * 0.05)) * 0.6
		+ bruit(point * vec2(1.9, 4.4) - vec2(temps * 0.11, temps * 0.07)) * 0.4;
	float fond = smoothstep(0.02, 0.42, bord);
	vec3 eau = mix(HAUT_FOND, FOND, floor(fond * 4.0) / 4.0);
	eau *= 1.0 - 0.16 * step(vague, 0.43);
	eau = mix(eau, vec3(0.24, 0.58, 0.64), 0.55 * step(0.56, vague));
	float ecume = step(bord, 0.045);
	// Une seconde ride suit la rive et meurt vers le large.
	float ride = fract(temps * 0.22 + clapot * 0.4);
	ecume = max(ecume, step(abs(bord - 0.07 - ride * 0.2), 0.012) * 0.55 * (1.0 - ride));
	ecume = max(ecume, ronds_de_pluie(point) * 0.7);
	ALBEDO = mix(eau, ECUME, ecume);
	EMISSION = vec3(0.45, 0.72, 0.74) * step(0.645, vague) * fond * 0.35;
	float terre_mouillee = smoothstep(-0.16, 0.0, bord) * 0.4;
	if (bord < 0.0) {
		ALBEDO = vec3(0.03, 0.06, 0.05);
		EMISSION = vec3(0.0);
	}
	ALPHA = bord < 0.0 ? terre_mouillee * step(0.01, montee) : mix(0.74, 0.95, max(fond, ecume));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
