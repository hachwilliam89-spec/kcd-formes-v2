class_name EclatsHd
extends Node3D
## Tirs, impacts et braises en petits cubes lumineux, à la taille des pixels du jeu.
## Un seul appel de rendu les dessine tous. Rien ici ne décide d'un dégât.

const CUBES_MAX: int = 1600
const LUMIERES: int = 8
const PESANTEUR: float = 7.0
const OR: Color = Color("ffc054")
const FEU: Color = Color("ff7a34")
const BRAISE: Color = Color("ffd27a")
const FUMEE: Color = Color("8a6a62")
const BALISTE: Color = Color("62f5be")
const PIERRE: Color = Color("8d7c86")
## Couleurs du mage par niveau, choisies par Kim : bleu glacé, bleu électrique, violet arcane.
const MAGIE: Array[Color] = [Color("8feaff"), Color("52afff"), Color("e7a6ff")]
const DUREE_RAYON: float = 0.16

var _lot: MultiMesh = MultiMesh.new()
var _cubes: Array[Dictionary] = []
var _tirs: Array[Dictionary] = []
var _rayons: Array[Dictionary] = []
var _lumieres: Array[OmniLight3D] = []
var _tour_de_lumiere: int = 0
var _nombre: int = 0


func _ready() -> void:
	var cube: BoxMesh = BoxMesh.new()
	cube.size = Vector3.ONE
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.vertex_color_use_as_albedo = true
	cube.material = matiere
	_lot.transform_format = MultiMesh.TRANSFORM_3D
	_lot.use_colors = true
	_lot.mesh = cube
	_lot.instance_count = CUBES_MAX
	_lot.visible_instance_count = 0
	var nuee: MultiMeshInstance3D = MultiMeshInstance3D.new()
	nuee.multimesh = _lot
	nuee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Les cubes bougent sans cesse : une boîte fixe évite de la recalculer.
	nuee.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(32, 16, 28))
	add_child(nuee)
	for i: int in LUMIERES:
		var lumiere: OmniLight3D = OmniLight3D.new()
		lumiere.light_energy = 0
		lumiere.omni_range = 3.4
		add_child(lumiere)
		_lumieres.append(lumiere)


## Même durée de vol que les tirs 2D (EffetsTir) : 90, 110 et 210 ms.
func tirer(type: String, niveau: int, depart: Vector3, arrivee: Vector3, rayon: float) -> void:
	if type == "MAGE":
		rayonner(depart, arrivee, MAGIE[clampi(niveau - 1, 0, 2)], niveau)
		return
	var duree: float = 0.09
	if type == "CATAPULT":
		duree = 0.21
	elif type == "BALLISTA":
		duree = 0.11
	_tirs.append({"type": type, "de": depart, "a": arrivee, "age": 0.0, "duree": duree, "rayon": rayon})


func rayonner(depart: Vector3, arrivee: Vector3, couleur: Color, epaisseur: float) -> void:
	_rayons.append({"de": depart, "a": arrivee, "couleur": couleur, "age": 0.0, "epaisseur": epaisseur})
	eclater(arrivee, couleur, 8, 1.6)
	_eclairer(arrivee, couleur, 0.9)


func eclater(lieu: Vector3, couleur: Color, nombre: int, vitesse: float) -> void:
	for i: int in nombre:
		var elan: Vector3 = Vector3(randf_range(-1, 1), randf_range(0.5, 1.7), randf_range(-1, 1)) * vitesse
		_ajouter(lieu, elan, couleur.lerp(Color.WHITE, randf() * 0.35), randf_range(0.04, 0.09), randf_range(0.2, 0.5), 1.0)


func exploser(lieu: Vector3, rayon: float) -> void:
	_eclairer(lieu + Vector3.UP * 0.4, FEU, 1.8)
	eclater(lieu, FEU, 22, 2.4)
	eclater(lieu, BRAISE, 12, 1.5)
	for i: int in 12:
		var angle: float = i * TAU / 12
		var bord: Vector3 = lieu + Vector3(cos(angle), 0.1, sin(angle)) * rayon * 0.5
		_ajouter(bord, Vector3(cos(angle), 1.3, sin(angle)) * 0.5, FUMEE, randf_range(0.07, 0.13), randf_range(0.5, 1.0), -0.08)


## Anneau au sol d'une onde de siège.
func onduler(lieu: Vector3, rayon: float, couleur: Color) -> void:
	_eclairer(lieu + Vector3.UP * 0.5, couleur, 1.5)
	for i: int in 48:
		var direction: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 48)
		_ajouter(lieu + Vector3.UP * 0.08, direction * rayon / 0.45, couleur, 0.09, 0.45, 0.0)


func _ajouter(lieu: Vector3, elan: Vector3, couleur: Color, taille: float, vie: float, poids: float) -> void:
	_cubes.append({"lieu": lieu, "elan": elan, "couleur": couleur, "taille": taille, "age": 0.0, "vie": vie, "poids": poids})


func _eclairer(lieu: Vector3, couleur: Color, force: float) -> void:
	var lumiere: OmniLight3D = _lumieres[_tour_de_lumiere]
	_tour_de_lumiere = (_tour_de_lumiere + 1) % LUMIERES
	lumiere.position = lieu + Vector3(0, 0.3, 0.3)
	lumiere.light_color = couleur
	lumiere.light_energy = force


func avancer(delta: float) -> void:
	_nombre = 0
	for lumiere: OmniLight3D in _lumieres:
		lumiere.light_energy = maxf(0, lumiere.light_energy * (1 - 7 * delta) - delta)
		lumiere.visible = lumiere.light_energy > 0.02
	_avancer_tirs(delta)
	_avancer_rayons(delta)
	_avancer_cubes(delta)
	_lot.visible_instance_count = _nombre


func _avancer_tirs(delta: float) -> void:
	for tir: Dictionary in _tirs:
		tir["age"] += delta
		if tir["age"] >= tir["duree"]:
			_arriver(tir)
			continue
		for i: int in 7:
			var t: float = maxf(0, (float(tir["age"]) - i * 0.008) / float(tir["duree"]))
			_dessiner_tir(tir, t, i)
	_tirs.assign(_tirs.filter(func(tir: Dictionary) -> bool: return tir["age"] < tir["duree"]))


func _dessiner_tir(tir: Dictionary, t: float, rang: int) -> void:
	var lieu: Vector3 = (tir["de"] as Vector3).lerp(tir["a"], t)
	if tir["type"] == "CATAPULT":
		lieu.y += 6.4 * t * (1 - t)
		_cube(lieu, 0.24 if rang == 0 else 0.12 - rang * 0.012, PIERRE if rang == 0 else FEU)
	elif tir["type"] == "BALLISTA":
		_cube(lieu, 0.11 - rang * 0.01, BALISTE.lerp(Color.WHITE, 0.5 if rang == 0 else 0.0))
	else:
		_cube(lieu, 0.08 - rang * 0.008, OR.lerp(Color.WHITE, 0.5 if rang == 0 else 0.0))


func _arriver(tir: Dictionary) -> void:
	var lieu: Vector3 = tir["a"]
	match tir["type"]:
		"CATAPULT": exploser(lieu, tir["rayon"])
		"BALLISTA": eclater(lieu, BALISTE, 9, 2.0)
		_: eclater(lieu, OR, 5, 1.4)


func _avancer_rayons(delta: float) -> void:
	for rayon: Dictionary in _rayons:
		rayon["age"] += delta
		var reste: float = 1 - float(rayon["age"]) / DUREE_RAYON
		if reste <= 0:
			continue
		var de: Vector3 = rayon["de"]
		var vers: Vector3 = rayon["a"]
		var epaisseur: float = (0.035 + 0.02 * float(rayon["epaisseur"])) * reste
		_trait(de, vers, epaisseur, (rayon["couleur"] as Color).lerp(Color.WHITE, 0.45))
		var nombre: int = int(de.distance_to(vers) * 6)
		for i: int in nombre:
			var t: float = float(i) / nombre
			var ecart: Vector3 = Vector3(0, sin(t * 16 + rayon["age"] * 40), cos(t * 16 + rayon["age"] * 40)) * 0.11
			_cube(de.lerp(vers, t) + ecart, 0.05, rayon["couleur"])
	_rayons.assign(_rayons.filter(func(rayon: Dictionary) -> bool: return rayon["age"] < DUREE_RAYON))


func _avancer_cubes(delta: float) -> void:
	for cube: Dictionary in _cubes:
		cube["age"] += delta
		cube["elan"] += Vector3.DOWN * PESANTEUR * float(cube["poids"]) * delta
		cube["lieu"] += cube["elan"] * delta
		var reste: float = 1 - float(cube["age"]) / float(cube["vie"])
		if reste > 0:
			_cube(cube["lieu"], float(cube["taille"]) * (0.4 + 0.6 * reste), cube["couleur"])
	_cubes.assign(_cubes.filter(func(cube: Dictionary) -> bool: return cube["age"] < cube["vie"]))


func _cube(lieu: Vector3, taille: float, couleur: Color) -> void:
	_poser(Transform3D(Basis.from_scale(Vector3.ONE * taille), lieu), couleur)


func _trait(de: Vector3, vers: Vector3, epaisseur: float, couleur: Color) -> void:
	var longueur: float = de.distance_to(vers)
	if longueur < 0.01:
		return
	var base: Basis = Basis.looking_at(vers - de, Vector3.UP if absf((vers - de).normalized().y) < 0.99 else Vector3.RIGHT)
	_poser(Transform3D(base * Basis.from_scale(Vector3(epaisseur, epaisseur, longueur)), (de + vers) * 0.5), couleur)


func _poser(place: Transform3D, couleur: Color) -> void:
	if _nombre >= CUBES_MAX:
		return
	_lot.set_instance_transform(_nombre, place)
	_lot.set_instance_color(_nombre, couleur)
	_nombre += 1
