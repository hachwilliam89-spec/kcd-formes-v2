class_name CadrePlateau
extends Control
## Cadre doré autour du plateau. Il annonce la surface libre, sans savoir quelle
## vue la remplit : carte 2D actuelle ou scène 2D HD.

signal surface_changee(surface: Rect2)

## `border: 6px` de `.hud-board`, et taille des gemmes aux quatre coins.
const BORD: float = 6.0
const GEMME: float = 19.0
const PROPORTION: float = 1.25

var surface: Rect2
var gemme: Texture2D:
	set(valeur):
		gemme = valeur
		%Gemmes.queue_redraw()


func _ready() -> void:
	resized.connect(_cadrer)
	%Gemmes.draw.connect(_dessiner_gemmes)
	_cadrer()


func _cadrer() -> void:
	var largeur: float = floorf(minf(size.x, PROPORTION * size.y - 3))
	if largeur <= BORD * 2:
		return
	var cadre: Rect2 = Rect2(Vector2.ZERO, Vector2(largeur, floorf(largeur / PROPORTION)))
	cadre.position = ((size - cadre.size) * 0.5).floor()
	surface = cadre.grow(-BORD)
	for element: Control in [%CadreCarte, %Gemmes]:
		element.position = cadre.position
		element.size = cadre.size
	# Comme le canvas du web, la toile coupe une portée qui dépasse du bord de la carte.
	for element: Control in [%Toile, %Surface]:
		element.position = surface.position
		element.size = surface.size
	surface_changee.emit(surface)


func _dessiner_gemmes() -> void:
	if gemme == null:
		return
	for coin: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]:
		var libre: Vector2 = %Gemmes.size - Vector2.ONE * (GEMME + 2)
		%Gemmes.draw_texture_rect(gemme, Rect2(Vector2.ONE + coin * libre, Vector2.ONE * GEMME), false)
