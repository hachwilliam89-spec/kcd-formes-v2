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

var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	root.get_node("Sound").muted = true
	var decor: DecorSet = DecorSet.new()
	decor.presentation = {"tours": CONSEILS}
	await _verifier_multi("Coop", decor)
	await _verifier_multi("Versus", decor)
	await _verifier_solo(decor)
	quit(1 if _echecs else 0)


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
