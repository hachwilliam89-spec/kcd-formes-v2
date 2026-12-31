class_name TickHerosDto
extends RefCounted

var id: String
var position: Vector2
var pv: int
var pv_max: int
var debut_attaque: bool
var duel: String = ""
var cible: String
var degats: int = 0
var preparation: float = 0.0
var cible_visee: String = ""
var ricochet: bool
var blessure: bool
var riposte_esquivee: bool
var bouclier: int
var ouverture: int
var magie: int
var charge: int = -1
var phase: String = ""
var cibles: Array[Vector2] = []


static func lire(donnees: Dictionary) -> TickHerosDto:
	var etat: TickHerosDto = TickHerosDto.new()
	etat.id = str(donnees.get("heros", ""))
	etat.position = Vector2(float(donnees.get("x", 0)), float(donnees.get("y", 0)))
	etat.pv = int(donnees.get("pv", 0))
	etat.pv_max = int(donnees.get("pvMax", 0))
	if donnees.get("duel") != null:
		etat.duel = str(donnees["duel"])
	etat.debut_attaque = bool(donnees.get("debutAttaque", false))
	var impact: Dictionary = DtoParse.dict(donnees.get("impact"))
	etat.cible = str(impact.get("ennemi", ""))
	etat.degats = int(impact.get("degatsInfliges", 0))
	etat.ricochet = not impact.is_empty() and etat.degats == 0
	etat.blessure = int(impact.get("degatsSubis", 0)) > 0
	etat.riposte_esquivee = bool(impact.get("riposteEsquivee", false))
	etat.bouclier = int(donnees.get("bouclier", 0))
	etat.ouverture = int(donnees.get("ouverture", 0))
	etat.magie = int(donnees.get("magie", 0))
	var eclipse: Dictionary = DtoParse.dict(donnees.get("eclipse"))
	if not eclipse.is_empty():
		etat.charge = int(eclipse["charge"])
		if eclipse.get("phase") != null:
			etat.phase = str(eclipse["phase"])
		for point: Dictionary in DtoParse.array(eclipse.get("cibles")):
			etat.cibles.append(Vector2(float(point["x"]), float(point["y"])))
	return etat
