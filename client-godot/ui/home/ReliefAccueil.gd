class_name ReliefAccueil
extends Node3D
## Panorama de l’accueil en relief. L’illustration est découpée en plans, et les terres
## sont posées sur une surface en profondeur. Les positions sont en pixels de l’illustration.

enum Cadrage { TITRE, MENU, ATLAS, APPROCHE }

const DOSSIER: String = "res://ui/home/panorama/"
const PANORAMA: Vector2 = Vector2(1672, 941)
const CENTRE: Vector2 = Vector2(836, 470)
const FOCALE: float = 1290.0
const PRES: float = 1.0
## Recul du sol au milieu de l’image. Ce point reste immobile quand la caméra glisse.
const RECUL_MILIEU: float = 42.0
## Largeur à garder dans l’atlas pour voir les quatre châteaux en entier.
const LARGEUR_ATLAS: float = 1660.0
const DUREE_APPROCHE: float = 4.2
const DUREE_CADRAGE: float = 1.4
## Position de la caméra, part de l’image montrée et hauteur visée pour chaque cadrage.
const POSES: Dictionary[Cadrage, Dictionary] = {
	Cadrage.TITRE: {"position": Vector3.ZERO, "zoom": 1.0, "vise": 470.0, "decalage": 0.0},
	Cadrage.MENU: {"position": Vector3(0, -0.3, -1.2), "zoom": 1.0, "vise": 470.0, "decalage": 0.0},
	Cadrage.ATLAS: {"position": Vector3.ZERO, "zoom": 1.0, "vise": 470.0, "decalage": 0.0},
	Cadrage.APPROCHE: {"position": Vector3(0, 1.2, -5), "zoom": 1.9, "vise": 320.0, "decalage": -0.1},
}
## Position, taille et profondeur des lanternes volantes.
const LANTERNES: Array[Dictionary] = [
	{"position": Vector2(544, 303), "taille": 1.0}, {"position": Vector2(636, 239), "taille": 0.8},
	{"position": Vector2(1085, 251), "taille": 1.25}, {"position": Vector2(1153, 320), "taille": 0.7},
	{"position": Vector2(480, 250), "taille": 0.55}, {"position": Vector2(1230, 395), "taille": 0.5},
]
const BRUMES: Array[Dictionary] = [
	{"taille": Vector2(72, 4.4), "recul": 38.0, "hauteur": 556.0, "vitesse": 0.05, "densite": 0.62, "force": 0.5},
	{"taille": Vector2(60, 3.4), "recul": 30.0, "hauteur": 640.0, "vitesse": -0.04, "densite": 0.58, "force": 0.32},
	{"taille": Vector2(46, 2.6), "recul": 23.0, "hauteur": 742.0, "vitesse": 0.05, "densite": 0.56, "force": 0.26},
]
## Chaque duché a ses poussières : pétales, sable, feuilles et neige. Des braises montent devant.
const POUSSIERES: Array[Dictionary] = [
	{"nombre": 130, "zone": Rect2(-40, 420, 510, 440), "recul": 22.0, "chute": Vector3(0.55, -0.5, 0),
		"houle": 0.6, "taille": 0.1, "eclat": 1.0, "couleurs": ["ffc6da", "f58fb4", "fff0f5"]},
	{"nombre": 110, "zone": Rect2(430, 430, 450, 420), "recul": 22.0, "chute": Vector3(1.5, 0.12, 0),
		"houle": 0.25, "taille": 0.055, "eclat": 1.4, "couleurs": ["ffe29a", "fff6cf"]},
	{"nombre": 120, "zone": Rect2(880, 420, 520, 440), "recul": 22.0, "chute": Vector3(-0.5, -0.7, 0),
		"houle": 0.9, "taille": 0.12, "eclat": 1.0, "couleurs": ["ff7a2c", "ffc04a", "c9341f"]},
	{"nombre": 260, "zone": Rect2(1290, 380, 430, 480), "recul": 22.0, "chute": Vector3(-0.35, -0.8, 0),
		"houle": 0.35, "taille": 0.075, "eclat": 1.0, "couleurs": ["ffffff", "cfe6ff"]},
	{"nombre": 60, "zone": Rect2(200, 760, 1280, 200), "recul": 11.0, "chute": Vector3(0.1, 0.35, 0),
		"houle": 0.2, "taille": 0.035, "eclat": 1.6, "couleurs": ["ffb84a", "ff7a2c"]},
]

## Un nuanceur libéré serait compilé de nouveau au prochain passage par l’accueil.
static var _nuanceurs: Dictionary[Shader, bool] = {}

var _materiaux: Array[ShaderMaterial] = []
var _points: Array[ShaderMaterial] = []
var _lanternes: Array[Node3D] = []
var _cadrage: Cadrage = Cadrage.TITRE
var _depart: Dictionary = POSES[Cadrage.TITRE]
var _pose: Dictionary = POSES[Cadrage.TITRE]
var _avance: float = 1.0
var _duree: float = DUREE_CADRAGE
var _temps: float = 0.0
var _pointeur: Vector2
var _hauteur_depart: float = PANORAMA.y
var _format: float = 16.0 / 9.0

@onready var _camera: Camera3D = %Camera
@onready var _chateau: Node3D = %Chateau
@onready var _dragon: Sprite3D = %Dragon


## Point de l’espace affiché à cet endroit de l’illustration, à la profondeur demandée.
static func poser(point: Vector2, recul: float) -> Vector3:
	return Vector3((point.x - CENTRE.x) * recul / FOCALE, (CENTRE.y - point.y) * recul / FOCALE, -recul)


## Hauteur d’illustration visible. L’image couvre tout l’écran, sauf dans l’atlas où
## les quatre châteaux passent avant les bords.
static func hauteur_visible(cadrage: Cadrage, format: float) -> float:
	if cadrage == Cadrage.ATLAS:
		return LARGEUR_ATLAS / format
	return minf(PANORAMA.y, PANORAMA.x / format) * 0.955


func installer(calque: Texture2D) -> void:
	(%Assaut.material_override as ShaderMaterial).set_shader_parameter(&"calque", calque)


func _ready() -> void:
	for plan: MeshInstance3D in [%Terres, %Forteresse, %CascadeGauche, %CascadeDroite]:
		_materiaux.append(plan.material_override as ShaderMaterial)
	for brume: Dictionary in BRUMES:
		_ajouter_brume(brume)
	for lanterne: Dictionary in LANTERNES:
		_ajouter_lanterne(lanterne)
	for index: int in POUSSIERES.size():
		_ajouter_poussieres(POUSSIERES[index], index)
	for cle: Variant in _regrouper_plans():
		if cle is Shader:
			_nuanceurs[cle] = true
	_cadrer()


## Plans visibles du relief, réunis par nuanceur pour les dessiner une première fois sans à-coup.
func plans_par_nuanceur() -> Array[Array]:
	var groupes: Array[Array] = []
	groupes.assign(_regrouper_plans().values())
	return groupes


func _regrouper_plans() -> Dictionary:
	var groupes: Dictionary = {}
	for noeud: Node in find_children("*", "GeometryInstance3D", true, false):
		var plan: GeometryInstance3D = noeud as GeometryInstance3D
		if not plan.visible:
			continue
		var materiau: ShaderMaterial = plan.material_override as ShaderMaterial
		var cle: Variant = materiau.shader if materiau != null else plan.get_class()
		groupes.get_or_add(cle, []).append(plan)
	return groupes


func adapter(dimensions: Vector2i) -> void:
	_format = float(dimensions.x) / maxf(float(dimensions.y), 1.0)
	for materiau: ShaderMaterial in _points:
		materiau.set_shader_parameter(&"hauteur_ecran", float(dimensions.y))
	_cadrer()


func aller(cadrage: Cadrage, glisser: bool) -> void:
	_hauteur_depart = _hauteur()
	_depart = _pose
	_cadrage = cadrage
	_duree = DUREE_CADRAGE
	_avance = 0.0 if glisser else 1.0
	_cadrer()


func approcher() -> void:
	aller(Cadrage.APPROCHE, false)
	aller(Cadrage.TITRE, true)
	_duree = DUREE_APPROCHE


func animer(temps: float, delta: float, pointeur: Vector2) -> void:
	_temps = temps
	_pointeur = pointeur
	_avance = minf(1.0, _avance + delta / _duree)
	for materiau: ShaderMaterial in _materiaux:
		materiau.set_shader_parameter(&"temps", temps)
	_chateau.position.y = -0.9 + sin(temps * 0.62) * 0.22
	for index: int in _lanternes.size():
		_lanternes[index].position.y = float(_lanternes[index].get_meta(&"hauteur")) + sin(temps * 0.5 + index * 1.7) * 0.45
	_cadrer()


## Place, dans la vue 3D, d’un point de l’espace.
func place_a_l_image(point: Vector3) -> Vector2:
	return _camera.unproject_position(point)


func montrer_dragon(cinematique: CinematiqueAccueil) -> void:
	_dragon.visible = cinematique != null and cinematique.poser_dragon(_dragon, _temps)


func _hauteur() -> float:
	return lerpf(_hauteur_depart, hauteur_visible(_cadrage, _format), _adoucir(_avance))


func _cadrer() -> void:
	var arrivee: Dictionary = POSES[_cadrage]
	var part: float = _adoucir(_avance)
	_pose = {}
	for cle: String in arrivee:
		_pose[cle] = lerp(_depart[cle], arrivee[cle], part)
	var lieu: Vector3 = _pose["position"]
	# Dans l’atlas, la caméra se fige pour garder les châteaux sous leurs boutons.
	var liberte: float = 1.0 - part if _cadrage == Cadrage.ATLAS else 1.0
	lieu += Vector3(_pointeur.x * 0.95 + sin(_temps * 0.17) * 0.3,
		-_pointeur.y * 0.3 + sin(_temps * 0.23) * 0.1, 0) * liberte
	_camera.position = lieu
	# L’objectif se décentre au lieu de tourner : le dessin reste droit et le milieu du sol immobile.
	var hauteur: float = _hauteur() / FOCALE * PRES / float(_pose["zoom"])
	var vise: Vector2 = Vector2(0, (CENTRE.y - float(_pose["vise"])) * RECUL_MILIEU / FOCALE)
	var decentrement: Vector2 = (vise - Vector2(lieu.x, lieu.y)) * PRES / (RECUL_MILIEU + lieu.z)
	decentrement.y -= float(_pose["decalage"]) * hauteur * 0.5
	_camera.set_frustum(hauteur, decentrement, PRES, 200.0)


static func _adoucir(avance: float) -> float:
	return avance * avance * avance * (avance * (avance * 6.0 - 15.0) + 10.0)


func _ajouter_brume(brume: Dictionary) -> void:
	var taille: Vector2 = brume["taille"]
	var materiau: ShaderMaterial = _materiau("brume", 2)
	for parametre: String in ["taille", "vitesse", "densite", "force"]:
		materiau.set_shader_parameter(parametre, brume[parametre])
	_materiaux.append(materiau)
	add_child(_plan(taille, materiau, poser(Vector2(CENTRE.x, brume["hauteur"]), brume["recul"])))


func _ajouter_lanterne(lanterne: Dictionary) -> void:
	var taille: float = lanterne["taille"]
	var halo: Sprite3D = (%HaloLanterne as Sprite3D).duplicate()
	halo.pixel_size *= taille
	halo.show()
	var materiau: ShaderMaterial = _materiau("plan", 3)
	materiau.set_shader_parameter(&"dessin", load(DOSSIER + "lanterne.webp"))
	materiau.set_shader_parameter(&"eclat", 1.25)
	var groupe: Node3D = Node3D.new()
	groupe.add_child(halo)
	groupe.add_child(_plan(Vector2(1.1, 1.44) * taille, materiau, Vector3.ZERO))
	groupe.position = poser(lanterne["position"], 28.0 + _lanternes.size() * 0.7)
	groupe.set_meta(&"hauteur", groupe.position.y)
	add_child(groupe)
	_lanternes.append(groupe)


func _ajouter_poussieres(poussieres: Dictionary, graine: int) -> void:
	var hasard: RandomNumberGenerator = RandomNumberGenerator.new()
	hasard.seed = graine + 1
	var places: PackedVector3Array = PackedVector3Array()
	var teintes: PackedColorArray = PackedColorArray()
	var variations: PackedVector2Array = PackedVector2Array()
	var couleurs: Array = poussieres["couleurs"]
	for index: int in int(poussieres["nombre"]):
		places.append(Vector3(hasard.randf(), hasard.randf(), hasard.randf()))
		teintes.append(Color(str(couleurs[index % couleurs.size()])))
		variations.append(Vector2(hasard.randf(), 0))
	var donnees: Array = []
	donnees.resize(Mesh.ARRAY_MAX)
	donnees[Mesh.ARRAY_VERTEX] = places
	donnees[Mesh.ARRAY_COLOR] = teintes
	donnees[Mesh.ARRAY_TEX_UV] = variations
	var nuage: ArrayMesh = ArrayMesh.new()
	nuage.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, donnees)

	var recul: float = poussieres["recul"]
	var zone: Rect2 = poussieres["zone"]
	var bas: Vector3 = poser(Vector2(zone.position.x, zone.end.y), recul)
	var haut: Vector3 = poser(Vector2(zone.end.x, zone.position.y), recul)
	var volume: AABB = AABB(bas - Vector3(0, 0, 6), haut - bas + Vector3(0, 0, 10))
	var materiau: ShaderMaterial = _materiau("poussieres", 6)
	materiau.set_shader_parameter(&"origine", volume.position)
	materiau.set_shader_parameter(&"volume", volume.size)
	materiau.set_shader_parameter(&"chute", poussieres["chute"])
	materiau.set_shader_parameter(&"houle", poussieres["houle"])
	materiau.set_shader_parameter(&"grosseur", poussieres["taille"])
	materiau.set_shader_parameter(&"eclat", poussieres["eclat"])
	_materiaux.append(materiau)
	_points.append(materiau)
	var points: MeshInstance3D = MeshInstance3D.new()
	points.mesh = nuage
	points.material_override = materiau
	points.custom_aabb = volume.grow(2)
	add_child(points)


func _materiau(nuanceur: String, priorite: int) -> ShaderMaterial:
	var materiau: ShaderMaterial = ShaderMaterial.new()
	materiau.shader = load(DOSSIER + nuanceur + ".gdshader")
	materiau.render_priority = priorite
	return materiau


func _plan(taille: Vector2, materiau: ShaderMaterial, lieu: Vector3) -> MeshInstance3D:
	var surface: QuadMesh = QuadMesh.new()
	surface.size = taille
	var plan: MeshInstance3D = MeshInstance3D.new()
	plan.mesh = surface
	plan.material_override = materiau
	plan.position = lieu
	return plan
