shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
#include "res://ui/home/panorama/relief.gdshaderinc"
// Troupes, portails et salves, dessinés à plat puis posés sur le même relief que les terres.

uniform sampler2D calque : filter_linear, repeat_disable;
varying vec2 point;

void vertex() {
	point = point_du_panorama(UV);
	VERTEX = poser(point);
}

void fragment() {
	vec2 uv = point / TAILLE;
	if (min(uv.x, uv.y) < 0.0 || max(uv.x, uv.y) > 1.0) {
		discard;
	}
	// Une vue transparente contient des couleurs déjà multipliées par leur opacité.
	vec4 trait = texture(calque, uv);
	vec3 couleur = lineaire(trait.rgb / max(trait.a, 0.001));
	float feu = smoothstep(0.6, 1.0, couleur.r);
	ALBEDO = afficher(couleur * mix(TEINTE, vec3(1.6), feu));
	ALPHA = trait.a;
}
