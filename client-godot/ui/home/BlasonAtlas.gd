class_name BlasonAtlas
extends Button
## La surface interactive couvre le château. Le blason flotte au-dessus,
## comme dans l’atlas web, et l’anneau indique le survol ou le focus clavier.

var blason: Texture2D
var largeur_panorama: float
var haut_chateau: float


func _ready() -> void:
	flat = true
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func _draw() -> void:
	if blason == null or largeur_panorama <= 0.0:
		return
	var actif: bool = is_hovered() or has_focus()
	if actif:
		_anneau()
	var dimensions: Vector2 = largeur_panorama * Vector2(0.032, 0.036)
	if actif:
		dimensions *= 1.13
	var haut: float = haut_chateau - largeur_panorama * (0.0316 if actif else 0.027)
	draw_texture_rect(blason, Rect2(Vector2((size.x - dimensions.x) * 0.5, haut), dimensions), false)
	var pointe: Vector2 = Vector2(size.x * 0.5, haut + dimensions.y * 0.98)
	var demi_largeur: float = largeur_panorama * 0.0055
	draw_colored_polygon(PackedVector2Array([
		pointe - Vector2(demi_largeur, 0),
		pointe + Vector2(demi_largeur, 0),
		pointe + Vector2(0, largeur_panorama * 0.0077),
	]), Color("#ffed9a"))


func _anneau() -> void:
	var hauteur: float = size.y - haut_chateau
	var origine: Vector2 = Vector2(size.x * 0.5, haut_chateau + hauteur * 0.895)
	var rayons: Vector2 = Vector2(size.x * 0.475, hauteur * 0.105)
	var trace: PackedVector2Array = PackedVector2Array()
	for indice: int in 25:
		var angle: float = PI * float(indice) / 24.0
		trace.append(origine + Vector2(cos(angle), sin(angle)) * rayons)
	draw_polyline(trace, Color("#ffb42166"), largeur_panorama * 0.005)
	draw_polyline(trace, Color("#fff4ad"), largeur_panorama * 0.0016, true)
