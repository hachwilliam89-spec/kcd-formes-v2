class_name AnimationAccueil
extends Node2D
## Décor du WarMap web, dans le repère de duches.png. Ces assaillants animent
## l’accueil. Les unités et les combats d’une partie restent gérés par le serveur.

const DIMENSIONS: Vector2 = Vector2(1672, 941)
const PAS: float = 1.0 / 25.0
const LANTERNES: Array[Vector2] = [
	Vector2(544, 303), Vector2(636, 239), Vector2(1085, 251), Vector2(1153, 320),
	Vector2(572, 376), Vector2(781, 302), Vector2(910, 341),
]
const FENETRES: Array[Vector2] = [
	Vector2(807, 329), Vector2(846, 345), Vector2(881, 362), Vector2(747, 349),
	Vector2(952, 352), Vector2(684, 367), Vector2(870, 232), Vector2(914, 327), Vector2(815, 282),
]
const COULEURS_SAISON: Array[Color] = [
	Color("#ffcbdf"), Color("#ffe88f"), Color("#f96e30"), Color.WHITE,
]

var _panorama: TextureRect
var _duches: Array[Dictionary]
var _parallaxe: ShaderMaterial
var _halo_ambre: GradientTexture2D
var _halo_rose: GradientTexture2D
var _temps: float = 0.0
var _accumulation: float = 0.0
var _pointeur: Vector2
var _ciel: Vector2
var _donjon: Vector2
var _ouverture: CinematiqueAccueil


func installer(panorama: TextureRect, duches: Array[Dictionary], ouverture: CinematiqueAccueil) -> void:
	_panorama = panorama
	_duches = duches
	if _panorama.texture == null or mouvement_reduit():
		return
	_parallaxe = ShaderMaterial.new()
	_parallaxe.shader = preload("res://ui/home/parallaxe_accueil.gdshader")
	_panorama.material = _parallaxe
	_halo_ambre = _fabriquer_halo(Color("#ffb338"))
	_halo_rose = _fabriquer_halo(Color("#f15cff"))
	_ouverture = ouverture
	set_process(true)


func saturation(valeur: float) -> void:
	if _parallaxe != null:
		_parallaxe.set_shader_parameter("saturation", valeur)


static func mouvement_reduit() -> bool:
	return OS.has_feature("web") and bool(JavaScriptBridge.eval(
		"window.matchMedia('(prefers-reduced-motion: reduce)').matches", true))


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_accumulation += delta
	if _accumulation < PAS:
		return
	_temps += minf(_accumulation, 0.08)
	_accumulation = 0.0
	var cible: Vector2 = Vector2.ZERO
	if _panorama.get_global_rect().has_point(_panorama.get_global_mouse_position()):
		cible = _panorama.get_local_mouse_position() / _panorama.size * 2.0 - Vector2.ONE
	_pointeur = _pointeur.lerp(cible, 0.12)
	_donjon = Vector2(8.0 * _pointeur.x + 2.0 * sin(_temps * 0.49),
		5.0 * sin(_temps * 0.81) + 3.0 * _pointeur.y).round()
	_ciel = Vector2(11.0 * sin(_temps * 0.13) - 4.0 * _pointeur.x,
		-2.0 * _pointeur.y + cos(_temps * 0.28)).round()
	scale = _panorama.size / DIMENSIONS
	_parallaxe.set_shader_parameter("mouvement_ciel", _ciel / DIMENSIONS)
	_parallaxe.set_shader_parameter("mouvement_donjon", _donjon / DIMENSIONS)
	queue_redraw()


func _draw() -> void:
	if _halo_ambre == null:
		return
	_eclairer_le_donjon()
	_tracer_les_oiseaux()
	for index: int in _duches.size():
		_animer_assaut(_duches[index], index)
	_tracer_les_particules()
	if _ouverture != null:
		_ouverture.dessiner(self, _temps)


func _eclairer_le_donjon() -> void:
	for index: int in LANTERNES.size():
		var centre: Vector2 = LANTERNES[index] + (_donjon if index >= 5 else _ciel)
		var rayon: float = 30.0 + 9.0 * sin(_temps * 2.0 + index)
		_halo(_halo_ambre, centre, Vector2.ONE * rayon, 0.36 + 0.13 * cos(_temps * 3.0 + index))
		for grain: int in 4:
			var phase: float = fposmod(_temps * 0.27 + grain * 0.27 + index * 0.81, 1.0)
			_pixel(centre + Vector2(6.0 * sin(6.0 * phase + grain), 9.0 + phase * 49.0),
				Vector2(2, 3), Color("#ffd56d"), 0.85 * sin(phase * PI))
	for index: int in FENETRES.size():
		_halo(_halo_ambre, FENETRES[index] + _donjon, Vector2(16, 21),
			0.18 + 0.16 * sin(_temps * 2.0 + index * 7.0))
	for cascade: float in [723.0, 947.0]:
		for grain: int in 32:
			var phase: float = fposmod(grain * 0.397 + _temps * (0.56 + 0.09 * (grain % 4)), 1.0)
			_pixel(_donjon + Vector2(cascade + grain % 10 - 5 + sin(grain + phase * 7), 389 + phase * 143),
				Vector2(1 + grain % 2, 5 + grain % 13), Color("#a2e8ff"), 0.36 * (1.0 - phase))


func _animer_assaut(duche: Dictionary, index: int) -> void:
	var porte: Vector2 = duche["porte"]
	var forteresse: Vector2 = duche["position"]
	var base: float = duche["base"]
	_halo(_halo_rose, porte, Vector2(53, 65), 0.25 + 0.16 * sin(_temps * 2.0 + index * 4.0))
	for grain: int in 36:
		var angle: float = grain * 2.4 + _temps * (1.7 if grain % 2 != 0 else -1.1)
		var phase: float = fposmod(grain * 0.387 + _temps * 0.52, 1.0)
		var ecart: Vector2 = Vector2((20 + 10 * phase) * cos(angle),
			(32 + 14 * phase) * sin(angle) - 9 * phase)
		var teinte: Color = Color("#ff9cff") if grain % 4 != 0 else Color("#fffcff")
		_pixel(porte + ecart, Vector2.ONE * (2 if grain % 3 != 0 else 3), teinte, sin(phase * PI))
	for soldat: int in 12:
		var phase: float = fposmod(soldat / 12.0 + _temps * 0.063, 1.0)
		var point: Vector2 = porte + Vector2(phase * (forteresse.x - porte.x - 84) + sin(phase * 8) * 4,
			36 + phase * (base - porte.y - 85) + sin(phase * 9) * 3)
		var alpha: float = minf(1.0, minf(phase * 12.0, (1.0 - phase) * 12.0))
		var pas: float = sin(_temps * 13 + soldat * 3.0)
		_pixel(point + Vector2(-3, -8), Vector2(6, 7), Color("#241831"), alpha)
		_pixel(point + Vector2(-2, -11), Vector2(4, 4), Color("#211934"), alpha)
		_pixel(point + Vector2(-2, -11), Vector2(3, 1), Color("#9b7896"), alpha)
		_pixel(point + Vector2(-2, -1), Vector2(2, 3 if pas > 0 else 1), Color("#211934"), alpha)
		_pixel(point + Vector2(2, -1), Vector2(2, 3 if pas < 0 else 1), Color("#211934"), alpha)
		if soldat % 3 == 0:
			_pixel(point + Vector2(3, -14), Vector2(1, 10), Color("#482337"), alpha)
			_halo(_halo_ambre, point + Vector2(4, -15), Vector2(10, 10), alpha)
			_pixel(point + Vector2(2, -16 + pas), Vector2(3, 4), Color("#ffb837"), alpha)


func _tracer_les_oiseaux() -> void:
	for oiseau: int in 6:
		var phase: float = fposmod(_temps * 0.026 + 1 - oiseau * 0.009, 1.0)
		var point: Vector2 = Vector2(phase * DIMENSIONS.x,
			328 - 98 * sin(phase * PI) + oiseau % 3 * 12 + sin(_temps * 0.8 + oiseau) * 6)
		var alpha: float = clampf((absf(point.x - 831) - 194) / 50.0, 0.0, 1.0)
		var battement: float = sin(_temps * 6 - oiseau * 1.3) * (
			0.36 + 0.35 * cos(_temps * 1.4 + oiseau * 0.3)) - 0.25
		for plume: int in range(-6, 7):
			_pixel(point + Vector2(plume * 2, absi(plume) * battement + plume * plume * 0.04),
				Vector2(2, 3 if absi(plume) < 3 else 2), Color("#22203d"), alpha)


func _tracer_les_particules() -> void:
	for etoile: int in 22:
		var phase: float = maxf(0.0, sin(_temps * (0.7 + etoile % 4 * 0.19) + etoile * 131))
		var point: Vector2 = Vector2(48 + etoile * 137 % 1570, 46 + etoile * 31 % 94)
		var alpha: float = 0.75 * pow(phase, 6)
		_pixel(point - Vector2(1, 0), Vector2(3, 1), Color("#fff5b9"), alpha)
		_pixel(point - Vector2(0, 2), Vector2(1, 5), Color.WHITE, alpha)
	for grain: int in 65:
		var phase: float = fposmod(grain * 0.233 + _temps * 0.095, 1.0)
		var zone: int = grain % 4
		var point: Vector2 = Vector2(zone * 418 + 39 + grain * 83 % 333 + sin(grain + phase * 5) * 22,
			501 + phase * 308 + sin(_temps + grain) * 4)
		_pixel(point, Vector2(3 if zone == 3 else 4, 2), COULEURS_SAISON[zone], 0.9 * sin(phase * PI))


func _pixel(point: Vector2, dimensions: Vector2, couleur: Color, alpha: float) -> void:
	couleur.a = alpha
	draw_rect(Rect2(point.round(), dimensions), couleur)


func _halo(texture: GradientTexture2D, centre: Vector2, rayons: Vector2, alpha: float) -> void:
	draw_texture_rect(texture, Rect2(centre - rayons, rayons * 2.0), false, Color(1, 1, 1, alpha))


static func _fabriquer_halo(couleur: Color) -> GradientTexture2D:
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	texture.gradient.colors = PackedColorArray([couleur, Color(couleur, 0.47), Color(couleur, 0.0)])
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 96
	texture.height = 96
	return texture
