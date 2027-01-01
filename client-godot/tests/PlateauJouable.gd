extends SceneTree
## Les trois scènes doivent utiliser la caméra de la partie pour viser le relief.

var erreurs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	for chemin: String in ["Game", "multi/Coop", "multi/Versus"]:
		var scene: Node = load("res://game/%s.tscn" % chemin).instantiate()
		# Isoler les vues des contrôleurs pour ne créer aucune session réseau.
		var carte: MapView = scene.get_node("%MapView")
		var bataille: Node = scene.get_node("%BattleView")
		var lecteur: TickPlayer = scene.get_node("%TickPlayer")
		carte.get_parent().remove_child(carte)
		scene.remove_child(lecteur)
		scene.free()
		var zone: Control = Control.new()
		root.add_child(zone)
		zone.add_child(lecteur)
		zone.add_child(carte)
		carte.ecouter(zone)
		bataille.bind(lecteur)
		var clics: Array[Vector2i] = []
		carte.case_activee.connect(func(cellule: Vector2i) -> void: clics.append(cellule))
		for saison: String in ["desert", "autumn", "spring", "fourche"]:
			var fichier: String = "res://visuals/hd2d/%s/decor.json" % saison
			var disposition: MapLayoutDto = MapLayoutDto.from_variant(JSON.parse_string(FileAccess.get_file_as_string(fichier))["disposition"])
			carte.show_layout(disposition)
			bataille.setup(disposition, null)
			await process_frame
			var cameras: Array[Node] = carte.find_children("*", "Camera3D", true, false)
			_exiger(cameras.size() == 1, "%s sur %s doit montrer un seul plateau en relief" % [chemin, saison])
			if cameras.size() != 1:
				continue
			var camera: CadreHd = cameras[0]
			for cellule: Vector2i in disposition.buildable_cells + disposition.corridor_cells:
				var lieu: Vector3 = CadreHd.vers_monde(Vector2(cellule), CadreHd.hauteur_de(cellule, disposition))
				var point: Vector2 = camera.unproject_position(lieu) / camera.get_viewport().get_visible_rect().size * carte.local_size()
				clics.clear()
				for appui: bool in [true, false]:
					var clic: InputEventMouseButton = InputEventMouseButton.new()
					clic.position = point
					clic.button_index = MOUSE_BUTTON_LEFT
					clic.pressed = appui
					zone.gui_input.emit(clic)
				_exiger(clics == [cellule], "La case %s de %s reçoit le clic projeté" % [cellule, saison])
			var combat: CombatHd = carte.find_child("Combat", true, false)
			var tour: TowerDto = TowerDto.from_variant({"id":"a", "type":"ARCHER", "x":5, "y":1, "level":1})
			bataille.show_towers([tour] as Array[TowerDto])
			var socle: Node3D = combat._tours["a"]["socle"]
			bataille.show_towers([tour] as Array[TowerDto])
			_exiger(socle == combat._tours["a"]["socle"], "Le snapshot suivant conserve la tour et son animation")
			bataille.show_towers([] as Array[TowerDto])
			_exiger(combat._tours.is_empty(), "La tour retirée disparaît")
		zone.queue_free()
		await process_frame
	quit(1 if erreurs else 0)


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		erreurs += 1
