extends SceneTree
## Météo d’ambiance : quantités du web, grains gardés sur le plateau, mouvement réduit.

const TAILLE: Vector2 = Vector2(800, 640)

var erreurs: int = 0


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	var ambiance: AmbianceSaison = AmbianceSaison.new()
	var attendus: Dictionary = {"spring": 36, "autumn": 36, "snow": 90, "desert": 70, "": 0}
	for biome: String in attendus:
		ambiance.installer(biome, TAILLE)
		_verifier(ambiance.grains.size() == attendus[biome], "Nombre de grains pour « %s »" % biome)
		for i: int in 400:
			ambiance.avancer(0.05)
		_verifier(ambiance.grains.all(_sur_le_plateau), "Les grains de « %s » restent sur le plateau" % biome)
	_verifier_mouvement_reduit(ambiance)
	ambiance.densite = 0.5
	ambiance.installer("snow", TAILLE)
	_verifier(ambiance.grains.size() == 45, "La densité allège la météo")
	ambiance.free()
	_verifier_plateau()
	quit(1 if erreurs else 0)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)


func _sur_le_plateau(grain: AmbianceSaison.Grain) -> bool:
	return Rect2(Vector2.ZERO, TAILLE).grow(0.1).has_point(grain.position)


func _verifier_mouvement_reduit(ambiance: AmbianceSaison) -> void:
	ambiance.installer("snow", TAILLE)
	var depart: Vector2 = ambiance.grains[0].position
	MouvementReduit.actif = true
	ambiance._process(0.05)
	_verifier(ambiance.grains[0].position == depart, "Le mouvement réduit fige la météo")
	MouvementReduit.actif = false
	ambiance._process(0.05)
	_verifier(ambiance.grains[0].position != depart, "La météo avance sinon")


func _verifier_plateau() -> void:
	var vue: Variant = load("res://game/battle/BattleView.gd").new()
	vue.catalog = load("res://visuals/visual_catalog.tres")
	for carte: String in ["fourche", "spring"]:
		var disposition: Dictionary = {"id": carte, "width": 20, "height": 16, "castle": {"x": 4, "y": 4}}
		vue.setup(MapLayoutDto.from_variant(disposition), null)
	_verifier(vue._ambiance.grains.size() == 36, "Changer de carte remplace la météo")
	_verifier(vue.ciel.get_child_count() == 1, "Un seul calque de météo par plateau")
	MouvementReduit.actif = true
	vue.afficher_etat_chateau(80, 100)
	vue.afficher_etat_chateau(70, 100)
	var chateau: DecorSet.Item = DecorSet.Item.new()
	_verifier(vue.teinte_chateau(chateau) == Color.WHITE, "Le mouvement réduit supprime l’éclat du château")
	var tour: TowerDto = TowerDto.from_variant({"id": "a", "type": "ARCHER", "level": 1})
	var tours: Array[TowerDto] = [tour]
	vue.show_towers(tours)
	tour.level = 2
	vue.show_towers(tours)
	_verifier(not vue._tower_fx.a.has("promotion"), "Le mouvement réduit supprime l’échafaudage")
	MouvementReduit.actif = false
	vue.free()
