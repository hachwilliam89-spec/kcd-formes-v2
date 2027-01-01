extends SceneTree
## Commandes clavier et manette du solo, par de vrais événements d'entrée, sur
## l'écran complet et un serveur factice de la boucle locale.

const REGLAGE_API: String = "war_seasons/network/api_base_url"
const DELAI_MS: int = 8000
const NIVEAUX: Array = [{"level": 1, "damage": 12, "range": 3.0, "maxHp": 150, "upgradeCost": 100}]
const CATALOGUE: Array = [
	{"type": "ARCHER", "cost": 50, "unlockWave": 0, "levels": NIVEAUX},
	{"type": "MAGE", "cost": 60, "unlockWave": 0, "levels": NIVEAUX},
	{"type": "BALLISTA", "cost": 60, "unlockWave": 10, "levels": NIVEAUX},
]

var _serveur: Node
var _jeu: Control
var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var son: Node = root.get_node("Sound")
	son.muted = true
	await _ouvrir()
	await _viser_et_poser()
	_choisir_une_tour()
	await _inspecter_une_tour()
	_parcourir_le_hud()
	_couper_le_son()
	_consulter_l_aide()
	_utiliser_le_menu()
	await _conduire_la_vague()
	await _fermer()
	await _choisir_un_renfort()
	await _campagne()
	son.music("")
	await create_timer(0.8).timeout
	quit(1 if _echecs else 0)


func _viser_et_poser() -> void:
	_touche(KEY_ENTER)
	_exiger(_survol() == Vector2i(2, 2) and _serveur.tours.is_empty(), "La première validation vise seulement")
	_touche(KEY_ENTER, true)
	_touche(KEY_A)
	_exiger(_survol() == Vector2i(1, 2), "Q ou A déplace la visée")
	_bouton(JOY_BUTTON_A)
	# Un second appui pendant la demande ne pose pas une autre tour.
	_bouton(JOY_BUTTON_A)
	await _attendre_la_main()
	_exiger(_serveur.tours.size() == 1 and _serveur.tours[0]["x"] == 1, "Un appui pose une seule tour")
	_touche(KEY_ESCAPE)
	_exiger(_survol() == MapView.HORS_CARTE and _tours().selected_spec() == null, "Échap quitte la visée et la pose")
	_axe(JOY_AXIS_LEFT_X, -0.8)
	_axe(JOY_AXIS_LEFT_X, 0)
	_exiger(_survol() == Vector2i(0, 2), "Le stick reprend la visée")
	_bouton(JOY_BUTTON_B)


func _choisir_une_tour() -> void:
	_touche(KEY_KP_2)
	_exiger(_choisie() == "MAGE", "Le pavé numérique choisit la deuxième tour")
	_touche(KEY_3)
	_exiger(_choisie() == "MAGE" and _jeu._info.text.contains("vague 10"), "Une tour verrouillée explique pourquoi")
	_bouton(JOY_BUTTON_RIGHT_SHOULDER)
	_exiger(_choisie() == "ARCHER" and _survol() != MapView.HORS_CARTE, "RB passe à la tour disponible suivante et vise")
	_bouton(JOY_BUTTON_LEFT_SHOULDER)
	_exiger(_choisie() == "MAGE", "LB revient en arrière")


func _inspecter_une_tour() -> void:
	var fiche: Control = _jeu._atelier
	_jeu._on_cell_tapped(Vector2i(1, 2))
	_exiger(fiche.visible, "La fiche de la tour est ouverte")
	var visee: Vector2i = _survol()
	_touche(KEY_DOWN)
	_exiger(fiche.is_ancestor_of(root.gui_get_focus_owner()) and _survol() in [visee, MapView.HORS_CARTE],
		"Les flèches parcourent la fiche sans déplacer la visée")
	_touche(KEY_ESCAPE)
	_exiger(not fiche.visible, "Échap referme la fiche")
	_jeu._on_cell_tapped(Vector2i(1, 2))
	_touche(KEY_1)
	_exiger(not fiche.visible and _choisie() == "ARCHER", "Choisir une tour referme la fiche")
	await process_frame


func _parcourir_le_hud() -> void:
	_bouton(JOY_BUTTON_Y)
	_exiger(root.gui_get_focus_owner() == _tours().get_child(0), "Y commence par la tour choisie")
	_bouton(JOY_BUTTON_DPAD_RIGHT)
	_exiger(root.gui_get_focus_owner() == _tours().get_child(1), "La croix avance dans le HUD")
	_bouton(JOY_BUTTON_A)
	_exiger(_choisie() == "MAGE" and _plateau().has_focus(), "A choisit la tour et rend la visée")
	_touche(KEY_TAB)
	_exiger(root.gui_get_focus_owner() == _tours().get_child(1), "Tab parcourt les mêmes commandes")
	_touche(KEY_ESCAPE)
	_exiger(_plateau().has_focus(), "Échap revient au plateau")


func _couper_le_son() -> void:
	var son: Node = root.get_node("Sound")
	_touche(KEY_M)
	_exiger(not son.muted, "M rétablit le son")
	_axe(JOY_AXIS_TRIGGER_LEFT, 0.7)
	_axe(JOY_AXIS_TRIGGER_LEFT, 1)
	_axe(JOY_AXIS_TRIGGER_LEFT, 0)
	_exiger(son.muted, "LT coupe le son une seule fois")


func _consulter_l_aide() -> void:
	var aide: Control = _jeu.get_node("%Aide")
	_touche(KEY_QUESTION)
	_exiger(aide.visible, "? ouvre l'aide")
	var textes: Array[Node] = aide.find_children("*", "Label", true, false)
	for attendu: String in ["Lancer la vague", "Pause", "Vitesse x1 ou x2", "Espace", "Select"]:
		_exiger(textes.any(func(texte: Label) -> bool: return texte.text == attendu), "L'aide mentionne « %s »" % attendu)
	_touche(KEY_SPACE)
	_touche(KEY_1)
	_exiger(_serveur.lancements == 0 and _choisie() == "", "L'aide retient les raccourcis de partie")
	_bouton(JOY_BUTTON_B)
	_exiger(not aide.visible, "B ferme l'aide")
	_bouton(JOY_BUTTON_BACK)
	_exiger(aide.visible, "Select ouvre l'aide")
	_touche(KEY_ESCAPE)


func _utiliser_le_menu() -> void:
	var menu: Control = _jeu.get_node("%Menu")
	_bouton(JOY_BUTTON_START)
	_exiger(menu.visible, "Hors combat, Start ouvre le menu")
	_touche(KEY_DOWN)
	_touche(KEY_ENTER)
	_exiger(_jeu.get_node("%Aide").visible and not menu.visible, "La première entrée du menu ouvre l'aide")
	_touche(KEY_ESCAPE)
	_bouton(JOY_BUTTON_START)
	_touche(KEY_ESCAPE)
	_exiger(not menu.visible, "Échap ferme le menu")


func _conduire_la_vague() -> void:
	_serveur.ticks = 200
	_touche(KEY_SPACE)
	_touche(KEY_SPACE)
	await _attendre(func() -> bool: return _jeu._ticks.playing)
	_exiger(_serveur.lancements == 1, "Espace lance une seule vague")
	_touche(KEY_2)
	_exiger(_choisie() != "MAGE", "Aucun choix de tour pendant le combat")
	_touche(KEY_P)
	_exiger(_jeu._ticks.est_en_pause(), "P suspend le combat")
	_touche(KEY_P, true)
	_exiger(_jeu._ticks.est_en_pause(), "Maintenir P ne relance pas le combat")
	_touche(KEY_DOWN)
	_exiger(_survol() == MapView.HORS_CARTE, "Le voile de pause retient la visée")
	_bouton(JOY_BUTTON_X)
	_exiger(not _jeu._ticks.est_en_pause(), "X reprend le combat")
	_bouton(JOY_BUTTON_START)
	_exiger(_jeu._ticks.est_en_pause(), "Start suspend le combat")
	_touche(KEY_ESCAPE)
	_exiger(not _jeu._ticks.est_en_pause(), "Échap reprend le combat")
	_accelerer_la_vague()


func _accelerer_la_vague() -> void:
	_exiger(is_equal_approx(Engine.time_scale, 1.0), "La vague commence à la vitesse normale")
	_touche(KEY_V)
	_touche(KEY_V, true)
	_exiger(is_equal_approx(Engine.time_scale, 2.0), "V accélère la vague une seule fois")
	_touche(KEY_P)
	_exiger(is_equal_approx(Engine.time_scale, 1.0), "La pause rend la vitesse normale")
	_touche(KEY_P)
	_exiger(is_equal_approx(Engine.time_scale, 2.0), "La reprise retrouve la vitesse choisie")
	for pression: float in [0.7, 1.0, 0.0]:
		_axe(JOY_AXIS_TRIGGER_RIGHT, pression)
	_exiger(is_equal_approx(Engine.time_scale, 1.0), "RT revient à la vitesse normale")
	_touche(KEY_V)


func _choisir_un_renfort() -> void:
	_exiger(is_equal_approx(Engine.time_scale, 1.0), "Quitter la partie rend la vitesse normale")
	await _ouvrir(4)
	_bouton(JOY_BUTTON_X)
	await _attendre(func() -> bool: return _jeu._bilan.visible)
	_exiger(_serveur.lancements == 1, "X lance la vague")
	_touche(KEY_ESCAPE)
	_exiger(_jeu._bilan.visible, "Le renfort ne se ferme pas sans choix")
	_touche(KEY_DOWN)
	_bouton(JOY_BUTTON_A)
	await _attendre_la_main()
	_exiger(_serveur.renfort_choisi and not _jeu._bilan.visible, "A choisit le renfort")
	await _fermer()


func _campagne() -> void:
	await _ouvrir(0, "DEPLOYER")
	_bouton(JOY_BUTTON_START)
	_exiger(_jeu.get_node("%Menu").visible, "En campagne, Start ouvre le menu")
	_touche(KEY_ESCAPE)
	_touche(KEY_V)
	_exiger(not _jeu._vitesse.rapide, "La campagne n'a pas d'accélération")
	await _fermer()


func _ouvrir(vague: int = 0, ordre: String = "") -> void:
	_serveur = load("res://tests/doublures/ServeurSolo.gd").new()
	_serveur.vague = vague
	_serveur.catalogue = CATALOGUE
	_serveur.cases_constructibles = [{"x": 1, "y": 2}, {"x": 0, "y": 2}]
	root.add_child(_serveur)
	ProjectSettings.set_setting(REGLAGE_API, _serveur.demarrer())
	root.get_node("Session").player_id = "essai"
	var routeur: Node = root.get_node("Router")
	routeur.current_map_id = "hiver"
	routeur.ordre_mission = ordre
	routeur.heros_mission = "" if ordre.is_empty() else "SOLKAR"
	_jeu = load("res://game/Game.tscn").instantiate()
	root.add_child(_jeu)
	if _jeu._tutoriel.est_actif():
		_jeu._tutoriel.basculer()
	await _attendre_la_main()


func _fermer() -> void:
	_jeu._ticks.stop()
	_jeu.queue_free()
	_serveur.queue_free()
	await process_frame


func _attendre_la_main() -> void:
	await _attendre(func() -> bool:
		return _jeu._state != null and not _jeu._wave_button.disabled and root.get_node("Api").get_child_count() == 0)


func _attendre(condition: Callable) -> void:
	var limite: int = Time.get_ticks_msec() + DELAI_MS
	while not condition.call():
		if Time.get_ticks_msec() > limite:
			_exiger(false, "Attente trop longue : " + _jeu._info.text)
			return
		await process_frame


func _touche(code: Key, repetition: bool = false) -> void:
	var touche: InputEventKey = InputEventKey.new()
	touche.physical_keycode = code
	touche.keycode = code
	touche.pressed = true
	touche.echo = repetition
	root.push_input(touche)


func _bouton(code: JoyButton) -> void:
	for appui: bool in [true, false]:
		var bouton: InputEventJoypadButton = InputEventJoypadButton.new()
		bouton.button_index = code
		bouton.pressed = appui
		root.push_input(bouton)


func _axe(axe: JoyAxis, valeur: float) -> void:
	var mouvement: InputEventJoypadMotion = InputEventJoypadMotion.new()
	mouvement.axis = axe
	mouvement.axis_value = valeur
	root.push_input(mouvement)


func _survol() -> Vector2i:
	return _jeu._map_view.survol


func _plateau() -> Control:
	return _jeu._map_area


func _tours() -> TowerBar:
	return _jeu._tower_bar


func _choisie() -> String:
	var spec: TowerSpecDto = _tours().selected_spec()
	return spec.type if spec != null else ""


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
