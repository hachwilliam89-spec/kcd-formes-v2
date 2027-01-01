// Lecture et lumière communes aux sprites debout.

uniform sampler2D planche : source_color, filter_linear, repeat_disable;
uniform float eclat = 0.0;
/** Part de lumière reçue même à contre-jour, pour garder les silhouettes lisibles. */
uniform float souplesse = 0.45;

// Une planche n'a pas de volume. Sa normale vise le ciel et la caméra.
const vec3 NORMALE_PLANCHE = vec3(0.0, 0.5425, 0.8384);

/** Bords nets à toute échelle, sans pixels qui grossissent par endroits. */
vec4 lire_planche(vec2 repere) {
	vec2 taille = vec2(textureSize(planche, 0));
	vec2 point = repere * taille;
	vec2 joint = floor(point + 0.5);
	point = joint + clamp((point - joint) / max(fwidth(point), vec2(0.0001)), -0.5, 0.5);
	return texture(planche, point / taille);
}
