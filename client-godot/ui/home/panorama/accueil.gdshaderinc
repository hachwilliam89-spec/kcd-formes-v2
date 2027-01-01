// Repère commun aux plans du panorama. Les positions sont en pixels de l'illustration.
const vec2 TAILLE = vec2(1672.0, 941.0);
const vec2 CENTRE = vec2(836.0, 470.0);
const float FOCALE = 1290.0;
// Lumière du soir de l'accueil : une pointe de nuit allume les feux et les fenêtres.
const vec3 TEINTE = vec3(1.0, 0.888, 0.76);
const float NUIT = 0.12;

// En rendu Compatibility, les images et le résultat restent en sRGB. Les lumières
// s'additionnent en valeurs linéaires, sinon le soir écrase les ombres.
vec3 lineaire(vec3 couleur) {
	return pow(couleur, vec3(2.2));
}

vec3 afficher(vec3 lumiere) {
	return pow(max(lumiere, vec3(0.0)), vec3(1.0 / 2.2));
}

float hasard(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float bruit(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hasard(i), hasard(i + vec2(1.0, 0.0)), f.x),
		mix(hasard(i + vec2(0.0, 1.0)), hasard(i + vec2(1.0, 1.0)), f.x), f.y);
}

float nuee(vec2 p) {
	float somme = 0.0;
	float poids = 0.5;
	for (int i = 0; i < 4; i++) {
		somme += poids * bruit(p);
		p = p * 2.03 + 7.1;
		poids *= 0.5;
	}
	return somme;
}

float clarte(vec3 couleur) {
	return dot(couleur, vec3(0.3, 0.6, 0.1));
}

// Couleur linéaire, aux bords nets à toutes les tailles et sans pixels de largeur inégale.
vec4 pixel_net(sampler2D image, vec2 uv) {
	vec2 dimensions = vec2(textureSize(image, 0));
	vec2 point = uv * dimensions;
	vec2 jointure = floor(point + 0.5);
	vec2 net = jointure + clamp((point - jointure) / max(fwidth(point), vec2(0.0001)), -0.5, 0.5);
	vec4 trait = textureGrad(image, net / dimensions, dFdx(uv), dFdy(uv));
	return vec4(lineaire(trait.rgb), trait.a);
}
