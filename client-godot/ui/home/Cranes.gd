class_name Cranes
extends Control
## Difficulté d’un duché, en crânes pleins ou éteints.

const MAXIMUM: int = 3
const DESSIN: Array[String] = [".#####.", "#######", "#..#..#", "#######", ".##.##.", ".#####.", ".#.#.#."]

var niveau: int = 0:
	set(valeur):
		niveau = valeur
		queue_redraw()


func adapter(cote: float) -> void:
	custom_minimum_size = Vector2(cote * (MAXIMUM + 0.18 * (MAXIMUM - 1)), cote)
	queue_redraw()


func _draw() -> void:
	var point: float = custom_minimum_size.y / DESSIN.size()
	for index: int in MAXIMUM:
		var couleur: Color = Color("f1e4c6") if index < niveau else Color("4a4152")
		var origine: Vector2 = Vector2(index * custom_minimum_size.y * 1.18, (size.y - custom_minimum_size.y) * 0.5)
		for rangee: int in DESSIN.size():
			_tracer_rangee(DESSIN[rangee], origine + Vector2(0, rangee * point), point, couleur)


## Les points voisins sont réunis : dessinés un par un, ils laisseraient voir des joints.
func _tracer_rangee(motif: String, origine: Vector2, point: float, couleur: Color) -> void:
	var debut: int = -1
	for colonne: int in motif.length() + 1:
		var plein: bool = colonne < motif.length() and motif[colonne] == "#"
		if plein and debut < 0:
			debut = colonne
		elif not plein and debut >= 0:
			draw_rect(Rect2(origine + Vector2(debut * point, 0), Vector2((colonne - debut) * point, point * 1.03)), couleur)
			debut = -1
