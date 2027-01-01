class_name PinceauSiege
extends RefCounted
## Pinceau commun aux frappes : des carrés posés sur la grille de pixels du plateau,
## comme SiegeFx.px sur le web. Les tests remplacent `carre` pour relever le tracé.

const CLAIR: Color = Color("fffee2")

var _vue: CanvasItem


func _init(vue: CanvasItem = null) -> void:
	_vue = vue


func carre(centre: Vector2, taille: float, couleur: Color) -> void:
	_vue.draw_rect(Rect2(arrondi(centre.x - taille * 0.5), arrondi(centre.y - taille * 0.5), taille, taille), couleur)


## Bande horizontale d’un pixel de haut, du premier au dernier pixel compris.
func bande(debut: float, fin: float, y: float, couleur: Color) -> void:
	_vue.draw_rect(Rect2(debut, y, fin - debut + 1, 1), couleur)


## Math.round du navigateur : une demie monte toujours, même sous zéro.
static func arrondi(valeur: float) -> float:
	return floorf(valeur + 0.5)
