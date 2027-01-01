extends SceneTree
## Les PV des tours affichés en coop et en versus sont ceux du serveur, pas ceux du catalogue.

const CASE: Vector2i = Vector2i(4, 3)


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	for mode: String in ["Coop", "Versus"]:
		await _verifier_mode(mode)
	_verifier_repli_catalogue()
	root.get_node("Sound").music("")
	await create_timer(1.0).timeout
	print("PV des tours en coop et versus vérifiés")
	quit()


func _verifier_mode(mode: String) -> void:
	var scene: PackedScene = load("res://game/multi/%s.tscn" % mode)
	var jeu: Control = scene.instantiate()
	jeu.set_script(load("res://tests/doublures/%s.gd" % ("DuelFin" if mode == "Versus" else "PartieBonus")))
	root.add_child(jeu)
	jeu._match = MatchStateDto.from_variant({"mode": mode.to_upper(), "id": "essai",
		"code": "ABCDEF", "status": "RUNNING", "mapId": "desert", "wave": 3})
	jeu._layout = MapLayoutDto.from_variant({"id": "desert", "width": 10, "height": 8,
		"castle": {"x": 9, "y": 4}})
	jeu._layout_id = "desert"
	jeu._tower_bar.catalog = _catalogue()

	_recevoir(jeu, mode, 1, [_tour(100, 100)])
	_attendre(jeu, mode, 100, 100, "tour intacte")
	# Même tour, même niveau : seuls les PV changent d'un tick à l'autre.
	_recevoir(jeu, mode, 2, [_tour(12, 100)])
	_attendre(jeu, mode, 12, 100, "tour assiégée")
	_recevoir(jeu, mode, 3, [_tour(100, 100)])
	_attendre(jeu, mode, 100, 100, "tour réparée")
	# Le maximum du serveur prime sur celui du catalogue.
	_recevoir(jeu, mode, 4, [_tour(40, 160)])
	_attendre(jeu, mode, 40, 160, "maximum du serveur")
	# Retour après une coupure : la tour déjà abîmée ne redevient pas intacte.
	_recevoir(jeu, mode, 60, [_tour(7, 160)])
	_attendre(jeu, mode, 7, 160, "reprise après coupure")
	_recevoir(jeu, mode, 61, [])
	assert(jeu._battle.tour_affichee(CASE) == null, "%s : tour détruite retirée" % mode)
	jeu.queue_free()
	await process_frame


## L'essai de placement hors ligne compose ses tours sans PV : elles restent intactes.
func _verifier_repli_catalogue() -> void:
	var etat: MatchSnapshotDto = MatchSnapshotDto.from_variant({"tick": 1, "towers": [
		{"id": "t1", "type": "ARCHER", "x": CASE.x, "y": CASE.y, "level": 1}]})
	var tour: TowerDto = SnapshotFeed.towers_of(etat, _catalogue())[0]
	assert(tour.hp == 100 and tour.max_hp == 100, "Sans PV transmis, la tour est intacte")


func _recevoir(jeu: Control, mode: String, tick: int, tours: Array) -> void:
	var plateau: Dictionary = {"tick": tick, "wave": 3, "gold": 50, "castleHp": 100,
		"castleMaxHp": 100, "status": "RUNNING", "towers": tours}
	var corps: Dictionary = plateau
	if mode == "Versus":
		corps = {"status": "RUNNING", "board": plateau, "opponent": {"username": "Ada"}}
	jeu._on_message(jeu._game_topic("essai"), corps)


func _attendre(jeu: Control, mode: String, pv: int, maximum: int, cas: String) -> void:
	var tour: TowerDto = jeu._battle.tour_affichee(CASE)
	assert(tour != null, "%s, %s : tour affichée" % [mode, cas])
	assert(tour.hp == pv and tour.max_hp == maximum,
		"%s, %s : %d/%d affichés au lieu de %d/%d" % [mode, cas, tour.hp, tour.max_hp, pv, maximum])


func _tour(pv: int, maximum: int) -> Dictionary:
	return {"id": "t1", "type": "ARCHER", "x": CASE.x, "y": CASE.y, "level": 1, "hp": pv, "maxHp": maximum}


func _catalogue() -> Array[TowerSpecDto]:
	return TowerSpecDto.list_from([{"type": "ARCHER", "cost": 50, "damageType": "SINGLE",
		"levels": [{"level": 1, "damage": 8, "range": 3.0, "maxHp": 100, "upgradeCost": 80}]}])
