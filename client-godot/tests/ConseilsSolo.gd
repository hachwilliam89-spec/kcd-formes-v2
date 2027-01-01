extends SceneTree
## Les conseils du solo informent sans retenir le joueur : une seule bulle à la fois, hors
## du plateau, et un simple avis dans le bestiaire pendant une vague.

const REGLAGE_API: String = "war_seasons/network/api_base_url"
const DELAI_MS: int = 8000
const NIVEAUX: Array = [{"level": 1, "damage": 12, "range": 3.0, "maxHp": 150, "upgradeCost": 100}]
const CATALOGUE: Array = [{"type": "ARCHER", "cost": 50, "unlockWave": 0, "levels": NIVEAUX}]

var _serveur: Node
var _jeu: Control
var _bulle: Control
var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	root.size = Vector2i(1440, 810)
	var son: Node = root.get_node("Sound")
	son.muted = true
	await _ouvrir()
	_une_seule_bulle_a_l_ouverture()
	await _hors_du_plateau()
	await _jouer_avec_la_bulle_ouverte()
	await _lancer_sans_lire()
	await _annoncer_un_ennemi_sans_pause()
	await _un_conseil_apres_la_vague()
	await _fermer_a_la_manette()
	_jeu._ticks.stop()
	_jeu.queue_free()
	_serveur.queue_free()
	son.music("")
	await create_timer(0.8).timeout
	quit(1 if _echecs else 0)


func _une_seule_bulle_a_l_ouverture() -> void:
	_exiger(_bulle.visible and _titre() == "Construire", "Le premier conseil explique la pose")
	_exiger(not _jeu._wave_button.disabled, "La vague peut être lancée pendant un conseil")


func _hors_du_plateau() -> void:
	for fenetre: Vector2i in [Vector2i(1100, 665), Vector2i(1920, 1080), Vector2i(1440, 810)]:
		root.size = fenetre
		_jeu.get_node("Layout").adapter_format(Vector2(fenetre))
		for image: int in 4:
			await process_frame
		for nom: String in ["%Surface", "%WaveButton", "%Droite", "%Hud"]:
			var element: Control = _jeu.get_node(nom)
			_exiger(not _bulle.get_global_rect().intersects(element.get_global_rect()),
				"La bulle recouvre %s en %s" % [nom, fenetre])


## Un clic à côté de la bulle joue normalement et ne la ferme pas sans qu'elle soit lue.
func _jouer_avec_la_bulle_ouverte() -> void:
	_cliquer(_centre_de_la_case(Vector2i(1, 2)))
	await _attendre_la_main()
	_exiger(_serveur.tours.size() == 1, "Une tour se pose pendant un conseil")
	_exiger(_bulle.visible and _titre() == "Construire", "Un clic à côté ne ferme pas le conseil")
	_cliquer(_bulle.get_global_rect().position + Vector2.ONE * 12)
	_exiger(_bulle.visible, "Un clic sur le texte ne ferme pas le conseil")
	_touche(KEY_ENTER)
	_exiger(not _bulle.visible, "Entrée ferme le conseil, sans en enchaîner un autre")
	_exiger(_serveur.tours.size() == 1, "Fermer un conseil ne pose pas de tour")


func _lancer_sans_lire() -> void:
	_jeu._presenter_conseil()
	_exiger(_bulle.visible and _titre() == "Archer", "Le conseil de la tour posée passe en premier")
	_serveur.ticks = 200
	_serveur.types_annonces = ["GOBLIN", "ORC"]
	_serveur.ennemis = [{"id": "a", "type": "GOBLIN", "hp": 10, "maxHp": 10}, {"id": "b", "type": "ORC", "hp": 10, "maxHp": 10}]
	_cliquer(_jeu._wave_button.get_global_rect().get_center())
	await _attendre(func() -> bool: return _jeu._ticks.playing)
	_exiger(not _bulle.visible, "Aucune bulle pendant une vague")


func _annoncer_un_ennemi_sans_pause() -> void:
	await _attendre(func() -> bool: return _jeu._ticks.current != null)
	var livre: Control = _jeu._livre
	_exiger(not _jeu._ticks.est_en_pause() and not _bulle.visible, "Un nouvel ennemi ne suspend pas la vague")
	_exiger(livre.get_node("%TitreBestiaire").text == "NOUVEL ENNEMI", "Le bestiaire annonce le nouvel ennemi")
	_exiger(livre.get_node("%NomEnnemi").text == "Gobelin", "Le bestiaire montre le premier ennemi inconnu")
	_exiger(livre.get_node("%FicheEnnemi").text.contains("dégât de zone"), "Le conseil reste lisible dans le bestiaire")
	await _attendre(func() -> bool: return livre.get_node("%NomEnnemi").text == "Orc")
	_exiger(livre.get_node("%Bestiaire").get_child(1).button_pressed, "La case de l'ennemi annoncé est allumée")
	_exiger(not _jeu._ticks.est_en_pause(), "Deux nouveaux ennemis s'annoncent l'un après l'autre, sans pause")


func _un_conseil_apres_la_vague() -> void:
	_jeu._ticks.stop()
	_jeu._on_wave_finished()
	await _attendre_la_main()
	await _attendre(func() -> bool: return _bulle.visible)
	_exiger(_titre() == "Archer", "Un conseil pas encore lu revient après la vague")
	_exiger(_jeu._livre.get_node("%TitreBestiaire").text == "BESTIAIRE", "L'annonce s'efface avec la vague")
	_touche(KEY_ESCAPE)
	_exiger(not _bulle.visible, "Échap ferme le conseil")


func _fermer_a_la_manette() -> void:
	_jeu._presenter_conseil()
	_exiger(_bulle.visible, "Le conseil suivant attend le moment suivant")
	var bouton: InputEventJoypadButton = InputEventJoypadButton.new()
	bouton.button_index = JOY_BUTTON_A
	bouton.pressed = true
	root.push_input(bouton)
	_exiger(not _bulle.visible and _serveur.tours.size() == 1, "A ferme le conseil sans poser de tour")
	_jeu._presenter_conseil()
	_exiger(_bulle.visible, "Un autre conseil est en attente")
	_cliquer(_bulle.get_node("%Compris").get_global_rect().get_center())
	_exiger(not _bulle.visible, "« Compris ! » ferme le conseil")


func _ouvrir() -> void:
	_serveur = load("res://tests/doublures/ServeurSolo.gd").new()
	_serveur.catalogue = CATALOGUE
	_serveur.terrain = "SPRING"
	_serveur.types_annonces = ["GOBLIN", "ORC"]
	_serveur.cases_constructibles = [{"x": 1, "y": 2}, {"x": 0, "y": 2}]
	root.add_child(_serveur)
	ProjectSettings.set_setting(REGLAGE_API, _serveur.demarrer())
	root.get_node("Session").player_id = "essai%d" % Time.get_ticks_usec()
	root.get_node("Router").current_map_id = "spring"
	_jeu = load("res://game/Game.tscn").instantiate()
	root.add_child(_jeu)
	_bulle = _jeu._tutoriel
	await _attendre_la_main()
	await _attendre(func() -> bool: return _bulle.visible)


func _titre() -> String:
	return _bulle.get_node("%Titre").text


func _centre_de_la_case(cellule: Vector2i) -> Vector2:
	var vue: MapView = _jeu._map_view
	return vue.get_global_transform_with_canvas() * Grid.cell_center(cellule)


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


func _touche(code: Key) -> void:
	var touche: InputEventKey = InputEventKey.new()
	touche.physical_keycode = code
	touche.keycode = code
	touche.pressed = true
	root.push_input(touche)


## Coordonnées de l'écran de jeu (640 × 360 étiré).
func _cliquer(position: Vector2) -> void:
	for appui: bool in [true, false]:
		var clic: InputEventMouseButton = InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.position = position
		clic.global_position = position
		clic.pressed = appui
		root.push_input(clic, true)


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
