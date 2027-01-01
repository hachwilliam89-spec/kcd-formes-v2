shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://game/hd2d/nature.gdshaderinc"
// Brume d'automne : trois nappes superposées au ras du sol, chacune avec sa dérive.
// Les tours en émergent. La route n'en garde qu'un filet, pour lire les ennemis.

uniform sampler2D masque : filter_linear, repeat_disable;
uniform sampler2D masque_precedent : filter_linear, repeat_disable;
uniform float passage = 1.0;
uniform vec2 taille;

varying vec2 lieu;
varying flat float nappe;

void vertex() {
	lieu = UV;
	nappe = UV2.x;
}

void fragment() {
	// Presque tout le plateau est dégagé : inutile d'y calculer des volutes.
	if (max(texture(masque, lieu / taille).r, texture(masque_precedent, lieu / taille).r) < 0.01) {
		discard;
	}
	vec2 point = (floor(lieu * 12.0) + 0.5) / 12.0;
	float temps = TIME * allure;
	vec2 derive = vec2(temps * (0.10 + 0.05 * nappe), temps * 0.025) * (mod(nappe, 2.0) < 0.5 ? 1.0 : -1.0);
	float volute = bruit(point * vec2(0.3, 0.6) + derive + nappe * 2.7) * 0.68
		+ bruit(point * vec2(0.9, 1.6) + derive * 1.9) * 0.32;
	vec2 ondule = point + vec2(volute - 0.5, 0.0) * 0.5;
	float presence = mix(texture(masque_precedent, ondule / taille).r, texture(masque, ondule / taille).r, passage);
	float seuil = 0.36 + nappe * 0.045;
	float matiere = smoothstep(seuil, seuil + 0.24, volute) * 0.7 + 0.3;
	float corps = smoothstep(0.1, 0.75, presence) * matiere;
	// Des paliers plutôt qu'un fondu : la nappe garde le dessin du pixel art.
	corps = floor(corps * 7.0 + 0.5) / 7.0;
	ALBEDO = mix(vec3(0.62, 0.52, 0.60), vec3(0.95, 0.88, 0.80), smoothstep(0.38, 0.62, volute + nappe * 0.05));
	ALPHA = corps * 0.42;
}
