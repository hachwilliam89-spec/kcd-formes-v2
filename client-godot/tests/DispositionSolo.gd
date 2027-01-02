extends SceneTree
## Vérifie le HUD solo réellement disposé, après calcul des tailles de texte.
## Les mesures elles-mêmes sont comparées au web par MesuresSolo.gd. Les panneaux
## gardent ici un type générique : ils dépendent d'autoloads, absents à la compilation.

const FENETRES: Array[Vector2] = [Vector2(1440, 720), Vector2(1100, 665), Vector2(1920, 1080),
	Vector2(2560, 1440), Vector2(854, 480), Vector2(390, 844)]

var _erreurs: int = 0
var _ecran: Control


func _initialize() -> void:
	_lancer.call_deferred()


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_erreurs += 1


func _lancer() -> void:
	root.get_node("Sound").muted = true
	_verifier_liberation()
	root.get_node("Session").username = "Invité-189583"
	_ecran = load("res://game/Game.tscn").instantiate()
	# Retirer le contrôleur avant l'entrée dans l'arbre exclut tout démarrage réseau.
	_ecran.set_script(null)
	root.add_child(_ecran)
	_remplir()
	for fenetre: Vector2 in FENETRES:
		_ecran.get_node("Layout").adapter_format(fenetre)
		for image: int in 3:
			await process_frame
		_verifier_panneaux(fenetre)
	await _verifier_bestiaire()
	await _verifier_noms_longs()
	await _verifier_raccourci()
	await _verifier_pseudo()
	_verifier_or_manquant()
	_verifier_gardien()
	await _verifier_avis()
	_ecran.queue_free()
	root.get_node("Session").username = ""
	await process_frame
	quit(1 if _erreurs else 0)


## Un écran fermé avant son ouverture ne laisse aucun élément du HUD en mémoire.
func _verifier_liberation() -> void:
	var avant: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	load("res://game/Game.tscn").instantiate().free()
	var restants: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) - avant
	_verifier(restants == 0, "%d éléments oubliés en mémoire" % restants)


func _remplir() -> void:
	var catalogue: VisualCatalog = _ecran.get_node("%BattleView").catalog
	_ecran.get_node("%Duche").presenter(catalogue, "desert", null)
	_ecran.get_node("%Livre").presenter(catalogue, "desert", null)
	_ecran.get_node("%Droite").presenter(catalogue, null)
	_ecran.get_node("%Pied").presenter(catalogue, "desert", null)
	var tours: Array[TowerSpecDto] = []
	for type: String in ["ARCHER", "MAGE", "CATAPULT", "BALLISTA", "WALL"]:
		tours.append(TowerSpecDto.from_variant({"type": type, "cost": 100,
			"unlockWave": 10 if type == "BALLISTA" else 0, "levels": [{"level": 1, "maxHp": 120, "damage": 20, "range": 3}]}))
	var barre: TowerBar = _ecran.get_node("%TowerBar")
	barre.tower_selected.connect(_ecran.get_node("%Droite").choisir)
	barre.gold = 200
	barre.setup(tours)
	barre.illustrer(Fortifications.new(), catalogue)
	var prevision: WavePreviewDto = WavePreviewDto.from_variant({"waveNumber": 12,
		"enemyTypes": ["GOBLIN", "ORC", "TROLL", "SAPPER", "ARCHER", "SHAMAN"]})
	_ecran.get_node("%Livre").annoncer(prevision)
	_ecran.get_node("%Pied").annoncer(prevision, PackedStringArray(["Gobelin", "Orc", "Troll de roche", "Sapeur", "Archer", "Chaman"]))


func _verifier_panneaux(fenetre: Vector2) -> void:
	var grille: Control = _ecran.get_node("Layout")
	var voile: Control = _ecran.get_node("BilanSolo")
	_verifier(voile.size.is_equal_approx(grille.size) and voile.scale.is_equal_approx(grille.scale),
		"Le bilan suit l’échelle du HUD en %s" % fenetre)
	var panneaux: Array[String] = ["%Hud", "%Gauche", "%MapArea", "%Droite", "%Pied"]
	var surface: Rect2 = (_ecran.get_node("Layout") as Control).get_global_rect().grow(0.5)
	for i: int in panneaux.size():
		var panneau: Rect2 = (_ecran.get_node(panneaux[i]) as Control).get_global_rect()
		_verifier(surface.encloses(panneau), "%s sort de la fenêtre %s" % [panneaux[i], fenetre])
		for j: int in range(i + 1, panneaux.size()):
			var voisin: Rect2 = (_ecran.get_node(panneaux[j]) as Control).get_global_rect()
			_verifier(not panneau.intersects(voisin), "%s recouvre %s en %s" % [panneaux[i], panneaux[j], fenetre])
	for cadre_et_contenu: Array in [["%Droite", "%TowerBar"], ["%Droite", "%Conseil"], ["%Gauche", "%Livre"],
			["%Livre", "%FicheEnnemi"], ["%Pied", "%WaveButton"], ["%Pied", "%ProchaineVague"]]:
		var cadre: Rect2 = (_ecran.get_node(cadre_et_contenu[0]) as Control).get_global_rect().grow(0.5)
		var contenu: Rect2 = (_ecran.get_node(cadre_et_contenu[1]) as Control).get_global_rect()
		_verifier(cadre.encloses(contenu), "%s déborde de %s en %s" % [cadre_et_contenu[1], cadre_et_contenu[0], fenetre])


## La liste grandit avec la vague : la précédente ne fixe pas sa hauteur.
func _verifier_bestiaire() -> void:
	(_ecran.get_node("Layout") as Control).call(&"adapter_format", Vector2(1440, 810))
	var livre: Control = _ecran.get_node("%Livre")
	for types: Array in [["GOBLIN"], ["GOBLIN", "ORC", "TROLL"]]:
		livre.call(&"annoncer", WavePreviewDto.from_variant({"waveNumber": types.size(), "enemyTypes": types}))
		for image: int in 3:
			await process_frame
		var liste: Rect2 = (_ecran.get_node("%DefilementBestiaire") as Control).get_global_rect().grow(0.5)
		for case_ennemi: Control in _ecran.get_node("%Bestiaire").get_children():
			_verifier(liste.encloses(case_ennemi.get_global_rect()),
				"Bestiaire de %d ennemis : case %d cachée" % [types.size(), case_ennemi.get_index() + 1])


## Le plus long nom reste entier, à l'écart de l'ornement des coins, dans toutes les fenêtres.
func _verifier_noms_longs() -> void:
	var livre: Control = _ecran.get_node("%Livre")
	livre.call(&"presenter", _ecran.get_node("%BattleView").catalog, "autumn", null)
	livre.set(&"_fiches", {"BOSS_WARLORD": {"title": "Seigneur écarlate"}})
	for fenetre: Vector2 in FENETRES:
		(_ecran.get_node("Layout") as Control).call(&"adapter_format", fenetre)
		livre.call(&"annoncer", WavePreviewDto.from_variant({"waveNumber": 10, "enemyTypes": ["BOSS_WARLORD"],
			"newEnemyTypes": ["BOSS_WARLORD"]}))
		for image: int in 3:
			await process_frame
		var case_gardien: Control = _ecran.get_node("%Bestiaire").get_child(0)
		var nom: Label = case_gardien.find_children("*", "Label", true, false)[0]
		var fin: float = (case_gardien.get_global_transform().affine_inverse() * nom.get_global_transform() * Vector2(nom.get_minimum_size().x, 0)).x
		_verifier(fin <= case_gardien.size.x - 11, "Le nom du gardien touche le bord en %s (%.0f sur %.0f)" % [fenetre, fin, case_gardien.size.x])


## L'ornement d'une case choisie occupe les coins sur 18 px.
func _verifier_raccourci() -> void:
	var barre: TowerBar = _ecran.get_node("%TowerBar")
	barre.select_slot(0)
	await process_frame
	var choisie: Control = barre.get_child(0)
	var chiffre: Control = choisie.get_node("Raccourci")
	_verifier(choisie.size.x - chiffre.get_rect().end.x >= 18, "L'ornement cache le raccourci de la tour choisie")
	_verifier(choisie.size.x - (barre.get_child(1).get_node("Raccourci") as Control).get_rect().end.x < 18,
		"Les autres raccourcis gardent la place du web")


## Pendant une vague, la touche pause pousse le pseudo vers l’or : il s’efface s’il n’a plus sa place.
func _verifier_pseudo() -> void:
	var bandeau: Control = _ecran.get_node("%Hud")
	var tresor: Control = bandeau.get(&"_tresor")
	var joueur: Control = bandeau.get(&"_joueur")
	for fenetre: Vector2 in [Vector2(1600, 900), Vector2(1728, 900), Vector2(1920, 1080), Vector2(2560, 1080), Vector2(2560, 1440)]:
		(_ecran.get_node("Layout") as Control).call(&"adapter_format", fenetre)
		for en_vague: bool in [false, true]:
			bandeau.call(&"presenter_pause", en_vague, false)
			bandeau.call(&"show_state", 12500, 100, 100, 9)
			for image: int in 3:
				await process_frame
			_verifier(not joueur.visible or not joueur.get_global_rect().intersects(tresor.get_global_rect()),
				"Le pseudo recouvre l’or en %s (vague : %s)" % [fenetre, en_vague])
	_verifier(joueur.visible, "Le pseudo reste affiché quand il a sa place")
	bandeau.call(&"presenter_pause", false, false)


## Comme sur le web, une tour trop chère se consulte ; une tour verrouillée non.
func _verifier_or_manquant() -> void:
	var barre: TowerBar = _ecran.get_node("%TowerBar")
	barre.gold = 10
	barre.refresh()
	_verifier(barre.select_slot(1).is_empty() and barre.selected_spec().type == "MAGE", "Une tour trop chère se consulte")
	var montant: Label = barre.get_child(1).find_child("Montant", true, false)
	_verifier(montant.modulate != Color.WHITE, "Le prix signale l'or manquant")
	_verifier(not barre.select_slot(3).is_empty() and barre.selected_spec().type == "MAGE", "Une tour verrouillée reste fermée")
	barre.busy = true
	barre.refresh()
	_verifier(barre.get_children().all(func(case_tour: Button) -> bool: return case_tour.disabled), "Poses suspendues")


func _verifier_gardien() -> void:
	var pied: Control = _ecran.get_node("%Pied")
	var gardien: EnemyStateDto = EnemyStateDto.new()
	gardien.type = "BOSS_WARLORD"
	gardien.hp = 2150
	gardien.max_hp = 3000
	var ennemis: Array[EnemyStateDto] = [gardien]
	pied.call(&"actualiser_gardien", ennemis)
	_verifier(_ecran.get_node("%Gardien").visible and not _ecran.get_node("%Barre").visible, "Le gardien prend la place du pied")
	ennemis.clear()
	pied.call(&"actualiser_gardien", ennemis)
	_verifier(_ecran.get_node("%Barre").visible and not _ecran.get_node("%Gardien").visible, "Le pied revient après le gardien")


func _verifier_avis() -> void:
	var avis: AvisPlateau = _ecran.get_node("%Info")
	# Un tableau, car une fonction anonyme copie les variables simples.
	var attente: Array[bool] = [true]
	avis.conserver = func() -> bool: return attente[0]
	avis.text = "Un message nettement plus long que celui qui va le remplacer"
	await process_frame
	avis.text = "Pose ta première tour"
	await process_frame
	var plateau: Rect2 = (avis.get_parent() as Control).get_global_rect()
	_verifier(absf(avis.get_global_rect().get_center().x - plateau.get_center().x) < 1.5, "L'avis reste centré sur le plateau")
	await create_timer(AvisPlateau.DUREE + 0.3).timeout
	_verifier(avis.visible, "Un avis qui attend une action reste affiché")
	attente[0] = false
	await create_timer(AvisPlateau.DUREE).timeout
	_verifier(not avis.visible, "Un avis ne masque pas le plateau durablement")
	avis.text = "Or insuffisant"
	_verifier(avis.visible, "Un nouvel avis s'affiche")
