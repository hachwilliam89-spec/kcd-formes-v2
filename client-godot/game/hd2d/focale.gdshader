shader_type canvas_item;
// Finition de l'image : flou de maquette hors du plateau, rais de lumière, vignette.
// Le moteur de rendu du web n'a pas de profondeur de champ. Ce flou suit donc la
// hauteur à l'écran, ce qui laisse toujours les cases jouables nettes.

uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear;
uniform float haut_net = 0.14;
uniform float bas_net = 0.94;
uniform float flou = 5.0;
uniform vec4 rais : source_color = vec4(1.0, 0.82, 0.5, 1.0);
uniform float force_rais = 0.10;
uniform vec3 ombres = vec3(0.96, 0.95, 1.06);
uniform vec3 clartes = vec3(1.05, 1.0, 0.93);

/** Air qui tremble au-dessus du sable, loin derrière le plateau seulement. */
uniform float chaleur = 0.0;

const int PAS = 20;

void fragment() {
	float ecart = max(haut_net - SCREEN_UV.y, 0.0) / max(haut_net, 0.01)
		+ max(SCREEN_UV.y - bas_net, 0.0) / max(1.0 - bas_net, 0.01);
	float rayon = flou * smoothstep(0.0, 1.0, ecart) * (1.0 / SCREEN_PIXEL_SIZE.y) / 1080.0;
	float lointain = smoothstep(0.24, 0.05, SCREEN_UV.y) * chaleur;
	vec2 tremblement = vec2(sin(SCREEN_UV.y * 190.0 - TIME * 3.1), sin(SCREEN_UV.x * 60.0 + TIME * 2.2) * 0.5) * lointain;
	vec3 image = texture(ecran, SCREEN_UV + tremblement).rgb;
	if (rayon > 0.4) {
		float poids = 1.0;
		for (int i = 0; i < PAS; i++) {
			float angle = float(i) * 2.39996;
			vec2 pas = vec2(cos(angle), sin(angle)) * sqrt((float(i) + 0.5) / float(PAS)) * rayon * 2.0;
			vec3 voisin = texture(ecran, SCREEN_UV + pas * SCREEN_PIXEL_SIZE).rgb;
			// Les points clairs s'étalent davantage, comme dans un objectif.
			float clair = 1.0 + 2.0 * smoothstep(0.6, 1.0, max(voisin.r, voisin.g));
			image += voisin * clair;
			poids += clair;
		}
		image /= poids;
	}
	float diagonale = SCREEN_UV.x * 1.5 + SCREEN_UV.y * 0.9;
	float faisceau = sin(diagonale * 13.0 + TIME * 0.10) * sin(diagonale * 29.0 - TIME * 0.07);
	float descente = smoothstep(1.0, 0.0, SCREEN_UV.y) * smoothstep(1.15, 0.1, SCREEN_UV.x);
	image += rais.rgb * force_rais * smoothstep(0.05, 0.9, faisceau) * descente;
	float valeur = dot(image, vec3(0.299, 0.587, 0.114));
	image *= mix(ombres, clartes, smoothstep(0.1, 0.75, valeur));
	vec2 centre = (SCREEN_UV - 0.5) * vec2(1.0, 0.9);
	image *= 1.0 - 0.55 * smoothstep(0.32, 0.78, length(centre));
	COLOR = vec4(image, 1.0);
}
