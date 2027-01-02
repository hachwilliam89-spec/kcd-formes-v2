shader_type spatial;
render_mode blend_mix, depth_draw_never, unshaded, shadows_disabled;
#include "res://game/hd2d/nature.gdshaderinc"
// Ombre de contact sous les arbres, les rochers et les maisons : une tache en deux tons.

varying vec2 monde;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float rayon = length((UV - 0.5) * 2.0) + (bruit(en_pixels(monde) * 3.0) - 0.5) * 0.5;
	ALBEDO = vec3(0.07, 0.04, 0.13);
	ALPHA = 0.24 * step(rayon, 0.92) + 0.2 * step(rayon, 0.58);
}
