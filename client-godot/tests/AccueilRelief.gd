extends SceneTree
## Le panorama en relief remplit l’écran à tous les formats. L’accueil s’ouvre sur « Jouer »,
## puis sur le menu.

const FORMATS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1280, 960), Vector2i(844, 390),
]
var _erreurs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	for format: Vector2i in FORMATS:
		await _verifier_cadrage(format)
	await _verifier_connexion()
	await _verifier_formulaire()
	await _verifier_accueil()
	_verifier_compte_connu()
	await _couper_la_musique()
	print("OK AccueilRelief" if _erreurs == 0 else "Échec AccueilRelief")
	quit(1 if _erreurs else 0)


## Le lecteur audio rend sa piste avec un léger retard. Quitter pendant la musique du menu
## laisserait ce fichier ouvert, ce que la suite de tests compte comme une erreur.
func _couper_la_musique() -> void:
	root.get_node("Sound").queue_free()
	await create_timer(0.2).timeout


func _attendre(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_erreurs += 1


func _verifier_cadrage(format: Vector2i) -> void:
	root.size = format
	var decor: DecorAccueil = (load("res://ui/home/DecorAccueil.tscn") as PackedScene).instantiate()
	root.add_child(decor)
	await process_frame
	var ecran: Rect2 = Rect2(Vector2.ZERO, decor.size)
	_attendre(decor.rectangle_monde().grow(1).encloses(ecran), "Le panorama laisse un vide en %s" % format)
	var vue: Vector2 = Vector2((decor.get_node("%Vue") as SubViewport).size)
	for _seconde: int in 20:
		if decor._finesse.relever(20.0):
			decor._disposer()
	var allegee: Vector2 = Vector2((decor.get_node("%Vue") as SubViewport).size)
	_attendre(allegee.y < vue.y and allegee.y > vue.y * 0.35, "Un appareil lent allège l’image, sans excès")
	decor.queue_free()
	await process_frame


func _verifier_connexion() -> void:
	root.size = Vector2i(1280, 720)
	var session: Node = root.get_node("Session")
	for connu: bool in [false, true]:
		session.compte_connu = connu
		var ecran: Control = (load("res://ui/login/Login.tscn") as PackedScene).instantiate()
		root.add_child(ecran)
		await process_frame
		var jouer: Button = ecran.get_node("%Commencer")
		_attendre(jouer.has_focus() and jouer.text == "Jouer", "« Jouer » est la première action")
		jouer.pressed.emit()
		_attendre((ecran.get_node("%Formulaire") as Control).visible, "« Jouer » ouvre le compte")
		_attendre((ecran.get_node("%Email") as Control).visible != connu,
			"Inscription à la première visite, connexion ensuite")
		_attendre((ecran.get_node("%PhraseCompte") as Label).text.contains("garde ton classement") != connu,
			"L’inscription dit à quoi sert le compte")
		for aide: String in ["%AideCourriel", "%AideMotDePasse"]:
			_attendre(ecran.has_node(aide) and (ecran.get_node(aide) as Control).is_visible_in_tree() != connu,
				"%s accompagne l’inscription seulement" % aide)
		ecran.queue_free()
		await process_frame
	session.compte_connu = false


## Le formulaire laisse voir le château, tient sans défiler et guide vers le champ oublié.
func _verifier_formulaire() -> void:
	for format: Vector2i in [Vector2i(1100, 665), Vector2i(1920, 1080), Vector2i(1280, 960), Vector2i(390, 844)]:
		root.size = format
		var ecran: Control = (load("res://ui/login/Login.tscn") as PackedScene).instantiate()
		root.add_child(ecran)
		await process_frame
		(ecran.get_node("%Commencer") as Button).pressed.emit()
		await create_timer(0.5).timeout
		var feuille: FeuilleAccueil = ecran.get_node("%Feuille")
		var place: Rect2 = feuille.get_global_rect()
		_attendre(Rect2(Vector2.ZERO, ecran.size).encloses(place), "Le formulaire reste à l’écran en %s" % format)
		_attendre((place.position.x > ecran.size.x * 0.5) == (format.x > format.y * 1.45),
			"Le formulaire laisse la gauche au château s’il en a la place, en %s" % format)
		var champs: Control = ecran.get_node("%Submit").get_parent()
		_attendre(feuille.defilement.size.y >= champs.get_combined_minimum_size().y, "Le formulaire ne défile pas en %s" % format)
		_verifier_saisie(ecran)
		_verifier_flou(ecran)
		ecran.queue_free()
		await process_frame


## Le flou ne se calcule que derrière une fenêtre, et sur une petite image.
func _verifier_flou(ecran: Control) -> void:
	var decor: DecorAccueil = ecran.get_node("%DecorAccueil")
	var flou: SubViewport = decor.get_node("%Estompe")
	_attendre((flou.render_target_update_mode == SubViewport.UPDATE_ALWAYS) == not decor.compte_de_cote(),
		"Le paysage n’est estompé que derrière un formulaire centré")
	_attendre(flou.size.x * 3 < (decor.get_node("%Vue") as SubViewport).size.x, "Le flou se calcule sur une petite image")


func _verifier_saisie(ecran: Control) -> void:
	var secret: LineEdit = ecran.get_node("%Password")
	(ecran.get_node("%Username") as LineEdit).text = "Essai"
	(ecran.get_node("%Submit") as Button).pressed.emit()
	_attendre((ecran.get_node("%Email") as LineEdit).has_focus(), "Le champ oublié reprend la main")
	_attendre((ecran.get_node("%Error") as Label).visible, "Le message dit ce qui manque")
	_attendre(not (ecran.get_node("%AideMotDePasse") as Control).visible, "L’erreur prend la place du conseil")
	(ecran.get_node("%VoirMotDePasse") as Button).button_pressed = true
	_attendre(not secret.secret, "Le mot de passe se montre à la demande")
	(ecran.get_node("%OngletConnexion") as Button).pressed.emit()
	_attendre(not (ecran.get_node("%Email") as Control).visible, "L’onglet mène à la connexion")
	_attendre((ecran.get_node("%Username") as LineEdit).text == "Essai", "Changer d’onglet garde la saisie")


func _verifier_compte_connu() -> void:
	var session: Node = root.get_node("Session")
	session.username = "Essai"
	session.token = "jeton"
	session.compte_connu = true
	session.clear()
	session.compte_connu = false
	session._load()
	_attendre(session.compte_connu, "L’appareil se souvient qu’un compte a servi")
	_attendre(not session.is_logged_in() and session.username.is_empty(), "La déconnexion efface le compte")
	session.compte_connu = false
	session.clear()


func _verifier_accueil() -> void:
	var routeur: Node = root.get_node("Router")
	root.get_node("Session").username = "Essai"
	routeur.ouvrir_sur_titre = true
	var ecran: Control = (load("res://ui/home/Home.tscn") as PackedScene).instantiate()
	root.add_child(ecran)
	await process_frame
	var jouer: Button = ecran.get_node("%Entrer")
	var solo: Button = ecran.get_node("%Solo")
	var legende: Label = ecran.get_node("%Legende")
	_attendre(jouer.has_focus() and not solo.visible, "L’accueil s’ouvre sur « Jouer » seul")
	await process_frame
	_attendre(jouer.get_global_rect().position.y > ecran.size.y * 0.7, "« Jouer » reste sous le château volant")
	_attendre(legende.text.contains("Essai"), "Le joueur est salué par son nom")
	_attendre(not (ecran.get_node("%Cour") as Control).visible, "La cour attend le menu")
	jouer.pressed.emit()
	_attendre(solo.has_focus() and not jouer.visible, "« Jouer » mène au menu")
	var premiere: String = legende.text
	(ecran.get_node("%Coop") as Button).grab_focus()
	_attendre(not legende.text.is_empty() and legende.text != premiere, "Chaque mode est expliqué")
	for nom: String in ["Classement", "Bestiaire", "Arsenal"]:
		_attendre((ecran.get_node("%" + nom) as FanionAccueil).nom == nom, "Le fanion %s porte son nom" % nom)
	var echap: InputEventAction = InputEventAction.new()
	echap.action = &"ui_cancel"
	echap.pressed = true
	ecran._unhandled_key_input(echap)
	_attendre(jouer.has_focus() and not solo.visible, "Échap ramène au titre")
	_attendre(not routeur.ouvrir_sur_titre, "Le titre ne revient pas après une partie")
	ecran.queue_free()
	root.get_node("Session").username = ""
	await process_frame
