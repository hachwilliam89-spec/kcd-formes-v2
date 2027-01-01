shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
#include "res://ui/home/panorama/accueil.gdshaderinc"
// Bas des cascades : l'eau se défait avant de toucher les terres.

uniform float temps;

void fragment() {
	vec2 maille = floor(UV * vec2(10.0, 50.0));
	float eau = bruit(vec2(maille.x * 1.3, maille.y * 0.3 - temps * 6.0));
	float bords = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	ALBEDO = afficher(mix(vec3(0.45, 0.62, 0.9), vec3(0.95, 1.0, 1.05), step(0.55, eau)));
	ALPHA = smoothstep(1.0, 0.2, UV.y) * bords * (0.35 + 0.65 * eau) * 0.75;
}
