extends SceneTree
## Réactions visibles du château, selon setCastleHealth et updateWeather dans GameScene.ts.

var erreurs: int = 0


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	_verifier_degats()
	_verifier_transparence()
	quit(1 if erreurs else 0)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


func _verifier_degats() -> void:
	var vue: Variant = load("res://game/battle/BattleView.gd").new()
	var chateau: DecorSet.Item = DecorSet.Item.new()
	vue.afficher_etat_chateau(80, 100)
	_verifier(vue.teinte_chateau(chateau) == Color.WHITE, "Aucun éclat à la reprise d’un château déjà abîmé")
	vue.afficher_etat_chateau(70, 100)
	_verifier(vue.teinte_chateau(chateau) == Color("ff9982"), "Une perte de PV rougit le château")
	vue._animate(0.1)
	vue.afficher_etat_chateau(70, 100)
	vue._animate(0.021)
	_verifier(vue.teinte_chateau(chateau) == Color.WHITE, "Un état identique ne prolonge pas les 120 ms")
	vue.afficher_etat_chateau(90, 100)
	_verifier(vue.teinte_chateau(chateau) == Color.WHITE, "Une réparation ne fait pas rougir le château")
	vue.catalog = load("res://visuals/visual_catalog.tres")
	vue.setup(MapLayoutDto.from_variant({"id": "spring", "width": 5, "height": 5, "castle": {"x": 4, "y": 4}}), null)
	vue.afficher_etat_chateau(50, 100)
	_verifier(vue.teinte_chateau(chateau) == Color.WHITE, "Les PV du plateau précédent ne comptent pas")
	vue.free()


func _verifier_transparence() -> void:
	var carte: MapLayoutDto = MapLayoutDto.from_variant({"id": "essai", "width": 12, "height": 12, "castle": {"x": 6, "y": 4},
		"buildableCells": [{"x": 4, "y": 3}, {"x": 5, "y": 3}, {"x": 7, "y": 3}, {"x": 8, "y": 3},
			{"x": 6, "y": 0}, {"x": 6, "y": 1}, {"x": 6, "y": 5}]})
	var plateau: MapView = MapView.new()
	var pose: Variant = load("res://game/battle/ApercuPose.gd").new()
	# Pied à la ligne 5, largeur de 3 cases et hauteur de 3,5 cases, soit les colonnes 5 à 7 et les lignes 1 à 4.
	var chateau: DecorSet.Item = DecorSet.Item.new()
	chateau.position = Vector2(6.5, 5) * Grid.CELL_SIZE
	chateau.size = Vector2(3, 3.5) * Grid.CELL_SIZE
	_verifier(pose.opacite_chateau(chateau) == 1.0, "Sans plateau, le château reste opaque")
	pose.configurer(carte, plateau, null, null)
	_verifier(pose.opacite_chateau(chateau) == 1.0, "Sans visée, le château reste opaque")
	for cellule: Vector2i in [Vector2i(5, 3), Vector2i(7, 3), Vector2i(6, 1)]:
		plateau.survol = cellule
		_verifier(pose.opacite_chateau(chateau) == 0.25, "Le château dégage la case %s" % cellule)
	for cellule: Vector2i in [Vector2i(4, 3), Vector2i(8, 3), Vector2i(6, 0), Vector2i(6, 5), Vector2i(6, 3)]:
		plateau.survol = cellule
		_verifier(pose.opacite_chateau(chateau) == 1.0, "Le château reste opaque pour la case %s" % cellule)
	plateau.free()
