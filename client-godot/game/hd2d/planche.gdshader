shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

#include "res://game/hd2d/planche.gdshaderinc"

/** Balancement au vent, en cases. Nul pour les unités et les bâtiments. */
uniform float vent = 0.0;
/** À 1, l'ombre des bâtiments n'assombrit plus le sprite vu à travers le château. */
uniform float au_jour = 0.0;

void vertex() {
	if (vent > 0.0) {
		// Le pied ne bouge pas. Une rafale traverse le plateau de gauche à droite.
		vec2 pied = MODEL_MATRIX[3].xz;
		float rafale = 0.6 + 0.4 * sin(TIME * 0.5 - pied.x * 0.3);
		float balancement = sin(TIME * 1.7 - pied.x * 0.7 + pied.y * 0.4) + 0.35 * sin(TIME * 4.3 + pied.x * 2.0);
		VERTEX.x += vent * rafale * balancement * VERTEX.y * VERTEX.y * sign(MODEL_MATRIX[0].x);
	}
	NORMAL = NORMALE_PLANCHE;
}

void fragment() {
	vec4 teinte = lire_planche(UV);
	ALBEDO = teinte.rgb * COLOR.rgb;
	ALPHA = teinte.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float valeur = max(teinte.r, max(teinte.g, teinte.b));
	EMISSION = teinte.rgb * eclat * smoothstep(0.72, 0.98, valeur);
}

void light() {
	float face = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float recue = LIGHT_IS_DIRECTIONAL ? mix(ATTENUATION, 1.0, au_jour) : ATTENUATION;
	DIFFUSE_LIGHT += mix(face, 1.0, souplesse) * recue * LIGHT_COLOR / PI;
}
