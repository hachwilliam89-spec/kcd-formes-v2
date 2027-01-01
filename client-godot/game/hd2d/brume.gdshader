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
	// Les couches hautes se soulèvent par vagues, le voile bas épouse le sol.
	VERTEX.y += nappe * 0.065 * sin(UV.x * 0.72 + UV.y * 1.4 - TIME * allure * 0.76);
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
	float filet = bruit(point * vec2(0.52, 2.8) + derive * 1.7 + volute * 1.6);
	vec2 ondule = point + vec2(volute - 0.5, filet - 0.5) * 0.72;
	float presence = mix(texture(masque_precedent, ondule / taille).r, texture(masque, ondule / taille).r, passage);
	float seuil = 0.36 + nappe * 0.045;
	float matiere = smoothstep(seuil, seuil + 0.24, volute) * 0.7 + 0.3;
	float ourlet = smoothstep(0.51, 0.68, filet) * smoothstep(0.32, 0.60, volute);
	float corps = smoothstep(0.06, 0.85, presence) * (matiere * 0.83 + ourlet * 0.36);
	// Des paliers plutôt qu'un fondu : la nappe garde le dessin du pixel art.
	corps = floor(corps * 7.0 + 0.5) / 7.0;
	vec3 ombre = mix(vec3(0.28, 0.24, 0.41), vec3(0.66, 0.65, 0.81), nappe * 0.5);
	ALBEDO = mix(ombre, vec3(1.0, 0.91, 0.79), smoothstep(0.42, 0.73, volute + ourlet * 0.22));
	ALPHA = corps * 0.48;
}
