extends SceneTree
## Les clics d'inspection doivent être consommés avant tout envoi HTTP ou STOMP.


func _initialize() -> void:
	# Les dépendances de la scène utilisent les autoloads, absents à la compilation de --script.
	_verifier.call_deferred()


func _verifier() -> void:
	var barre: TowerBar = TowerBar.new()
	var carte: MapLayoutDto = MapLayoutDto.from_variant({
		"id": "essai", "width": 5, "height": 5, "castle": {"x": 4, "y": 4},
		"buildableCells": [{"x": 1, "y": 2}], "corridorCells": [{"x": 2, "y": 2}]
	})
	var libre: Vector2i = Vector2i(1, 2)
	var route: Vector2i = Vector2i(2, 2)
	var tour: TowerDto = TowerDto.from_variant({"id": "a", "type": "ARCHER", "x": 3, "y": 2})
	var mur: TowerDto = TowerDto.from_variant({"id": "m", "type": "WALL", "x": 2, "y": 2})
	var archer: TowerSpecDto = TowerSpecDto.from_variant({"type": "ARCHER", "cost": 73})
	var barrage: TowerSpecDto = TowerSpecDto.from_variant({
		"type": "WALL", "placement": "ON_CORRIDOR", "maxCount": 1
	})
	barre.gold = 73
	barre.setup([archer, barrage])
	var pose: RefCounted = load("res://game/battle/ApercuPose.gd").new()
	var correct: bool = barre.motif_refus(archer, carte, libre).is_empty()
	correct = correct and not barre.motif_refus(archer, carte, route).is_empty()
	correct = correct and barre.motif_refus(barrage, carte, route).is_empty()
	barre.gold = 72
	correct = correct and not barre.motif_refus(archer, carte, libre).is_empty()
	barre.placed = [tour, mur]
	correct = correct and not barre.motif_refus(barrage, carte, route).is_empty()
	correct = correct and pose.inspecter(tour) and pose.selection == "a"
	correct = correct and pose.inspecter(null) and pose.selection.is_empty()
	correct = correct and not pose.inspecter(null)
	correct = correct and pose.inspecter(mur) and pose.selection.is_empty()
	pose.multijoueur = true
	correct = correct and pose.inspecter(tour) and pose.inspecter(tour) and pose.selection.is_empty()
	correct = correct and _verifier_pointage(carte, libre, route)
	barre.free()
	if not correct:
		push_error("La pose doit respecter les données serveur et les clics réservés à l’inspection.")
	quit(0 if correct else 1)


func _verifier_pointage(carte: MapLayoutDto, libre: Vector2i, route: Vector2i) -> bool:
	var zone: Control = Control.new()
	var vue: MapView = MapView.new()
	zone.add_child(vue)
	vue.show_layout(carte)
	vue.position = Vector2(37, 19)
	vue.scale = Vector2.ONE * 0.75
	vue.ecouter(zone)
	var clics: Array[Vector2i] = []
	vue.case_activee.connect(func(cellule: Vector2i) -> void: clics.append(cellule))
	var clic: InputEventMouseButton = InputEventMouseButton.new()
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.pressed = true
	clic.position = vue.transform * Grid.cell_center(libre)
	zone.gui_input.emit(clic)
	var vise: bool = vue.survol == libre and clics.is_empty()
	clic.pressed = false
	zone.gui_input.emit(clic)
	clic.pressed = true
	zone.gui_input.emit(clic)
	clic.position = vue.transform * Grid.cell_center(route)
	clic.pressed = false
	zone.gui_input.emit(clic)
	zone.mouse_exited.emit()
	var correct: bool = vise and clics == [libre] and vue.survol == MapView.HORS_CARTE
	zone.free()
	return correct
