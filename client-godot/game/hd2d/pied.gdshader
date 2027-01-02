shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled;
#include "res://game/hd2d/nature.gdshaderinc"
// Pied du château fondu dans le terrain : la matière de la saison s'y amasse, bords
// irréguliers en pixels, puis une ombre de contact l'assombrit sous la façade.

uniform vec3 clair : source_color;
uniform vec3 sombre : source_color;
/** Demi-largeur du château et demi-taille de la tache, en cases. */
uniform float demi_facade;
uniform vec2 demi_tache;
/** 0 : nappe continue, 1 : éclats dispersés comme des feuilles tombées. */
uniform float dispersion = 0.0;
/** Petites fleurs semées dans la matière. Alpha nul : aucune. */
uniform vec4 semis : source_color = vec4(0.0);

varying vec2 lieu;
varying vec2 monde;

void vertex() {
	lieu = VERTEX.xz;
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 place = en_pixels(lieu);
	vec2 point = en_pixels(monde);
	vec2 rayon = place / demi_tache;
	float bord = 1.0 - length(vec2(pow(abs(rayon.x), 3.0), rayon.y));
	float motif = bruit(point * 2.6) * 0.6 + bruit(point * 7.0) * 0.4;
	float eclat = hasard(floor(monde * PIXELS_PAR_CASE * 0.5)).x;
	float amas = smoothstep(0.0, 0.7, bord);
	float nappe = step(0.78, amas + motif * 0.8);
	float feuilles = step(eclat, amas * 0.75);
	float matiere = mix(nappe, feuilles, dispersion) * step(0.0, bord);

	vec2 ecart = vec2(max(abs(place.x) - demi_facade + 0.25, 0.0), max(abs(place.y + 0.05) - 0.1, 0.0));
	float ombre = 0.62 * (1.0 - smoothstep(0.0, 0.5, length(ecart * vec2(1.3, 1.0))));
	// Trois tons tramés plutôt qu'un dégradé en colonnes.
	ombre = floor(ombre / 0.62 * 3.0 + hasard(floor(monde * PIXELS_PAR_CASE)).x * 0.9) / 3.0 * 0.62;

	vec3 teinte = mix(sombre, clair, step(0.5, mix(motif, hasard(floor(monde * PIXELS_PAR_CASE * 0.5) + 7.0).x, max(dispersion, 0.35))));
	teinte = mix(teinte, semis.rgb, step(0.95, eclat) * semis.a);
	float presence = max(matiere, ombre);
	ALBEDO = mix(vec3(0.05, 0.03, 0.09), teinte, matiere * (1.0 - ombre) / max(presence, 0.001));
	ALPHA = presence;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
