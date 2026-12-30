shader_type canvas_item;

uniform vec2 mouvement_ciel;
uniform vec2 mouvement_donjon;
uniform float saturation : hint_range(0.0, 1.0) = 1.0;
varying vec4 teinte_panorama;

void vertex() {
	teinte_panorama = COLOR;
}

void fragment() {
	vec4 fond = texture(TEXTURE, UV);
	// Les masques de kingdom.css isolent les nuages et le donjon. Les portes
	// et les routes restent ancrées à l’illustration et aux blasons de l’atlas.
	float nuages = smoothstep(0.03, 0.12, UV.y) * (1.0 - smoothstep(0.41, 0.51, UV.y));
	nuages *= smoothstep(0.0, 0.04, UV.x) * (1.0 - smoothstep(0.96, 1.0, UV.x));
	float donjon = 1.0 - smoothstep(0.9, 1.0,
		length((UV - vec2(0.5, 0.35)) / vec2(0.185, 0.264)));
	fond = mix(fond, texture(TEXTURE, clamp(UV - mouvement_ciel, vec2(0.0), vec2(1.0))), nuages);
	fond = mix(fond, texture(TEXTURE, clamp(UV - mouvement_donjon, vec2(0.0), vec2(1.0))), donjon);
	float gris = dot(fond.rgb, vec3(0.213, 0.715, 0.072));
	COLOR = vec4(mix(vec3(gris), fond.rgb, saturation), fond.a) * teinte_panorama;
}
