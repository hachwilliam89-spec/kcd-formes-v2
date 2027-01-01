class_name ReliefHd
extends Node3D
## Relief d'une carte : route en contrebas, terrasses constructibles, falaises autour.
## Le sol peint par le web est posé sur le dessus. Les hauteurs sont une présentation,
## la nature des cases vient toujours du serveur.

const NUANCEUR: Shader = preload("res://game/hd2d/relief.gdshader")
const NUANCEUR_EAU: Shader = preload("res://game/hd2d/eau.gdshader")
const DOSSIER: String = "res://visuals/hd2d/%s/"
## Cases de paysage ajoutées autour du plateau : gauche, fond, droite, devant.
const MARGES: Vector4i = Vector4i(16, 15, 16, 8)
const FOND: float = -4.0
const PAROI_CASES: float = 4.0
## Les arbres du web sont dessinés deux fois plus petits que les autres motifs.
const ECHELLE_ARBRE: float = 1.7
## Longueur de route visible sous un portail ou derrière un palais, en cases.
const PROLONGEMENT: int = 4
const PIED_MOTIF: float = 0.97
const ESSENCES: Array[String] = ["tree", "fir", "blossom"]
const VENT_ARBRES: float = 0.022
const BOIS: Color = Color("a8683f")
const BOIS_CLAIR: Color = Color("dc9e61")
const DUREE_FLAQUES: float = 3.0
## Le sol sèche plus lentement qu'il ne se mouille.
const DUREE_SECHAGE: float = 6.0
const FEUX: Array[String] = ["brazier", "fire", "beacon"]

var _disposition: MapLayoutDto
var _bruit: FastNoiseLite = FastNoiseLite.new()
var _animes: Array[Dictionary] = []
## Motifs immobiles réunis par image, puis dessinés en un seul appel chacun.
var _lots: Dictionary = {}
var _poutres: Array[Dictionary] = []
var _flammes: Array[OmniLight3D] = []
var _temps: float = 0.0
## Le sol et le lac, dont la pluie change l'aspect.
var _sols: Array[ShaderMaterial] = []
var _averse: Tween


func construire(carte: String, disposition: MapLayoutDto, motifs: Array) -> void:
	_disposition = disposition
	_bruit.seed = 7
	_bruit.frequency = 0.16
	var dossier: String = DOSSIER % carte
	_lever_terrain(load(dossier + "sol.png"), load(dossier + "paroi.png"))
	_tracer_emplacements()
	for motif: Dictionary in motifs:
		_planter(dossier, motif)
	_boiser(dossier, motifs, SaisonHd.fiche(carte)["arbres_au_loin"])
	_dresser_ponts()
	_livrer_lots()
	_livrer_poutres()
	var image: Texture2D = load(dossier + "portail.png")
	for entree: Vector2i in disposition.spawns:
		var portail: PlancheHd = _ajouter_anime(image, Vector2(144, 176), 2.3, 32, 16, 0.89, 0.6)
		portail.position = Vector3(clampf(entree.x + 0.5, 1.1, disposition.width - 1.1), 0, entree.y + 0.9)
		_allumer(portail.position + Vector3(0.3, 1.2, 0.9), Color("ff6a48"), 4.5, 1.3)


func hauteur(x: int, z: int) -> float:
	var case: Vector2i = Vector2i(x, z)
	if _disposition.contains(case):
		return CadreHd.hauteur_de(case, _disposition)
	var largeur: int = _disposition.width
	var profondeur: int = _disposition.height
	# La route se prolonge sous le portail et derrière le palais.
	if _route_prolongee(x, z):
		return 0.0
	var accident: float = _bruit.get_noise_2d(x, z)
	if z >= profondeur:
		return -0.6 * (z - profondeur + 1) + snappedf(accident, 0.3)
	var ecart: int = maxi(maxi(-x, x - largeur + 1), -z)
	if ecart <= 1:
		return CadreHd.HAUTEUR_TERRASSE
	var pente: float = 0.3 if z >= 0 else 0.42
	return CadreHd.HAUTEUR_TERRASSE + snappedf(maxf(0, ecart * pente + accident * 3.2), 0.45)


func _route_prolongee(x: int, z: int) -> bool:
	var bord: int = 0 if x < 0 else _disposition.width - 1
	if absi(x - bord) >= PROLONGEMENT or not _disposition.is_corridor(Vector2i(bord, z)):
		return false
	for issue: Vector2i in _disposition.spawns + [_disposition.castle]:
		if issue.x == bord and absi(issue.y - z) <= 2:
			return true
	return false


func _lever_terrain(sol: Texture2D, paroi: Texture2D) -> void:
	var dessus: SurfaceTool = _nouvelle_surface()
	var cotes: SurfaceTool = _nouvelle_surface()
	var eau: SurfaceTool = _nouvelle_surface()
	for z: int in range(-MARGES.y, _disposition.height + MARGES.w):
		for x: int in range(-MARGES.x, _disposition.width + MARGES.z):
			var haut: float = hauteur(x, z)
			_poser_dessus(eau if _disposition.is_water(Vector2i(x, z)) else dessus, x, z, haut)
			for cote: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var bas: float = hauteur(x + cote.x, z + cote.y)
				if bas < haut - 0.01:
					_poser_cote(cotes, x, z, cote, haut, bas)
	_sols.append(_livrer(dessus, sol, NUANCEUR))
	_livrer(cotes, paroi, NUANCEUR)
	if not _disposition.water_cells.is_empty():
		var lac: ShaderMaterial = _livrer(eau, sol, NUANCEUR_EAU)
		var masque: Image = IntemperiesHd.masque_de_cases(_disposition.size(), _disposition.water_cells)
		lac.set_shader_parameter("lac", ImageTexture.create_from_image(masque))
		lac.set_shader_parameter("taille", Vector2(_disposition.size()))
		_sols.append(lac)


## Ombres des nuages et poussière portée par le vent, selon la saison.
func aerer(air: Dictionary) -> void:
	for sol: ShaderMaterial in _sols:
		sol.set_shader_parameter("nuages", air["nuages"])
		sol.set_shader_parameter("souffle", air["souffle"])
		sol.set_shader_parameter("couleur_souffle", air["couleur_souffle"])


func mouiller(force: float) -> void:
	if _averse != null:
		_averse.kill()
	_averse = create_tween().set_parallel()
	for sol: ShaderMaterial in _sols:
		var depart: Variant = sol.get_shader_parameter("pluie")
		_averse.tween_method(func(valeur: float) -> void: sol.set_shader_parameter("pluie", valeur),
			float(depart) if depart != null else 0.0, force, DUREE_FLAQUES if force > 0 else DUREE_SECHAGE)


func _nouvelle_surface() -> SurfaceTool:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


func _livrer(surface: SurfaceTool, image: Texture2D, nuanceur: Shader) -> ShaderMaterial:
	surface.generate_tangents()
	var matiere: ShaderMaterial = NatureHd.matiere(nuanceur)
	matiere.set_shader_parameter("motif", image)
	var volume: MeshInstance3D = MeshInstance3D.new()
	volume.mesh = surface.commit()
	volume.material_override = matiere
	add_child(volume)
	return matiere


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
	if _route_prolongee(x, z):
		return Vector2(-x - 1 if x < 0 else 2 * largeur - x - 1, z)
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
	var pied: Vector3 = pied_de(motif)
	if images == 1:
		_ranger(image, largeur, motif["flip"], pied, VENT_ARBRES if genre in ESSENCES else 0.0)
		return
	var planche: PlancheHd = _ajouter_anime(image, cadre, largeur, images, 8, PIED_MOTIF, 0.5 if genre in FEUX else 0.0)
	planche.flip_h = motif["flip"]
	planche.position = pied
	if genre in FEUX:
		_allumer(planche.position + Vector3(0, 0.9, 0.35), Color("ffab52"), 3.0, 0.8)


func pied_de(motif: Dictionary) -> Vector3:
	var x: float = motif["x"]
	var y: float = motif["y"]
	return Vector3(x, hauteur(floori(x), floori(y - 0.1)), y - 0.06)


func _ranger(image: Texture2D, largeur: float, miroir: bool, pied: Vector3, vent: float) -> void:
	if not _lots.has(image):
		_lots[image] = {"largeur": largeur, "vent": vent, "places": [] as Array[Transform3D]}
	var base: Basis = Basis.from_scale(Vector3(-1.0 if miroir else 1.0, CadreHd.REDRESSEMENT, 1))
	(_lots[image]["places"] as Array[Transform3D]).append(Transform3D(base, pied))


func _livrer_lots() -> void:
	for image: Texture2D in _lots:
		var largeur: float = _lots[image]["largeur"]
		var panneau: QuadMesh = QuadMesh.new()
		panneau.size = Vector2(largeur, largeur * image.get_height() / image.get_width())
		panneau.center_offset = Vector3(0, panneau.size.y * (PIED_MOTIF - 0.5), 0)
		panneau.material = PlancheHd.matiere(image, 0.0, _lots[image]["vent"])
		_livrer_lot(panneau, _lots[image]["places"])


func _livrer_lot(volume: Mesh, places: Array[Transform3D], couleurs: Array[Color] = []) -> void:
	var lot: MultiMesh = MultiMesh.new()
	lot.transform_format = MultiMesh.TRANSFORM_3D
	lot.use_colors = not couleurs.is_empty()
	lot.mesh = volume
	lot.instance_count = places.size()
	for i: int in places.size():
		lot.set_instance_transform(i, places[i])
		if lot.use_colors:
			lot.set_instance_color(i, couleurs[i])
	var groupe: MultiMeshInstance3D = MultiMeshInstance3D.new()
	groupe.multimesh = lot
	add_child(groupe)


## Prolonge la forêt de la carte sur les hauteurs, hors du plateau et loin des portails.
func _boiser(dossier: String, motifs: Array, densite: float) -> void:
	var essences: Array = motifs.filter(func(motif: Dictionary) -> bool: return motif["kind"] == "tree")
	if essences.is_empty() or is_zero_approx(densite):
		return
	var hasard: RandomNumberGenerator = RandomNumberGenerator.new()
	hasard.seed = 11
	for z: int in range(-7, _disposition.height):
		for x: int in range(-8, _disposition.width + 8):
			var ecart: int = maxi(maxi(-x, x - _disposition.width + 1), -z)
			var tirage: float = hasard.randf()
			if ecart < 2 or tirage > densite or _borde_une_issue(x, z):
				continue
			var motif: Dictionary = (essences[hasard.randi() % essences.size()] as Dictionary).duplicate()
			motif["x"] = x + hasard.randf_range(0.3, 0.7)
			motif["y"] = z + hasard.randf_range(0.6, 0.95)
			_planter(dossier, motif)


func _borde_une_issue(x: int, z: int) -> bool:
	for decalage: int in [-1, 0, 1, 2]:
		if _route_prolongee(x, z - decalage):
			return true
	return false


## Garde-corps des ponts : la route enjambe le lac sans changer de hauteur.
func _dresser_ponts() -> void:
	var lac: Rect2i = _disposition.lake_rect()
	for case: Vector2i in _disposition.corridor_cells:
		if not lac.has_point(case) or absi(case.y - _disposition.castle.y) <= 1:
			continue
		for cote: int in [-1, 1]:
			if not _disposition.is_water(case + Vector2i(cote, 0)):
				continue
			var bord: Vector3 = Vector3(case.x + 0.5 + cote * 0.46, 0, case.y + 0.5)
			_ajouter_poutre(bord + Vector3(0, 0.36, 0), Vector3(0.09, 0.07, 1.0), BOIS_CLAIR)
			_ajouter_poutre(bord + Vector3(0, -0.06, 0), Vector3(0.1, 0.12, 1.0), BOIS)
			for bout: float in [-0.44, 0.0, 0.44]:
				_ajouter_poutre(bord + Vector3(0, 0.2, bout), Vector3(0.11, 0.5, 0.11), BOIS)


func _ajouter_poutre(lieu: Vector3, taille: Vector3, couleur: Color) -> void:
	_poutres.append({"place": Transform3D(Basis.from_scale(taille), lieu), "couleur": couleur})


func _livrer_poutres() -> void:
	if _poutres.is_empty():
		return
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.vertex_color_use_as_albedo = true
	matiere.vertex_color_is_srgb = true
	matiere.roughness = 1.0
	var volume: BoxMesh = BoxMesh.new()
	volume.material = matiere
	var places: Array[Transform3D] = []
	var couleurs: Array[Color] = []
	for poutre: Dictionary in _poutres:
		places.append(poutre["place"])
		couleurs.append(poutre["couleur"])
	_livrer_lot(volume, places, couleurs)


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


## Le calque 2D de SeasonView épouse chaque relief. La pluie reste devant les
## combattants ; les berges annoncées et les rebonds de grêle restent sous leurs pieds.
func couvrir_sol(image: Texture2D) -> void:
	var surface: SurfaceTool = _nouvelle_surface()
	for z: int in _disposition.height:
		for x: int in _disposition.width:
			_poser_dessus(surface, x, z, hauteur(x, z) + 0.025)
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matiere.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	matiere.albedo_texture = image
	matiere.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	# Au-dessus de la crue et de la boue, sous la brume.
	matiere.render_priority = 2
	var couche: MeshInstance3D = MeshInstance3D.new()
	couche.mesh = surface.commit()
	couche.material_override = matiere
	couche.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(couche)
