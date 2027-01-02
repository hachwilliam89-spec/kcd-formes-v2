shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Gouffre au sol sous les arrivées : le dessin des portails, couché sur la voie.
// Le temps vient du jeu et non de TIME, pour que la pause fige la spirale.

uniform vec4 teinte : source_color = vec4(1.0);
uniform vec4 nuit : source_color = vec4(0.13, 0.06, 0.2, 1.0);
/** De 0 (fermé) à 1 (grand ouvert). */
uniform float ouverture = 0.0;
uniform float tour = 0.0;
/** Pixels du dessin sur toute la largeur, au grain des sprites. */
uniform float grain = 76.0;

/** Même avance que les unités : le rebord d'une terrasse ne rogne pas le gouffre. */
uniform float avance = 0.0;

void vertex() {
	vec4 vue = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 devant = PROJECTION_MATRIX * (vue + vec4(0.0, 0.0, avance, 0.0));
	POSITION = PROJECTION_MATRIX * vue;
	POSITION.z = devant.z / devant.w * POSITION.w;
}

void fragment() {
	vec2 point = (floor(UV * grain) + 0.5) / grain * 2.0 - 1.0;
	float rayon = length(point) / max(ouverture, 0.001);
	float bras = sin(atan(point.y, point.x) * 3.0 + log(rayon + 0.12) * 4.6 - tour);
	// Le bord s'effiloche : seuls les bras lumineux dépassent du gouffre.
	if (rayon > 1.0 || (rayon > 0.76 && bras < (rayon - 0.76) * 3.4)) {
		discard;
	}
	vec3 couleur = mix(nuit.rgb, teinte.rgb * 0.62, step(-0.25, bras));
	couleur = mix(couleur, teinte.rgb, step(0.3, bras));
	couleur = mix(couleur, mix(teinte.rgb, vec3(1.0), 0.72), step(0.82, bras + (0.5 - rayon) * 0.35));
	ALBEDO = couleur;
}
