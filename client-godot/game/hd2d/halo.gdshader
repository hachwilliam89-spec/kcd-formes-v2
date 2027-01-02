shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, shadows_disabled, fog_disabled;
#include "res://game/hd2d/nature.gdshaderinc"
// Halo au sol d'une flamme, d'une lanterne ou d'un cristal : trois anneaux qui vacillent.

varying vec2 monde;
varying flat float phase;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	phase = MODEL_MATRIX[3].x * 2.1 + MODEL_MATRIX[3].z;
}

void fragment() {
	float vacille = 0.05 * sin(heure(12.0) * 7.0 + phase) + 0.03 * sin(heure(12.0) * 17.0 + phase * 2.0);
	float rayon = length((UV - 0.5) * vec2(2.0, 2.0)) + vacille;
	float lueur = clamp(1.0 - rayon, 0.0, 1.0);
	float trame = (bruit(en_pixels(monde) * 5.0) - 0.5) * 0.14;
	ALBEDO = COLOR.rgb * (floor((lueur * lueur + trame * lueur) * 7.0 + 0.5) / 7.0) * 0.42;
}
