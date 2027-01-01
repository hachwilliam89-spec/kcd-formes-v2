extends SceneTree
## Une fermeture perd le replay, jamais les bonus encore proposés par le serveur.

const PARTIE: String = "00000000-0000-0000-0000-000000000001"
var _erreurs: int = 0


func _verifier(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_erreurs += 1


func _initialize() -> void:
	var fichier: String = "user://test-reprise-%d.cfg" % Time.get_ticks_usec()
	var alice: RepriseSolo = RepriseSolo.new("serveur", "alice", fichier)
	var bob: RepriseSolo = RepriseSolo.new("serveur", "bob", fichier)
	var ailleurs: RepriseSolo = RepriseSolo.new("autre", "alice", fichier)
	alice.enregistrer(PARTIE, "desert")
	alice.oublier()
	_verifier(RepriseSolo.new("serveur", "alice", fichier).partie.is_empty(), "Partie oubliée après fermeture")
	_verifier(not FileAccess.get_file_as_bytes(fichier).is_empty(),
		"Le navigateur ne garde pas un fichier vidé : il rendrait l’ancienne partie")
	alice.enregistrer(PARTIE, "desert")
	var retour: RepriseSolo = RepriseSolo.new("serveur", "alice", fichier)
	_verifier(retour.partie == PARTIE and retour.carte == "desert", "Relecture après fermeture")
	_verifier(RepriseSolo.new("serveur", "bob", fichier).partie.is_empty(), "Autre compte")
	_verifier(RepriseSolo.new("autre", "alice", fichier).partie.is_empty(), "Autre serveur")
	_verifier(not retour.correspond("serveur", "bob"), "Changement de compte pendant la requête")
	_verifier(retour.disponible_sur("desert"), "Même carte après redémarrage")
	_verifier(not retour.disponible_sur("hiver"), "Autre carte")
	_verifier(not bob.disponible_sur("desert"), "Aucune survie pour ce compte")
	bob.enregistrer(PARTIE, "hiver")
	ailleurs.enregistrer(PARTIE, "automne")
	var etat: Dictionary = {"gameId": PARTIE, "status": "IN_PROGRESS", "waveNumber": 5,
		"gold": 42, "castleHp": 7, "castleMaxHp": 10, "map": {"towers": [{"id": "tour", "type": "ARCHER", "hp": 8}]},
		"awaitingBonusChoice": true, "availableBonuses": [{"type": "OR", "label": "Or"}]}
	var partie: GameStateDto = retour.lire(ApiResult.from_response(200, etat))
	_verifier(partie != null and partie.awaiting_bonus_choice and partie.available_bonuses.size() == 1
		and partie.towers.size() == 1 and partie.towers[0].hp == 8
		and partie.gold == 42 and partie.wave_number == 5, "État et bonus du serveur")
	for code: int in [0, 401, 429, 500, 503, 200]:
		_verifier(retour.lire(ApiResult.from_response(code, null)) == null, "Réponse inutilisable")
		_verifier(RepriseSolo.new("serveur", "alice", fichier).partie == PARTIE, "Réessai possible")
	var incomplet: Dictionary = {"gameId": PARTIE, "status": "IN_PROGRESS"}
	_verifier(retour.lire(ApiResult.from_response(200, incomplet)) == null and retour.partie == PARTIE,
		"Ne pas afficher un plateau vide après une réponse incomplète")
	etat.status = "DEFEAT"
	etat.gameId = "autre"
	_verifier(retour.lire(ApiResult.from_response(200, etat)) == null and retour.partie == PARTIE,
		"Réponse d’une autre partie")
	etat.gameId = PARTIE
	_verifier(retour.lire(ApiResult.from_response(200, etat)) == null and retour.partie.is_empty(),
		"Partie terminée")
	for code: int in [400, 403, 404, 410]:
		retour.enregistrer(PARTIE, "desert")
		retour.lire(ApiResult.from_response(code, null))
		_verifier(RepriseSolo.new("serveur", "alice", fichier).partie.is_empty(), "Partie indisponible")
	_verifier(RepriseSolo.new("serveur", "bob", fichier).carte == "hiver", "Préserver Bob")
	_verifier(RepriseSolo.new("autre", "alice", fichier).carte == "automne", "Préserver l’autre serveur")
	DirAccess.remove_absolute(fichier)
	quit(1 if _erreurs else 0)
