shader_type spatial;
render_mode shadows_disabled;
#include "res://game/hd2d/nature.gdshaderinc"
// Rivière et bassin : du profond au clair en cinq tons, des rubans de courant, de l'écume
// sur les rives. L'hiver, la glace prend l'eau et n'en laisse qu'un chenal.

uniform sampler2D rives : filter_linear, repeat_disable;
uniform vec2 origine;
uniform vec2 etendue;
/** Du plus profond à l'écume. */
uniform vec4 flots[5] : source_color;
uniform float gel = 0.0;
/** Pétales, feuilles ou nénuphars portés par le courant. Alpha nul : aucun. */
uniform vec4 flottants : source_color = vec4(0.0);
/** Pied de la chute : des ronds en partent. Hors du monde sans chute. */
uniform vec2 source = vec2(-1000.0);

varying vec3 lieu;

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float temps = heure(10.0);
	vec2 pixel = en_pixels(lieu.xz);
	float large = texture(rives, (pixel - origine) / etendue).r - 0.5;
	float ecart = distance(pixel, source);
	bool bassin = source.x > -900.0;
	vec2 derive = bassin ? vec2(0.0, temps * 0.25) : vec2(temps * 0.55, 0.0);
	float remous = bruit(pixel * vec2(0.5, 1.1) - derive * 0.35);
	float ruban = bruit(vec2(pixel.x * 0.42, pixel.y * 3.3 + remous * 2.4) - derive * vec2(0.9, 1.4));
	float clapot = bruit(pixel * vec2(1.7, 4.2) - derive * 1.5);

	float fond = smoothstep(0.02, 0.4, large + (remous - 0.5) * 0.3);
	vec3 eau = mix(flots[2].rgb, flots[1].rgb, step(0.34, fond));
	eau = mix(eau, flots[0].rgb, step(0.72, fond + (ruban - 0.5) * 0.6));
	eau = mix(eau, flots[2].rgb, step(0.57, ruban) * 0.75);
	eau = mix(eau, flots[3].rgb, step(0.655, ruban) * step(0.46, clapot));
	float eclat = step(0.69, clapot) * step(0.55, remous);

	float souffle = 0.045 + 0.025 * sin(temps * 1.3 + pixel.x * 1.7);
	float ecume = step(large, souffle + (clapot - 0.5) * 0.13);
	ecume = max(ecume, step(abs(large - 0.15 - 0.03 * sin(temps + pixel.x)), 0.012) * step(0.5, clapot));
	if (bassin) {
		float rond = fract(ecart * 2.6 - temps * 0.8 + clapot * 0.25);
		ecume = max(ecume, step(rond, 0.17) * step(ecart, 1.1) * step(0.5, clapot + 0.12 - ecart * 0.1));
		ecume = max(ecume, step(length((pixel - source) * vec2(0.55, 1.0)), 0.2 + clapot * 0.22));
	}
	eau = mix(eau, flots[4].rgb, ecume * 0.85);

	if (gel > 0.0) {
		float prise = bruit(pixel * vec2(0.34, 0.6) + 5.0) * 0.7 + bruit(pixel * 1.3) * 0.3 + (0.42 - large) * 0.55;
		if (prise > 1.0 - gel * 0.58) {
			float veine = abs(bruit(pixel * vec2(0.8, 1.3) + 2.0) - 0.5);
			float fine = abs(bruit(pixel * vec2(1.9, 2.7) + 8.0) - 0.5);
			vec3 glace = mix(flots[2].rgb, flots[3].rgb, step(0.47, bruit(pixel * vec2(0.5, 1.4) + 11.0)));
			glace = mix(glace, flots[4].rgb, step(veine, 0.014) * 0.9 + step(fine, 0.009) * 0.45);
			glace = mix(glace, vec3(0.94, 0.97, 1.0), step(0.56, bruit(pixel * vec2(0.7, 1.5) + 21.0)));
			// La tranche de la banquise se détache de l'eau noire.
			eau = mix(vec3(0.86, 0.95, 1.0), glace, step(1.03 - gel * 0.58, prise));
			eclat = step(0.72, fine + veine);
		}
	}
	if (flottants.a > 0.0) {
		vec2 maille = (pixel - derive * 0.8) * vec2(1.5, 2.4);
		vec2 tirage = hasard(floor(maille) + 3.0);
		vec2 place = (fract(maille) - 0.3 - tirage * 0.4) / vec2(1.5, 2.4);
		float presence = step(0.72, tirage.x) * step(abs(place.x) + abs(place.y) * 1.3, 0.075) * step(0.06, large);
		eau = mix(eau, flottants.rgb * (0.8 + 0.35 * tirage.y), presence);
	}
	ALBEDO = eau;
	EMISSION = flots[4].rgb * eclat * 0.45;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
