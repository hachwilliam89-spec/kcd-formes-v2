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
	_verifier_or_manquant()
	_verifier_gardien()
	await _verifier_avis()
	_ecran.queue_free()
	await process_frame
	quit(1 if _erreurs else 0)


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
