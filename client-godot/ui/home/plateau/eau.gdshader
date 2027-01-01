shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://ui/home/panorama/accueil.gdshaderinc"
// Rivières et chutes d'eau entre les duchés, en aplats de pixels.

uniform bool chute = false;
uniform float temps;
uniform vec3 teinte;
uniform float eclat;
varying vec3 lieu;

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 maille = chute
		? vec2(floor(lieu.x * 20.0) * 0.5, floor(lieu.y * 12.0) * 0.22 + temps * 2.6)
		: vec2(floor(lieu.x * 20.0) * 0.22, floor(lieu.z * 20.0) * 0.10 - temps * 0.9);
	float vague = bruit(maille * 1.5) + 0.5 * bruit(maille * 3.1 + 4.0);
	vec3 eau = mix(vec3(0.03, 0.16, 0.28), vec3(0.09, 0.36, 0.46), step(0.62, vague));
	eau = mix(eau, vec3(0.55, 0.85, 0.92), step(chute ? 0.86 : 1.12, vague));
	ALBEDO = afficher(eau * mix(vec3(1.15), teinte * 0.9, eclat));
	ALPHA = chute ? smoothstep(-8.5, -3.0, lieu.y) * 0.95 : 0.94;
}
