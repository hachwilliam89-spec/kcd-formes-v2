class_name RepriseSolo
extends RefCounted
## Le serveur conserve la partie. GET /games/{id} ne précise pas le duché.

var partie: String = ""
var carte: String = ""
var erreur: String = ""
var _section: String
var _fichier: String


func _init(serveur: String, compte: String, fichier: String = "user://solo.cfg") -> void:
	_fichier = fichier
	_section = _cle(serveur, compte)
	if _section.is_empty():
		return
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_fichier) != OK:
		return
	var id: Variant = cfg.get_value(_section, "partie", "")
	var duche: Variant = cfg.get_value(_section, "carte", "")
	if id is String and duche is String and not duche.is_empty() and _id_valide(id):
		partie = id
		carte = duche


func _id_valide(id: String) -> bool:
	var format: RegEx = RegEx.create_from_string("^[a-fA-F0-9]{8}(-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}$")
	return format.search(id) != null


func _cle(serveur: String, compte: String) -> String:
	if serveur.is_empty() or compte.is_empty():
		return ""
	return JSON.stringify([serveur, compte]).sha256_text()


func correspond(serveur: String, compte: String) -> bool:
	return not _section.is_empty() and _section == _cle(serveur, compte)


func disponible_sur(duche: String) -> bool:
	return not partie.is_empty() and carte == duche


func enregistrer(id: String, duche: String) -> void:
	if _section.is_empty() or not _id_valide(id) or duche.is_empty():
		return
	partie = id
	carte = duche
	_ecrire()


func oublier() -> void:
	partie = ""
	carte = ""
	_ecrire()


func _ecrire() -> void:
	# Relire les autres comptes avant toute modification.
	var cfg: ConfigFile = ConfigFile.new()
	if FileAccess.file_exists(_fichier) and cfg.load(_fichier) != OK:
		push_warning("Fichier de reprise illisible")
		return
	# Une partie oubliée laisse des valeurs vides. Effacer la section viderait le fichier, et
	# l'export web n'enregistre pas ce changement : la partie reviendrait au rechargement.
	cfg.set_value(_section, "partie", partie)
	cfg.set_value(_section, "carte", carte)
	if cfg.save(_fichier) != OK:
		push_warning("Reprise solo non sauvegardée")


func lire(resultat: ApiResult) -> GameStateDto:
	erreur = ""
	if not resultat.ok:
		# GameService.loadOwnedGame renvoie aussi 400 pour une partie d’un autre joueur.
		if resultat.status in [400, 403, 404, 410]:
			oublier()
			erreur = "Cette partie n’est plus disponible."
		else:
			erreur = resultat.error
		return null
	var etat: GameStateDto = GameStateDto.from_variant(resultat.data)
	if etat == null or etat.game_id != partie or etat.status.is_empty():
		erreur = "État de partie illisible."
		return null
	if etat.is_over():
		oublier()
		erreur = "Cette partie est terminée."
		return null
	var corps: Dictionary = DtoParse.dict(resultat.data)
	var plateau: Dictionary = DtoParse.dict(corps.get("map"))
	var champs: Array = ["waveNumber", "gold", "castleHp", "castleMaxHp", "awaitingBonusChoice"]
	if not corps.has_all(champs) or not plateau.get("towers") is Array:
		erreur = "État de partie incomplet."
		return null
	if etat.awaiting_bonus_choice and etat.available_bonuses.is_empty():
		erreur = "Choix de bonus incomplet."
		return null
	return etat
