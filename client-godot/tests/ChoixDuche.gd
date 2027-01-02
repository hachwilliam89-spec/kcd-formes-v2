extends SceneTree
## Du menu au plateau des duchés et retour : le passage par les nuages, le panneau de chaque
## duché, les livres, et tout ce qui doit tenir à l’écran sans défiler.
## Les écrans qui parlent au réseau restent typés « Control » : leurs scripts citent des autoloads,
## absents quand ce script-ci est compilé.

const ACCUEIL: String = "res://ui/home/Home.tscn"
const CARTES: Array[String] = ["spring", "desert", "autumn", "fourche"]
const FORMATS: Array[Vector2i] = [
	Vector2i(1440, 810), Vector2i(1440, 760), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1280, 960),
	Vector2i(844, 390), Vector2i(390, 844),
]
## À partir de cette hauteur, aucun livre ne défile.
const GRAND_ECRAN: int = 760
const REGLAGE_API: String = "war_seasons/network/api_base_url"

var _erreurs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	root.get_node("Session").username = "Essai"
	for format: Vector2i in FORMATS:
		await _verifier_format(format)
	await _verifier_passage()
	await _verifier_panneau()
	await _verifier_clavier()
	await _verifier_serveur_injoignable()
	root.get_node("Session").username = ""
	root.get_node("Router").current_map_id = "desert"
	root.get_node("Sound").queue_free()
	await create_timer(0.2).timeout
	print("OK ChoixDuche" if _erreurs == 0 else "Échec ChoixDuche")
	quit(1 if _erreurs else 0)


func _attendre(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_erreurs += 1


## Sans serveur, la liste des cartes échoue : le test fournit ensuite celle du catalogue.
func _ouvrir_accueil(carte: String = "desert") -> Control:
	root.get_node("Router").current_map_id = carte
	var ecran: Control = (load(ACCUEIL) as PackedScene).instantiate()
	root.add_child(ecran)
	_decor(ecran).set_process(false)
	await process_frame
	return ecran


func _decor(ecran: Control) -> DecorAccueil:
	return ecran.get_node("%DecorAccueil")


func _choisir_en_solo(ecran: Control, cartes: Array[String]) -> Control:
	ecran._cartes = cartes
	var duches: Control = ecran.get_node("%ChoixDuche")
	(ecran.get_node("%Solo") as Button).pressed.emit()
	duches.proposer(cartes, root.get_node("Router").current_map_id)
	return duches


func _fermer(ecran: Control) -> void:
	ecran.queue_free()
	await process_frame


func _verifier_format(format: Vector2i) -> void:
	root.size = format
	var ecran: Control = await _ouvrir_accueil()
	var place: Rect2 = Rect2(Vector2.ZERO, ecran.size).grow(1)
	var duches: Control = _choisir_en_solo(ecran, CARTES)
	for carte: String in CARTES:
		duches.viser(carte)
		for _image: int in 3:
			await process_frame
		var panneau: Rect2 = (duches.get_node("%PanneauDuche") as Control).get_global_rect()
		var barre: Rect2 = (duches.get_node("%BarreDuches") as Control).get_global_rect()
		_attendre(place.encloses(panneau), "%s : le panneau sort de l’écran en %s" % [carte, format])
		_attendre(place.encloses(barre), "%s : les blasons sortent de l’écran en %s" % [carte, format])
		_attendre(not panneau.intersects(barre), "%s : le panneau couvre les blasons en %s" % [carte, format])
	ecran._revenir()
	await _verifier_livres(ecran, format, place)
	await _fermer(ecran)


func _verifier_livres(ecran: Control, format: Vector2i, place: Rect2) -> void:
	var livres: Control = ecran.get_node("%LivresAccueil")
	var feuille: FeuilleAccueil = livres.get_node("%FeuilleLivre")
	for nom: String in ["Classement", "Bestiaire", "Arsenal"]:
		var fanion: Button = ecran.get_node("%" + nom)
		fanion.pressed.emit()
		_remplir(nom, livres.get_node("%DefilementLivre").get_child(0))
		for _image: int in 5:
			await process_frame
		var bords: Rect2 = feuille.get_global_rect()
		_attendre(livres.visible and place.encloses(bords), "%s sort de l’écran en %s" % [nom, format])
		_attendre(absf(bords.get_center().x - ecran.size.x * 0.5) < 1.0, "%s est centré en %s" % [nom, format])
		var retour: Rect2 = (livres.get_node("%RetourLivre") as Control).get_global_rect()
		_attendre(place.encloses(retour), "Le retour de %s reste visible en %s" % [nom, format])
		if format.y >= GRAND_ECRAN and format.x > format.y:
			_attendre(not feuille.defilement.get_v_scroll_bar().visible, "%s défile en %s" % [nom, format])
		if nom == "Classement":
			await _verifier_classement(livres, format)
		ecran._revenir()
		_attendre(not livres.visible and fanion.has_focus(), "Échap ferme %s et rend la main au fanion" % nom)


## Vingt joueurs défilent dans la liste ; la place du joueur, au-dessus, ne défile jamais.
func _verifier_classement(livres: Control, format: Vector2i) -> void:
	# Un tableau neuf n'a pas interrogé le serveur absent : aucune réponse tardive ne l'efface.
	livres.fermer()
	var tableau: Control = load("res://ui/home/TableauClassement.gd").new()
	livres._ouvrir("Classement", tableau)
	_remplir("Classement", tableau)
	for _image: int in 5:
		await process_frame
	var liste: ScrollContainer = tableau._liste
	var place: Label = tableau._place
	_attendre(place.text == "Toi : 42e sur 120 · vague 3", "La place du joueur est annoncée : « %s »" % place.text)
	_attendre(tableau._lignes.get_child_count() == 20, "Les vingt premiers sont listés")
	_attendre(liste.get_v_scroll_bar().visible and not liste.is_ancestor_of(place),
		"La liste défile sans emporter la place du joueur en %s" % format)
	liste.grab_focus()
	for _appui: int in 30:
		var bas: InputEventAction = InputEventAction.new()
		bas.action = &"ui_down"
		bas.pressed = true
		root.push_input(bas)
	await process_frame
	var dernier: Rect2 = (tableau._lignes.get_child(19) as Control).get_global_rect()
	_attendre(liste.get_global_rect().grow(1).encloses(dernier), "Le clavier atteint le vingtième en %s" % format)
	tableau._presenter(LeaderboardDto.from_variant({"top": [{"rank": 1, "username": "Essai", "bestWave": 9}],
		"me": {"rank": 1, "username": "Essai", "bestWave": 9}, "total": 1}))
	await process_frame
	await process_frame
	_attendre(place.text == "Toi : 1er sur 1 · vague 9", "Le premier se lit « 1er » : « %s »" % place.text)
	_attendre(not liste.get_v_scroll_bar().visible, "Un classement court ne défile pas en %s" % format)
	tableau._presenter(LeaderboardDto.from_variant({"top": [{"rank": 1, "username": "Ada", "bestWave": 9}], "me": null, "total": 1}))
	_attendre(place.text == tableau.HORS_CLASSEMENT, "Sans vague, le joueur sait comment entrer au classement")


## Le serveur est absent : on présente des données de la même taille que les vraies.
func _remplir(nom: String, livre: Node) -> void:
	if nom == "Classement":
		var joueurs: Array[Dictionary] = []
		for rang: int in range(1, 21):
			joueurs.append({"rank": rang, "username": "Joueur %d" % rang, "bestWave": 50 - rang})
		livre._cartes.assign(CARTES)
		livre._dresser_onglets()
		livre._presenter(LeaderboardDto.from_variant({"top": joueurs, "me": {"rank": 42, "username": "Essai", "bestWave": 3}, "total": 120}))
	elif nom == "Arsenal":
		var niveaux: Array[Dictionary] = []
		for niveau: int in range(1, 4):
			niveaux.append({"level": niveau, "damage": 12, "range": 3.5, "maxHp": 150, "upgradeCost": 100})
		var defenses: Array[TowerSpecDto] = TowerSpecDto.list_from([
			{"type": "ARCHER", "cost": 50, "levels": niveaux}, {"type": "MAGE", "cost": 80, "levels": niveaux}])
		livre.presenter(defenses, CARTES)


func _verifier_passage() -> void:
	root.size = Vector2i(1280, 720)
	var ecran: Control = await _ouvrir_accueil()
	var decor: DecorAccueil = _decor(ecran)
	_choisir_en_solo(ecran, CARTES)
	_attendre(not decor._sur_plateau, "Le panorama reste visible pendant que les nuages arrivent")
	decor._animer(DecorAccueil.FERMER)
	_attendre(decor._sur_plateau, "Le plateau apparaît derrière les nuages fermés")
	decor._animer(DecorAccueil.OUVRIR)
	_attendre(_nuages(decor) == 0.0, "Les nuages s’écartent entièrement")
	ecran._revenir()
	decor._animer(DecorAccueil.FERMER * 0.5)
	# Le joueur change d’avis au milieu des nuages : il ne reste pas devant le mauvais décor.
	(ecran.get_node("%Solo") as Button).pressed.emit()
	for _etape: int in 8:
		decor._animer(1.0)
	_attendre(decor._sur_plateau and _nuages(decor) == 0.0, "Un demi-tour finit sur le plateau")
	ecran._revenir()
	for _etape: int in 8:
		decor._animer(1.0)
	_attendre(not decor._sur_plateau and _nuages(decor) == 0.0, "Le retour finit sur le panorama")
	_attendre((ecran.get_node("%Solo") as Button).has_focus(), "Le retour rend la main au mode choisi")
	await _fermer(ecran)


func _nuages(decor: DecorAccueil) -> float:
	return float(decor._finition.get_shader_parameter(&"nuages"))


func _verifier_panneau() -> void:
	var ecran: Control = await _ouvrir_accueil()
	var duches: Control = _choisir_en_solo(ecran, CARTES)
	var textes: Dictionary[String, bool] = {}
	for carte: String in CARTES:
		duches.viser(carte)
		_attendre((duches.get_node("%NomDuche") as Label).text == MapNames.label(carte), "%s porte son nom" % carte)
		_attendre((duches.get_node("%Surtitre") as Label).text == MapNames.titre(carte), "%s annonce son titre" % carte)
		textes[(duches.get_node("%Description") as Label).text] = true
		_attendre((duches.get_node("%MissionSolkar") as Control).visible == (carte == "desert"),
			"La mission de Solkar n’est proposée qu’en été (%s)" % carte)
		_attendre(root.get_node("Router").current_map_id == carte, "Le choix de %s est retenu" % carte)
	_attendre(textes.size() == CARTES.size(), "Chaque duché a sa description")
	ecran._revenir()
	(ecran.get_node("%Coop") as Button).pressed.emit()
	duches.viser("desert")
	_attendre((duches.get_node("%Defendre") as Button).text == "Ouvrir le salon coopératif", "La coopération ouvre un salon")
	_attendre(not (duches.get_node("%MissionSolkar") as Control).visible, "La mission reste en solo")
	var catalogue: Array[String] = ["desert", "nouvelle"]
	duches.proposer(catalogue, "nouvelle")
	_attendre(duches.carte_visee() == "nouvelle" and not (duches.get_node("%Defendre") as Button).disabled,
		"Une carte ajoutée au serveur reste jouable")
	duches.proposer(CARTES, "disparue")
	_attendre(duches.carte_visee() == CARTES[0], "Une carte retirée du serveur laisse la première")
	await _fermer(ecran)


func _verifier_clavier() -> void:
	var ecran: Control = await _ouvrir_accueil("spring")
	var duches: Control = _choisir_en_solo(ecran, CARTES)
	for attendu: String in ["desert", "autumn", "fourche", "spring"]:
		duches._input(_touche(&"ui_right"))
		_attendre(duches.carte_visee() == attendu, "Droite mène à %s" % attendu)
	duches._input(_touche(&"ui_left"))
	_attendre(duches.carte_visee() == "fourche", "Gauche revient en arrière")
	_attendre((duches.get_node("%Defendre") as Button).has_focus(), "Entrée défend le duché montré")
	await _fermer(ecran)


func _touche(action: StringName) -> InputEventAction:
	var evenement: InputEventAction = InputEventAction.new()
	evenement.action = action
	evenement.pressed = true
	return evenement


func _verifier_serveur_injoignable() -> void:
	# Port fermé : un serveur de développement ou de la CI répondrait sur l’adresse habituelle.
	var adresse: String = ProjectSettings.get_setting(REGLAGE_API)
	ProjectSettings.set_setting(REGLAGE_API, "http://127.0.0.1:1")
	var ecran: Control = await _ouvrir_accueil()
	var duches: Control = ecran.get_node("%ChoixDuche")
	(ecran.get_node("%Solo") as Button).pressed.emit()
	var bouton: Button = duches.get_node("%Defendre")
	# L’accueil doit annoncer la panne lui-même, une fois la demande échouée.
	var limite: int = Time.get_ticks_msec() + 10000
	while bouton.text != "Réessayer" and Time.get_ticks_msec() < limite:
		await process_frame
	_attendre(bouton.text == "Réessayer" and bouton.has_focus(), "Une panne propose de réessayer")
	_attendre(not (duches.get_node("%BarreDuches") as Control).visible, "Sans carte, pas de blason")
	var demandes: Array[bool] = []
	duches.reessai_demande.connect(func() -> void: demandes.append(true))
	bouton.pressed.emit()
	_attendre(demandes.size() == 1, "Le bouton relance la demande")
	await _fermer(ecran)
	ProjectSettings.set_setting(REGLAGE_API, adresse)
