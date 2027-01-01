shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
#include "res://ui/home/panorama/accueil.gdshaderinc"

uniform sampler2D dessin : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float eclat = 1.0;

void fragment() {
	vec4 trait = pixel_net(dessin, UV);
	ALBEDO = afficher(trait.rgb * TEINTE * eclat);
	ALPHA = trait.a;
}
