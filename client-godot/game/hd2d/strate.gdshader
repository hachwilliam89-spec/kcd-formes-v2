shader_type spatial;
#include "res://game/hd2d/nature.gdshaderinc"
// Les bancs de roche gardent les teintes de chaque duché, avec les irrégularités
// et les cassures des petites dalles du plateau.
varying vec3 monde;
varying float dessus;

void vertex() {
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dessus = NORMAL.y;
}

void fragment() {
	vec2 plan = dessus > 0.5 ? monde.xz : vec2(monde.x + monde.z, monde.y);
	vec2 pixel = en_pixels(plan);
	float grain_fin = bruit(pixel * 3.6);
	float veine = bruit(pixel * vec2(1.7, 4.0));
	float teinte = 0.74 + floor(veine * 5.0) * 0.09 + step(0.64, grain_fin) * 0.22;
	if (dessus < 0.5) {
		teinte *= 0.74 + 0.26 * step(0.13, fract(pixel.y * 3.0 + grain_fin * 0.25));
	}
	vec2 bord = abs(fract(UV * vec2(3.0, 2.0)) - 0.5);
	teinte *= mix(1.0, 0.72, step(0.465, max(bord.x, bord.y)));
	ALBEDO = COLOR.rgb * teinte;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
