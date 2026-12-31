extends SceneTree
## Parcours local sur les données des quatre cartes exportées avec les décors.

const SCENE: String = "res://game/bench/EssaiPlacement.tscn"


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	# Avec --script, Sound n’est enregistré qu’après la compilation du test.
	var scene: PackedScene = load(SCENE) as PackedScene
	if scene == null:
		_echec("Scène de placement introuvable.")
		return
	# Le scénario enchaîne toutes les poses dans une seule image.
	root.get_node("Sound").muted = true
	var ecran: Control = scene.instantiate()
	root.add_child(ecran)
	var plan: MapView = ecran.get_node("%Plan")
	var barre: TowerBar = ecran.get_node("%Tours")
	var cartes: OptionButton = ecran.get_node("%Cartes")
	var combat: Node = ecran.get_node("%Combat")
	var niveau: Button = ecran.get_node("%Niveau")
	var annuler: Button = ecran.get_node("%Annuler")
	var vider: Button = ecran.get_node("%Vider")
	var fichier: String = ecran.get("fichier")
	var donnees: Dictionary = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(fichier)))
	var dispositions: Array = DtoParse.array(donnees.get("maps"))
	if dispositions.is_empty() or cartes.item_count != dispositions.size() or barre.catalog.is_empty():
		_echec("L’essai doit proposer les cartes et les tours du catalogue exporté.")
		return
	for indice: int in dispositions.size():
		cartes.item_selected.emit(indice)
		var carte: MapLayoutDto = MapLayoutDto.from_variant(dispositions[indice])
		if not barre.placed.is_empty():
			_echec("La carte précédente a laissé une défense sur le plateau.")
			return
		for emplacement: int in barre.catalog.size():
			var modele: TowerSpecDto = barre.catalog[emplacement]
			var cible: Vector2i = carte.corridor_cells[0] if modele.on_corridor else carte.buildable_cells[0]
			var refus: Vector2i = carte.buildable_cells[0] if modele.on_corridor else carte.corridor_cells[0]
			barre.select_slot(emplacement)
			plan.case_activee.emit(refus)
			if not barre.placed.is_empty():
				_echec("Une case refusée a reçu une défense.")
				return
			plan.case_activee.emit(cible)
			var tour: TowerDto = combat.tour_affichee(cible)
			if tour == null or tour.type != modele.type:
				_echec("Défense absente sur %s : %s" % [carte.id, modele.type])
				return
			plan.case_activee.emit(cible)
			if not modele.on_corridor and modele.levels.size() > 1:
				if niveau.disabled:
					_echec("La tour inspectée ne propose pas son niveau suivant.")
					return
				niveau.pressed.emit()
				var amelioree: TowerDto = combat.tour_affichee(cible)
				if amelioree.level != 2 or amelioree.range_cells != modele.level(2).range_cells:
					_echec("La portée ne correspond pas au niveau affiché.")
					return
				plan.case_activee.emit(carte.buildable_cells[1])
				if barre.placed.size() != 1:
					_echec("Fermer une fiche ne doit pas construire de tour.")
					return
			annuler.pressed.emit()
			if combat.tour_affichee(cible) != null:
				_echec("Annuler doit retirer la dernière défense.")
				return
		barre.select_slot(0)
		plan.case_activee.emit(carte.buildable_cells[0])
		plan.case_activee.emit(carte.buildable_cells[1])
		vider.pressed.emit()
		if not barre.placed.is_empty() or not combat.apercu.selection.is_empty():
			_echec("Tout retirer doit également oublier la sélection.")
			return
		plan.case_activee.emit(carte.buildable_cells[0])
	quit(0)


func _echec(message: String) -> void:
	push_error(message)
	quit(1)
