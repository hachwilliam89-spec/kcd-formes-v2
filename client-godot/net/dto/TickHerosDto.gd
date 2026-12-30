class_name TickHerosDto
extends RefCounted

var id: String
var position: Vector2
var pv: int
var pv_max: int
var debut_attaque: bool
var cible: String
var blessure: bool
var riposte_esquivee: bool


static func lire(donnees: Dictionary) -> TickHerosDto:
	var etat: TickHerosDto = TickHerosDto.new()
	etat.id = str(donnees.get("heros", ""))
	etat.position = Vector2(float(donnees.get("x", 0)), float(donnees.get("y", 0)))
	etat.pv = int(donnees.get("pv", 0))
	etat.pv_max = int(donnees.get("pvMax", 0))
	etat.debut_attaque = bool(donnees.get("debutAttaque", false))
	var impact: Dictionary = DtoParse.dict(donnees.get("impact"))
	etat.cible = str(impact.get("ennemi", ""))
	etat.blessure = int(impact.get("degatsSubis", 0)) > 0
	etat.riposte_esquivee = bool(impact.get("riposteEsquivee", false))
	return etat
