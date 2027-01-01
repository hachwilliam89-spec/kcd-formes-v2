class_name PalaisHd
extends Node3D
## Château à défendre : dessin debout sur un socle de pierre, ombre de contact, usure.
## Il s'efface autour des ennemis et de la case visée qu'il cacherait.

const NUANCEUR_EFFACE: Shader = preload("res://game/hd2d/palais.gdshader")
const PAROI: String = "res://visuals/hd2d/%s/paroi.png"
const TAILLE: Vector2 = Vector2(144, 176)
const IMAGES: int = 12
const PIED: float = 0.95
const FOYERS_MAX: int = 8
## Marches du socle : débord autour du château, puis hauteur, en cases.
const MARCHES: Array[Vector2] = [Vector2(0.2, 0.09), Vector2(0.06, 0.18)]
## Le socle s'arrête derrière la façade, avant la ligne de marche des ennemis.
const PROFONDEUR: float = 0.55
const DEBORD_OMBRE: Vector2 = Vector2(0.7, 0.75)
const MARGE_FOYER: float = 0.35

## Emplacement de tour visé par le joueur, hors carte sinon.
var visee: Vector2i = Vector2i(-1, -1)

var _disposition: MapLayoutDto
var _largeur: float
var _facade: PlancheHd
var _silhouette: PlancheHd
var _pleine: Material
var _effacee: ShaderMaterial
var _usure: int = 0


## Milieu du château sur la largeur du plateau.
static func milieu(disposition: MapLayoutDto) -> float:
	var fiche: Dictionary = SaisonHd.fiche(disposition.id)
	var centre: float = disposition.castle.x + 0.5
	if fiche.has("recul_palais"):
		return centre + float(fiche["recul_palais"])
	# Un château au bord du plateau rentre entièrement dans le cadre.
	return minf(centre, disposition.width - float(fiche["largeur_palais"]) * 0.5)


static func bord_droit(disposition: MapLayoutDto) -> float:
	return milieu(disposition) + float(SaisonHd.fiche(disposition.id)["largeur_palais"]) * 0.5


func installer(disposition: MapLayoutDto, image: Texture2D) -> void:
	_disposition = disposition
	_largeur = SaisonHd.fiche(disposition.id)["largeur_palais"]
	position = Vector3(milieu(disposition), 0, disposition.castle.y + _largeur * 0.5)
	_poser_ombre()
	_batir_socle(load(PAROI % disposition.id))
	_facade = PlancheHd.creer(image, TAILLE, _largeur, PIED)
	_facade.position.y = MARCHES[-1].y
	add_child(_facade)
	# Une façade effacée ne projette plus d'ombre : son double s'en charge en permanence.
	_silhouette = PlancheHd.creer(image, TAILLE, _largeur, PIED)
	_silhouette.name = "Silhouette"
	_silhouette.position = _facade.position
	_silhouette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_facade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_silhouette)
	_pleine = _facade.material_override
	_effacee = ShaderMaterial.new()
	_effacee.shader = NUANCEUR_EFFACE
	_effacee.set_shader_parameter("planche", image)
	_effacee.set_shader_parameter("tassement", 1.0 / CadreHd.REDRESSEMENT)


func teinter(couleur: Color) -> void:
	_facade.modulate = couleur


## Créneaux d'où partent les flèches de la garnison.
func toit() -> Vector3:
	return position + Vector3(0, 3.2, 0.1)


func user(pv: int, maximum: int) -> void:
	_usure = 0
	if pv <= 0:
		_usure = 4
	elif pv * 3 <= maximum:
		_usure = 3
	elif pv * 3 <= maximum * 2:
		_usure = 2
	elif pv < maximum:
		_usure = 1


## `ennemis` : pied de chaque ennemi, puis sa taille en cases.
func animer(temps: float, ennemis: Array[Vector4]) -> void:
	var numero: int = _usure * IMAGES + int(temps * 10) % IMAGES
	var image: Rect2 = TextureCache.frame_rect(_facade.texture, Vector2i(TAILLE), numero)
	_facade.montrer(image)
	_silhouette.montrer(image)
	var foyers: PackedVector3Array = foyers_caches(ennemis)
	if foyers.is_empty():
		_facade.material_override = _pleine
		return
	_effacee.set_shader_parameter("nombre", foyers.size())
	foyers.resize(FOYERS_MAX)
	_effacee.set_shader_parameter("foyers", foyers)
	_facade.material_override = _effacee


## Ce que le château cache, ramené dans son plan le long du regard de la caméra.
func foyers_caches(ennemis: Array[Vector4]) -> PackedVector3Array:
	var foyers: PackedVector3Array = []
	var sujets: Array[Vector4] = ennemis.duplicate()
	if _disposition.contains(visee):
		var case: Vector3 = CadreHd.vers_monde(Vector2(visee), CadreHd.hauteur_de(visee, _disposition))
		sujets.push_front(Vector4(case.x, case.y, case.z, 1.0))
	for sujet: Vector4 in sujets:
		var foyer: Vector3 = _foyer(sujet)
		if foyer.z > 0:
			foyers.append(foyer)
		if foyers.size() == FOYERS_MAX:
			break
	return foyers


func cache(sujet: Vector4) -> bool:
	return _foyer(sujet).z > 0


## Centre puis rayon de la trouée, nuls si le château ne cache pas le sujet.
func _foyer(sujet: Vector4) -> Vector3:
	var hauteur: float = _largeur * TAILLE.y / TAILLE.x * PIED * CadreHd.REDRESSEMENT
	var recul: float = position.z - sujet.z
	var rayon: float = sujet.w * 0.5 + MARGE_FOYER
	var centre: float = sujet.y + recul * tan(deg_to_rad(CadreHd.INCLINAISON)) + sujet.w * 0.45 * CadreHd.REDRESSEMENT
	var bas: float = centre - rayon * CadreHd.REDRESSEMENT
	if recul <= 0 or bas > hauteur or absf(sujet.x - position.x) > _largeur * 0.5 + rayon * 0.6:
		return Vector3.ZERO
	return Vector3(sujet.x, centre, rayon)


func _batir_socle(pierre: Texture2D) -> void:
	var matiere: ShaderMaterial = NatureHd.matiere(ReliefHd.NUANCEUR)
	matiere.set_shader_parameter("motif", pierre)
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bas: float = 0.0
	for marche: Vector2 in MARCHES:
		var demi: float = _largeur * 0.5 + marche.x
		_poser_marche(surface, Vector2(-demi, -PROFONDEUR), Vector2(demi, marche.x + 0.14), bas, marche.y)
		bas = marche.y
	surface.generate_tangents()
	var socle: MeshInstance3D = MeshInstance3D.new()
	socle.name = "Socle"
	socle.mesh = surface.commit()
	socle.material_override = matiere
	add_child(socle)


## Dessus, façade et deux flancs. L'arrière reste caché par le château.
func _poser_marche(surface: SurfaceTool, debut: Vector2, fin: Vector2, bas: float, haut: float) -> void:
	_poser_face(surface, Vector3.UP, Color(1.5, 1.5, 1.5),
		[Vector3(debut.x, haut, debut.y), Vector3(fin.x, haut, debut.y), Vector3(fin.x, haut, fin.y), Vector3(debut.x, haut, fin.y)])
	_poser_face(surface, Vector3.BACK, Color(0.95, 0.95, 0.95),
		[Vector3(debut.x, haut, fin.y), Vector3(fin.x, haut, fin.y), Vector3(fin.x, bas, fin.y), Vector3(debut.x, bas, fin.y)])
	_poser_face(surface, Vector3.LEFT, Color(0.8, 0.8, 0.8),
		[Vector3(debut.x, haut, debut.y), Vector3(debut.x, haut, fin.y), Vector3(debut.x, bas, fin.y), Vector3(debut.x, bas, debut.y)])
	_poser_face(surface, Vector3.RIGHT, Color(0.8, 0.8, 0.8),
		[Vector3(fin.x, haut, fin.y), Vector3(fin.x, haut, debut.y), Vector3(fin.x, bas, debut.y), Vector3(fin.x, bas, fin.y)])


func _poser_face(surface: SurfaceTool, normale: Vector3, teinte: Color, coins: Array[Vector3]) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		var coin: Vector3 = coins[i]
		surface.set_normal(normale)
		surface.set_color(teinte)
		var travers: float = coin.z if normale.x != 0 else coin.x
		var montant: float = coin.z if normale.y != 0 else -coin.y
		surface.set_uv(Vector2(travers, montant) / ReliefHd.PAROI_CASES)
		surface.add_vertex(coin)


func _poser_ombre() -> void:
	var degrade: Gradient = Gradient.new()
	degrade.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	degrade.colors = PackedColorArray([Color(0.05, 0.03, 0.09, 0.75), Color(0.05, 0.03, 0.09, 0.6), Color(0.05, 0.03, 0.09, 0.0)])
	var tache: GradientTexture2D = GradientTexture2D.new()
	tache.gradient = degrade
	tache.fill = GradientTexture2D.FILL_RADIAL
	tache.fill_from = Vector2(0.5, 0.5)
	tache.fill_to = Vector2(1, 0.5)
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	matiere.albedo_texture = tache
	var sol: PlaneMesh = PlaneMesh.new()
	sol.size = Vector2(_largeur + DEBORD_OMBRE.x * 2, PROFONDEUR + DEBORD_OMBRE.y * 2)
	sol.material = matiere
	var ombre: MeshInstance3D = MeshInstance3D.new()
	ombre.name = "Ombre"
	ombre.mesh = sol
	ombre.position = Vector3(0, 0.015, -0.05)
	ombre.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ombre)
