class_name MapNames
extends RefCounted
## Libellés affichés des cartes (présentation uniquement ; les ids viennent de l'API).

const SAISONS: Dictionary[String, String] = {
	"spring": "Printemps", "desert": "Été", "autumn": "Automne", "fourche": "Hiver",
}

const LABELS: Dictionary = {
	"desert": "Terres désolées",
	"fourche": "La Fourche",
	"spring": "Les Jardins éveillés",
	"autumn": "Le Val des feuilles",
}


static func label(map_id: String) -> String:
	return str(LABELS.get(map_id, map_id))
