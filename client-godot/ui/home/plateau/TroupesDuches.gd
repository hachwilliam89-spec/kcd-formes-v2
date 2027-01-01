class_name TroupesDuches
extends MultiMeshInstance3D
## Un type d’ennemi en marche du portail au château d’un duché. Simple mise en scène :
## aucune règle du jeu ne dépend de cette marche.

const TYPES: Dictionary[String, Array] = {
	"spring": ["GOBLIN", "ORC", "SAPEUR"], "desert": ["GOBLIN", "SAPEUR", "CHARIOT"],
	"autumn": ["ORC", "DARK_KNIGHT", "GOBLIN"], "fourche": ["DARK_KNIGHT", "TROLL", "SAPEUR"],
}
const ETAPES: Array[Vector2] = [Vector2(3, 5), Vector2(3, 9), Vector2(11, 9), Vector2(11, 13), Vector2(8.6, 13), Vector2(8.6, 14.2)]
const PAR_TYPE: int = 3
const GRANDS: Array[String] = ["TROLL", "CHARIOT"]
## Part du trajet parcourue en une seconde.
const VITESSE: float = 0.034

var _duche: int
var _rang: int
var _longueur: float = 0.0


func installer(duche: int, rang: int, type: String, grille: Vector2i) -> void:
	_duche = duche
	_rang = rang
	for etape: int in ETAPES.size() - 1:
		_longueur += ETAPES[etape].distance_to(ETAPES[etape + 1])
	var cote: float = 2.5 if type in GRANDS else 2.05
	var surface: TerrainDuches.Surface = TerrainDuches.Surface.new()
	var image: Vector2 = Vector2.ONE / Vector2(grille)
	var demi: float = cote * 0.5
	var bas: float = -cote * 0.08
	surface.ajouter([Vector3(-demi, bas, 0), Vector3(demi, bas, 0), Vector3(demi, bas + cote, 0), Vector3(-demi, bas + cote, 0)],
		[Vector2(0, image.y), image, Vector2(image.x, 0), Vector2.ZERO], Vector3(0, 0.6, 0.8), [1.0, 1.0, 1.0, 1.0])
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = surface.livrer()
	multimesh.instance_count = PAR_TYPE
	custom_aabb = AABB(TerrainDuches.vers_monde(duche, Vector2(0, 0)) * Vector3(1, 0, 1), Vector3(TerrainDuches.LARGEUR, 4, TerrainDuches.LONGUEUR))
	for index: int in PAR_TYPE:
		multimesh.set_instance_color(index, Color.WHITE)
		multimesh.set_instance_custom_data(index, Color(_numero(index) * 5.0, 0, 0))


func avancer(temps: float) -> void:
	for index: int in PAR_TYPE:
		multimesh.set_instance_transform(index, _placer(_numero(index), temps))


func _numero(index: int) -> int:
	return index * PAR_TYPE + _rang


func _placer(numero: int, temps: float) -> Transform3D:
	var part: float = fposmod(numero / 9.0 + temps * VITESSE, 1.0)
	var reste: float = part * _longueur
	var etape: int = 0
	while etape < ETAPES.size() - 2 and reste > ETAPES[etape].distance_to(ETAPES[etape + 1]):
		reste -= ETAPES[etape].distance_to(ETAPES[etape + 1])
		etape += 1
	var point: Vector2 = ETAPES[etape].move_toward(ETAPES[etape + 1], reste)
	# Chacun garde sa file, pour ne pas marcher en colonne parfaite.
	point.y += 0.35 * sin(numero * 2.1) + 0.2
	# La troupe sort du portail en grandissant et disparaît dans la porte du château.
	var taille: float = clampf(minf(part * 14.0, (1.0 - part) * 16.0), 0.01, 1.0)
	var sens: float = -1.0 if ETAPES[etape + 1].x < ETAPES[etape].x else 1.0
	return Transform3D(Basis.from_scale(Vector3(sens * taille, taille, 1)), TerrainDuches.vers_monde(_duche, point) * Vector3(1, 0, 1))
