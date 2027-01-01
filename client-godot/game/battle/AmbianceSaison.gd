class_name AmbianceSaison
extends Node2D
## Météo d’ambiance de GameScene.initWeather : pétales, feuilles, flocons ou sable,
## et pour l’été le halo du soleil et les ondes de chaleur. Aucun effet sur le jeu.
##
## Le halo et la chaleur passent sous les unités, les grains au-dessus de tout.

const COTE_GRAIN: int = 8
const ONDE: Vector2i = Vector2i(180, 12)
const AMPLITUDE_ONDE: float = 3.0
const LIGNES_CHALEUR: int = 10
const PERIODE_HALO: float = 8.4
## Position du soleil et portée de son halo, en fractions du plateau.
const SOLEIL: Vector2 = Vector2(0.85, 0.05)
const PORTEE_HALO: float = 0.95
## Décalage des grains vers le pointeur, en pixels du plateau.
const DERIVE_VENT: Vector2 = Vector2(9, 6)
const INERTIE_VENT: float = 0.19

## Minimum puis étendue de chaque tirage, valeurs d’initWeather.
const GRAINS: Dictionary = {
	"spring": {"nombre": 36, "chute": Vector2(9, 17), "derive": Vector2(8, 11), "rayon": Vector2(1, 1),
		"opacite": Vector2(0.65, 0), "couleurs": [Color("ffc7cf")]},
	"autumn": {"nombre": 36, "chute": Vector2(9, 17), "derive": Vector2(8, 11), "rayon": Vector2(1, 1),
		"opacite": Vector2(0.65, 0), "couleurs": [Color("ff9d40")]},
	"snow": {"nombre": 90, "chute": Vector2(12, 22), "derive": Vector2(-6, 12), "rayon": Vector2(1, 2.2),
		"opacite": Vector2(0.35, 0.5), "couleurs": [Color.WHITE]},
	"desert": {"nombre": 70, "chute": Vector2(5, 11), "derive": Vector2(40, 52), "rayon": Vector2(0.9, 1.7),
		"opacite": Vector2(0.24, 0.32), "couleurs": [Color("e7d7ac"), Color("dcc790")]},
}


class Grain:
	var position: Vector2
	var vitesse: Vector2
	var rayon: float
	var couleur: Color


## Part des grains conservée, à baisser pour alléger un appareil modeste.
@export_range(0, 1) var densite: float = 1.0

var grains: Array[Grain] = []
var _taille: Vector2
var _plateau: MapView
var _vent: Vector2 = Vector2.ZERO
var _temps: float = 0.0
var _chaleur: bool = false
var _sol: Node2D
var _ciel: Node2D
var _texture_grain: Texture2D
var _texture_onde: Texture2D
var _texture_halo: Texture2D


func _init() -> void:
	_sol = Node2D.new()
	_sol.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_sol.draw.connect(_dessiner_sol)
	add_child(_sol)
	_ciel = Node2D.new()
	_ciel.name = "Grains"
	_ciel.draw.connect(_dessiner_grains)
	add_child(_ciel)


## Le calque du sol reste derrière les unités ; celui des grains passe devant.
func placer_grains(calque: Control) -> void:
	_ciel.reparent(calque, false)


## `plateau` oriente la dérive vers le pointeur ; null = pas de vent.
func installer(biome: String, taille: Vector2, plateau: MapView = null) -> void:
	_taille = taille
	_plateau = plateau
	_vent = Vector2.ZERO
	_chaleur = biome == "desert"
	grains.clear()
	if GRAINS.has(biome):
		var reglage: Dictionary = GRAINS[biome]
		for i: int in roundi(int(reglage["nombre"]) * densite):
			grains.append(_nouveau_grain(reglage))
	if not grains.is_empty() and _texture_grain == null:
		_texture_grain = _peindre_grain()
	if _chaleur and _texture_onde == null:
		_texture_onde = _peindre_onde()
		_texture_halo = _peindre_halo()
	_sol.queue_redraw()
	_ciel.queue_redraw()


func _nouveau_grain(reglage: Dictionary) -> Grain:
	var grain: Grain = Grain.new()
	grain.position = Vector2(randf(), randf()) * _taille
	grain.vitesse = Vector2(_tirer(reglage["derive"]), _tirer(reglage["chute"]))
	grain.rayon = _tirer(reglage["rayon"])
	var couleurs: Array = reglage["couleurs"]
	grain.couleur = Color(couleurs.pick_random() as Color, _tirer(reglage["opacite"]))
	return grain


func _tirer(intervalle: Vector2) -> float:
	return intervalle.x + randf() * intervalle.y


func _process(delta: float) -> void:
	if grains.is_empty() or MouvementReduit.actif:
		return
	# Une application mise en arrière-plan ne doit pas faire sauter les grains au retour.
	avancer(minf(delta, 0.05))


func avancer(duree: float) -> void:
	_temps += duree
	_vent = _vent.lerp(_direction_vent(), 1 - exp(-duree / INERTIE_VENT))
	for grain: Grain in grains:
		grain.position.y += grain.vitesse.y * duree
		# Le web ajoute 0,4 pixel par image, soit 24 pixels par seconde à 60 images.
		grain.position.x += (grain.vitesse.x + sin(grain.position.y * 0.03) * 24) * duree
		if grain.position.y > _taille.y:
			grain.position = Vector2(randf() * _taille.x, 0)
		grain.position.x = fposmod(grain.position.x, _taille.x)
	if _chaleur:
		_sol.queue_redraw()
	_ciel.queue_redraw()


func _direction_vent() -> Vector2:
	if _plateau == null or _plateau.survol == MapView.HORS_CARTE:
		return Vector2.ZERO
	var visee: Vector2 = _plateau.get_local_mouse_position() / _taille * 2 - Vector2.ONE
	return visee.clampf(-1, 1)


func _dessiner_grains() -> void:
	# Les grains glissent avec le vent, mais ne sortent jamais du plateau.
	for grain: Grain in grains:
		var centre: Vector2 = (grain.position + _vent * DERIVE_VENT).clamp(Vector2.ZERO, _taille)
		var cote: Vector2 = Vector2.ONE * grain.rayon * 2
		_ciel.draw_texture_rect(_texture_grain, Rect2(centre - cote * 0.5, cote), false, grain.couleur)


func _dessiner_sol() -> void:
	if not _chaleur:
		return
	var portee: float = maxf(_taille.x, _taille.y) * PORTEE_HALO
	var echelle: float = _texture_halo.get_width() / (portee * 2)
	var visible_halo: Rect2 = Rect2((Vector2.ONE * portee - SOLEIL * _taille) * echelle, _taille * echelle)
	var respiration: float = 0.5 - 0.5 * cos(_temps * TAU / PERIODE_HALO)
	_sol.draw_texture_rect_region(_texture_halo, Rect2(Vector2.ZERO, _taille), visible_halo,
		Color(Color.WHITE, lerpf(0.45, 0.8, respiration)))
	var phase: float = _temps * 4
	for i: int in LIGNES_CHALEUR:
		var hauteur: float = ONDE.y * (2 + 1.6 * i / LIGNES_CHALEUR) / AMPLITUDE_ONDE
		var y: float = _taille.y * (0.4 + 0.55 * i / (LIGNES_CHALEUR - 1))
		var defilement: float = (phase * 3 + i) * ONDE.x / TAU
		var opacite: float = 0.05 + 0.06 * (0.5 + 0.5 * sin(phase * 1.6 + i * 0.7))
		_sol.draw_texture_rect_region(_texture_onde, Rect2(0, y - hauteur * 0.5, _taille.x, hauteur),
			Rect2(fposmod(defilement, ONDE.x), 0, _taille.x, ONDE.y), Color(Color.WHITE, opacite))


func _peindre_grain() -> Texture2D:
	var image: Image = Image.create_empty(COTE_GRAIN, COTE_GRAIN, false, Image.FORMAT_RGBA8)
	var centre: Vector2 = Vector2.ONE * COTE_GRAIN * 0.5
	for y: int in COTE_GRAIN:
		for x: int in COTE_GRAIN:
			var bord: float = centre.x - (Vector2(x, y) + Vector2.ONE * 0.5).distance_to(centre)
			image.set_pixel(x, y, Color(Color.WHITE, clampf(bord + 0.5, 0, 1)))
	return ImageTexture.create_from_image(image)


func _peindre_onde() -> Texture2D:
	var image: Image = Image.create_empty(ONDE.x, ONDE.y, false, Image.FORMAT_RGBA8)
	for x: int in ONDE.x:
		var creux: float = ONDE.y * 0.5 + sin((x + 0.5) / ONDE.x * TAU) * AMPLITUDE_ONDE
		for y: int in ONDE.y:
			var couverture: float = clampf(1.5 - absf(y + 0.5 - creux), 0, 1)
			image.set_pixel(x, y, Color(Color("fff2d0"), couverture))
	return ImageTexture.create_from_image(image)


func _peindre_halo() -> Texture2D:
	var degrade: Gradient = Gradient.new()
	degrade.offsets = PackedFloat32Array([0, 0.18, 1])
	degrade.colors = PackedColorArray([Color8(255, 244, 190, 179), Color8(255, 212, 120, 82), Color8(255, 170, 80, 0)])
	var halo: GradientTexture2D = GradientTexture2D.new()
	halo.gradient = degrade
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1, 0.5)
	halo.width = 512
	halo.height = 512
	return halo
