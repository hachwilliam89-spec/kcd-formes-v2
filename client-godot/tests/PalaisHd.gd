extends SceneTree
## Le château en relief se fond dans le terrain, touche la voie et laisse voir le croisement de La Fourche.

const CARTES: Array[String] = ["spring", "desert", "autumn", "fourche"]

var _echecs: int = 0


func _initialize() -> void:
	for carte: String in CARTES:
		_verifier_pose(carte)
	quit(1 if _echecs > 0 else 0)


func _palais(carte: String) -> PalaisHd:
	var palais: PalaisHd = PalaisHd.new()
	palais.installer(_disposition(carte), PlaceholderTexture2D.new())
	return palais


func _disposition(carte: String) -> MapLayoutDto:
	var disposition: MapLayoutDto = MapLayoutDto.new()
	disposition.id = carte
	disposition.width = 20
	disposition.height = 16
	disposition.castle = {"spring": Vector2i(10, 8), "fourche": Vector2i(19, 8)}.get(carte, Vector2i(19, 13))
	return disposition


func _verifier_pose(carte: String) -> void:
	var disposition: MapLayoutDto = _disposition(carte)
	var palais: PalaisHd = _palais(carte)
	_attendre(palais.has_node("Pied"), "%s : le château flotte sans matière à son pied" % carte)
	var arrivee: float = disposition.castle.x + 0.5
	var largeur: float = SaisonHd.fiche(carte)["largeur_palais"]
	var gauche: float = PalaisHd.bord_droit(disposition) - largeur
	_attendre(arrivee - gauche > -0.6, "%s : les ennemis frapperaient dans le vide" % carte)
	if carte == "fourche":
		_attendre(gauche >= arrivee, "fourche : le château recouvre encore le croisement des voies")
	palais.free()


func _attendre(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
