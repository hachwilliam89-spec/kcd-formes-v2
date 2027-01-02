class_name PlateauDuches
extends Node3D
## Les quatre duchés en maquette 2D HD : relief, sols et sprites des cartes de jeu, avec la
## vraie ombre du soleil. La caméra passe de l’un à l’autre selon le duché choisi.

const DOSSIER: String = "res://ui/home/plateau/"
## Vue d’ensemble, d’où la caméra arrive et où elle repart.
const ENSEMBLE: String = ""
const DUREE: float = 1.7
const CHAMP: float = 26.0
const FORMAT_LARGE: float = 16.0 / 9.0
## Distance de la caméra, hauteur du regard et point visé.
const POSE_ENSEMBLE: Dictionary = {"vise": Vector3(-7, 5.4, 1), "distance": 60.0, "angle": 0.27}
const POSE_DUCHE: Dictionary = {"vise": Vector3(3.1, 2.7, 3), "distance": 31.0, "angle": 0.37}
const PORTAILS: Dictionary[String, String] = {"spring": "a8ff5a", "desert": "ff6a4a", "autumn": "e07bff", "fourche": "a07bff"}
const COULEUR_COUR: String = "ffb25a"
const COULEUR_FEU: String = "ff9d3c"
const NIVEAU_EAU: float = -0.42
const LARGEUR_NAPPE: float = 3.4
## De la cascade du fond au bord du vide, dans le monde.
const DEBUT_RIVIERE: float = -7.85
const FIN_RIVIERE: float = 7.5
## Formes de poussieres.gdshaderinc.
const PETALE: int = 1
const FLOCON: int = 2
const PARTICULES: Dictionary[String, Dictionary] = {
	"spring": {"nombre": 120, "couleurs": ["ffc6da", "f58fb4", "fff0f5"], "chute": Vector3(0.5, -0.5, 0.1), "houle": 0.6, "taille": 0.42, "forme": PETALE},
	"desert": {"nombre": 90, "couleurs": ["ffe29a", "fff6cf"], "chute": Vector3(1.3, 0.1, 0), "houle": 0.3, "taille": 0.2, "forme": FLOCON},
	"autumn": {"nombre": 110, "couleurs": ["ff7a2c", "ffc04a", "c9341f"], "chute": Vector3(-0.5, -0.7, 0.1), "houle": 0.9, "taille": 0.5, "forme": PETALE},
	"fourche": {"nombre": 260, "couleurs": ["ffffff", "cfe6ff"], "chute": Vector3(-0.3, -0.9, 0), "houle": 0.35, "taille": 0.28, "forme": FLOCON},
}
const NUAGES: Array[Dictionary] = [
	{"taille": Vector2(170, 22), "place": Vector3(0, -4, -46), "vitesse": 0.012, "densite": 0.66, "force": 0.9},
	{"taille": Vector2(120, 11), "place": Vector3(0, -1.5, -15), "vitesse": -0.02, "densite": 0.6, "force": 0.8},
	{"taille": Vector2(96, 7), "place": Vector3(0, -4.6, 9.5), "vitesse": 0.03, "densite": 0.68, "force": 0.95},
	{"taille": Vector2(88, 7), "place": Vector3(0, -6.4, 14), "vitesse": -0.035, "densite": 0.78, "force": 1.0},
	{"taille": Vector2(80, 7), "place": Vector3(0, -8.4, 19), "vitesse": 0.03, "densite": 0.85, "force": 1.0},
]

## Le relief ne change jamais : il est levé une fois, puis gardé d’un écran à l’autre.
static var _reliefs: Array[Array] = []
## Nuanceurs gardés prêts, comme ceux du panorama.
static var _nuanceurs: Dictionary[Shader, bool] = {}

var _matieres: Array[ShaderMaterial] = []
var _animees: Array[ShaderMaterial] = []
var _par_duche: Array[Array] = [[], [], [], []]
var _suiveurs: Array[MeshInstance3D] = []
var _troupes: Array[TroupesDuches] = []
var _particules: Array[ShaderMaterial] = []
var _halos: Array[Dictionary] = []
var _lieu: String = ENSEMBLE
var _depart: Dictionary = POSE_ENSEMBLE
var _pose: Dictionary = POSE_ENSEMBLE
var _avance: float = 1.0
var _recul_format: float = 1.0
var _finesse: FinesseImage = FinesseImage.new()

@onready var _camera: Camera3D = %Camera
@onready var _soleil: DirectionalLight3D = %Soleil
@onready var _forteresse: MeshInstance3D = %Forteresse
@onready var _ciel: MeshInstance3D = %Ciel


static func pose_de(lieu: String) -> Dictionary:
	var duche: int = TerrainDuches.SAISONS.find(lieu)
	if duche < 0:
		return POSE_ENSEMBLE
	var pose: Dictionary = POSE_DUCHE.duplicate()
	pose["vise"] += Vector3(TerrainDuches.centre(duche), 0, 0)
	return pose


## Lève les reliefs un par un avant la première visite, pour ne pas figer l’image.
static func lever_relief(duche: int) -> void:
	if _reliefs.size() == duche:
		_reliefs.append(TerrainDuches.construire(duche))


func _ready() -> void:
	for duche: int in TerrainDuches.SAISONS.size():
		_lever_duche(duche)
		if duche > 0:
			_couler_riviere(duche)
	for nuage: Dictionary in NUAGES:
		_ajouter_nuage(nuage)
	_livrer_halos()
	for plan: MeshInstance3D in [_ciel, _forteresse]:
		_suivre(plan.material_override as ShaderMaterial, true)
	_cadrer(Vector2.ZERO, 0.0)


## Un écran étroit recule la caméra pour garder le château et son portail.
func adapter(dimensions: Vector2i) -> void:
	var format: float = float(dimensions.x) / maxf(float(dimensions.y), 1.0)
	_recul_format = clampf(FORMAT_LARGE / format, 1.0, 1.35)
	for materiau: ShaderMaterial in _particules:
		materiau.set_shader_parameter(&"hauteur_ecran", float(dimensions.y))


func aller(lieu: String, glisser: bool) -> void:
	_depart = _pose
	_lieu = lieu
	_avance = 0.0 if glisser else 1.0


func animer(temps: float, delta: float, pointeur: Vector2, ambiance: AmbianceDuches) -> void:
	_avance = minf(1.0, _avance + delta / DUREE)
	if _finesse.suivre(delta):
		alleger()
	for materiau: ShaderMaterial in _animees:
		materiau.set_shader_parameter(&"temps", temps)
	for troupe: TroupesDuches in _troupes:
		troupe.avancer(temps)
	_cadrer(pointeur, temps)
	_eclairer(ambiance, temps)


## DecorAccueil réduit déjà la finesse de l’image. Ici, l’ombre du soleil coûte davantage :
## elle redessine tout le relief.
func alleger() -> void:
	_soleil.shadow_enabled = false


func camera() -> Camera3D:
	return _camera


func _cadrer(pointeur: Vector2, temps: float) -> void:
	var arrivee: Dictionary = pose_de(_lieu)
	var part: float = ReliefAccueil.adoucir(_avance)
	_pose = {}
	for cle: String in arrivee:
		_pose[cle] = lerp(_depart[cle], arrivee[cle], part)
	var vise: Vector3 = _pose["vise"]
	# Entre deux duchés, la caméra prend un peu de hauteur.
	var trajet: float = (_depart["vise"] as Vector3).distance_to(arrivee["vise"])
	var distance: float = (float(_pose["distance"]) + sin(part * PI) * minf(9.0, trajet * 0.16)) * _recul_format
	var cote: float = -pointeur.x * 0.05 + sin(temps * 0.13) * 0.012
	var hauteur: float = float(_pose["angle"]) + pointeur.y * 0.025 + sin(temps * 0.19) * 0.006
	_camera.position = vise + Vector3(-sin(cote), sin(hauteur), cos(hauteur) * cos(cote)) * distance
	_camera.look_at(vise)
	_forteresse.position = Vector3(vise.x * 0.35, 7.6 + sin(temps * 0.6) * 0.35, -32)
	_ciel.position.x = vise.x * 0.7
	for nuage: MeshInstance3D in _suiveurs:
		nuage.position.x = vise.x * 0.5


func _eclairer(ambiance: AmbianceDuches, temps: float) -> void:
	var direction: Vector3 = ambiance.direction.normalized()
	_soleil.look_at_from_position(direction * 60.0, Vector3.ZERO)
	var reglages: Dictionary[StringName, Variant] = {
		&"soleil": ambiance.soleil * ambiance.force, &"direction": direction, &"ciel": ambiance.ciel * ambiance.ambiante,
		&"sol": ambiance.sol * ambiance.ambiante, &"eclat": ambiance.eclat, &"teinte": ambiance.teinte,
		&"nuit": ambiance.nuit, &"brume": ambiance.brume,
	}
	for materiau: ShaderMaterial in _matieres:
		for nom: StringName in reglages:
			materiau.set_shader_parameter(nom, reglages[nom])
	for duche: int in _par_duche.size():
		var portail: Color = Color(PORTAILS[TerrainDuches.SAISONS[duche]]).srgb_to_linear()
		var cour: Color = Color(COULEUR_COUR).srgb_to_linear()
		var couleurs: PackedVector3Array = [
			_couleur(portail * lerpf(13.0, 24.0, ambiance.eclat) * (0.9 + 0.1 * sin(temps * 7.0 + duche * 4.0))),
			_couleur(cour * 11.0 * ambiance.eclat * (0.9 + 0.1 * sin(temps * 7.0 + duche * 4.0 + 2.0))),
		]
		for materiau: ShaderMaterial in _par_duche[duche]:
			materiau.set_shader_parameter(&"feux_couleur", couleurs)


static func _couleur(couleur: Color) -> Vector3:
	return Vector3(couleur.r, couleur.g, couleur.b)


func _lever_duche(duche: int) -> void:
	var saison: String = TerrainDuches.SAISONS[duche]
	lever_relief(duche)
	var coin: Vector3 = TerrainDuches.coin(duche)
	var sol: Texture2D = load(DOSSIER + "sol-%s.png" % saison)
	var falaise: Texture2D = TextureCache.get_texture(PeuplementDuches.MOTIFS % saison + "falaise.png")
	var volumes: Array = _reliefs[duche]
	for index: int in volumes.size():
		var materiau: ShaderMaterial = _matiere(duche, sol if falaise == null else falaise, "terrain")
		materiau.set_shader_parameter(&"paroi", index == 1)
		materiau.set_shader_parameter(&"terrain", sol)
		materiau.set_shader_parameter(&"coin", Vector2(coin.x, coin.z))
		_ajouter_volume(volumes[index], materiau).position = coin
	var peuplement: PeuplementDuches = PeuplementDuches.new(duche)
	for lot: PeuplementDuches.Lot in peuplement.lots:
		_ajouter_volume(lot.surface.livrer(), _matiere_debout(duche, lot))
	for feu: Vector4 in peuplement.feux:
		_ajouter_halo(Vector3(feu.x, feu.y, feu.z), feu.w, COULEUR_FEU, Vector3(0.136, 0.47, 0.15))
	var portail: Vector3 = TerrainDuches.vers_monde(duche, PeuplementDuches.PORTAIL)
	_ajouter_halo(Vector3(portail.x, 2.3, portail.z + 0.7), 7.0, PORTAILS[saison], Vector3(0.14, 0.3, 0.0))
	_lancer_troupes(duche, peuplement)
	_ajouter_particules(duche)


func _lancer_troupes(duche: int, peuplement: PeuplementDuches) -> void:
	var types: Array = TroupesDuches.TYPES[TerrainDuches.SAISONS[duche]]
	for rang: int in types.size():
		var lot: PeuplementDuches.Lot = peuplement.ajouter_marcheur(types[rang])
		if lot == null:
			continue
		lot.recoit_ombre = false
		var troupe: TroupesDuches = TroupesDuches.new()
		troupe.installer(duche, rang, types[rang], lot.grille)
		troupe.material_override = _matiere_debout(duche, lot)
		add_child(troupe)
		_troupes.append(troupe)


func _matiere(duche: int, image: Texture2D, nuanceur: String = "matiere") -> ShaderMaterial:
	var materiau: ShaderMaterial = _materiau(DOSSIER + nuanceur, 0, false)
	materiau.set_shader_parameter(&"dessin", image)
	var portail: Vector3 = TerrainDuches.vers_monde(duche, PeuplementDuches.PORTAIL)
	var cour: Vector3 = TerrainDuches.vers_monde(duche, PeuplementDuches.CHATEAU)
	var places: Array[Vector4] = [Vector4(portail.x, 2.0, portail.z + 1.2, 9), Vector4(cour.x, 1.6, cour.z + 0.9, 9)]
	materiau.set_shader_parameter(&"feux_place", places)
	_par_duche[duche].append(materiau)
	return materiau


func _matiere_debout(duche: int, lot: PeuplementDuches.Lot) -> ShaderMaterial:
	var materiau: ShaderMaterial = _matiere(duche, lot.image)
	materiau.set_shader_parameter(&"recoit_ombre", lot.recoit_ombre)
	materiau.set_shader_parameter(&"grille", Vector2(lot.grille))
	materiau.set_shader_parameter(&"images", float(lot.images))
	materiau.set_shader_parameter(&"cadence", lot.cadence)
	if lot.images > 1:
		_animees.append(materiau)
	return materiau


func _materiau(nuanceur: String, priorite: int, anime: bool) -> ShaderMaterial:
	var materiau: ShaderMaterial = ShaderMaterial.new()
	materiau.shader = load(nuanceur + ".gdshader")
	materiau.render_priority = priorite
	_suivre(materiau, anime)
	return materiau


## Un matériau suivi reçoit la lumière du lieu, et le temps s’il est animé.
func _suivre(materiau: ShaderMaterial, anime: bool) -> void:
	_matieres.append(materiau)
	_nuanceurs[materiau.shader] = true
	if anime:
		_animees.append(materiau)


## La rivière entre ce duché et le précédent : elle tombe d’une crête, court entre les deux
## berges et se jette dans les nuages.
func _couler_riviere(duche: int) -> void:
	var milieu: float = TerrainDuches.coin(duche).x
	var nappe: MeshInstance3D = _ajouter_volume(_plan(Vector2(LARGEUR_NAPPE, FIN_RIVIERE - DEBUT_RIVIERE)), _materiau_eau(duche, false))
	nappe.rotation.x = -PI * 0.5
	nappe.position = Vector3(milieu, NIVEAU_EAU, (FIN_RIVIERE + DEBUT_RIVIERE) * 0.5)
	var source: float = ReliefDuche.ETAGES[ReliefDuche.CRETE + 1]
	_dresser_chute(duche, Vector3(milieu, source, DEBUT_RIVIERE + 0.45), source - NIVEAU_EAU, 1.5)
	_dresser_chute(duche, Vector3(milieu, NIVEAU_EAU, FIN_RIVIERE), 8.3, 1.9)


func _dresser_chute(duche: int, sommet: Vector3, hauteur: float, largeur: float) -> void:
	var chute: MeshInstance3D = _ajouter_volume(_plan(Vector2(largeur, hauteur)), _materiau_eau(duche, true))
	sommet.x += ReliefDuche.meandre(duche, sommet.z + TerrainDuches.RANGEE_MILIEU)
	chute.position = sommet - Vector3(0, hauteur * 0.5, 0)
	(chute.material_override as ShaderMaterial).set_shader_parameter(&"milieu", sommet.x)


func _materiau_eau(duche: int, chute: bool) -> ShaderMaterial:
	var materiau: ShaderMaterial = _materiau(DOSSIER + "eau", 0, true)
	materiau.set_shader_parameter(&"chute", chute)
	materiau.set_shader_parameter(&"milieu", TerrainDuches.coin(duche).x)
	materiau.set_shader_parameter(&"phase", duche * 2.1)
	materiau.set_shader_parameter(&"rangee_milieu", TerrainDuches.RANGEE_MILIEU)
	materiau.set_shader_parameter(&"pied_source", DEBUT_RIVIERE + 0.45)
	materiau.set_shader_parameter(&"bord_du_vide", FIN_RIVIERE)
	return materiau


func _ajouter_nuage(nuage: Dictionary) -> void:
	var place: Vector3 = nuage["place"]
	var materiau: ShaderMaterial = _materiau(DOSSIER + "nuages", 3 if place.z > 0.0 else -1, true)
	for parametre: String in ["taille", "vitesse", "densite", "force"]:
		materiau.set_shader_parameter(parametre, nuage[parametre])
	var nappe: MeshInstance3D = _ajouter_volume(_plan(nuage["taille"]), materiau)
	nappe.position = place
	_suiveurs.append(nappe)


func _ajouter_halo(place: Vector3, taille: float, couleur: String, force: Vector3) -> void:
	_halos.append({"place": Transform3D(Basis.from_scale(Vector3.ONE * taille), place), "couleur": Color(couleur),
		"donnees": Color(force.x, force.y, force.z, float(_halos.size()))})


func _livrer_halos() -> void:
	var halos: MultiMesh = MultiMesh.new()
	halos.transform_format = MultiMesh.TRANSFORM_3D
	halos.use_colors = true
	halos.use_custom_data = true
	halos.mesh = _plan(Vector2.ONE)
	halos.instance_count = _halos.size()
	for index: int in _halos.size():
		halos.set_instance_transform(index, _halos[index]["place"])
		halos.set_instance_color(index, _halos[index]["couleur"])
		halos.set_instance_custom_data(index, _halos[index]["donnees"])
	var groupe: MultiMeshInstance3D = MultiMeshInstance3D.new()
	groupe.multimesh = halos
	groupe.material_override = _materiau(DOSSIER + "halos", 1, true)
	groupe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(groupe)


func _ajouter_particules(duche: int) -> void:
	var reglages: Dictionary = PARTICULES[TerrainDuches.SAISONS[duche]]
	var volume: AABB = AABB(Vector3(TerrainDuches.centre(duche) - 7.0, -1, -9), Vector3(14, 11, 18))
	var points: MeshInstance3D = ReliefAccueil.fabriquer_poussieres(reglages, volume, duche + 1, DOSSIER + "poussieres_plateau.gdshader")
	var materiau: ShaderMaterial = points.material_override as ShaderMaterial
	materiau.render_priority = 4
	_animees.append(materiau)
	_particules.append(materiau)
	add_child(points)


func _plan(taille: Vector2) -> QuadMesh:
	var surface: QuadMesh = QuadMesh.new()
	surface.size = taille
	return surface


func _ajouter_volume(volume: Mesh, materiau: ShaderMaterial) -> MeshInstance3D:
	var noeud: MeshInstance3D = MeshInstance3D.new()
	noeud.mesh = volume
	noeud.material_override = materiau
	add_child(noeud)
	return noeud
