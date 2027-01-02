shader_type spatial;
#include "res://game/hd2d/nature.gdshaderinc"
// Eau du lac : un fond clair près des berges, des rides en gros pixels, une frange
// d'écume qui respire le long des rives et les ronds de la pluie.

uniform sampler2D lac : filter_linear, repeat_disable;
uniform vec2 taille;
uniform sampler2D berges : hint_default_black, filter_linear, repeat_disable;
uniform float hauteur_relative = 0.0;
uniform float pluie = 0.0;
uniform float nuages = 0.0;

varying vec3 lieu;

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float temps = heure(8.0);
	vec2 pixel = en_pixels(lieu.xz);
	float clapot = bruit(pixel * 1.7 + vec2(temps * 0.12, -temps * 0.09));
	float vague = bruit(pixel * vec2(0.9, 2.6) + vec2(temps * 0.16, temps * 0.05)) * 0.6
		+ bruit(pixel * vec2(1.9, 4.4) - vec2(temps * 0.11, temps * 0.07)) * 0.4;
	float large = texture(lac, pixel / taille).r - 0.5;
	vec3 eau = mix(vec3(0.15, 0.45, 0.53), vec3(0.045, 0.19, 0.38), step(0.3, large + (clapot - 0.5) * 0.25));
	eau *= 1.0 - 0.2 * step(vague, 0.43);
	eau = mix(eau, vec3(0.16, 0.48, 0.58), step(0.56, vague) * 0.6);
	float jonction = texture(berges, pixel / taille).r * hauteur_relative;
	float rive = texture(lac, pixel / taille).r + jonction - 0.5;
	vec3 flot = courant(pixel, temps, vague, clapot);
	eau = mix(eau, flot, 0.32 + 0.42 * hauteur_relative + 0.25 * smoothstep(0.0, 0.45, jonction));
	float souffle = 0.05 + 0.03 * sin(temps * 1.1 + pixel.x * 1.3 + pixel.y);
	float ecume = step(rive, souffle + (clapot - 0.5) * 0.14) * 0.6;
	ecume = max(ecume, ronds_de_pluie(pixel) * pluie * 0.8);
	eau = mix(eau, vec3(0.72, 0.9, 0.92), ecume);
	ALBEDO = eau * (1.0 - nuages * nuage(lieu.xz));
	EMISSION = vec3(0.45, 0.72, 0.74) * step(0.635, vague) * 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
