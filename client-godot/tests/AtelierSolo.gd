extends SceneTree
## Atelier d'une tour posée, sur l'écran complet et un serveur factice.

const REGLAGE_API: String = "war_seasons/network/api_base_url"
const DELAI_MS: int = 8000
const NIVEAUX: Array = [
	{"level": 1, "damage": 12, "range": 3.0, "maxHp": 150, "upgradeCost": 100},
	{"level": 2, "damage": 19, "range": 3.35, "maxHp": 225, "upgradeCost": 200},
]

var _serveur: Node
var _jeu: Control
var _atelier: Control
var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var son: Node = root.get_node("Sound")
	son.muted = true
	await _ouvrir()
	_rappeler_l_or()
	_presenter_la_tour()
	_regarder_un_niveau()
	await _tenir_dans_le_panneau()
	await _tenir_sans_defiler()
	await _changer_la_priorite()
	await _ameliorer()
	await _suivre_le_siege()
	_fermer_l_atelier()
	_jeu._ticks.stop()
	_jeu.queue_free()
	_serveur.queue_free()
	son.music("")
	await create_timer(0.8).timeout
	quit(1 if _echecs else 0)


func _rappeler_l_or() -> void:
	var consigne: Label = _jeu.get_node("%Consigne")
	_jeu._state.gold = 100
	_jeu._set_busy(false)
	_exiger(consigne.text == "Il te reste 100 or à dépenser.", "L'or restant est rappelé avant la vague : " + consigne.text)
	_exiger(not _jeu._wave_button.disabled, "Le rappel ne bloque pas la vague")
	_jeu._state.gold = 20
	_jeu._set_busy(false)
	_exiger(consigne.text == "Choisis une défense, puis une case.", "Aucun rappel sans de quoi acheter une tour")
	_jeu._state.gold = 100
	_jeu._set_busy(false)


func _presenter_la_tour() -> void:
	_jeu._on_cell_tapped(Vector2i(1, 2))
	_exiger(_atelier.visible and not _jeu._defenses.visible, "L'atelier remplace les défenses")
	for attendu: String in ["ARCHER · NIV. 1", "Tour de guet", "3,35", "140 / 150", "Portée après amélioration",
			"Vise l’ennemi le plus proche de la tour."]:
		_exiger(_affiche(attendu), "L'atelier affiche « %s »" % attendu)
	_exiger(_bouton("Améliorer · 100\u00a0or") != null, "Le coût vient du catalogue")
	_jeu._state.gold = 20
	_jeu._actualiser_atelier()
	_exiger(_affiche("Manque 80 or") and _bouton("Améliorer · 100\u00a0or").disabled, "L'or manquant bloque l'amélioration")
	_jeu._state.gold = 100
	_jeu._actualiser_atelier()
	_exiger(not _affiche("Manque 80 or"), "L'avertissement disparaît avec assez d'or")


func _regarder_un_niveau() -> void:
	var niveaux: Array[Node] = _atelier._niveaux.get_children()
	_exiger(niveaux.size() == 2, "Un bouton par niveau du catalogue")
	(niveaux[1] as Button).pressed.emit()
	_exiger(_affiche("APERÇU · NIV. 2") and _affiche("Bastion des archers"), "La vitrine montre le niveau regardé")
	_exiger(_affiche("NIV. 1") and _serveur.depenses == 0, "Regarder un niveau ne change pas la tour")
	_jeu._presenter_atelier()
	_exiger(_affiche("APERÇU · NIV. 2"), "Une mise à jour garde le niveau regardé")


func _tenir_dans_le_panneau() -> void:
	for fenetre: Vector2 in [Vector2(1100, 665), Vector2(1280, 720), Vector2(1440, 810), Vector2(1920, 1080), Vector2(2560, 1440)]:
		_jeu.get_node("Layout").adapter_format(fenetre)
		for image: int in 3:
			await process_frame
		var cadre: Control = _atelier.get_child(0)
		_exiger(cadre.size.x <= _atelier.size.x + 0.5, "L'atelier déborde en largeur : %s en %s" % [cadre.size, fenetre])
		_exiger(_jeu._map_view.get_parent().clip_contents and _jeu._map_view.get_parent().get_rect() == _jeu._map_area.surface,
				"La portée reste dans le cadre du plateau en %s" % fenetre)
		_exiger(_atelier.size.is_equal_approx(_jeu._defenses.size), "L'atelier garde la place des défenses en %s : %s et %s" % [fenetre, _atelier.size, _jeu._defenses.size])


## Hauteurs utiles d'un navigateur sur un écran de portable, avec les textes les plus longs.
func _tenir_sans_defiler() -> void:
	var tour: TowerDto = _jeu._state.towers[0]
	var type: String = tour.type
	for fenetre: Vector2 in [Vector2(1280, 585), Vector2(1280, 720), Vector2(1366, 650), Vector2(1440, 760), Vector2(1536, 730)]:
		_jeu.get_node("Layout").adapter_format(fenetre)
		for cas: Array in [["ARCHER", 100, false], ["BALLISTA", 20, false], ["BALLISTA", 100, true]]:
			tour.type = cas[0]
			_atelier.presenter(tour, _atelier._modele, 0, "")
			_atelier.actualiser(cas[1], cas[2], false)
			for image: int in 4:
				await process_frame
			var besoin: float = (_atelier.get_child(0) as Control).get_combined_minimum_size().y
			_exiger(besoin <= _atelier.size.y + 0.5, "La fiche défile en %s, %s : %d px pour %d" % [fenetre, cas, besoin, _atelier.size.y])
	tour.type = type
	_jeu._presenter_atelier()
	_jeu._actualiser_atelier()


func _changer_la_priorite() -> void:
	var solide: Button = _bouton("Solide")
	solide.grab_focus()
	solide.button_pressed = true
	solide.pressed.emit()
	_exiger(not solide.button_pressed, "Le choix attend la réponse du serveur")
	await _attendre_la_main()
	_exiger(_serveur.priorites_demandees == ["STRONGEST"], "La priorité est demandée une fois")
	_exiger(solide.button_pressed and _affiche("Vise la cible qui a le plus de points de vie."), "Le choix suit le serveur")
	_exiger(solide.has_focus(), "Le focus reste sur le bouton choisi")


func _ameliorer() -> void:
	var bouton: Button = _atelier._ameliorer
	bouton.pressed.emit()
	_exiger(bouton.text.begins_with("En cours…") and bouton.disabled, "L'attente est visible")
	await _attendre_la_main()
	_exiger(_serveur.depenses == 100 and _affiche("ARCHER · NIV. 2"), "La tour passe au niveau 2")
	_exiger(_affiche("Niveau maximum") and not bouton.visible, "Le dernier niveau ne propose plus rien")
	_exiger(_jeu._info.text == "Archer : niveau MAX — un vrai pilier ! (-100 or)", "Le joueur sait ce qu'il a payé : " + _jeu._info.text)


func _suivre_le_siege() -> void:
	_serveur.ticks = 200
	_serveur.siege = [{"towerId": "tour", "damage": 15}, {"towerId": "tour", "damage": 5}]
	_jeu._wave_button.pressed.emit()
	await _attendre(func() -> bool: return _jeu._ticks.playing)
	_exiger(_affiche("140 / 150") and _affiche("Réglages disponibles entre les vagues."), "L'atelier reste consultable pendant la vague")
	await _attendre(func() -> bool: return _affiche("120 / 150"))
	_exiger(_bouton("Proche").disabled, "Aucun réglage pendant la vague")
	_exiger(_jeu.get_node("%Consigne").text == "Sélectionne une tour pour l’inspecter.", "Aucun rappel de l'or pendant la vague")


func _fermer_l_atelier() -> void:
	var fermer: Button = _atelier.find_children("*", "Button", true, false).filter(
		func(bouton: Button) -> bool: return bouton.tooltip_text == "Fermer")[0]
	fermer.pressed.emit()
	_exiger(not _atelier.visible and _jeu._defenses.visible, "Fermer rend les défenses")


func _ouvrir() -> void:
	_serveur = load("res://tests/doublures/ServeurSolo.gd").new()
	_serveur.catalogue = [{"type": "ARCHER", "cost": 50, "unlockWave": 0, "levels": NIVEAUX}]
	_serveur.tours = [{"id": "tour", "type": "ARCHER", "x": 1, "y": 2, "level": 1, "damage": 12, "range": 3.0,
		"hp": 140, "maxHp": 150, "targetingMode": "CLOSEST"}]
	root.add_child(_serveur)
	ProjectSettings.set_setting(REGLAGE_API, _serveur.demarrer())
	root.get_node("Session").player_id = "essai"
	root.get_node("Router").current_map_id = "hiver"
	_jeu = load("res://game/Game.tscn").instantiate()
	root.add_child(_jeu)
	_atelier = _jeu.get_node("%Atelier")
	if _jeu._tutoriel.est_actif():
		_jeu._tutoriel.basculer()
	await _attendre_la_main()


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


func _affiche(texte: String) -> bool:
	return _atelier.find_children("*", "Label", true, false).any(
		func(label: Label) -> bool: return label.is_visible_in_tree() and _sur_une_ligne(label.text) == _sur_une_ligne(texte))


func _bouton(texte: String) -> Button:
	for bouton: Button in _atelier.find_children("*", "Button", true, false):
		if _sur_une_ligne(bouton.text) == _sur_une_ligne(texte):
			return bouton
	return null


## L'atelier répartit lui-même ses textes en lignes selon la place.
func _sur_une_ligne(texte: String) -> String:
	return texte.replace("\n", " ").replace("\u00a0", " ")


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
