shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://ui/home/panorama/relief.gdshaderinc"

uniform sampler2D dessin : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float temps;
varying vec2 point;

void vertex() {
	point = point_du_panorama(UV);
	VERTEX = poser(point);
}

void fragment() {
	// Au-delà du cadre, le paysage continue en miroir.
	vec2 lieu = vec2(TAILLE.x - abs(TAILLE.x - abs(point.x)), max(point.y, 1.0));
	vec3 image = pixel_net(dessin, lieu / TAILLE).rgb;
	float lumiere = clarte(image);
	float ciel = 1.0 - smoothstep(470.0, 530.0, point.y);
	// Le soir assombrit le ciel plus que les terres, et laisse sortir les étoiles.
	vec3 soir = (vec3(lumiere) * 0.25 + image * 0.75) * mix(1.05, 0.5, ciel);
	vec3 rendu = mix(image, soir, NUIT) * TEINTE;
	vec2 maille = floor(point / 3.0);
	float etoile = step(0.9975, hasard(maille)) * (0.5 + 0.5 * sin(temps * 2.0 + hasard(maille + 3.0) * 40.0));
	rendu += vec3(0.8, 0.9, 1.2) * etoile * ciel * NUIT * smoothstep(0.25, 0.02, lumiere);
	// Les portails gardent leur lumière.
	float violet = smoothstep(0.25, 0.6, min(image.r, image.b) - image.g);
	rendu += image * violet * (1.1 + 1.5 * NUIT) * (0.8 + 0.2 * sin(temps * 3.0 + point.x * 0.01));
	// Reflets sur les rivières.
	float eau = smoothstep(0.02, 0.12, image.b - image.r) * step(690.0, point.y) * step(390.0, point.x)
		* step(point.x, 1420.0) * (1.0 - step(1000.0, point.x) * step(point.x, 1280.0));
	float reflet = step(0.84, bruit(vec2(floor(point.x / 3.0) * 0.34 + temps * 0.5,
		floor(point.y / 2.0) * 0.9 - temps * 0.25)));
	ALBEDO = afficher(rendu + eau * reflet * vec3(1.0, 0.9, 0.72) * 0.36);
}
