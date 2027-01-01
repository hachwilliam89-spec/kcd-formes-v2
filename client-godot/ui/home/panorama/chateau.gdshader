shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
#include "res://ui/home/panorama/accueil.gdshaderinc"

uniform sampler2D dessin : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float temps;
// Place du château dans l'illustration, pour retrouver ses cascades.
uniform vec2 coin = vec2(600.0, 112.0);
uniform vec2 taille = vec2(476.0, 440.0);

void fragment() {
	vec4 trait = pixel_net(dessin, UV);
	vec3 image = trait.rgb;
	vec3 soir = (vec3(clarte(image)) * 0.2 + image * 0.8) * 0.75;
	vec3 rendu = mix(image, soir, NUIT) * TEINTE;
	float feu = smoothstep(0.55, 0.95, image.r) * smoothstep(0.22, 0.6, image.r - image.b) * smoothstep(0.12, 0.4, image.g);
	rendu += image * feu * (0.22 + 0.9 * NUIT) * (0.88 + 0.12 * sin(temps * 5.0 + UV.x * 90.0));
	// L'eau des deux cascades coule.
	vec2 point = coin + UV * taille;
	float chute = step(715.0, point.x) * step(point.x, 732.0) + step(945.0, point.x) * step(point.x, 962.0);
	chute *= step(380.0, point.y) * step(0.2, image.b) * step(-0.1, image.b - image.r);
	float ecume = step(0.62, bruit(vec2(floor(point.x / 2.0) * 1.7, floor(point.y / 3.0) * 0.35 - temps * 6.0)));
	ALBEDO = afficher(rendu + chute * ecume * vec3(0.28, 0.39, 0.47));
	ALPHA = trait.a;
}
