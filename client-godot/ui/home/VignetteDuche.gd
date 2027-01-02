class_name VignetteDuche
extends Control
## Coin du panorama encadré d’or, derrière un ennemi ou une défense. Il montre la saison choisie.

const PANORAMA: Texture2D = preload("res://ui/home/panorama/fond.webp")
## Partie du panorama montrée pour chaque duché, en pixels de l’illustration.
const LIEUX: Dictionary[String, Rect2] = {
	"spring": Rect2(205, 560, 260, 190), "desert": Rect2(620, 560, 260, 190),
	"autumn": Rect2(1060, 565, 260, 190), "fourche": Rect2(1412, 540, 260, 190),
}
const VOILE_HAUT: Color = Color("0c102430")
const VOILE_BAS: Color = Color("0c1024d8")
const BORD: Color = Color("b98a3c")

var carte: String = "spring":
	set(valeur):
		carte = valeur
		queue_redraw()
## Largeur de l’ombre posée sous le sujet, en part de la largeur du cadre. Nulle : aucune ombre.
var ombre: float = 0.0
var _bord: float = 1.0


func adapter(unite: float) -> void:
	_bord = maxf(0.16 * unite, 1.0)
	queue_redraw()


func _draw() -> void:
	var cadre: Rect2 = Rect2(Vector2.ZERO, size)
	draw_texture_rect_region(PANORAMA, cadre, _cadrer(LIEUX.get(carte, LIEUX["desert"])))
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)],
		[VOILE_HAUT, VOILE_HAUT, VOILE_BAS, VOILE_BAS])
	if ombre > 0.0:
		draw_set_transform(Vector2(size.x * 0.5, size.y * 0.9), 0.0, Vector2(1.0, 0.2))
		for couche: int in 3:
			draw_circle(Vector2.ZERO, size.x * ombre * (0.5 - couche * 0.1), Color(0.02, 0.02, 0.07, 0.28))
		draw_set_transform(Vector2.ZERO)
	draw_rect(cadre.grow(-_bord * 0.5), BORD, false, _bord)


## Garde les proportions du dessin, quel que soit le format du cadre.
func _cadrer(lieu: Rect2) -> Rect2:
	var format: float = size.x / maxf(size.y, 1.0)
	var taille: Vector2 = lieu.size
	if format > taille.aspect():
		taille.y = taille.x / format
	else:
		taille.x = taille.y * format
	return Rect2(lieu.position + (lieu.size - taille) * 0.5, taille)
