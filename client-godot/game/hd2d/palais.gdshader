shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://game/hd2d/planche.gdshaderinc"
// Château qui s'efface autour de ce qu'il cache : un ennemi ou la case visée.
// Le reste du bâtiment garde sa pleine couleur.

const int FOYERS_MAX = 8;
/** Par foyer : position dans le plan du château, puis rayon, en cases. */
uniform vec3 foyers[FOYERS_MAX];
uniform int nombre = 0;
/** Écrasement vertical du château vu de haut. */
uniform float tassement = 0.643;
uniform float fond = 0.2;

varying vec2 lieu;

void vertex() {
	NORMAL = NORMALE_PLANCHE;
	lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xy;
}

void fragment() {
	vec4 teinte = lire_planche(UV);
	float presence = 1.0;
	for (int i = 0; i < nombre; i++) {
		float ecart = length((lieu - foyers[i].xy) * vec2(1.0, tassement));
		presence = min(presence, smoothstep(foyers[i].z * 0.62, foyers[i].z, ecart));
	}
	ALBEDO = teinte.rgb * COLOR.rgb;
	ALPHA = step(0.5, teinte.a) * mix(fond, 1.0, presence);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float face = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += mix(face, 1.0, souplesse) * ATTENUATION * LIGHT_COLOR / PI;
}
