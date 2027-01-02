class_name SaisonHd
extends RefCounted
## Présentation de chaque carte en 2D HD : noms, lumière du jour et du crépuscule, grains
## portés par le vent et paysage autour du plateau. Aucune règle de jeu ici.

## Lumière : `soleil` et sa `force`, `hauteur` en degrés, `ciel` pour les ombres et son
## `ambiance`, `brume` du fond, `rais` pour l'intensité des rayons.
## `recul_palais` : cases entre la case du château et son image, vers la droite. Le tracé
## et les cases restent ceux du serveur, seul le dessin dégage la voie.
## `pied_palais` : matière du terrain amassée au pied du château, en nappe ou dispersée, et son
## `debord` de chaque côté, en cases.
## `chute` : pied de la chute d'eau, en cases, hors de la grille. `eau` : du profond à l'écume, prise
## par le `gel`, et ce que porte le courant (`flottants`).
## Vie : ombres des `nuages`, `souffle` au ras du sol, air qui tremble (`chaleur`), `fumee`,
## `vegetation` semée hors des emplacements et `vols` (voir VolsHd).
## Grains : `chute` et `derive` en cases par seconde, `taille` en cases.
const FICHES: Dictionary = {
	"desert": {
		"chute": Vector2(14.0, -1.45),
		"eau": {"gel": 0.0, "flottants": Color(0, 0, 0, 0),
			"flots": [Color("12506b"), Color("1b7f8a"), Color("3fb0a2"), Color("8cdcc0"), Color("f2fff0")]},
		"palais": "Palais de Solkar", "gardien": "Dragon solaire", "largeur_palais": 3.0, "recul_palais": 0.0, "arbres_au_loin": 0.14,
		"pied_palais": {"clair": Color("eddab2"), "sombre": Color("cbaa7b"), "dispersion": 0.0, "debord": 0.45},
		"jour": {"soleil": Color("ffe9c9"), "force": 0.74, "hauteur": -46.0, "ciel": Color("aab6f0"), "ambiance": 0.36,
			"brume": Color("e9b98a"), "rais": 0.06},
		"crepuscule": {"soleil": Color("ff8f5a"), "force": 0.62, "hauteur": -26.0, "ciel": Color("6a70c8"), "ambiance": 0.42,
			"brume": Color("5d4470"), "rais": 0.05},
		"grains": {"nombre": 140, "couleurs": [Color(1, 0.88, 0.62, 0.55)], "taille": 0.035, "chute": -0.05, "derive": 0.6},
		"vie": {"nuages": 0.0, "souffle": 0.3, "couleur_souffle": Color("ffe3a6"), "chaleur": 0.0016, "fumee": Color("e8d3b0"),
			"vegetation": {"dessins": [MotifsVie.TOUFFE, MotifsVie.CACTUS, MotifsVie.BUISSON],
				"palette": {"a": Color("d9b765"), "b": Color("a98443"), "c": Color("6d4f2c"), "d": Color("f0708a")}},
			"vols": [
				{"allure": "ronde", "dessin": MotifsVie.OISEAU, "palette": {"a": Color("5b3a33"), "b": Color("33232b")}, "poses": 2,
					"nombre": 3, "echelle": 1.25, "battements": 1.6},
				{"allure": "tourbillon", "dessin": MotifsVie.ROND, "palette": {"a": Color("f6d796")}, "nombre": 70, "echelle": 0.16,
					"periode": 21.0}]},
	},
	"spring": {
		"chute": Vector2(10.4, -1.45),
		"eau": {"gel": 0.0, "flottants": Color("ffb9cb"),
			"flots": [Color("123f72"), Color("1f6a9c"), Color("3e9fc0"), Color("8fd6e2"), Color("f4ffff")]},
		"palais": "Palais de Valfleur", "gardien": "Titan des Racines", "largeur_palais": 3.0, "arbres_au_loin": 0.3,
		"pied_palais": {"clair": Color("66a24f"), "sombre": Color("478649"), "dispersion": 0.0, "debord": 0.0,
			"semis": Color("ffc4d4")},
		"jour": {"soleil": Color("fff0cf"), "force": 0.84, "hauteur": -50.0, "ciel": Color("a9c4f2"), "ambiance": 0.4,
			"brume": Color("b9d8c4"), "rais": 0.07},
		"crepuscule": {"soleil": Color("ff9c86"), "force": 0.58, "hauteur": -28.0, "ciel": Color("7278c8"), "ambiance": 0.46,
			"brume": Color("6a5488"), "rais": 0.05},
		"grains": {"nombre": 130, "couleurs": [Color("ffd3dc"), Color("f7a3b4")], "taille": 0.085, "chute": 0.42, "derive": 0.5},
		"vie": {"nuages": 0.2, "souffle": 0.0, "couleur_souffle": Color.WHITE, "chaleur": 0.0, "fumee": Color("eef0ea"),
			"vegetation": {"dessins": [MotifsVie.TOUFFE, MotifsVie.FLEURS, MotifsVie.BUISSON],
				"palette": {"a": Color("a5d65c"), "b": Color("5da345"), "c": Color("2f6b3d"), "d": Color("fff3f6"), "e": Color("ffcf4a")}},
			"vols": [
				{"allure": "passage", "dessin": MotifsVie.OISEAU, "palette": {"a": Color("f2f4f6"), "b": Color("4a5f8a")}, "poses": 2,
					"nombre": 5, "echelle": 0.85, "battements": 7.0, "periode": 24.0},
				{"allure": "papillon", "dessin": MotifsVie.PAPILLON, "palette": {"a": Color.WHITE, "b": Color("3a2c3c")}, "poses": 2,
					"nombre": 9, "echelle": 1.0, "battements": 8.0, "couleurs": [Color("ffd84f"), Color("8fd0ff"), Color("ffffff")]}]},
	},
	"autumn": {
		"chute": Vector2(13.0, -1.45),
		"eau": {"gel": 0.0, "flottants": Color("ff8f3a"),
			"flots": [Color("25345f"), Color("3c5683"), Color("6585a3"), Color("a9bfc6"), Color("fff3e2")]},
		"palais": "Palais d’Akagane", "gardien": "Seigneur écarlate", "largeur_palais": 3.0, "arbres_au_loin": 0.3,
		"pied_palais": {"clair": Color("f09a3a"), "sombre": Color("c0502a"), "dispersion": 1.0, "debord": 0.5},
		"jour": {"soleil": Color("ffe3c2"), "force": 0.84, "hauteur": -42.0, "ciel": Color("b4b2ea"), "ambiance": 0.5,
			"brume": Color("d9a888"), "rais": 0.09},
		"crepuscule": {"soleil": Color("ff9a68"), "force": 0.74, "hauteur": -26.0, "ciel": Color("7c78cc"), "ambiance": 0.64,
			"brume": Color("54385e"), "rais": 0.06},
		"grains": {"nombre": 120, "couleurs": [Color("ff9d40"), Color("d5522e"), Color("ffc65c")], "taille": 0.1, "chute": 0.5,
			"derive": 0.8},
		"vie": {"nuages": 0.15, "souffle": 0.0, "couleur_souffle": Color.WHITE, "chaleur": 0.0, "fumee": Color("e9dcd6"),
			"vegetation": {"dessins": [MotifsVie.TOUFFE, MotifsVie.CHAMPIGNONS, MotifsVie.BUISSON],
				"palette": {"a": Color("f0a63c"), "b": Color("c4622a"), "c": Color("7a3324"), "d": Color("c93a2c"), "e": Color("fff0dc"),
					"f": Color("f3e0c0")}},
			"vols": [
				{"allure": "passage", "dessin": MotifsVie.OISEAU, "palette": {"a": Color("57404a"), "b": Color("2e2433")}, "poses": 2,
					"nombre": 7, "echelle": 1.1, "battements": 4.0, "periode": 28.0},
				{"allure": "tourbillon", "dessin": MotifsVie.FEUILLE, "palette": {"a": Color.WHITE}, "nombre": 26, "echelle": 0.8,
					"periode": 19.0, "couleurs": [Color("ff9d40"), Color("d5522e"), Color("ffc65c")]}]},
	},
	"fourche": {
		"chute": Vector2(12.4, -1.45),
		"eau": {"gel": 1.0, "flottants": Color(0, 0, 0, 0),
			"flots": [Color("16285c"), Color("2a4f8f"), Color("5f97cf"), Color("a4d2ee"), Color("effaff")]},
		"palais": "Palais de Nordheim", "gardien": "Veilleuse des glaces", "largeur_palais": 2.6, "recul_palais": 1.6, "arbres_au_loin": 0.34,
		"pied_palais": {"clair": Color("a5bfe0"), "sombre": Color("84a2cf"), "dispersion": 0.0, "debord": 0.35},
		"jour": {"soleil": Color("ffe9d6"), "force": 0.56, "hauteur": -44.0, "ciel": Color("93aef0"), "ambiance": 0.4,
			"brume": Color("b4c9e8"), "rais": 0.04},
		"crepuscule": {"soleil": Color("ff9a8a"), "force": 0.44, "hauteur": -24.0, "ciel": Color("5f72cc"), "ambiance": 0.44,
			"brume": Color("46508a"), "rais": 0.03},
		"grains": {"nombre": 320, "couleurs": [Color.WHITE, Color("dcebff")], "taille": 0.07, "chute": 0.75, "derive": 0.15},
		"vie": {"nuages": 0.13, "souffle": 0.42, "couleur_souffle": Color("f4f9ff"), "chaleur": 0.0, "fumee": Color("dfe6f2"),
			"vegetation": {"dessins": [MotifsVie.TOUFFE, MotifsVie.BAIES, MotifsVie.BUISSON],
				"palette": {"a": Color("f4fbff"), "b": Color("a9c6e6"), "c": Color("5f80b4"), "d": Color("e23c4c"), "e": Color("ffffff")}},
			"vols": [
				{"allure": "passage", "dessin": MotifsVie.OISEAU, "palette": {"a": Color("ffffff"), "b": Color("c3d6ee")}, "poses": 2,
					"nombre": 3, "echelle": 1.3, "battements": 3.0, "periode": 30.0}]},
	},
}


static func fiche(carte: String) -> Dictionary:
	return FICHES.get(carte, FICHES["desert"])


static func lumiere(carte: String, heure: String) -> Dictionary:
	return fiche(carte)[heure]
