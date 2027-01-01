extends SceneTree
## Vérifie les contrôles réellement disposés, après calcul des tailles de texte.


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var scene: PackedScene = load("res://game/multi/Versus.tscn")
	var ecran: Control = scene.instantiate()
	# Retirer le contrôleur avant l’entrée dans l’arbre exclut tout démarrage réseau.
	ecran.set_script(null)
	root.add_child(ecran)
	var grille: GrilleMulti = ecran.get_node("Layout")
	var catalogue: VisualCatalog = ecran.get_node("%BattleView").catalog
	HabillageBataille.charger(catalogue.habillage)
	ecran.get_node("%Entete").construire(catalogue, "Versus", "Essai")
	ecran.get_node("%Marque").text = "War Seasons · Versus   Essai"
	grille.adapter_format(Vector2(1440, 720))
	await process_frame
	await process_frame
	assert(ecran.get_node("%AccueilSalon").size.y <= 60, "Le bandeau doit laisser voir le salon")
	var barre: TowerBar = ecran.get_node("%TowerBar")
	var tours: Array[TowerSpecDto] = []
	for type: String in ["ARCHER", "MAGE", "CATAPULT", "BALLISTA", "WALL"]:
		tours.append(TowerSpecDto.from_variant({"type": type, "cost": 100}))
	barre.setup(tours)
	ecran.get_node("%Role").text = "Rayon continu"
	ecran.get_node("%Conseil").text = "Dégâts magiques, ignore l’armure."
	grille.afficher_partie(true)
	for dimensions: Vector2 in [Vector2(1440, 720), Vector2(854, 480), Vector2(844, 390), Vector2(390, 844)]:
		grille.adapter_format(dimensions)
		await process_frame
		await process_frame
		var defenses: Control = ecran.get_node("%Defenses")
		var dernier: Control = barre.get_child(4)
		assert(defenses.get_global_rect().encloses(dernier.get_global_rect()), "Le mur doit rester accessible")
		assert(not defenses.get_global_rect().intersects(ecran.get_node("%Pied").get_global_rect()))
		assert(ecran.get_node("%Gauche").visible == (dimensions.x > 1000))
		if dimensions.x < 1000:
			ecran.get_node("%Plus").pressed.emit()
			assert(ecran.get_node("%Chat").is_visible_in_tree())
			ecran.get_node("%Fermer").pressed.emit()
			assert(not ecran.get_node("%Chat").is_visible_in_tree())
	grille.adapter_format(Vector2(1440, 810))
	await process_frame
	await process_frame
	var ruban: TextureRect = ecran.get_node("%Entete")._ruban
	var titres: Control = ruban.get_child(0)
	assert(is_equal_approx(ruban.size.y, ruban.size.x * 84 / 416), "Le ruban garde les proportions du web")
	assert(titres.get_child(1).get_rect().end.y <= ruban.size.y * 0.78, "« EN COMBAT » tient dans la partie rouge")
	assert(ecran.get_node("%Home").custom_minimum_size.y >= 40, "Même hauteur de touche que le bilan solo")
	# Le contrôleur, absent ici, cale ce cadre sur la carte.
	ecran.get_node("%CadreCarte").size = Vector2(600, 480)
	grille.afficher_avis("Or insuffisant")
	await process_frame
	var avis: Control = ecran.get_node("%Info")
	var plateau: Rect2 = Rect2(Vector2.ZERO, ecran.get_node("%CadreCarte").size).grow(-10)
	assert(avis.visible and avis.text == "Or insuffisant")
	assert(plateau.encloses(avis.get_rect()), "Le refus se lit à l’intérieur du cadre")
	assert(avis.size.y < 50, "Un refus court tient sur une ligne dès son premier affichage")
	await create_timer(3.2).timeout
	assert(not avis.visible, "Un refus ne doit pas masquer le plateau durablement")
	ecran.queue_free()
	await process_frame
	quit()
