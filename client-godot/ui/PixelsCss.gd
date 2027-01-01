class_name PixelsCss
extends RefCounted
## Conversion entre l’interface (640 × 360 au minimum) et les pixels logiques de la fenêtre.
## Un écran Retina compte deux pixels réels par pixel logique.

## Hauteur de fenêtre à partir de laquelle les petites fenêtres du jeu grandissent.
const HAUTEUR_DE_REFERENCE: float = 900
const AGRANDISSEMENT_MAXIMAL: float = 1.6


static func fenetre(cadre: Window) -> Vector2:
	return Vector2(cadre.size) / maxf(1, DisplayServer.screen_get_scale(cadre.current_screen))


## Taille d’un pixel logique dans l’interface, un peu plus grande sur un très grand écran.
static func echelle(cadre: Window) -> float:
	var logique: Vector2 = fenetre(cadre)
	var agrandissement: float = clampf(logique.y / HAUTEUR_DE_REFERENCE, 1, AGRANDISSEMENT_MAXIMAL)
	return cadre.get_visible_rect().size.x / maxf(1, logique.x) * agrandissement
