extends SceneTree
## Le panorama en relief remplit l’écran à tous les formats, et les châteaux de l’atlas
## restent sous leurs boutons. L’accueil s’ouvre sur « Jouer », puis sur le menu.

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
	decor.afficher_atlas(true, false)
	await process_frame
	var monde: Rect2 = decor.rectangle_monde()
	var relief: ReliefAccueil = decor.get_node("%Relief")
	var vue: Vector2 = Vector2((decor.get_node("%Vue") as SubViewport).size)
	for duche: Dictionary in DecorAccueil.DUCHES:
		var position: Vector2 = duche["position"]
		var demi: float = float(duche["largeur"]) * 0.5
		var facteur: float = monde.size.x / DecorAccueil.PANORAMA.x
		var bouton: Rect2 = Rect2(monde.position + (position - Vector2(demi, 0)) * facteur,
			Vector2(demi * 2.0, float(duche["base"]) - position.y) * facteur)
		_attendre(ecran.grow(1).encloses(bouton), "%s sort de l’écran en %s" % [duche["id"], format])
		# Le relief éloigne plus ou moins chaque château. Sa place à l’image ne doit pas en dépendre.
		for recul: float in [20.0, 45.0]:
			var vu: Vector2 = relief.place_a_l_image(ReliefAccueil.poser(position, recul)) / vue * decor.size
			_attendre(vu.distance_to(monde.position + position * facteur) < 1.5,
				"%s décalé de son bouton en %s" % [duche["id"], format])
	for _seconde: int in 20:
		decor._alleger_si_lent(20.0)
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
		ecran.queue_free()
		await process_frame
	session.compte_connu = false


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
