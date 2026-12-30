class_name NomsHeros
extends RefCounted

const SOLKAR: Dictionary[String, String] = {
	"zahir": "Zahir",
	"nayla": "Nayla",
	"idriss": "Idriss",
}


static func libelle(id: String) -> String:
	return str(SOLKAR.get(id, id))
