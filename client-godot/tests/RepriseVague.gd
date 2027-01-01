extends SceneTree
## Coupures pendant le lancement d'une vague, par le vrai client HTTP, sur la boucle locale.
## Une vague jouée par le serveur ne doit jamais être suivie d'un second lancement à l'aveugle.

const REGLAGE_API: String = "war_seasons/network/api_base_url"
const DELAI_MS: int = 8000

var _serveur: Node
var _jeu: Control
var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	# Avec les sons synchronisés, une piste encore en lecture fuirait à la sortie.
	var son: Node = root.get_node("Sound")
	son.muted = true
	await _vague_jouee_reponse_perdue()
	await _erreur_du_proxy()
	await _vague_jamais_partie()
	await _relecture_coupee()
	await _palier_de_bonus()
	await _defaite()
	await _mission()
	await _refus_du_serveur()
	son.music("")
	await create_timer(0.8).timeout
	quit(1 if _echecs else 0)


func _vague_jouee_reponse_perdue() -> void:
	await _ouvrir()
	_serveur.coupure = _serveur.Coupure.APRES_LA_VAGUE
	await _appuyer()
	_exiger(_jeu._state.wave_number == 1 and _serveur.lancements == 1, "La vague jouée est retrouvée")
	_exiger(_info().contains("Vague 1") and _info().contains("+15 or") and _info().contains("−10 PV"),
		"Le joueur apprend le résultat de la vague non montrée : " + _info())
	_exiger(_bouton().text.contains("vague 2") and not _bouton().disabled, "Le bouton annonce la vague suivante")
	_serveur.coupure = _serveur.Coupure.AUCUNE
	await _appuyer()
	_exiger(_serveur.vague == 2 and _info().begins_with("Vague 2 repoussée"), "La partie continue : " + _info())
	await _fermer()


func _erreur_du_proxy() -> void:
	await _ouvrir()
	_serveur.code_lancement = 504
	await _appuyer()
	_exiger(_jeu._state.wave_number == 1 and _bouton().text.contains("vague 2"), "Une erreur 504 peut cacher une vague jouée")
	await _fermer()


func _vague_jamais_partie() -> void:
	await _ouvrir()
	_serveur.coupure = _serveur.Coupure.AVANT_LA_VAGUE
	await _appuyer()
	_exiger(_jeu._state.wave_number == 0 and _bouton().text.contains("vague 1") and not _bouton().disabled,
		"Une vague jamais partie peut être relancée")
	_exiger(_info().contains("pas été lancée"), "Le joueur sait que rien n'a été joué : " + _info())
	_serveur.coupure = _serveur.Coupure.AUCUNE
	await _appuyer()
	_exiger(_serveur.vague == 1 and _info().begins_with("Vague 1 repoussée"), "La vague 1 est montrée : " + _info())
	await _fermer()


func _relecture_coupee() -> void:
	await _ouvrir()
	_serveur.coupure = _serveur.Coupure.APRES_LA_VAGUE
	_serveur.lecture_coupee = true
	await _appuyer()
	_exiger(_bouton().text == "Réessayer" and not _bouton().disabled, "La vérification peut être relancée")
	_exiger(_jeu._tower_bar.busy, "Aucune pose tant que l'état est inconnu")
	await _appuyer()
	_exiger(_serveur.lancements == 1 and _serveur.lectures == 2, "Réessayer relit sans relancer de vague")
	_serveur.lecture_coupee = false
	await _appuyer()
	_exiger(_serveur.lancements == 1 and _bouton().text.contains("vague 2"), "Le retour du réseau rend la main")
	await _fermer()


func _palier_de_bonus() -> void:
	await _ouvrir(4)
	_serveur.coupure = _serveur.Coupure.APRES_LA_VAGUE
	await _appuyer()
	_exiger(_jeu._bilan.visible and _jeu._state.awaiting_bonus_choice, "Le choix de renfort reste proposé")
	_exiger(_jeu._hud._phase.text == "RÉCOMPENSE", "Le bandeau annonce la récompense")
	_jeu._on_bonus_chosen("CASTLE_REPAIR")
	await _attendre_la_main()
	_exiger(_jeu._hud._phase.text == "PRÉPARATION", "Le renfort choisi rend la préparation : " + _jeu._hud._phase.text)
	await _fermer()


func _defaite() -> void:
	await _ouvrir()
	_serveur.coupure = _serveur.Coupure.APRES_LA_VAGUE
	_serveur.statut_apres_vague = "DEFEAT"
	await _appuyer()
	_exiger(_jeu._bilan.visible and _jeu._state.is_over(), "La défaite est annoncée")
	_exiger(_jeu._sauvegarde.partie.is_empty(), "Une partie perdue n'est plus proposée à la reprise")
	await _fermer()


func _mission() -> void:
	await _ouvrir(0, "DEPLOYER")
	_serveur.coupure = _serveur.Coupure.APRES_LA_VAGUE
	_serveur.statut_apres_vague = "MISSION_ACCOMPLIE"
	await _appuyer()
	_exiger(_bouton().text == "Retour au conseil" and _info().contains("Solkar tient"),
		"La mission jouée montre son bilan : " + _info())
	await _fermer()


func _refus_du_serveur() -> void:
	await _ouvrir()
	_serveur.code_lancement = 409
	await _appuyer()
	_exiger(_info() == "Refus du serveur" and _serveur.lectures == 0, "Un refus explicite ne demande pas de vérification")
	await _fermer()


func _ouvrir(vague: int = 0, ordre: String = "") -> void:
	_serveur = load("res://tests/doublures/ServeurSolo.gd").new()
	_serveur.vague = vague
	root.add_child(_serveur)
	ProjectSettings.set_setting(REGLAGE_API, _serveur.demarrer())
	root.get_node("Session").player_id = "essai"
	var routeur: Node = root.get_node("Router")
	routeur.current_map_id = "hiver"
	routeur.ordre_mission = ordre
	routeur.heros_mission = "" if ordre.is_empty() else "SOLKAR"
	_jeu = load("res://game/Game.tscn").instantiate()
	root.add_child(_jeu)
	# Une bulle du tutoriel suspendrait le rejeu.
	if _jeu._tutoriel.est_actif():
		_jeu._tutoriel.basculer()
	await _attendre_la_main()


func _fermer() -> void:
	_jeu.queue_free()
	_serveur.queue_free()
	await process_frame


func _appuyer() -> void:
	_bouton().pressed.emit()
	await _attendre_la_main()


## Le joueur a la main quand le bouton de vague ou le bilan attend une action.
func _attendre_la_main() -> void:
	var limite: int = Time.get_ticks_msec() + DELAI_MS
	while Time.get_ticks_msec() < limite:
		await process_frame
		var bouton_pret: bool = _bouton().visible and not _bouton().disabled
		if _jeu._state != null and (bouton_pret or _jeu._bilan.visible) and root.get_node("Api").get_child_count() == 0:
			return
	_exiger(false, "Aucune commande disponible après %d ms : %s" % [DELAI_MS, _info()])


func _bouton() -> Button:
	return _jeu._wave_button


func _info() -> String:
	return _jeu._info.text


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
