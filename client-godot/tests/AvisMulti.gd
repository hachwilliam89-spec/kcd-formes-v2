extends SceneTree
## En coop et en versus, une coupure reste annoncée jusqu'au retour du jeu, et le cadre du
## Héraut s'éteint sans demander un clic.

var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	root.get_node("Sound").muted = true
	for mode: String in ["Coop", "Versus"]:
		var partie: Control = load("res://game/multi/%s.tscn" % mode).instantiate()
		partie.set_script(load("res://tests/doublures/PartieBonus.gd"))
		root.add_child(partie)
		_preparer(partie)
		await _couper_puis_reprendre(partie, mode)
		_eteindre_le_cadre_a_la_pose(partie, mode)
		await _eteindre_le_cadre_seul(partie, mode)
		_ranger_le_bonus(partie, mode)
		partie.queue_free()
		await process_frame
	quit(1 if _echecs else 0)


func _preparer(partie: Control) -> void:
	var carte: MapLayoutDto = MapLayoutDto.from_variant({"id": "essai", "width": 20, "height": 16, "castle": {"x": 19, "y": 8},
		"buildableCells": [{"x": 2, "y": 2}]})
	partie._layout = carte
	partie._layout_id = "essai"
	partie._match.map_id = "essai"
	partie._map_view.show_layout(carte)
	partie._tower_bar.setup(TowerSpecDto.list_from([{"type": "ARCHER", "cost": 50}]))
	partie._tower_bar.select_slot(0)
	partie._info = partie.get_node("%Info")
	partie._ticks.play_live()
	# Sans serveur, le chien de garde rouvrirait la connexion pendant l'essai.
	partie.set_process(false)


func _couper_puis_reprendre(partie: Control, mode: String) -> void:
	var avis: AvisPlateau = partie.get_node("%Info")
	avis.duree = 0.1
	partie._set_online(false)
	await create_timer(0.3).timeout
	_exiger(avis.visible and avis.text.contains("Connexion perdue"), "%s : la coupure reste annoncée" % mode)
	partie._on_cell_tapped(Vector2i(2, 2))
	_exiger(avis.visible and avis.text.contains("tour") and partie._stomp.poses == 0, "%s : une pose pendant la coupure s'explique" % mode)
	partie._on_disconnected("")
	_exiger(avis.text.contains("aucune tour"), "%s : l'essai suivant garde l'explication lisible" % mode)
	partie._set_online(true)
	_exiger(avis.text.contains("Connexion perdue"), "%s : l'avis attend l'état du jeu" % mode)
	partie._apply_snapshot(_etat(1))
	_exiger(not avis.text.contains("perdue"), "%s : l'avis part au retour du jeu" % mode)
	await create_timer(0.3).timeout
	_exiger(not avis.visible, "%s : le plateau est dégagé après la reprise" % mode)


func _eteindre_le_cadre_a_la_pose(partie: Control, mode: String) -> void:
	partie._surligner("plateau")
	_exiger(_cadre_allume(partie), "%s : le Héraut montre le plateau" % mode)
	partie._on_cell_tapped(Vector2i(2, 2))
	_exiger(partie._stomp.poses == 1 and not _cadre_allume(partie), "%s : la première pose éteint le cadre" % mode)


func _eteindre_le_cadre_seul(partie: Control, mode: String) -> void:
	partie._surligner("tours")
	await create_timer(partie.DUREE_CADRE + 0.3).timeout
	_exiger(not _cadre_allume(partie), "%s : le cadre s'éteint seul" % mode)


## Sur grand écran, le choix de bonus quitte le plateau : il y couvrait des cases.
func _ranger_le_bonus(partie: Control, mode: String) -> void:
	var bonus: Control = partie.get_node("%BonusBox")
	var plateau: Control = partie.get_node("%MapArea")
	partie._grille.adapter_format(Vector2(1440, 810))
	_exiger(not plateau.is_ancestor_of(bonus), "%s : le bonus laisse le plateau libre" % mode)
	partie._grille.adapter_format(Vector2(844, 390))
	_exiger(plateau.is_ancestor_of(bonus), "%s : sur un petit écran, le bonus reste sur le plateau" % mode)


func _etat(tick: int) -> MatchSnapshotDto:
	return MatchSnapshotDto.from_variant({"tick": tick, "status": "RUNNING", "wave": 1, "gold": 100, "castleHp": 10, "castleMaxHp": 10})


func _cadre_allume(partie: Control) -> bool:
	return is_instance_valid(partie._cadre) and not partie._cadre.is_queued_for_deletion()


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
