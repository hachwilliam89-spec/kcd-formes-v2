extends SceneTree
## Un PC lent reçoit un plateau moins fin, sans que les cases visées bougent.

var erreurs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var finesse: FinesseImage = FinesseImage.new()
	_exiger(not finesse.relever(20.0) and not finesse.relever(20.0) and not finesse.relever(60.0),
		"Un à-coup isolé ne change pas l’image")
	_exiger(is_equal_approx(finesse.valeur, 1.0), "L’image reste entière sur un appareil fluide")
	_exiger(not finesse.relever(20.0) and not finesse.relever(20.0) and finesse.relever(20.0),
		"Trois secondes lentes allègent l’image")
	for _seconde: int in 30:
		finesse.relever(5.0)
	_exiger(is_equal_approx(finesse.valeur, FinesseImage.MINIMUM), "L’image garde une finesse minimale")
	await _verifier_plateau()
	quit(1 if erreurs else 0)


func _verifier_plateau() -> void:
	var fiche: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PlateauHd.DECOR % "desert"))
	var lecteur: TickPlayer = TickPlayer.new()
	var plateau: PlateauHd = PlateauHd.new()
	root.add_child(lecteur)
	root.add_child(plateau)
	plateau.installer(MapLayoutDto.from_variant(fiche["disposition"]), load("res://visuals/visual_catalog.tres"), lecteur, false)
	await process_frame
	var point: Vector2 = Vector2(330, 210)
	var visee: Vector2i = plateau.case_sous(point)
	for _seconde: int in 3:
		plateau._finesse.relever(20.0)
	plateau._alleger()
	_exiger(plateau.scaling_3d_scale < 1.0, "Le relief est dessiné moins fin")
	_exiger(plateau.case_sous(point) == visee, "La case visée reste la même")
	for _seconde: int in 12:
		plateau._finesse.relever(5.0)
	plateau._alleger()
	_exiger(plateau.scaling_3d_scale >= PlateauHd.FINESSE_LISIBLE, "Le plateau le plus léger reste lisible")
	_verifier_affichage(plateau, point, visee)
	plateau.queue_free()
	_verifier_grand_ecran()
	lecteur.queue_free()
	await process_frame


## Le plateau se calcule à la taille où il s’affiche, sans que les cases ni les repères bougent.
func _verifier_affichage(plateau: PlateauHd, point: Vector2, visee: Vector2i) -> void:
	var carte: Vector2 = Vector2(plateau.size)
	var repere: Transform2D = plateau.repere(Vector2i(4, 6))
	for echelle: float in [0.88, 1.33, 1.96]:
		plateau.ajuster(echelle)
		_exiger(plateau.size == Vector2i((carte * echelle).round()), "Le plateau a les pixels affichés à l’échelle %s" % echelle)
		_exiger(plateau.case_sous(point) == visee, "La case visée ne dépend pas de la taille calculée")
		_exiger(plateau.repere(Vector2i(4, 6)).origin.distance_to(repere.origin) < 1.0, "Le repère reste sur sa case")
	plateau.ajuster(6.0)
	_exiger(plateau.size == Vector2i(carte * PlateauHd.DENSITE_MAXIMUM), "Un très grand écran reste abordable")


## Le jeu est dessiné sur une toile de 640 × 360, puis étiré à la fenêtre. Oublier cet
## étirement donnait un plateau de 480 × 384 sur un écran Retina.
func _verifier_grand_ecran() -> void:
	var carte: Node2D = Node2D.new()
	carte.scale = Vector2.ONE * 0.44
	root.add_child(carte)
	root.size = Vector2i(2560, 1440)
	var etirement: float = float(root.size.y) / root.content_scale_size.y
	_exiger(is_equal_approx(PlateauHd.echelle_affichee(carte).y, 0.44 * etirement),
		"L’échelle affichée compte les vrais pixels de l’écran : %s" % PlateauHd.echelle_affichee(carte))
	carte.queue_free()


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1
