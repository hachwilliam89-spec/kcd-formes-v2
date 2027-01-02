shader_type spatial;
#include "res://game/hd2d/nature.gdshaderinc"
// Parois : la roche du duché, l'herbe ou la neige qui déborde du replat, et le pied
// dans l'ombre où le talus s'élargit.

uniform sampler2D motif : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sol : source_color, filter_nearest, repeat_disable;
uniform vec2 origine;
const float PEINTURE = 24.0;
const vec2 TUILE = vec2(192.0, 96.0);

varying vec3 lieu;
varying vec3 face;

void vertex() {
	lieu = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = NORMAL;
}

void fragment() {
	float chute = (1.0 - COLOR.a) * 8.0;
	float pied = COLOR.r * 8.0 - chute;
	// Les parois de côté sont lues le long de la profondeur, les autres le long de la largeur.
	float long = abs(face.z) > abs(face.x) * 0.8 ? lieu.x : lieu.z + 0.37;
	vec2 point = vec2(long, -lieu.y * 1.25) * PEINTURE;
	vec2 joint = floor(point + 0.5);
	vec2 net = joint + clamp((point - joint) / max(fwidth(point), vec2(0.0001)), -0.5, 0.5);
	vec3 roche = textureGrad(motif, net / TUILE, dFdx(point) / TUILE, dFdy(point) / TUILE).rgb;

	float fil = floor(long * PEINTURE) / PEINTURE;
	float palier = floor(chute * PEINTURE) / PEINTURE;
	float frange = 0.06 + 0.36 * max(0.0, bruit(vec2(fil * 2.3, 0.37)) - 0.3) + 0.05 * hasard(vec2(fil * 24.0, 3.0)).x;
	vec2 bord = (floor((lieu.xz - face.xz * (0.1 + chute * 1.3) - origine) * PEINTURE) + 0.5) / vec2(textureSize(sol, 0));
	vec3 couverture = texture(sol, bord).rgb;
	roche *= mix(0.55, 1.0, step(frange + 0.07, palier));
	roche *= mix(0.62, 1.0, smoothstep(0.0, 0.5, pied));
	roche = mix(roche, couverture * mix(0.8, 1.0, step(palier, frange * 0.55)), step(palier, frange));
	ALBEDO = roche;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
