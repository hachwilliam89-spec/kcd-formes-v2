class_name TraceSiege
extends RefCounted
## Coordonnées en cases au moment du coup, même si la tour disparaît dans le tick.

var id: String
var type: String
var genre: String
var origine: Vector2
var cible: Vector2
var rayon: float


static func lire(valeur: Variant) -> TraceSiege:
	var source: Dictionary = DtoParse.dict(valeur)
	if not source.has_all(["enemyId", "type", "kind", "x", "y", "tx", "ty"]):
		return null
	if source["kind"] not in ["CONTACT", "RAY", "BURST", "AURA"]:
		return null
	var trace: TraceSiege = TraceSiege.new()
	trace.id = str(source["enemyId"])
	trace.type = str(source["type"])
	trace.genre = str(source["kind"])
	trace.origine = Vector2(float(source["x"]), float(source["y"]))
	trace.cible = Vector2(float(source["tx"]), float(source["ty"]))
	trace.rayon = float(source.get("radius", 0))
	return trace
