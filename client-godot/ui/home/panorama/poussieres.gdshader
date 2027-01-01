shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
// Pétales, sable, feuilles, neige et braises. Chaque point tourne en boucle dans son volume.

uniform vec3 origine;
uniform vec3 volume;
uniform vec3 chute;
uniform float houle;
uniform float grosseur;
uniform float hauteur_ecran = 720.0;
uniform float eclat = 1.0;
uniform float temps;
varying float visible;

void vertex() {
	float hasard = UV.x;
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
	ALBEDO = COLOR.rgb * eclat;
	ALPHA = visible;
}
