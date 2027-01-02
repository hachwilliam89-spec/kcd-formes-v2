shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D planche : source_color, filter_linear, repeat_disable;
uniform float eclat = 0.0;
uniform float pulsation = 0.0;
/** Part de lumière reçue même à contre-jour, pour garder les silhouettes lisibles. */
uniform float souplesse = 0.45;

/** Balancement au vent, en cases. Nul pour les unités et les bâtiments. */
uniform float vent = 0.0;

/** Avance vers la caméra, en cases, pour la seule profondeur : le dessin ne bouge pas.
 *  Une unité qui longe une terrasse n'a ainsi jamais les jambes coupées par son rebord. */
uniform float avance = 0.0;

/** Épaisseur du contour sombre, en pixels du dessin. Nulle pour le décor. */
uniform float contour = 0.0;
/** Taille d'une image de la planche : le contour ne lit jamais l'image voisine. */
uniform vec2 cadre = vec2(1.0);
const vec3 ENCRE = vec3(0.012, 0.008, 0.022);

float silhouette(vec2 pixel, vec2 debut, vec2 taille) {
	vec2 dedans = step(debut, pixel) * step(pixel, debut + cadre - 0.5);
	return textureLod(planche, pixel / taille, 0.0).a * dedans.x * dedans.y;
}

/** Un point vide au bord du dessin appartient au contour. */
bool est_contour(vec2 point, vec2 debut, vec2 taille) {
	vec2 pas = vec2(contour, 0.0);
	float voisins = max(
		max(silhouette(point + pas.xy, debut, taille), silhouette(point - pas.xy, debut, taille)),
		max(silhouette(point + pas.yx, debut, taille), silhouette(point - pas.yx, debut, taille)));
	if (voisins < 0.5) {
		return false;
	}
	// Un pixel perdu hors du dessin n'a pas de voisin : cerné, il deviendrait une tache.
	float appuis = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 ecart = vec2(float(i % 3 - 1), float(i / 3 - 1)) * contour;
		appuis += step(0.5, silhouette(point + ecart, debut, taille));
	}
	return appuis > 1.5;
}

void vertex() {
	if (vent > 0.0) {
		// Le pied ne bouge pas. Une rafale traverse le plateau de gauche à droite.
		vec2 pied = MODEL_MATRIX[3].xz;
		float rafale = 0.6 + 0.4 * sin(TIME * 0.5 - pied.x * 0.3);
		float balancement = sin(TIME * 1.7 - pied.x * 0.7 + pied.y * 0.4) + 0.35 * sin(TIME * 4.3 + pied.x * 2.0);
		VERTEX.x += vent * rafale * balancement * VERTEX.y * VERTEX.y * sign(MODEL_MATRIX[0].x);
	}
	// Une planche n'a pas de volume. Sa normale vise le ciel et la caméra.
	NORMAL = normalize(vec3(0.0, 0.55, 0.85));
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (avance > 0.0 && !IN_SHADOW_PASS) {
		vec4 devant = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, avance, 0.0));
		POSITION.z = devant.z / devant.w * POSITION.w;
	}
}

void fragment() {
	// Bords nets à toute échelle, sans pixels qui grossissent par endroits.
	vec2 taille = vec2(textureSize(planche, 0));
	vec2 point = UV * taille;
	vec2 joint = floor(point + 0.5);
	point = joint + clamp((point - joint) / max(fwidth(point), vec2(0.0001)), -0.5, 0.5);
	vec4 teinte = texture(planche, point / taille);
	if (contour > 0.0 && teinte.a < 0.5 && est_contour(point, floor(UV * taille / cadre) * cadre, taille)) {
		teinte = vec4(ENCRE, 1.0);
	}
	ALBEDO = teinte.rgb * COLOR.rgb;
	ALPHA = teinte.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float valeur = max(teinte.r, max(teinte.g, teinte.b));
	float feu = eclat;
	if (pulsation > 0.0) {
		feu += pulsation * (0.5 + 0.5 * sin(TIME * 1.7 + MODEL_MATRIX[3].x));
	}
	EMISSION = teinte.rgb * feu * smoothstep(0.72, 0.98, valeur);
}

void light() {
	float face = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += mix(face, 1.0, souplesse) * ATTENUATION * LIGHT_COLOR / PI;
}
