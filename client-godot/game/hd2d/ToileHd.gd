class_name ToileHd
extends MultiMeshInstance3D
## Toile tendue face à la caméra, où les frappes posent leurs carrés de couleur.
## Un seul appel de rendu les dessine tous, dans l’ordre où ils arrivent.

const FLOTTANTS: int = 16
const RESERVE: int = 1024

var _donnees: PackedFloat32Array = PackedFloat32Array()
var _nombre: int = 0


func _init() -> void:
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	matiere.vertex_color_use_as_albedo = true
	matiere.vertex_color_is_srgb = true
	matiere.disable_fog = true
	# Comme en 2D, une tour au premier plan ne masque pas un coup.
	matiere.no_depth_test = true
	matiere.render_priority = 10
	var carre: QuadMesh = QuadMesh.new()
	carre.material = matiere
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = carre
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rotation.x = -deg_to_rad(CadreHd.INCLINAISON)
	# Les carrés bougent sans cesse : une boîte fixe évite de la recalculer.
	custom_aabb = AABB(Vector3.ONE * -60, Vector3.ONE * 120)


func effacer() -> void:
	_nombre = 0


## Centre et taille dans le repère de la toile, en cases.
func poser(centre: Vector3, taille: Vector2, couleur: Color) -> void:
	var i: int = _nombre * FLOTTANTS
	if i >= _donnees.size():
		_donnees.resize(i + RESERVE * FLOTTANTS)
	_donnees[i] = taille.x
	_donnees[i + 3] = centre.x
	_donnees[i + 5] = taille.y
	_donnees[i + 7] = centre.y
	_donnees[i + 10] = 1
	_donnees[i + 11] = centre.z
	_donnees[i + 12] = couleur.r
	_donnees[i + 13] = couleur.g
	_donnees[i + 14] = couleur.b
	_donnees[i + 15] = couleur.a
	_nombre += 1


func afficher() -> void:
	visible = _nombre > 0
	if not visible:
		return
	var places: int = _donnees.size() / FLOTTANTS
	if multimesh.instance_count != places:
		multimesh.instance_count = places
	multimesh.buffer = _donnees
	multimesh.visible_instance_count = _nombre


func nombre() -> int:
	return _nombre
