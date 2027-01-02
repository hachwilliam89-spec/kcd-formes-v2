class_name MapNames
extends RefCounted
## Libellés affichés des cartes (présentation uniquement ; les ids viennent de l'API).

const SAISONS: Dictionary[String, String] = {
	"spring": "Printemps", "desert": "Été", "autumn": "Automne", "fourche": "Hiver",
}

## Un seul nom par duché, celui du scénario. `fourche` n’est que l’identifiant de Nordheim.
const LABELS: Dictionary = {
	"desert": "Solkar",
	"fourche": "Nordheim",
	"spring": "Valfleur",
	"autumn": "Akagane",
}

const TITRES: Dictionary[String, String] = {
	"desert": "Duché de l’Été ardent",
	"fourche": "Duché de l’Hiver éternel",
	"spring": "Duché du Printemps béni",
	"autumn": "Duché de l’Automne écarlate",
}


static func label(map_id: String) -> String:
	return str(LABELS.get(map_id, map_id))


static func titre(map_id: String) -> String:
	return TITRES.get(map_id, "Terre inconnue")


## « Automne écarlate » : le titre sans « Duché de », trop long pour la colonne du HUD.
static func saison_du_titre(map_id: String) -> String:
	return titre(map_id).trim_prefix("Duché du ").trim_prefix("Duché de l’")


## Nom et saison sur une ligne, là où le titre complet ne tient pas.
static func avec_saison(map_id: String) -> String:
	if not SAISONS.has(map_id):
		return label(map_id)
	return "%s · %s" % [label(map_id), SAISONS[map_id]]
