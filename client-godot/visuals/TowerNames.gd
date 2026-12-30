class_name TowerNames
extends RefCounted
## Libellés affichés des tours (présentation uniquement ; les types et les
## valeurs viennent de l'API, GET /api/v1/towers).

const LABELS: Dictionary = {
	"ARCHER": "Archer",
	"MAGE": "Mage",
	"CATAPULT": "Catapulte",
	"BALLISTA": "Baliste",
	"WALL": "Mur",
}

## Version courte pour les boutons de la barre de construction.
const SHORT: Dictionary = {
	"CATAPULT": "Catap.",
}

const ROLES: Dictionary[String, String] = {
	"ARCHER": "Tir rapide monocible, polyvalent.",
	"MAGE": "Dégâts magiques, ignore l’armure.",
	"CATAPULT": "Dégâts de zone sur les groupes.",
	"BALLISTA": "Longue portée, priorise les grosses cibles.",
	"WALL": "Bloque les ennemis sur la route.",
}

const NOMS_NIVEAUX: Dictionary = {
	"WALL": ["Palissade"],
	"ARCHER": ["Tour de guet", "Bastion des archers", "Donjon royal"],
	"MAGE": ["Sanctuaire", "Flèche de cristal", "Observatoire astral"],
	"CATAPULT": ["Lance-pierres", "Mangonneau", "Trébuchet solaire"],
	"BALLISTA": ["Arbalète de siège", "Baliste blindée", "Crocs du dragon"],
}

static func label(type: String) -> String:
	return str(LABELS.get(type, type))


static func short(type: String) -> String:
	return str(SHORT.get(type, label(type)))


static func role(type: String) -> String:
	return ROLES.get(type, "")


static func niveau(type: String, rang: int) -> String:
	var noms: Array = NOMS_NIVEAUX.get(type, [])
	return str(noms[rang - 1]) if rang > 0 and rang <= noms.size() else label(type)
