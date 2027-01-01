extends Node
## Serveur HTTP minimal sur la boucle locale. Il joue la vague avant de couper la
## réponse : c'est le cas qui distingue une vague perdue d'une vague jamais partie.

enum Coupure { AUCUNE, AVANT_LA_VAGUE, APRES_LA_VAGUE }

const PARTIE: String = "00000000-0000-0000-0000-000000000051"

var coupure: Coupure = Coupure.AUCUNE
## Renvoyé à la place de la réponse de lancement (0 : réponse normale ou coupure).
var code_lancement: int = 0
var lecture_coupee: bool = false
var lancements: int = 0
var lectures: int = 0
var vague: int = 0
var renfort_choisi: bool = false
var statut: String = "IN_PROGRESS"
## Statut de la partie une fois la prochaine vague jouée.
var statut_apres_vague: String = "IN_PROGRESS"
var catalogue: Array = [{"type": "ARCHER", "cost": 50, "unlockWave": 0, "levels": []}]
var cases_constructibles: Array = []
var taille: Vector2i = Vector2i(3, 3)
var tours: Array = []
## Or dépensé en améliorations.
var depenses: int = 0
var priorites_demandees: Array[String] = []
## Dégâts de siège infligés au neuvième tick du replay.
var siege: Array = []
## Durée du replay, en ticks.
var ticks: int = 1
## Saison de la carte ; vide : aucune règle saisonnière.
var terrain: String = ""
## Ennemis annoncés pour la prochaine vague, puis présents à chaque tick du replay.
var types_annonces: Array = ["GOBLIN"]
var ennemis: Array = []
var _ecoute: TCPServer = TCPServer.new()
var _connexions: Array[StreamPeerTCP] = []
var _recus: Dictionary[StreamPeerTCP, String] = {}


func demarrer() -> String:
	if _ecoute.listen(0, "127.0.0.1") != OK:
		return ""
	return "http://127.0.0.1:%d" % _ecoute.get_local_port()


func _process(_delta: float) -> void:
	while _ecoute.is_connection_available():
		var nouvelle: StreamPeerTCP = _ecoute.take_connection()
		_connexions.append(nouvelle)
		_recus[nouvelle] = ""
	for connexion: StreamPeerTCP in _connexions.duplicate():
		connexion.poll()
		if connexion.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_connexions.erase(connexion)
			_recus.erase(connexion)
			continue
		var disponibles: int = connexion.get_available_bytes()
		if disponibles > 0:
			_recus[connexion] += connexion.get_utf8_string(disponibles)
		if _est_complete(_recus[connexion]):
			_traiter(connexion, _recus[connexion].get_slice("\r\n", 0), _recus[connexion].get_slice("\r\n\r\n", 1))
			_connexions.erase(connexion)
			_recus.erase(connexion)


func _est_complete(requete: String) -> bool:
	var fin: int = requete.find("\r\n\r\n")
	if fin < 0:
		return false
	var taille: RegExMatch = RegEx.create_from_string("(?i)content-length: *(\\d+)").search(requete)
	return taille == null or requete.substr(fin + 4).to_utf8_buffer().size() >= int(taille.get_string(1))


func _traiter(connexion: StreamPeerTCP, ligne: String, corps: String) -> void:
	var chemin: String = ligne.get_slice(" ", 1)
	if chemin.ends_with("/waves/start") or chemin.ends_with("/campagne/mission"):
		_lancer(connexion, chemin.ends_with("/mission"))
	elif chemin.ends_with("/waves/next"):
		_repondre(connexion, 200, {"waveNumber": vague + 1, "enemyTypes": types_annonces})
	elif chemin.ends_with("/games/" + PARTIE):
		lectures += 1
		if lecture_coupee:
			connexion.disconnect_from_host()
			return
		_repondre(connexion, 200, _etat())
	elif chemin.ends_with("/games"):
		_repondre(connexion, 201, _etat())
	elif chemin.ends_with("/bonus/choose"):
		renfort_choisi = true
		_repondre(connexion, 200, _etat())
	elif chemin.ends_with("/towers") and ligne.begins_with("POST"):
		_poser(connexion, JSON.parse_string(corps))
	elif chemin.ends_with("/upgrade"):
		tours[0]["level"] += 1
		depenses += 100
		_repondre(connexion, 200, tours[0])
	elif chemin.ends_with("/targeting"):
		tours[0]["targetingMode"] = JSON.parse_string(corps)["mode"]
		priorites_demandees.append(tours[0]["targetingMode"])
		_repondre(connexion, 200, tours[0])
	elif chemin.ends_with("/towers"):
		_repondre(connexion, 200, catalogue)
	elif chemin.ends_with("/players/me"):
		_repondre(connexion, 200, {"bestWave": vague})
	else:
		_repondre(connexion, 200, {"id": "hiver", "width": taille.x, "height": taille.y, "castle": {"x": 2, "y": 1},
			"buildableCells": cases_constructibles, "terrain": terrain})


func _poser(connexion: StreamPeerTCP, demande: Dictionary) -> void:
	demande["id"] = "tour-%d" % tours.size()
	demande["type"] = demande["towerType"]
	tours.append(demande)
	_repondre(connexion, 201, demande)


func _lancer(connexion: StreamPeerTCP, mission: bool) -> void:
	lancements += 1
	if coupure == Coupure.AVANT_LA_VAGUE:
		connexion.disconnect_from_host()
		return
	if code_lancement >= 400 and code_lancement < 500:
		_repondre(connexion, code_lancement, {"error": "Refus du serveur"})
		return
	vague += 1
	statut = statut_apres_vague
	if coupure == Coupure.APRES_LA_VAGUE:
		connexion.disconnect_from_host()
		return
	if code_lancement >= 500:
		_repondre(connexion, code_lancement, null)
		return
	var replay: Array = []
	for numero: int in ticks:
		replay.append({"tick": numero, "castleHp": _chateau(), "enemies": ennemis,
			"towerDamageEvents": siege if numero == 8 else []})
	var resultat: Dictionary = {"number": vague, "status": "VICTORY", "goldEarned": 15,
		"castleHp": _chateau(), "castleMaxHp": 100, "gameStatus": statut,
		"ticks": replay}
	_repondre(connexion, 200, {"vague": resultat, "heros": [], "partie": _etat()} if mission else resultat)


func _chateau() -> int:
	return 0 if statut == "DEFEAT" else 100 - 10 * vague


func _etat() -> Dictionary:
	var palier: bool = statut == "IN_PROGRESS" and vague > 0 and vague % 5 == 0 and not renfort_choisi
	return {"gameId": PARTIE, "status": statut, "waveNumber": vague, "gold": 100 + 15 * vague - depenses,
		"castleHp": _chateau(), "castleMaxHp": 100, "map": {"towers": tours}, "awaitingBonusChoice": palier,
		"availableBonuses": [{"type": "CASTLE_REPAIR", "label": "Maçons"}] if palier else []}


func _repondre(connexion: StreamPeerTCP, code: int, donnees: Variant) -> void:
	var corps: PackedByteArray = JSON.stringify(donnees).to_utf8_buffer()
	var entete: String = "HTTP/1.1 %d Essai\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n"
	connexion.put_data((entete % [code, corps.size()]).to_utf8_buffer())
	connexion.put_data(corps)
