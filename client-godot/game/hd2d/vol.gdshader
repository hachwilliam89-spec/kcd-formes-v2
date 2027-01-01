shader_type spatial;
render_mode cull_disabled, unshaded;
#include "res://game/hd2d/nature.gdshaderinc"
// Oiseaux, papillons et feuilles du tourbillon. INSTANCE_CUSTOM.x décale le battement.

uniform sampler2D planche : source_color, filter_nearest, repeat_disable;
uniform float poses = 1.0;
uniform float battements = 5.0;

void vertex() {
	// La moitié du cycle en vol plané, pour ne pas battre comme un métronome.
	float cycle = TIME * allure * battements + INSTANCE_CUSTOM.x * 20.0;
	float pose = floor(mod(cycle, poses)) * step(0.0, sin(cycle * 0.21) + INSTANCE_CUSTOM.y);
	UV.x = (UV.x + pose) / poses;
}

void fragment() {
	vec4 teinte = texture(planche, UV);
	ALBEDO = teinte.rgb * COLOR.rgb;
	ALPHA = teinte.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
