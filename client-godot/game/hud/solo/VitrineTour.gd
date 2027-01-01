class_name VitrineTour
extends Control
## Tour en activité sur son socle (`.workshop-art`).

const HAUTEUR: float = 128
## Largeur d'une tour rapportée à sa hauteur dans la planche.
const PROPORTION: float = 80.0 / 128.0

var portrait: PortraitTour = PortraitTour.new()
var _halo: GradientTexture2D = GradientTexture2D.new()


func _init() -> void:
	custom_minimum_size.y = HAUTEUR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(0.5, 0.5)
	# `ellipse` s'étend jusqu'aux coins : le rayon vaut la demi-diagonale.
	_halo.fill_to = Vector2(0.5 + sqrt(0.5), 0.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.offsets = PackedFloat32Array([0.03, 0.52, 0.71])
	_halo.gradient.colors = PackedColorArray([Color("c09d5159"), Color("45566333"), Color("45566300")])
	portrait.atlas = Fortifications.new()
	portrait.grand = true
	portrait.anime = true
	portrait.remplissage = 1.0
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(portrait)
	resized.connect(_placer)


func _placer() -> void:
	# Le panneau serré réduit la tour de 15 % sans changer la hauteur de la fiche.
	# Une fenêtre basse réduit aussi la vitrine, et la tour avec elle.
	var largeur: float = HAUTEUR * PROPORTION * (1.0 if size.x >= HAUTEUR * PROPORTION else 0.85)
	largeur = minf(largeur, size.y * PROPORTION)
	portrait.size = Vector2(largeur, largeur / PROPORTION)
	portrait.position = (size - portrait.size) * 0.5
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(_halo, Rect2(Vector2.ZERO, size), false)
	var rayon: Vector2 = size * Vector2(0.47, 0.08)
	var centre: Vector2 = Vector2(size.x * 0.5, size.y * 0.99 - rayon.y)
	draw_set_transform(centre, 0, Vector2(1, rayon.y / rayon.x))
	draw_circle(Vector2.ZERO, rayon.x + 3, Color("ffc2661c"))
	draw_circle(Vector2.ZERO, rayon.x, Color("e6ba7188"))
	draw_circle(Vector2.ZERO, rayon.x - 1.2, Color("131521"))
	draw_set_transform(Vector2.ZERO)
