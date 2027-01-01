class_name ReliefHd
extends Node3D
## Relief d'une carte : route en contrebas, terrasses constructibles, falaises autour.
## Le sol peint par le web est posé sur le dessus. Les hauteurs sont une présentation,
## la nature des cases vient toujours du serveur.

const NUANCEUR: Shader = preload("res://game/hd2d/relief.gdshader")
const DOSSIER: String = "res://visuals/hd2d/%s/"
## Cases de paysage ajoutées autour du plateau : gauche, fond, droite, devant.
const MARGES: Vector4i = Vector4i(16, 15, 16, 8)
const FOND: float = -4.0
const PAROI_CASES: float = 4.0
## Les arbres du web sont dessinés deux fois plus petits que les autres motifs.
const ECHELLE_ARBRE: float = 1.7
const FEUX: Array[String] = ["brazier", "fire", "beacon"]

var _disposition: MapLayoutDto
var _bruit: FastNoiseLite = FastNoiseLite.new()
var _animes: Array[Dictionary] = []
var _flammes: Array[OmniLight3D] = []
var _temps: float = 0.0


func construire(carte: String, disposition: MapLayoutDto, motifs: Array) -> void:
	_disposition = disposition
	_bruit.seed = 7
	_bruit.frequency = 0.16
	var dossier: String = DOSSIER % carte
	_lever_terrain(load(dossier + "sol.png"), load(dossier + "paroi.png"))
	_tracer_emplacements()
	for motif: Dictionary in motifs:
		_planter(dossier, motif)
	var image: Texture2D = load(dossier + "portail.png")
	for entree: Vector2i in disposition.spawns:
		var portail: PlancheHd = _ajouter_anime(image, Vector2(144, 176), 2.3, 32, 16, 0.89, 0.6)
		portail.position = Vector3(maxf(1.1, entree.x + 0.5), 0, entree.y + 0.9)
		_allumer(portail.position + Vector3(0.3, 1.2, 0.9), Color("ff6a48"), 4.5, 1.3)


func hauteur(x: int, z: int) -> float:
	var case: Vector2i = Vector2i(x, z)
	if _disposition.contains(case):
		return CadreHd.hauteur_de(case, _disposition)
	var largeur: int = _disposition.width
	var profondeur: int = _disposition.height
	# La route se prolonge sous le portail et derrière le palais.
	if z >= 0 and z < profondeur:
		var bord: int = 0 if x < 0 else largeur - 1
		if _disposition.is_corridor(Vector2i(bord, z)) and mini(absi(x), absi(x - largeur + 1)) < 4:
			return 0.0
	var accident: float = _bruit.get_noise_2d(x, z)
	if z >= profondeur:
		return -0.6 * (z - profondeur + 1) + snappedf(accident, 0.3)
	var ecart: int = maxi(maxi(-x, x - largeur + 1), -z)
	if ecart <= 1:
		return CadreHd.HAUTEUR_TERRASSE
	var pente: float = 0.3 if z >= 0 else 0.42
	return CadreHd.HAUTEUR_TERRASSE + snappedf(maxf(0, ecart * pente + accident * 3.2), 0.45)


func _lever_terrain(sol: Texture2D, paroi: Texture2D) -> void:
	var dessus: SurfaceTool = _nouvelle_surface()
	var cotes: SurfaceTool = _nouvelle_surface()
	for z: int in range(-MARGES.y, _disposition.height + MARGES.w):
		for x: int in range(-MARGES.x, _disposition.width + MARGES.z):
			var haut: float = hauteur(x, z)
			_poser_dessus(dessus, x, z, haut)
			for cote: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var bas: float = hauteur(x + cote.x, z + cote.y)
				if bas < haut - 0.01:
					_poser_cote(cotes, x, z, cote, haut, bas)
	_livrer(dessus, sol)
	_livrer(cotes, paroi)


func _nouvelle_surface() -> SurfaceTool:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


func _livrer(surface: SurfaceTool, image: Texture2D) -> void:
	surface.generate_tangents()
	var matiere: ShaderMaterial = ShaderMaterial.new()
	matiere.shader = NUANCEUR
	matiere.set_shader_parameter("motif", image)
	var volume: MeshInstance3D = MeshInstance3D.new()
	volume.mesh = surface.commit()
	volume.material_override = matiere
	add_child(volume)


func _poser_dessus(surface: SurfaceTool, x: int, z: int, haut: float) -> void:
	var source: Vector2 = Vector2(x, z)
	if not _disposition.contains(Vector2i(x, z)):
		source = _case_de_reprise(x, z)
	var taille: Vector2 = Vector2(_disposition.size())
	var coins: Array[Vector3] = []
	for coin: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		coins.append(Vector3(x + coin.x, haut, z + coin.y))
	var repere: Array[Vector2] = []
	var teintes: Array[Color] = []
	for coin: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		repere.append((source + Vector2(coin)) / taille)
		teintes.append(_ombre_de_coin(x + coin.x, z + coin.y, haut))
	_quadrilatere(surface, coins, repere, Vector3.UP, teintes)


## Hors du plateau, le sable et la route reprennent une case voisine du même genre.
func _case_de_reprise(x: int, z: int) -> Vector2:
	var largeur: int = _disposition.width
	if z >= 0 and z < _disposition.height and is_zero_approx(hauteur(x, z)):
		return Vector2(posmod(x, 6) + 5, clampi(z, 2, 4) if x < 0 else clampi(z, 12, 14))
	return Vector2(posmod(x * 7 + z * 3, largeur - 9) + 1, 0)


## Assombrit le pied des parois, là où la lumière du ciel arrive mal.
func _ombre_de_coin(x: int, z: int, haut: float) -> Color:
	var masque: float = 0.0
	for dz: int in [-1, 0]:
		for dx: int in [-1, 0]:
			masque += clampf((hauteur(x + dx, z + dz) - haut) * 0.8, 0, 1)
	return Color.WHITE.darkened(minf(0.45, masque * 0.16))


func _poser_cote(surface: SurfaceTool, x: int, z: int, cote: Vector2i, haut: float, bas: float) -> void:
	var centre: Vector2 = Vector2(x + 0.5, z + 0.5) + Vector2(cote) * 0.5
	var travers: Vector2 = Vector2(-cote.y, cote.x) * 0.5
	var a: Vector2 = centre + travers
	var b: Vector2 = centre - travers
	var longueur: float = (a.x + a.y) / PAROI_CASES
	var fin: float = (b.x + b.y) / PAROI_CASES
	_quadrilatere(surface,
		[Vector3(a.x, haut, a.y), Vector3(b.x, haut, b.y), Vector3(b.x, bas, b.y), Vector3(a.x, bas, a.y)],
		[Vector2(longueur, -haut / PAROI_CASES), Vector2(fin, -haut / PAROI_CASES),
			Vector2(fin, -bas / PAROI_CASES), Vector2(longueur, -bas / PAROI_CASES)],
		Vector3(cote.x, 0, cote.y), [Color.WHITE, Color.WHITE, Color(0.62, 0.6, 0.66), Color(0.62, 0.6, 0.66)])


func _quadrilatere(surface: SurfaceTool, coins: Array[Vector3], repere: Array[Vector2], normale: Vector3,
		teintes: Array[Color]) -> void:
	var ordre: Array[int] = [0, 1, 2, 0, 2, 3]
	var sens: Vector3 = (coins[1] - coins[0]).cross(coins[2] - coins[0])
	# Godot affiche les faces dont les sommets tournent dans le sens horaire.
	if sens.dot(normale) > 0:
		ordre = [0, 2, 1, 0, 3, 2]
	for i: int in ordre:
		surface.set_normal(normale)
		surface.set_uv(repere[i])
		surface.set_color(teintes[i])
		surface.add_vertex(coins[i])


func _tracer_emplacements() -> void:
	var image: Image = Image.create_empty(40, 40, false, Image.FORMAT_RGBA8)
	image.fill_rect(Rect2i(3, 3, 34, 34), Color("1d192326"))
	for x: int in [3, 32]:
		for y: int in [3, 35]:
			image.fill_rect(Rect2i(x, y, 5, 2), Color("ffedbdb0"))
	for x: int in [3, 35]:
		for y: int in [3, 32]:
			image.fill_rect(Rect2i(x, y, 2, 5), Color("ffedbdb0"))
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.albedo_texture = ImageTexture.create_from_image(image)
	matiere.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var carreau: PlaneMesh = PlaneMesh.new()
	carreau.size = Vector2.ONE
	carreau.material = matiere
	var lot: MultiMesh = MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.mesh = carreau
	lot.instance_count = _disposition.buildable_cells.size()
	for i: int in lot.instance_count:
		var case: Vector2 = Vector2(_disposition.buildable_cells[i])
		lot.set_instance_transform(i, Transform3D(Basis.IDENTITY, CadreHd.vers_monde(case, CadreHd.HAUTEUR_TERRASSE + 0.012)))
	var carreaux: MultiMeshInstance3D = MultiMeshInstance3D.new()
	carreaux.multimesh = lot
	carreaux.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(carreaux)


func _planter(dossier: String, motif: Dictionary) -> void:
	var genre: String = motif["kind"]
	var image: Texture2D = load(dossier + str(motif["image"]) + ".png")
	var images: int = int(motif["frames"])
	var cadre: Vector2 = Vector2(float(image.get_width()) / images, image.get_height())
	var largeur: float = cadre.x / PlancheHd.PIXELS_PAR_CASE
	if genre == "tree":
		largeur *= ECHELLE_ARBRE
	var planche: PlancheHd = _ajouter_anime(image, cadre, largeur, images, 8, 0.97, 0.5 if genre in FEUX else 0.0)
	planche.flip_h = motif["flip"]
	planche.position = Vector3(float(motif["x"]), CadreHd.HAUTEUR_TERRASSE, float(motif["y"]) - 0.06)
	if genre in FEUX:
		_allumer(planche.position + Vector3(0, 0.9, 0.35), Color("ffab52"), 3.0, 0.8)


func _ajouter_anime(image: Texture2D, cadre: Vector2, largeur: float, images: int, vitesse: float,
		pied: float, lueur: float) -> PlancheHd:
	var planche: PlancheHd = PlancheHd.creer(image, cadre, largeur, pied, lueur)
	add_child(planche)
	if images > 1:
		_animes.append({"planche": planche, "images": images, "vitesse": vitesse, "cadre": cadre})
	return planche


func _allumer(lieu: Vector3, couleur: Color, portee: float, force: float) -> void:
	var lumiere: OmniLight3D = OmniLight3D.new()
	lumiere.position = lieu
	lumiere.light_color = couleur
	lumiere.omni_range = portee
	lumiere.light_energy = force
	lumiere.set_meta("force", force)
	add_child(lumiere)
	_flammes.append(lumiere)


func _process(delta: float) -> void:
	_temps += delta
	for anime: Dictionary in _animes:
		var cadre: Vector2 = anime["cadre"]
		var planche: PlancheHd = anime["planche"]
		var numero: int = int(_temps * float(anime["vitesse"]) + planche.position.x * 3) % int(anime["images"])
		planche.montrer(TextureCache.frame_rect(planche.texture, Vector2i(cadre), numero))
	for i: int in _flammes.size():
		var vacille: float = 1.0 + 0.12 * sin(_temps * 9 + i * 2.1) + 0.07 * sin(_temps * 23 + i)
		_flammes[i].light_energy = float(_flammes[i].get_meta("force")) * vacille
