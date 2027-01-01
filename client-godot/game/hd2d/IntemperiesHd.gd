class_name IntemperiesHd
extends Node3D
## Crue, boue et brume de la 2D HD. SeasonView transmet les cases reçues du serveur ;
## les nuanceurs en suivent le contour, sans jamais gagner une case absente.

signal niveau_du_lac(hauteur: float, berges: Texture2D)

const NUANCEUR_CRUE: Shader = preload("res://game/hd2d/crue.gdshader")
const NUANCEUR_BOUE: Shader = preload("res://game/hd2d/boue.gdshader")
const NUANCEUR_BRUME: Shader = preload("res://game/hd2d/brume.gdshader")
const VOISINES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const DUREE_MONTEE: float = 3.2
const DUREE_DECRUE: float = 2.4
const DUREE_BOUE: float = 2.7
const DUREE_BRUME: float = 1.8
## Hauteurs des nappes de brume : assez basses pour rester sur leurs cases à l'écran.
const NAPPES: Array[float] = [0.5, 0.62, 0.76]
## La route garde un voile léger, comme sur le web.
const BRUME_SUR_ROUTE: float = 0.3
const LEVEE: float = 0.02

var _disposition: MapLayoutDto
var _crue: MeshInstance3D
var _boue: MeshInstance3D
var _brume: MeshInstance3D
var _mouvements: Dictionary = {}


func installer(disposition: MapLayoutDto) -> void:
	_disposition = disposition
	if not disposition.bank_cells.is_empty():
		_crue = _creer(_maillage_des_berges(), NUANCEUR_CRUE)
		_crue.name = "Crue"
		_regler(_crue, "lac", _texture(masque_de_cases(disposition.size(), disposition.water_cells)))
	if disposition.terrain == "AUTUMN":
		_boue = _creer(_maillage_des_sols(), NUANCEUR_BOUE)
		_boue.name = "Boue"
		_brume = _creer(_maillage_des_nappes(), NUANCEUR_BRUME)
		_brume.name = "Brume"
		# La brume couvre les marques au sol, la boue reste dessous.
		(_brume.material_override as ShaderMaterial).render_priority = 3
		var vide: ImageTexture = _texture(masque_de_cases(disposition.size(), []))
		for couche: MeshInstance3D in [_boue, _brume]:
			_regler(couche, "masque", vide)


## Rouge : la case est humide. Vert et bleu : direction du lac, de 0 à 1 par axe.
## Alpha : nombre de cases jusqu'au lac, sur 255.
static func masque_humide(taille: Vector2i, humides: Array[Vector2i], lac: Array[Vector2i]) -> Image:
	var masque: Image = Image.create_empty(taille.x, taille.y, false, Image.FORMAT_RGBA8)
	for case: Vector2i in humides:
		masque.set_pixelv(case, Color(1, 0.5, 0.5, 1.0 / 255))
	var atteintes: Dictionary = {}
	for case: Vector2i in lac:
		atteintes[case] = 0
	var file: Array[Vector2i] = lac.duplicate()
	while not file.is_empty():
		var source: Vector2i = file.pop_front()
		for pas: Vector2i in VOISINES:
			var case: Vector2i = source + pas
			if atteintes.has(case) or not humides.has(case):
				continue
			atteintes[case] = int(atteintes[source]) + 1
			masque.set_pixelv(case, Color(1, 0.5 - pas.x * 0.5, 0.5 - pas.y * 0.5, float(atteintes[case]) / 255))
			file.append(case)
	return masque


static func masque_de_cases(taille: Vector2i, cases: Array[Vector2i]) -> Image:
	var masque: Image = Image.create_empty(taille.x, taille.y, false, Image.FORMAT_R8)
	for case: Vector2i in cases:
		masque.set_pixelv(case, Color.WHITE)
	return masque


func inonder(cases: Array[Vector2i]) -> void:
	if _crue == null:
		return
	if cases.is_empty():
		_animer(_crue, "montee", 0.0, DUREE_DECRUE)
		return
	var masque: Image = masque_humide(_disposition.size(), cases, _disposition.water_cells)
	var portee: float = 1.0
	for case: Vector2i in cases:
		portee = maxf(portee, roundf(masque.get_pixelv(case).a * 255))
	_regler(_crue, "masque", _texture(masque))
	_regler(_crue, "portee", portee)
	_regler(_crue, "montee", 0.0)
	_animer(_crue, "montee", 1.0, DUREE_MONTEE)


## `d_emblee` : la partie reprend en cours de vague, la boue est déjà là.
func embourber(cases: Array[Vector2i], d_emblee: bool) -> void:
	if _boue != null:
		_remplacer(_boue, masque_de_cases(_disposition.size(), cases), 0.0 if d_emblee else DUREE_BOUE)


func embrumer(cases: Array[Vector2i]) -> void:
	if _brume == null:
		return
	var masque: Image = masque_de_cases(_disposition.size(), cases)
	for case: Vector2i in cases:
		if _disposition.is_corridor(case):
			masque.set_pixelv(case, Color(BRUME_SUR_ROUTE, 0, 0))
	_remplacer(_brume, masque, DUREE_BRUME)


## Une averse passagère trouble la surface de la boue.
func pleuvoir(force: float) -> void:
	if _boue != null:
		_animer(_boue, "pluie", force, 1.2)


func _remplacer(couche: MeshInstance3D, masque: Image, duree: float) -> void:
	var matiere: ShaderMaterial = couche.material_override
	_regler(couche, "masque_precedent", matiere.get_shader_parameter("masque"))
	_regler(couche, "masque", _texture(masque))
	_regler(couche, "passage", 0.0)
	_animer(couche, "passage", 1.0, duree)


func _regler(couche: MeshInstance3D, nom: String, valeur: Variant) -> void:
	var matiere: ShaderMaterial = couche.material_override
	matiere.set_shader_parameter(nom, valeur)
	if couche == _crue and nom == "montee":
		# Le premier quart de la montée remplit le lit avant de gagner les berges.
		niveau_du_lac.emit(smoothstep(0.0, 0.25, float(valeur)), matiere.get_shader_parameter("masque"))


func _animer(couche: MeshInstance3D, nom: String, but: float, duree: float) -> void:
	var cle: String = "%s/%s" % [couche.name, nom]
	if _mouvements.has(cle):
		(_mouvements[cle] as Tween).kill()
		_mouvements.erase(cle)
	if is_zero_approx(duree):
		_regler(couche, nom, but)
		return
	var matiere: ShaderMaterial = couche.material_override
	var depart: Variant = matiere.get_shader_parameter(nom)
	var mouvement: Tween = couche.create_tween()
	mouvement.tween_method(func(valeur: float) -> void: _regler(couche, nom, valeur),
		float(depart) if depart != null else 0.0, but, duree).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_mouvements[cle] = mouvement


func _creer(maillage: Mesh, nuanceur: Shader) -> MeshInstance3D:
	var matiere: ShaderMaterial = NatureHd.matiere(nuanceur)
	matiere.set_shader_parameter("taille", Vector2(_disposition.size()))
	matiere.render_priority = 1
	var couche: MeshInstance3D = MeshInstance3D.new()
	couche.mesh = maillage
	couche.material_override = matiere
	couche.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(couche)
	return couche


func _texture(image: Image) -> ImageTexture:
	return ImageTexture.create_from_image(image)


# --- Surfaces ------------------------------------------------------------------

func _maillage_des_berges() -> Mesh:
	var surface: SurfaceTool = _surface()
	for berge: Vector2i in _disposition.bank_cells:
		var haut: float = CadreHd.hauteur_de(berge, _disposition) + LEVEE
		_poser_case(surface, berge, haut)
		# L'eau grimpe aussi la paroi qui fait face à la caméra.
		if _disposition.is_water(berge + Vector2i.DOWN):
			_poser_paroi(surface, berge, haut)
	return surface.commit()


func _maillage_des_sols() -> Mesh:
	var surface: SurfaceTool = _surface()
	for route: Vector2i in _disposition.corridor_cells:
		_poser_case(surface, route, CadreHd.hauteur_de(route, _disposition) + LEVEE)
	return surface.commit()


func _maillage_des_nappes() -> Mesh:
	var surface: SurfaceTool = _surface()
	for numero: int in NAPPES.size():
		surface.set_uv2(Vector2(numero, 0))
		var taille: Vector2i = _disposition.size()
		_poser_rectangle(surface, Vector2.ZERO, Vector2(taille), NAPPES[numero])
	return surface.commit()


func _surface() -> SurfaceTool:
	var surface: SurfaceTool = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.UP)
	return surface


func _poser_case(surface: SurfaceTool, case: Vector2i, haut: float) -> void:
	_poser_rectangle(surface, Vector2(case), Vector2(case) + Vector2.ONE, haut)


func _poser_rectangle(surface: SurfaceTool, debut: Vector2, fin: Vector2, haut: float) -> void:
	for coin: Vector2 in [debut, Vector2(fin.x, debut.y), fin, debut, fin, Vector2(debut.x, fin.y)]:
		surface.set_uv(coin)
		surface.add_vertex(Vector3(coin.x, haut, coin.y))


func _poser_paroi(surface: SurfaceTool, berge: Vector2i, haut: float) -> void:
	var z: float = berge.y + 1 + LEVEE
	for coin: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(0, 0)]:
		# La paroi reprend le bas de la case : même rive, même avancée.
		surface.set_uv(Vector2(berge.x + coin.x, berge.y + 0.999 - coin.y * 0.2))
		surface.add_vertex(Vector3(berge.x + coin.x, lerpf(CadreHd.HAUTEUR_EAU, haut, coin.y), z))
