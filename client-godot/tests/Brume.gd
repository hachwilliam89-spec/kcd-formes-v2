extends SceneTree
## Brume d’automne du web : au sol, sous les unités, et signalée sur les tours qui perdent de la portée.

var erreurs: int = 0


func _initialize() -> void:
	_executer.call_deferred()


func _executer() -> void:
	var combat: Variant = load("res://game/battle/BattleView.gd").new()
	var saison: Variant = load("res://game/battle/SeasonView.gd").new()
	combat.catalog = load("res://visuals/visual_catalog.tres")
	var plateau: Node2D = Node2D.new()
	plateau.add_child(saison)
	plateau.add_child(combat)
	root.add_child(plateau)
	_installer(combat, saison, 1.0)

	var annonce: TerrainForecastDto = TerrainForecastDto.from_variant({"fogCells": [{"x": 2, "y": 3}, {"x": 4, "y": 3}]})
	saison.render(null, annonce)
	_verifier(combat.tours_dans_la_brume() == [Vector2i(2, 3)],
		"La brume annoncée marque la tour couverte, pas le rempart ni la tour dégagée")
	_verifier(saison.find_children("*", "Sprite2D", true, false).size() == 2, "Les deux nappes restent au sol, avec la vue de saison")
	_verifier(combat.find_children("*", "Sprite2D", true, false).is_empty(), "Aucune nappe ne passe au-dessus des unités")

	saison.render(TerrainSnapshotDto.from_variant({"fog": [{"x": 6, "y": 3}]}))
	_verifier(combat.tours_dans_la_brume() == [Vector2i(6, 3)], "La marque suit la brume de la vague en cours")
	saison.render(TerrainSnapshotDto.from_variant({"fog": []}))
	_verifier(combat.tours_dans_la_brume().is_empty(), "La marque disparaît avec la brume")

	saison.render(null, annonce)
	_installer(combat, saison, 0.0)
	_verifier(combat.tours_dans_la_brume().is_empty(), "Une nouvelle carte repart sans marque")
	saison.render(null, annonce)
	_verifier(combat.tours_dans_la_brume().is_empty(), "Pas de marque si la brume ne coûte aucune portée")
	plateau.free()
	quit(1 if erreurs else 0)


func _installer(combat: Variant, saison: Variant, penalite: float) -> void:
	var carte: MapLayoutDto = MapLayoutDto.from_variant({"id": "autumn", "width": 20, "height": 16, "terrain": "AUTUMN",
		"castle": {"x": 19, "y": 15}, "seasonalRules": {"fogRangePenalty": penalite}})
	combat.setup(carte, null)
	saison.setup(carte, combat)
	var tours: Array[TowerDto] = [
		TowerDto.from_variant({"id": "a", "type": "ARCHER", "level": 1, "x": 2, "y": 3}),
		TowerDto.from_variant({"id": "b", "type": "WALL", "level": 1, "x": 4, "y": 3}),
		TowerDto.from_variant({"id": "c", "type": "MAGE", "level": 1, "x": 6, "y": 3}),
	]
	combat.show_towers(tours)


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		erreurs += 1
		push_error(message)
