extends SceneTree
## Aucun mot ni montant coupé dans l'atelier, pour chaque tour, chaque niveau construit
## et chaque niveau regardé. Les polices du site et celle de repli passent le même contrôle.

const REGLAGE_API: String = "war_seasons/network/api_base_url"
const DELAI_MS: int = 8000
const FENETRES: Array[Vector2i] = [Vector2i(1100, 665), Vector2i(1280, 720), Vector2i(1440, 810), Vector2i(1920, 1080)]
## Coûts à trois et quatre chiffres : le montant le plus long ne doit pas perdre « or ».
const COUTS: Array[int] = [200, 1250, 0]

var _serveur: Node
var _jeu: Control
var _atelier: AtelierTour
var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var son: Node = root.get_node("Sound")
	son.muted = true
	await _ouvrir()
	_atelier = _jeu.get_node("%Atelier")
	_atelier.show()
	for fenetre: Vector2i in FENETRES:
		root.size = fenetre
		for type: String in TowerNames.NOMS_NIVEAUX:
			await _parcourir(type, fenetre)
	_jeu.queue_free()
	_serveur.queue_free()
	son.music("")
	await create_timer(0.8).timeout
	quit(1 if _echecs else 0)


func _parcourir(type: String, fenetre: Vector2i) -> void:
	var nombre: int = (TowerNames.NOMS_NIVEAUX[type] as Array).size()
	var niveaux: Array = []
	for rang: int in nombre:
		niveaux.append({"level": rang + 1, "damage": 120, "range": 3.35, "maxHp": 1050,
			"upgradeCost": COUTS[rang] if rang + 1 < nombre else 0})
	var modele: TowerSpecDto = TowerSpecDto.from_variant({"type": type, "cost": 50, "levels": niveaux})
	for construit: int in range(1, nombre + 1):
		var tour: TowerDto = TowerDto.from_variant({"id": "%s%d" % [type, construit], "type": type, "x": 1, "y": 1,
			"level": construit, "hp": 1050, "maxHp": 1050, "targetingMode": "CLOSEST"})
		_atelier.presenter(tour, modele, 0, "")
		_atelier.actualiser(100, false, false)
		for regarde: int in range(1, nombre + 1):
			_atelier._regarder(regarde)
			for image: int in 3:
				await process_frame
			_mesurer("%s niveau %d, aperçu %d, en %s" % [type, construit, regarde, fenetre])


func _mesurer(cas: String) -> void:
	_exiger(_atelier.get_child(0).size.x <= _atelier.size.x + 0.5, "L'atelier déborde : " + cas)
	for texte: Label in _atelier.find_children("*", "Label", true, false):
		if texte.is_visible_in_tree():
			_exiger(_plus_long(texte, texte.text) <= texte.size.x + 0.5, "« %s » est coupé : %s" % [texte.text, cas])
	for bouton: Button in _atelier.find_children("*", "Button", true, false):
		if bouton.is_visible_in_tree():
			var fond: StyleBox = bouton.get_theme_stylebox(&"normal")
			_exiger(_plus_long(bouton, bouton.text) <= bouton.size.x - fond.get_minimum_size().x + 0.5,
					"Le bouton « %s » est coupé : %s" % [bouton.text, cas])
	var croix: Control = _atelier.find_children("*", "Button", true, false).filter(
		func(bouton: Button) -> bool: return bouton.tooltip_text == "Fermer")[0]
	var surtitre: Label = _atelier._surtitre
	var fin: float = surtitre.global_position.x + _plus_longue_ligne(surtitre) * surtitre.get_global_transform().get_scale().x
	_exiger(fin <= croix.global_position.x, "Le surtitre passe sous la croix : " + cas)


## Largeur du plus long morceau insécable : un mot, ou un montant avec son unité.
func _plus_long(element: Control, texte: String) -> float:
	var largeur: float = 0
	for morceau: String in texte.replace("\n", " ").replace("-", "- ").split(" "):
		largeur = maxf(largeur, _largeur(element, morceau))
	return largeur


func _plus_longue_ligne(element: Label) -> float:
	var largeur: float = 0
	for ligne: String in element.text.split("\n"):
		largeur = maxf(largeur, _largeur(element, ligne))
	return largeur


func _largeur(element: Control, texte: String) -> float:
	return element.get_theme_font(&"font").get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1,
			element.get_theme_font_size(&"font_size")).x


func _ouvrir() -> void:
	_serveur = load("res://tests/doublures/ServeurSolo.gd").new()
	root.add_child(_serveur)
	ProjectSettings.set_setting(REGLAGE_API, _serveur.demarrer())
	root.get_node("Session").player_id = "essai"
	root.get_node("Router").current_map_id = "hiver"
	_jeu = load("res://game/Game.tscn").instantiate()
	root.add_child(_jeu)
	if _jeu._tutoriel.est_actif():
		_jeu._tutoriel.basculer()
	var limite: int = Time.get_ticks_msec() + DELAI_MS
	while _jeu._state == null or _jeu._wave_button.disabled or root.get_node("Api").get_child_count() > 0:
		if Time.get_ticks_msec() > limite:
			_exiger(false, "Attente trop longue : " + _jeu._info.text)
			return
		await process_frame


func _exiger(condition: bool, message: String) -> void:
	if condition:
		return
	_echecs += 1
	push_error(message)
