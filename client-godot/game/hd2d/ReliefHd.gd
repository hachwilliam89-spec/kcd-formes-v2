class_name ReliefHd
extends Node3D
## Relief d'une carte : route en contrebas, terrasses constructibles, falaises autour.
## TerrainHd en donne la forme, les peintures de `peindre-terrain.mjs` l'habillent.
## Les hauteurs sont une présentation, la nature des cases vient toujours du serveur.

const NUANCEUR: Shader = preload("res://game/hd2d/relief.gdshader")
const HALO: Shader = preload("res://game/hd2d/halo.gdshader")
const CONTACT: Shader = preload("res://game/hd2d/contact.gdshader")
const FALAISE: Shader = preload("res://game/hd2d/falaise.gdshader")
const NUANCEUR_EAU: Shader = preload("res://game/hd2d/eau.gdshader")
const DOSSIER: String = "res://visuals/hd2d/%s/"
## Longueur de route visible sous un portail ou derrière un palais, en cases.
const PROLONGEMENT: int = TerrainHd.PROFONDEUR_ALCOVE
const RECUL_PORTAIL: float = 1.58
const PIED_MOTIF: float = 0.97
const ESSENCES: Array[String] = ["tree", "fir", "blossom"]
const VENT_ARBRES: float = 0.022
const BOIS: Color = Color("a8683f")
const BOIS_CLAIR: Color = Color("dc9e61")
const DUREE_FLAQUES: float = 3.0
## Le sol sèche plus lentement qu'il ne se mouille.
const DUREE_SECHAGE: float = 6.0
## Halo au sol par genre : teinte et rayon en cases.
const HALOS: Dictionary = {
	"brazier": [Color("ff9a3c"), 1.5], "fire": [Color("ff8a34"), 1.5], "beacon": [Color("ffb850"), 1.25],
	"crystal": [Color("3fa8ff"), 1.2], "shrine": [Color("35c8e8"), 1.5], "wellIce": [Color("5fc4ea"), 1.0],
}
const FEUX: Array[String] = ["brazier", "fire", "beacon"]

var _disposition: MapLayoutDto
var terrain: TerrainHd
var _animes: Array[Dictionary] = []
## Motifs immobiles réunis par image, puis dessinés en un seul appel chacun.
var _lots: Dictionary = {}
var _contacts: Array[Transform3D] = []
var _halos: Array[Transform3D] = []
var _lueurs: Array[Color] = []
var _poutres: Array[Dictionary] = []
var _flammes: Array[OmniLight3D] = []
var _temps: float = 0.0
## Le sol et le lac, dont la pluie change l'aspect.
var _sols: Array[ShaderMaterial] = []
var _averse: Tween
var _lac: MeshInstance3D


func construire(carte: String, disposition: MapLayoutDto, motifs: Array) -> void:
	_disposition = disposition
	var dossier: String = DOSSIER % carte
	terrain = terrain_de(disposition, motifs)
	_lever_terrain(load(dossier + "terrain.png"), load(dossier + "falaise.png"))
	_tracer_emplacements()
	for motif: Dictionary in motifs:
		_planter(dossier, motif)
	OrnementsHd.disposer(self, disposition, motifs)
	VestigesHd.dresser(self, carte)
	var promeneurs := PromeneursHd.new()
	promeneurs.name = "Promeneurs"
	add_child(promeneurs)
	promeneurs.installer(self, disposition)
	BoisHd.planter(self, disposition, motifs)
	EauxHd.couler(self, disposition)
	_dresser_ponts()
	if carte == "desert":
		_puits_du_temple()
	elif carte == "spring" and _lac != null:
		_amarrage()
	_livrer_lots()
	_livrer_poutres()
	var image: Texture2D = load(dossier + "portail.png")
	for entree: Vector2i in disposition.spawns:
		var portail: PlancheHd = _ajouter_anime(image, Vector2(144, 176), 2.3, 32, 16, 0.89, 0.6)
		portail.position = pied_portail(entree, disposition.width)
		var sens: float = -1.0 if entree.x == disposition.width - 1 else 1.0
		portail.rotation.y = sens * deg_to_rad(32.0)
		luire(portail.position + portail.basis.z * 0.9, CombatHd.LUEURS_PORTAIL.get(carte, Color("ff6a48")), 1.9)
		_donner_epaisseur(portail)
		_allumer(portail.position + portail.basis.z * 0.9 + Vector3.UP * 1.2, Color("ff6a48"), 4.5, 1.3)
	_livrer_contacts()
	_livrer_halos()


## Les assises suivent le profil de l’arche dans le repère local de la planche.
## La spirale reste animée sur sa face et les pierres portent leur propre ombre.
func _donner_epaisseur(portail: PlancheHd) -> void:
	var places: Array[Transform3D] = []
	var couleurs: Array[Color] = []
	for i: int in 10:
		var largeur: float = 1.38 - maxf(0, i - 6) * 0.16
		var taille := Vector3(largeur, 0.181, 0.32)
		var centre := Vector3(0, 0.10 + i * 0.187, -0.18)
		places.append(Transform3D(Basis.from_scale(taille), centre))
		couleurs.append(Color("493248") if i % 2 == 0 else Color("62435b"))
	for i: int in 2:
		var marche := Vector3(1.63 - i * 0.15, 0.064, 0.72 - i * 0.15)
		places.append(Transform3D(Basis.from_scale(marche), Vector3(0, 0.035 + i * 0.06, -0.06)))
		couleurs.append(Color("483449") if i == 0 else Color("895760"))
	_livrer_lot(_bloc(), places, couleurs).reparent(portail, false)


## Forme du terrain d'une carte. Le peintre des sols s'en sert aussi, hors du jeu.
static func terrain_de(disposition: MapLayoutDto, motifs: Array) -> TerrainHd:
	var haltes: Dictionary = {}
	for motif: Dictionary in motifs:
		if motif.get("halte", false):
			var case := Vector2i(floori(motif.x), floori(motif.y - 0.1))
			for z: int in range(case.y - 1, case.y + 2):
				haltes[Vector2i(-1 if case.x < 0 else 1, z)] = true
	return TerrainHd.new(disposition, haltes, SaisonHd.fiche(disposition.id).get("chute", Vector2.INF))


func hauteur(x: int, z: int) -> float:
	return terrain.hauteur_en(Vector2(x + 0.5, z + 0.5))


func _lever_terrain(sol: Texture2D, paroi: Texture2D) -> void:
	var maillages: Array[Mesh] = terrain.mailler()
	var replats: ShaderMaterial = _livrer(maillages[0], sol, NUANCEUR).material_override
	var parois: ShaderMaterial = _livrer(maillages[1], paroi, FALAISE).material_override
	parois.set_shader_parameter("sol", sol)
	for matiere: ShaderMaterial in [replats, parois]:
		matiere.set_shader_parameter("origine", Vector2(terrain.origine))
	_sols.append(replats)
	if not _disposition.water_cells.is_empty():
		var eau: SurfaceTool = SurfaceTool.new()
		eau.begin(Mesh.PRIMITIVE_TRIANGLES)
		for case: Vector2i in _disposition.water_cells:
			_poser_dessus(eau, case.x, case.y, CadreHd.HAUTEUR_EAU)
		_lac = _livrer(eau.commit(), sol, NUANCEUR_EAU)
		_lac.name = "Lac"
		var lac: ShaderMaterial = _lac.material_override
		lac.set_shader_parameter("lac", terrain.masque_du_lac())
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


func _livrer(maillage: Mesh, image: Texture2D, nuanceur: Shader) -> MeshInstance3D:
	var matiere: ShaderMaterial = NatureHd.matiere(nuanceur)
	matiere.set_shader_parameter("motif", image)
	var volume: MeshInstance3D = MeshInstance3D.new()
	volume.mesh = maillage
	volume.material_override = matiere
	add_child(volume)
	return volume


func soulever_lac(hauteur_relative: float, berges: Texture2D) -> void:
	if _lac == null:
		return
	var hauteur: float = CadreHd.HAUTEUR_TERRASSE + IntemperiesHd.LEVEE - CadreHd.HAUTEUR_EAU
	_lac.position.y = hauteur * hauteur_relative
	var matiere: ShaderMaterial = _lac.material_override
	matiere.set_shader_parameter("hauteur_relative", hauteur_relative)
	matiere.set_shader_parameter("berges", berges)


## Une case du plateau, à plat, repérée de 0 à 1 sur toute la grille.
func _poser_dessus(surface: SurfaceTool, x: int, z: int, haut: float) -> void:
	var taille: Vector2 = Vector2(_disposition.size())
	for coin: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		surface.set_normal(Vector3.UP)
		surface.set_uv(Vector2(x + coin.x, z + coin.y) / taille)
		surface.add_vertex(Vector3(x + coin.x, haut, z + coin.y))


func _tracer_emplacements() -> void:
	var image: Image = Image.create_empty(40, 40, false, Image.FORMAT_RGBA8)
	# Quatre équerres fines sur leur ombre : lisibles sur la neige comme sur les feuilles.
	for teinte: Array in [[Color("1d1923a0"), 1], [Color("fff3cfe0"), 0]]:
		var ecart: int = teinte[1]
		for x: int in [3, 29]:
			for y: int in [3, 34]:
				image.fill_rect(Rect2i(x + ecart, y + ecart, 7, 2), teinte[0])
		for x: int in [3, 34]:
			for y: int in [3, 29]:
				image.fill_rect(Rect2i(x + ecart, y + ecart, 2, 7), teinte[0])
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
	if genre == "tree":
		# BoisHd choisit l'essence et l'âge selon la place disponible.
		return
	if motif.has("halte") and LARGEURS.has(genre):
		_ajouter_ornement(motif)
		return
	var image: Texture2D = load(dossier + str(motif["image"]) + ".png")
	var images: int = int(motif["frames"])
	var cadre: Vector2 = Vector2(float(image.get_width()) / images, image.get_height())
	var largeur: float = cadre.x / PlancheHd.PIXELS_PAR_CASE
	var pied: Vector3 = pied_de(motif)
	if HALOS.has(genre):
		luire(pied, HALOS[genre][0], HALOS[genre][1])
	if images == 1 and genre not in ["boat", "ducks"]:
		ranger(image, largeur, motif["flip"], pied, VENT_ARBRES if genre in ESSENCES else 0.0)
		return
	var planche: PlancheHd = _ajouter_anime(image, cadre, largeur, images, 8, PIED_MOTIF, 0.5 if genre in FEUX else 0.0)
	if _lac != null and genre in ["boat", "ducks"]:
		planche.reparent(_lac, false)
	planche.flip_h = motif["flip"]
	planche.position = pied
	if planche.get_parent() == self:
		assombrir(pied, largeur)
	if motif.get("halte", false) and genre in ["hen", "sheep"] and not MouvementReduit.actif:
		var trajet: Tween = planche.create_tween().set_loops()
		var pas: float = 0.38 if genre == "hen" else 0.22
		trajet.tween_property(planche, "position:x", pied.x + pas, 1.4).set_delay(1.0)
		trajet.tween_callback(func() -> void: planche.flip_h = not planche.flip_h)
		trajet.tween_property(planche, "position:x", pied.x, 1.6).set_delay(2.0)
		trajet.tween_callback(func() -> void: planche.flip_h = not planche.flip_h)
	if genre in FEUX:
		_allumer(planche.position + Vector3(0, 0.9, 0.35), Color("ffab52"), 3.0, 0.8)


func pied_de(motif: Dictionary) -> Vector3:
	var x: float = motif["x"]
	var y: float = motif["y"]
	return Vector3(x, terrain.hauteur_en(Vector2(x, y - 0.1)), y - 0.06)


## Un dessin immobile, réuni avec ses semblables en un seul appel de rendu.
func ranger(image: Texture2D, largeur: float, miroir: bool, pied: Vector3, vent: float) -> void:
	if not _lots.has(image):
		_lots[image] = {"largeur": largeur, "vent": vent, "places": [] as Array[Transform3D]}
	var base: Basis = Basis.from_scale(Vector3(-1.0 if miroir else 1.0, CadreHd.REDRESSEMENT, 1))
	(_lots[image]["places"] as Array[Transform3D]).append(Transform3D(base, pied))
	assombrir(pied, largeur)


## Ombre de contact : sans elle, un dessin debout semble posé sur une vitre.
func assombrir(pied: Vector3, largeur: float) -> void:
	_contacts.append(Transform3D(Basis.from_scale(Vector3(largeur * 0.92, 1, minf(largeur * 0.42, 0.7))), pied + Vector3(0.03, 0.02, 0.0)))


## Halo posé au sol autour d'une lanterne, d'un feu ou d'un cristal. Le moteur compte les
## vraies lampes par surface ; ces nappes n'en consomment aucune.
func luire(pied: Vector3, couleur: Color, rayon: float) -> void:
	_halos.append(Transform3D(Basis.from_scale(Vector3(rayon * 2, 1, rayon * 2)), pied + Vector3(0, 0.03, 0.1)))
	_lueurs.append(couleur)


func _livrer_halos() -> void:
	if _halos.is_empty():
		return
	var nappe: PlaneMesh = PlaneMesh.new()
	nappe.size = Vector2.ONE
	nappe.material = NatureHd.matiere(HALO)
	_livrer_lot(nappe, _halos, _lueurs).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _livrer_contacts() -> void:
	var tache: PlaneMesh = PlaneMesh.new()
	tache.size = Vector2.ONE
	tache.material = NatureHd.matiere(CONTACT)
	_livrer_lot(tache, _contacts).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _livrer_lots() -> void:
	for image: Texture2D in _lots:
		var largeur: float = _lots[image]["largeur"]
		var panneau: QuadMesh = QuadMesh.new()
		panneau.size = Vector2(largeur, largeur * image.get_height() / image.get_width())
		panneau.center_offset = Vector3(0, panneau.size.y * (PIED_MOTIF - 0.5), 0)
		panneau.material = PlancheHd.matiere(image, 0.0, _lots[image]["vent"])
		_livrer_lot(panneau, _lots[image]["places"])


func _livrer_lot(volume: Mesh, places: Array[Transform3D], couleurs: Array[Color] = []) -> MultiMeshInstance3D:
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
	return groupe


func borde_une_issue(x: int, z: int) -> bool:
	for decalage: int in [-1, 0, 1, 2]:
		if terrain.alcove(x, z - decalage):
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
	var places: Array[Transform3D] = []
	var couleurs: Array[Color] = []
	for poutre: Dictionary in _poutres:
		places.append(poutre["place"])
		couleurs.append(poutre["couleur"])
	_livrer_lot(_bloc(), places, couleurs)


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


## Chaque lampe pèse sur tous les pixels qu’elle touche. Les flammes restent dessinées.
func garder_lampes(actives: bool) -> void:
	for lampe: OmniLight3D in _flammes:
		lampe.visible = actives


func _process(delta: float) -> void:
	_temps += delta
	for anime: Dictionary in _animes:
		var cadre: Vector2 = anime["cadre"]
		var planche: PlancheHd = anime["planche"]
		# À gauche de la grille, la phase initiale est négative.
		var phase: int = int(_temps * float(anime["vitesse"]) + planche.position.x * 3)
		var numero: int = posmod(phase, int(anime["images"]))
		planche.montrer(TextureCache.frame_rect(planche.texture, Vector2i(cadre), numero))
	for i: int in _flammes.size():
		var vacille: float = 1.0 + 0.12 * sin(_temps * 9 + i * 2.1) + 0.07 * sin(_temps * 23 + i)
		_flammes[i].light_energy = float(_flammes[i].get_meta("force")) * vacille


## Le calque 2D de SeasonView épouse chaque relief. La pluie reste devant les
## combattants ; les berges annoncées et les rebonds de grêle restent sous leurs pieds.
func couvrir_sol(image: Texture2D) -> void:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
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


## La margelle du puits de la halte du Dragon, entre l’arche et les jarres.
func _puits_du_temple() -> void:
	var x: int = _disposition.width + 1
	var centre := Vector3(x + 0.56, hauteur(x, 6), 6.92)
	for i: int in 8:
		var rotation := Basis(Vector3.UP, i * TAU / 8.0)
		var place: Vector3 = centre + rotation * Vector3(0, 0.16, 0.36)
		var bloc := Transform3D(rotation.scaled_local(Vector3(0.31, 0.32, 0.14)), place)
		_poutres.append({"place": bloc, "couleur": Color("f3bb6a") if i % 2 == 0 else Color("da8942")})
	_ajouter_poutre(centre + Vector3.UP * 0.18, Vector3(0.61, 0.03, 0.61), Color("286a83"))


## Le ponton du bac flotte avec le lac de Valfleur, à l'écart des ponts du palais.
func _amarrage() -> void:
	var places: Array[Transform3D] = []
	var couleurs: Array[Color] = []
	for i: int in 5:
		var lieu := Vector3(7.08 + i * 0.14, CadreHd.HAUTEUR_EAU + 0.04, 8.91)
		var base := Basis.from_scale(Vector3(0.13, 0.06, 0.45))
		places.append(Transform3D(base, lieu))
		couleurs.append(BOIS if i % 2 == 0 else BOIS_CLAIR)
	for x: float in [7.08, 7.64]:
		places.append(Transform3D(Basis.from_scale(Vector3(0.08, 0.32, 0.08)), Vector3(x, 0, 8.71)))
		couleurs.append(Color("663823"))
	_livrer_lot(_bloc(), places, couleurs).reparent(_lac, false)


func _bloc() -> BoxMesh:
	var matiere: StandardMaterial3D = StandardMaterial3D.new()
	matiere.vertex_color_use_as_albedo = true
	matiere.vertex_color_is_srgb = true
	matiere.roughness = 1.0
	var volume: BoxMesh = BoxMesh.new()
	volume.material = matiere
	return volume


const LARGEURS: Dictionary = {
	"Manoir": 1.97, "Ble": 1.57, "Porteur": 0.35,
	"Pagode": 1.64, "Maison": 1.21, "MaisonBasse": 0.91, "Torii": 1.12,
	"Echoppe": 1.17, "EchoppeBleue": 1.17, "Dome": 1.17, "Terrasse": 1.17,
}


func _ajouter_ornement(motif: Dictionary) -> void:
	var genre: String = motif.kind
	var dessin: Texture2D
	match genre:
		"Manoir", "Ble", "Porteur":
			dessin = DomainesHd.batir(genre)
		"Maison", "MaisonBasse", "Pagode", "Torii":
			dessin = AkaganeHd.batir(genre)
		_:
			dessin = SoukHd.batir(genre)
	var planche := PlancheHd.creer(dessin, dessin.get_size(), LARGEURS[genre], 0.98, 0.16)
	planche.name = genre
	planche.position = pied_de(motif)
	assombrir(planche.position, LARGEURS[genre])
	add_child(planche, true)
	if genre == "Ble":
		planche.material_override = PlancheHd.matiere(dessin, 0.0, 0.07)
	elif genre == "Porteur" and not MouvementReduit.actif:
		_livrer_grain(planche)


func _livrer_grain(porteur: PlancheHd) -> void:
	var origine: Vector3 = porteur.position
	var trajet: Tween = porteur.create_tween().set_loops()
	var duree: float = 1.5 + absf(origine.x) * 0.03
	for sens: int in [1, -1]:
		var depart: float = -0.27 if sens == 1 else 0.27
		trajet.tween_callback(func() -> void: porteur.flip_h = sens < 0)
		trajet.tween_method(func(t: float) -> void:
			var pas: float = absf(sin(t * TAU * 3.0))
			porteur.position = origine + Vector3(0.1 * sin(t * TAU), 0.045 * pas, lerpf(depart, -depart, t))
		, 0.0, 1.0, duree)
		trajet.tween_interval(0.9)


static func pied_portail(entree: Vector2i, largeur: int) -> Vector3:
	var x: float = entree.x + 0.5
	if entree.x == 0:
		x = -RECUL_PORTAIL
	elif entree.x == largeur - 1:
		x = largeur + RECUL_PORTAIL
	return Vector3(x, 0, entree.y + 0.67)
