class_name SaisonHd
extends RefCounted
## Présentation de chaque carte en 2D HD : noms, lumière du jour et du crépuscule, grains
## portés par le vent et paysage autour du plateau. Aucune règle de jeu ici.

## Lumière : `soleil` et sa `force`, `hauteur` en degrés, `ciel` pour les ombres et son
## `ambiance`, `brume` du fond, `rais` pour l'intensité des rayons.
## Grains : `chute` et `derive` en cases par seconde, `taille` en cases.
const FICHES: Dictionary = {
	"desert": {
		"palais": "Palais de Solkar", "gardien": "Dragon solaire", "largeur_palais": 3.0, "arbres_au_loin": 0.0,
		"jour": {"soleil": Color("ffe6bf"), "force": 0.82, "hauteur": -46.0, "ciel": Color("aab6f0"), "ambiance": 0.36,
			"brume": Color("e9b98a"), "rais": 0.06},
		"crepuscule": {"soleil": Color("ff8f5a"), "force": 0.62, "hauteur": -26.0, "ciel": Color("6a70c8"), "ambiance": 0.42,
			"brume": Color("5d4470"), "rais": 0.05},
		"grains": {"nombre": 140, "couleurs": [Color(1, 0.88, 0.62, 0.55)], "taille": 0.035, "chute": -0.05, "derive": 0.6},
	},
	"spring": {
		"palais": "Palais de Valfleur", "gardien": "Titan des Racines", "largeur_palais": 3.0, "arbres_au_loin": 0.3,
		"jour": {"soleil": Color("fff0cf"), "force": 0.84, "hauteur": -50.0, "ciel": Color("a9c4f2"), "ambiance": 0.4,
			"brume": Color("b9d8c4"), "rais": 0.07},
		"crepuscule": {"soleil": Color("ff9c86"), "force": 0.58, "hauteur": -28.0, "ciel": Color("7278c8"), "ambiance": 0.46,
			"brume": Color("6a5488"), "rais": 0.05},
		"grains": {"nombre": 130, "couleurs": [Color("ffd3dc"), Color("f7a3b4")], "taille": 0.085, "chute": 0.42, "derive": 0.5},
	},
	"autumn": {
		"palais": "Palais d’Akagane", "gardien": "Seigneur écarlate", "largeur_palais": 3.0, "arbres_au_loin": 0.3,
		"jour": {"soleil": Color("ffdcae"), "force": 1.06, "hauteur": -42.0, "ciel": Color("bcb4e6"), "ambiance": 0.56,
			"brume": Color("d9a888"), "rais": 0.09},
		"crepuscule": {"soleil": Color("ff9a68"), "force": 0.74, "hauteur": -26.0, "ciel": Color("7c78cc"), "ambiance": 0.64,
			"brume": Color("54385e"), "rais": 0.06},
		"grains": {"nombre": 120, "couleurs": [Color("ff9d40"), Color("d5522e"), Color("ffc65c")], "taille": 0.1, "chute": 0.5,
			"derive": 0.8},
	},
	"fourche": {
		"palais": "Palais de Nordheim", "gardien": "Veilleuse des glaces", "largeur_palais": 2.6, "arbres_au_loin": 0.34,
		"jour": {"soleil": Color("ffe9d2"), "force": 0.6, "hauteur": -44.0, "ciel": Color("93aef0"), "ambiance": 0.4,
			"brume": Color("b4c9e8"), "rais": 0.04},
		"crepuscule": {"soleil": Color("ff9a8a"), "force": 0.44, "hauteur": -24.0, "ciel": Color("5f72cc"), "ambiance": 0.44,
			"brume": Color("46508a"), "rais": 0.03},
		"grains": {"nombre": 320, "couleurs": [Color.WHITE, Color("dcebff")], "taille": 0.07, "chute": 0.75, "derive": 0.15},
	},
}


static func fiche(carte: String) -> Dictionary:
	return FICHES.get(carte, FICHES["desert"])


static func lumiere(carte: String, heure: String) -> Dictionary:
	return fiche(carte)[heure]
