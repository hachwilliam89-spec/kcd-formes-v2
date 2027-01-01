extends SceneTree
## Choisir une défense change sa description, jamais la place des boutons : sinon le clic
## suivant tombe sur une autre tour.

const CONSEILS: Dictionary = {
	"ARCHER": "Tir rapide monocible, polyvalent.",
	"MAGE": "Dégâts magiques, ignore l’armure.",
	"CATAPULT": "Dégâts de zone sur les groupes.",
	"BALLISTA": "Longue portée, priorise les grosses cibles.",
	"WALL": "Bloque les ennemis sur la route.",
}
const FENETRES: Array[Vector2] = [Vector2(1440, 810), Vector2(1100, 665), Vector2(1280, 720), Vector2(1920, 1080),
	Vector2(2560, 1440), Vector2(854, 480), Vector2(844, 390), Vector2(390, 844)]
## Le nom et le prix tiennent l'un sous l'autre.
const HAUTEUR_LISIBLE: float = 44

var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	root.get_node("Sound").muted = true
	var decor: DecorSet = DecorSet.new()
	decor.presentation = {"tours": CONSEILS}
	_verifier_reserve()
	await _verifier_multi("Coop", decor)
	await _verifier_multi("Versus", decor)
	await _verifier_ouverture("Coop", decor)
	await _verifier_ouverture("Versus", decor)
	await _verifier_solo(decor)
	quit(1 if _echecs else 0)


## Le panneau passe par des largeurs d'une lettre avant la sienne : seule la dernière compte.
func _verifier_reserve() -> void:
	var direct: TexteReserve = _libelle_de_conseil()
	direct.size.x = 195
	var par_etapes: TexteReserve = _libelle_de_conseil()
	for largeur: float in [1.0, 20.0, 195.0]:
		par_etapes.size.x = largeur
		# Le conteneur lit la taille minimale à chaque étape de sa mise en page.
		par_etapes.get_combined_minimum_size()
	_exiger(par_etapes.custom_minimum_size.y == direct.custom_minimum_size.y and direct.custom_minimum_size.y < 80,
		"Réserve de %d px après des largeurs étroites, %d px attendus" % [par_etapes.custom_minimum_size.y, direct.custom_minimum_size.y])
	direct.free()
	par_etapes.free()


func _libelle_de_conseil() -> TexteReserve:
	var libelle: TexteReserve = TexteReserve.new()
	libelle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(libelle)
	libelle.possibles = PackedStringArray(CONSEILS.values())
	libelle.text = CONSEILS.BALLISTA
	return libelle


func _verifier_multi(mode: String, decor: DecorSet) -> void:
	var partie: Control = load("res://game/multi/%s.tscn" % mode).instantiate()
	partie.set_script(load("res://tests/doublures/PartieBonus.gd"))
	root.add_child(partie)
	var barre: TowerBar = partie.get_node("%TowerBar")
	barre.tower_selected.connect(partie._presenter_tour)
	partie.get_node("%Entete").terrain("desert", decor)
	partie._preparer_defenses(_catalogue())
	barre.gold = 500
	barre.refresh()
	await _comparer(mode, partie.get_node("Layout"), barre)
	partie.queue_free()
	await process_frame


## Comme en vraie partie : les défenses arrivent pendant le salon, panneau caché et encore
## sans largeur, puis le combat s'ouvre et la fenêtre change de taille.
func _verifier_ouverture(mode: String, decor: DecorSet) -> void:
	var taille_initiale: Vector2i = root.size
	root.size = Vector2i(1440, 810)
	var partie: Control = load("res://game/multi/%s.tscn" % mode).instantiate()
	partie.set_script(load("res://tests/doublures/PartieBonus.gd"))
	root.add_child(partie)
	var grille: GrilleMulti = partie.get_node("Layout")
	grille.afficher_partie(false)
	await _attendre_la_mise_en_page()
	var barre: TowerBar = partie.get_node("%TowerBar")
	barre.tower_selected.connect(partie._presenter_tour)
	partie._preparer_defenses(_catalogue())
	partie.get_node("%Entete").terrain("desert", decor)
	var visuels: VisualCatalog = partie._battle.catalog
	var atlas: Fortifications = Fortifications.new()
	atlas.charger(visuels.fortifications, "desert")
	barre.illustrer(atlas, visuels)
	barre.gold = 500
	barre.refresh()
	await _attendre_la_mise_en_page()
	grille.afficher_partie(true)
	await _verifier_les_cases("%s à l'ouverture" % mode, barre)
	for fenetre: Vector2i in [Vector2i(1100, 665), Vector2i(1920, 1080), Vector2i(1440, 810)]:
		root.size = fenetre
		await _verifier_les_cases("%s redimensionné en %s" % [mode, fenetre], barre)
	partie.queue_free()
	root.size = taille_initiale
	await process_frame


func _verifier_les_cases(contexte: String, barre: TowerBar) -> void:
	await _attendre_la_mise_en_page()
	var reference: Array[Rect2] = _places(barre)
	var nom_precedent: Rect2 = Rect2()
	for indice: int in barre.get_child_count():
		var bouton: Button = barre.get_child(indice)
		var type: String = barre.catalog[indice].type
		_exiger(bouton.size.y >= HAUTEUR_LISIBLE, "%s : la case %s ne fait que %d px de haut" % [contexte, type, bouton.size.y])
		var nom: Rect2 = (bouton.get_node("Libelle") as Control).get_global_rect()
		_exiger(not nom.intersects(nom_precedent), "%s : le nom de %s chevauche le précédent" % [contexte, type])
		nom_precedent = nom
	for indice: int in barre.get_child_count():
		await _cliquer(reference[indice].get_center())
		var choisie: TowerSpecDto = barre.selected_spec()
		_exiger(choisie == barre.catalog[indice], "%s : le clic sur %s prend %s" % [contexte, barre.catalog[indice].type, choisie.type])
		_exiger(_places(barre) == reference, "%s : choisir %s déplace les boutons" % [contexte, barre.catalog[indice].type])


func _cliquer(point: Vector2) -> void:
	for enfonce: bool in [true, false]:
		var clic: InputEventMouseButton = InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = enfonce
		clic.position = point
		clic.global_position = point
		root.push_input(clic, true)
	await _attendre_la_mise_en_page()


func _verifier_solo(decor: DecorSet) -> void:
	var ecran: Control = load("res://game/Game.tscn").instantiate()
	# Retirer le contrôleur avant l'entrée dans l'arbre exclut tout démarrage réseau.
	ecran.set_script(null)
	root.add_child(ecran)
	var defenses: Control = ecran.get_node("%Droite")
	var visuels: VisualCatalog = ecran.get_node("%BattleView").catalog
	defenses.call(&"presenter", visuels, decor)
	var barre: TowerBar = ecran.get_node("%TowerBar")
	barre.tower_selected.connect(defenses.choisir)
	barre.gold = 500
	barre.setup(_catalogue())
	barre.illustrer(Fortifications.new(), visuels)
	await _comparer("Solo", ecran.get_node("Layout"), barre)
	var avant: Array[Rect2] = _places(barre)
	defenses.choisir(null)
	await _attendre_la_mise_en_page()
	_exiger(_places(barre) == avant, "Solo : renoncer à une tour déplace les boutons")
	ecran.queue_free()
	await process_frame


func _comparer(mode: String, grille: Control, barre: TowerBar) -> void:
	for fenetre: Vector2 in FENETRES:
		grille.call(&"adapter_format", fenetre)
		barre.select_slot(0)
		await _attendre_la_mise_en_page()
		var reference: Array[Rect2] = _places(barre)
		for indice: int in barre.get_child_count():
			barre.select_slot(indice)
			await _attendre_la_mise_en_page()
			_exiger(_places(barre) == reference, "%s en %s : choisir %s déplace les boutons" % [mode, fenetre, barre.catalog[indice].type])


func _places(barre: TowerBar) -> Array[Rect2]:
	var places: Array[Rect2] = []
	for bouton: Control in barre.get_children():
		places.append(bouton.get_global_rect())
	return places


func _attendre_la_mise_en_page() -> void:
	for image: int in 4:
		await process_frame


func _catalogue() -> Array[TowerSpecDto]:
	var fiches: Array = []
	for type: String in CONSEILS:
		fiches.append({"type": type, "cost": 50, "maxCount": 6 if type == "WALL" else 0, "placement": "ON_CORRIDOR" if type == "WALL" else "",
			"levels": [{"level": 1, "maxHp": 450, "damage": 40, "range": 2.5}]})
	return TowerSpecDto.list_from(fiches)


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
