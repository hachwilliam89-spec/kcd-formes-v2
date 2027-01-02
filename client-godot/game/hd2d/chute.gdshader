shader_type spatial;
render_mode cull_disabled;
#include "res://game/hd2d/nature.gdshaderinc"
// Chute d'eau : des mèches qui s'étirent en tombant, blanches au pied. Gelée, elle
// devient un rideau de stalactites.

uniform vec4 flots[5] : source_color;
uniform float gel = 0.0;
uniform vec4 flottants : source_color = vec4(0.0);
uniform float longueur = 3.0;

void fragment() {
	vec2 point = (floor(UV * 20.0) + 0.5) / 20.0;
	float temps = heure(14.0) * (1.0 - step(0.5, gel));
	float part = point.y / longueur;
	float meche = bruit(vec2(point.x * 6.5, point.y * 0.9 - temps * 2.3));
	float fil = bruit(vec2(point.x * 15.0, point.y * 1.7 - temps * 3.4) + 7.0);
	float bord = abs(point.x) - 0.6 + (bruit(vec2(point.x * 3.0, point.y * 2.2 - temps * 1.6)) - 0.5) * 0.24;
	if (bord > 0.07) {
		discard;
	}
	vec3 eau = mix(flots[1].rgb, flots[2].rgb, step(0.42, meche));
	eau = mix(eau, flots[3].rgb, step(0.53, meche * 0.6 + fil * 0.4));
	eau = mix(eau, flots[4].rgb, step(0.61 - part * 0.16, fil * 0.65 + meche * 0.35));
	eau = mix(eau, flots[4].rgb, step(-0.02, bord) * 0.7);
	if (gel > 0.5) {
		float colonne = fract(point.x * 5.0 + bruit(vec2(point.y * 0.7, 3.0)) * 0.8);
		eau = mix(flots[2].rgb, flots[3].rgb, step(colonne, 0.62));
		eau = mix(eau, flots[4].rgb, step(colonne, 0.24));
		eau = mix(eau, flots[1].rgb, step(0.9, colonne));
		eau = mix(eau, vec3(1.0), step(0.66, fil));
	}
	ALBEDO = eau;
	EMISSION = eau * (0.12 + 0.18 * gel);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
