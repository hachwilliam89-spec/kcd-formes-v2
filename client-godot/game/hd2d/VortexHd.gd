class_name VortexHd
extends MeshInstance3D
## Arrivée par un portail : des filets de magie jaillissent de l’arche et ouvrent un
## gouffre au sol, d’où sortent les ennemis. Purement visuel : CombatHd choisit quand
## l’éveiller, et la position des ennemis reste celle du serveur.

const NUANCEUR: Shader = preload("res://game/hd2d/vortex.gdshader")
const LARGEUR: float = 2.3
const ELEVATION: float = 0.03
## En secondes. Le gouffre reste ouvert tant que les arrivées se suivent.
const OUVERTURE: float = 0.14
const MAINTIEN: float = 0.42
const FERMETURE: float = 0.34
const DUREE_JET: float = 0.5
const TOURS_PAR_SECONDE: float = 1.5

var _matiere: ShaderMaterial = ShaderMaterial.new()
var _origine: Vector3
var _sortie: Vector3
var _teinte: Color
var _niveau: float = 0.0
var _reste: float = 0.0
var _jet: float = INF
var _tour: float = 0.0


func _init(origine: Vector3, sortie: Vector3, teinte: Color) -> void:
	_origine = origine
	_sortie = sortie
	position = sortie + Vector3.UP * ELEVATION
	_teinte = teinte
	var plan: PlaneMesh = PlaneMesh.new()
	plan.size = Vector2(LARGEUR, LARGEUR)
	mesh = plan
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_matiere.shader = NUANCEUR
	_matiere.set_shader_parameter("teinte", teinte)
	# Comme les unités qui en sortent : ses pixels restent sous leurs pieds.
	_matiere.set_shader_parameter("avance", CombatHd.AVANCE_UNITE)
	material_override = _matiere
	visible = false


func eveiller(eclats: EclatsHd) -> void:
	_reste = MAINTIEN
	# Une arrivée groupée entretient le même jet au lieu de le faire bégayer.
	if visible and _jet < DUREE_JET * 0.5:
		return
	visible = true
	_jet = 0.0
	eclats.eclairer(_origine, _teinte, 2.4)
	eclats.eclairer(_sortie + Vector3.UP * 0.5, _teinte, 2.0)
	eclats.eclater(_origine, _teinte, 7, 1.1)


func refermer() -> void:
	visible = false
	_niveau = 0.0
	_reste = 0.0
	_jet = INF


func animer(delta: float, eclats: EclatsHd) -> void:
	if not visible:
		return
	_reste -= delta
	_jet += delta
	_tour += delta * TAU * TOURS_PAR_SECONDE
	_niveau = move_toward(_niveau, 1.0 if _reste > 0 else 0.0, delta / (OUVERTURE if _reste > 0 else FERMETURE))
	if _niveau <= 0:
		refermer()
		return
	_matiere.set_shader_parameter("ouverture", _niveau)
	_matiere.set_shader_parameter("tour", _tour)
	if _jet < DUREE_JET:
		eclats.jaillir(_origine, _sortie, _teinte, _jet / DUREE_JET)
	eclats.tourbillonner(_sortie, _teinte, LARGEUR * 0.42 * _niveau, _tour)
