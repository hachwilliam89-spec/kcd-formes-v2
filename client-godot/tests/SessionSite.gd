extends SceneTree
## Un joueur connecté à la version Phaser garde son compte en passant à Godot :
## les deux jeux partagent l'adresse du site, donc le stockage du navigateur.

var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var session: Node = root.get_node("Session")
	_vider(session)
	for illisible: String in ["", "null", "pas du json", "[]", '{"state":null}', '{"state":{"token":null,"player":null}}', '{"state":{"token":"jeton"}}']:
		session.reprendre_session_du_site(illisible)
		_exiger(not session.is_logged_in() and not session.compte_connu, "Aucune session à reprendre : " + illisible)

	session.reprendre_session_du_site('{"state":{"token":"jeton","player":{"playerId":"p1","username":"Aldric"},"isAuthenticated":true},"version":0}')
	_exiger(session.token == "jeton" and session.player_id == "p1" and session.username == "Aldric", "La session du site est reprise")
	_exiger(session.compte_connu, "L'accueil propose la connexion, pas l'inscription")
	_exiger(FileAccess.file_exists(session.FILE_PATH), "La session est gardée pour la prochaine ouverture")

	session.clear()
	_exiger(FileAccess.file_exists(session.FILE_PATH), "Après une déconnexion, la session du site n'est plus reprise")
	_vider(session)
	quit(1 if _echecs else 0)


func _vider(session: Node) -> void:
	session.compte_connu = false
	session.clear()


func _exiger(condition: bool, message: String) -> void:
	if condition:
		return
	_echecs += 1
	push_error(message)
