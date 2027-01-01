extends SceneTree
## Essayer sans compte : la session d’invité est gardée, l’accueil mène au compte au lieu de
## la coop et du versus, et le bilan invite à s’inscrire sans bloquer une nouvelle partie.

const ETAT_DEFAITE: Dictionary = {"gameId": "survie", "status": "DEFEAT", "waveNumber": 7}

var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var session: Node = root.get_node("Session")
	session.compte_connu = false
	session.clear()
	_verifier_session(session)
	await _verifier_titre(session)
	for invite: bool in [true, false]:
		_ouvrir(session, invite)
		await _verifier_menu(invite)
		await _verifier_bilan(invite)
		_verifier_classement(invite)
	_ouvrir(session, true)
	await _verifier_creation_de_compte()
	session.compte_connu = false
	session.clear()
	root.get_node("Sound").queue_free()
	await create_timer(0.2).timeout
	quit(1 if _echecs else 0)


func _ouvrir(session: Node, invite: bool) -> void:
	session.open(AuthResponseDto.from_variant(
		{"token": "jeton", "playerId": "p1", "username": "Essai", "guest": invite}))


func _verifier_session(session: Node) -> void:
	_ouvrir(session, true)
	_exiger(session.invite and not session.compte_connu, "Un invité n’est pas un compte connu")
	session.invite = false
	session._load()
	_exiger(session.invite, "L’invité est retrouvé à la prochaine ouverture")
	_ouvrir(session, false)
	_exiger(not session.invite and session.compte_connu, "Le compte créé remplace l’invité")
	session.compte_connu = false
	session.clear()
	session.reprendre_session_du_site(
		'{"state":{"token":"jeton","player":{"playerId":"p1","username":"Essai","guest":true}}}')
	_exiger(session.invite and not session.compte_connu, "L’invité du site reste un invité")
	session.clear()
	_exiger(not session.invite, "Fermer la session oublie l’invité")


func _verifier_titre(_session: Node) -> void:
	var ecran: Control = await _afficher("res://ui/login/Login.tscn")
	var essayer: Button = ecran.get_node_or_null("%Essayer")
	_exiger(essayer != null and essayer.is_visible_in_tree(), "L’essai sans compte est proposé dès le titre")
	_exiger((ecran.get_node("%Commencer") as Button).has_focus(), "« Jouer » reste la première action")
	_exiger((ecran.get_node("%LegendeTitre") as Label).text.contains("pas classé"),
		"Le titre prévient que le score n’est pas classé")
	await _fermer(ecran)


func _verifier_menu(invite: bool) -> void:
	var ecran: Control = await _afficher("res://ui/home/Home.tscn")
	var compte: Button = ecran.get_node("%Deconnexion")
	_exiger((compte.text == "Créer un compte") == invite, "Le menu propose un compte à l’invité seulement")
	(ecran.get_node("%Coop") as Button).grab_focus()
	_exiger((ecran.get_node("%Legende") as Label).text.contains("compte") == invite,
		"La coop dit à l’invité qu’il faut un compte")
	await _fermer(ecran)


func _verifier_bilan(invite: bool) -> void:
	var bilan: Control = await _afficher("res://game/hud/BilanSolo.tscn")
	bilan.call("presenter", GameStateDto.from_variant(ETAT_DEFAITE), 7)
	var invitation: Control = bilan.get_node("%InvitationCompte")
	_exiger(invitation.is_visible_in_tree() == invite, "Le bilan n’invite à s’inscrire que sans compte")
	_exiger((bilan.get_node("%NouvellePartie") as Button).is_visible_in_tree(), "Rejouer reste possible")
	var demandes: Array[bool] = []
	bilan.connect("compte_demande", func() -> void: demandes.append(true))
	(bilan.get_node("%CreerCompte") as Button).pressed.emit()
	_exiger(demandes.size() == 1, "Le bouton du bilan mène au compte")
	await _fermer(bilan)


func _verifier_classement(invite: bool) -> void:
	# Chargé ici : ce script utilise les autoloads, absents à la compilation du test.
	var tableau: Control = (load("res://ui/home/TableauClassement.gd") as GDScript).new()
	root.add_child(tableau)
	var classement: LeaderboardDto = LeaderboardDto.from_variant(
		{"top": [{"rank": 1, "username": "Alix", "bestWave": 4}], "me": null, "total": 1})
	_exiger(str(tableau.call("_phrase_de_place", classement)).contains("Crée un compte") == invite,
		"Le classement dit à l’invité qu’il faut un compte")
	tableau.free()


func _verifier_creation_de_compte() -> void:
	var ecran: Control = await _afficher("res://ui/login/Login.tscn")
	_exiger((ecran.get_node("%Email") as Control).is_visible_in_tree(), "L’invité arrive sur l’inscription")
	_exiger((ecran.get_node("%PhraseCompte") as Label).text.contains("progression"),
		"L’inscription promet de garder la progression")
	_exiger(not (ecran.get_node("%EssayerFormulaire") as Control).visible, "Un invité ne redevient pas invité")
	await _fermer(ecran)


func _afficher(chemin: String) -> Control:
	var ecran: Control = (load(chemin) as PackedScene).instantiate()
	root.add_child(ecran)
	await process_frame
	return ecran


func _fermer(ecran: Control) -> void:
	ecran.queue_free()
	await process_frame


func _exiger(condition: bool, message: String) -> void:
	if condition:
		return
	_echecs += 1
	push_error(message)
