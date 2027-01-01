extends SceneTree
## Même référence que scripts/visual-export/verifier-hud.mjs. Les cases CSS
## vides (envois hors du duel) ne génèrent pas de commande dans le client.

const ZONES: Dictionary = {
	"head": "entete", "board": "plateau", "right": "defenses", "left": "gauche",
	"bottom": "pied", "more": "plus", "send": "envois",
}


func _initialize() -> void:
	var formats: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/formats-web.json"))
	assert(not formats.is_empty())
	for format: Dictionary in formats.values():
		for dimensions: Array in format.tailles:
			var taille: Vector2 = Vector2(dimensions[0], dimensions[1])
			for mode: String in ["solo", "coop", "versus"]:
				var zones: Dictionary = ZonesBataille.zones(taille, mode == "versus")
				_verifier(taille, zones, format[mode], mode)
	quit()


func _verifier(taille: Vector2, zones: Dictionary, grille: String, mode: String) -> void:
	var lignes: PackedStringArray = grille.split(" / ")
	var precedent: Dictionary = {}
	for ligne: String in lignes:
		var gauche: String = ""
		var cellules: PackedStringArray = ligne.split(" ")
		for colonne: int in range(cellules.size()):
			var cle: String = ZONES[cellules[colonne]]
			if cle == "envois" and mode != "versus":
				continue
			assert(zones.has(cle), cle)
			var zone: Rect2 = zones[cle]
			assert(zone.has_area() and Rect2(Vector2.ZERO, taille).encloses(zone))
			if gauche != "" and gauche != cle:
				assert(zones[gauche].end.x <= zone.position.x, gauche + " / " + cle)
			var dessus: String = precedent.get(colonne, "")
			if dessus != "" and dessus != cle:
				assert(zones[dessus].end.y <= zone.position.y, dessus + " / " + cle)
			precedent[colonne] = cle
			gauche = cle
	assert(zones.has("envois") == (mode == "versus"))
	assert(zones.has("gauche") == grille.contains("left"))
