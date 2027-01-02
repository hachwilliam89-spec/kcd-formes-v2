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
