// Pétales, sable, feuilles, neige et braises. Chaque point tourne en boucle dans son volume.

uniform vec3 origine;
uniform vec3 volume;
uniform vec3 chute;
uniform float houle;
uniform float grosseur;
uniform float hauteur_ecran = 720.0;
uniform float eclat = 1.0;
uniform float temps;
// 0 : pixel carré ; 1 : pétale ou feuille qui tournoie ; 2 : flocon ou lueur ronde.
uniform int forme = 0;
varying float visible;
varying float tour;

void vertex() {
	float hasard = UV.x;
	tour = temps * (0.9 + 1.6 * hasard) + hasard * 60.0;
	vec3 place = fract(VERTEX + temps * chute * (0.6 + 0.8 * hasard) / volume);
	visible = smoothstep(0.0, 0.12, place.y) * smoothstep(1.0, 0.85, place.y)
		* (0.55 + 0.45 * sin(temps * (2.0 + 3.0 * hasard) + hasard * 40.0));
	vec3 lieu = origine + place * volume;
	lieu.x += sin(temps * (0.7 + hasard) + hasard * 30.0) * houle;
	lieu.z += cos(temps * (0.5 + hasard) + hasard * 20.0) * houle * 0.6;
	VERTEX = lieu;
	float recul = -(MODELVIEW_MATRIX * vec4(lieu, 1.0)).z;
	POINT_SIZE = clamp(grosseur * (0.6 + 0.8 * hasard) * hauteur_ecran * 1.2 / recul, 1.5, hauteur_ecran * 0.013);
}

void fragment() {
	float opacite = visible;
	float relief = 1.0;
	// Dessin en gros pixels, comme l'illustration.
	vec2 point = (floor(POINT_COORD * 7.0) + 0.5) / 7.0 - 0.5;
	if (forme == 1) {
		vec2 axe = vec2(cos(tour), sin(tour));
		point = vec2(dot(point, axe), dot(point, vec2(-axe.y, axe.x)));
		// Il se présente tantôt à plat, tantôt par la tranche.
		point.y /= mix(0.6, 1.0, abs(cos(tour * 1.7)));
		opacite *= step(length(point * vec2(1.0, 1.7)), 0.47);
		relief = mix(0.72, 1.12, step(0.0, point.y));
	} else if (forme == 2) {
		opacite *= smoothstep(0.52, 0.12, length(point));
	}
	ALBEDO = COLOR.rgb * eclat * relief;
	ALPHA = opacite;
}
