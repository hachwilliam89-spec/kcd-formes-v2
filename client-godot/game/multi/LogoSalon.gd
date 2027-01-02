class_name LogoSalon
extends Control
## Titre du jeu, avec l'épée qui sépare ses deux mots.

var _titre: Texture2D
var _epee: Texture2D


func presenter(dossier: String) -> void:
	_titre = TextureCache.get_texture(dossier.path_join("war-seasons.png"))
	_epee = TextureCache.get_texture(dossier.path_join("sword.png"))
	queue_redraw()


func _draw() -> void:
	if _titre == null or _epee == null:
		return
	var echelle: float = minf(size.x / _titre.get_width(), size.y / _titre.get_height())
	for image: Texture2D in [_titre, _epee]:
		var dimensions: Vector2 = image.get_size() * echelle
		var place: Vector2 = (size - dimensions) * 0.5
		if image == _epee:
			# L'espace entre les mots n'est pas tout à fait au milieu de l'image.
			place.x += (140 - _titre.get_width() * 0.5) * echelle
		draw_texture_rect(image, Rect2(place, dimensions), false)
