extends SceneTree
## Le château en relief reste visible, touche la voie et ne cache ni ennemi ni case visée.

const CARTES: Array[String] = ["spring", "desert", "autumn", "fourche"]

var _echecs: int = 0


func _initialize() -> void:
	for carte: String in CARTES:
		_verifier_pose(carte)
	_verifier_transparence()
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
	_attendre(palais.has_node("Socle") and palais.has_node("Ombre"), "%s : il manque le socle ou l'ombre" % carte)
	var arrivee: float = disposition.castle.x + 0.5
	var largeur: float = SaisonHd.fiche(carte)["largeur_palais"]
	var gauche: float = PalaisHd.bord_droit(disposition) - largeur
	_attendre(arrivee - gauche > -0.6, "%s : les ennemis frapperaient dans le vide" % carte)
	if carte == "fourche":
		_attendre(gauche >= arrivee, "fourche : le château recouvre encore le croisement des voies")
	palais.free()


func _verifier_transparence() -> void:
	var palais: PalaisHd = _palais("spring")
	var pied: Vector3 = palais.position
	_attendre(palais.foyers_caches([]).is_empty(), "Le château doit rester plein quand il ne cache rien")
	_attendre(_efface(palais, pied + Vector3(0, 0, -2)), "Un ennemi derrière le château doit se voir")
	_attendre(_efface(palais, pied + Vector3(0, 0, -0.02)), "Un ennemi au ras de la façade doit se voir")
	_attendre(not _efface(palais, pied + Vector3(0, 0, 0.5)), "Un ennemi devant le château ne l'efface pas")
	_attendre(not _efface(palais, pied + Vector3(4, 0, -2)), "Un ennemi à côté du château ne l'efface pas")
	_attendre(not _efface(palais, pied + Vector3(0, 0, -7)), "Un ennemi au-delà des toits ne l'efface pas")
	palais.visee = Vector2i(10, 7)
	_attendre(palais.foyers_caches([]).size() == 1, "La case visée derrière le château doit se voir")
	palais.visee = MapView.HORS_CARTE
	var foule: Array[Vector4] = []
	for i: int in 20:
		foule.append(Vector4(pied.x, 0, pied.z - 1, 1))
	_attendre(palais.foyers_caches(foule).size() == PalaisHd.FOYERS_MAX, "Une foule ne dépasse pas la limite du nuanceur")
	palais.free()


func _efface(palais: PalaisHd, pied: Vector3) -> bool:
	return not palais.foyers_caches([Vector4(pied.x, pied.y, pied.z, 1.1)]).is_empty()


func _attendre(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
