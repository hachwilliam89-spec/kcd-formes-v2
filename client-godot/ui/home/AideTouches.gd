class_name AideTouches
extends Control
## Rappel des touches utiles, en bas à droite. Il suit l’appareil en main : clavier ou manette.

const MANETTE: Dictionary[String, String] = {"Entrée": "A", "Échap": "B"}
const FLECHES: Dictionary[String, Array] = {"horizontal": [Vector2.LEFT, Vector2.RIGHT], "vertical": [Vector2.UP, Vector2.DOWN]}
const COULEUR: Color = Color("e6dcc8")

static var _manette: bool = false

var _commandes: Array[Array] = []
var _unite: float = 1.0
var _taille: int = 8


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Couples touche et action, dans l’ordre de lecture. « horizontal » et « vertical » dessinent les flèches.
func montrer(commandes: Array[Array]) -> void:
	_commandes = commandes
	queue_redraw()


func adapter(unite: float, taille: int) -> void:
	_unite = unite
	_taille = taille
	queue_redraw()


func textes() -> PackedStringArray:
	var textes_affiches: PackedStringArray = PackedStringArray()
	for commande: Array in _commandes:
		textes_affiches.append("%s %s" % [_nom(commande[0]), commande[1]])
	return textes_affiches


func _input(evenement: InputEvent) -> void:
	var manette: bool = evenement is InputEventJoypadButton or evenement is InputEventJoypadMotion
	if manette == _manette or not (manette or evenement is InputEventKey or evenement is InputEventMouseButton):
		return
	_manette = manette
	queue_redraw()


func _nom(touche: String) -> String:
	return MANETTE.get(touche, touche) if _manette else touche


func _draw() -> void:
	var police: Font = get_theme_font(&"font", &"DetailsBataille")
	var droite: float = size.x
	for index: int in range(_commandes.size() - 1, -1, -1):
		droite = _ecrire(police, str(_commandes[index][1]), droite)
		droite = _dessiner_touche(police, str(_commandes[index][0]), droite - _taille * 0.4) - _taille * 0.8


## Écrit de droite à gauche et rend la nouvelle limite.
func _ecrire(police: Font, texte: String, droite: float) -> float:
	var largeur: float = police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, _taille).x
	var place: Vector2 = Vector2(droite - largeur, size.y - _taille * 0.45)
	draw_string_outline(police, place, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, _taille, maxi(2, roundi(_taille * 0.3)), Color(0, 0, 0, 0.6))
	draw_string(police, place, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, _taille, COULEUR)
	return droite - largeur


func _dessiner_touche(police: Font, touche: String, droite: float) -> float:
	var fleches: Array = FLECHES.get(touche, [])
	var largeur: float = _taille * 2.3
	if fleches.is_empty():
		largeur = police.get_string_size(_nom(touche), HORIZONTAL_ALIGNMENT_LEFT, -1, _taille).x + _taille * 0.9
	var cadre: Rect2 = Rect2(droite - largeur, size.y - _taille * 1.55, largeur, _taille * 1.55)
	draw_rect(cadre, Color("1a2138"))
	draw_rect(cadre, Color("b98f54"), false, maxf(_taille * 0.08, 0.4))
	if fleches.is_empty():
		_ecrire(police, _nom(touche), droite - _taille * 0.45)
		return cadre.position.x
	for index: int in fleches.size():
		_dessiner_fleche(cadre.get_center() + Vector2((index - 0.5) * _taille, 0), fleches[index])
	return cadre.position.x


func _dessiner_fleche(centre: Vector2, sens: Vector2) -> void:
	var demi: float = _taille * 0.3
	draw_colored_polygon(PackedVector2Array([centre + sens * demi, centre - sens * demi + sens.orthogonal() * demi,
		centre - sens * demi - sens.orthogonal() * demi]), COULEUR)
