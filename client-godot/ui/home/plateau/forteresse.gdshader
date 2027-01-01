shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never;
#include "res://ui/home/panorama/accueil.gdshaderinc"
// Le château volant de l'accueil, au loin derrière les duchés.

uniform sampler2D dessin : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float temps;
uniform vec3 teinte;
uniform vec3 brume;
uniform float nuit;

void fragment() {
	vec4 trait = pixel_net(dessin, UV);
	vec3 image = trait.rgb;
	vec3 rendu = mix(image * teinte, (vec3(clarte(image)) * 0.2 + image * 0.8) * teinte * 0.8, nuit);
	float feu = smoothstep(0.55, 0.95, image.r) * smoothstep(0.22, 0.6, image.r - image.b) * smoothstep(0.12, 0.4, image.g);
	rendu += image * feu * (0.2 + nuit) * (0.88 + 0.12 * sin(temps * 5.0 + UV.x * 90.0));
	ALBEDO = afficher(mix(rendu, brume, 0.10 + 0.28 * smoothstep(0.55, 1.0, UV.y)));
	ALPHA = trait.a;
}
