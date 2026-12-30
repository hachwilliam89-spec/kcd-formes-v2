class_name PortraitTour
extends Control

var atlas: Fortifications
var type: String
var mur: Texture2D


func _draw() -> void:
	var ligne: int = atlas.ligne(type, 1)
	if ligne < 0:
		if mur != null:
			draw_texture_rect(mur, Rect2(Vector2(1, 5), Vector2(23, 18)), false)
		return
	var cadre: Rect2 = Rect2(Vector2(2, 0), Vector2(20, 32))
	draw_texture_rect_region(atlas.texture, cadre, atlas.cadre(ligne, 0))
	if type != "MAGE":
		cadre.position.y += (atlas.pivot(type, 1) - atlas.taille.y * 0.5) * 0.5
		draw_texture_rect_region(atlas.texture, cadre, atlas.cadre(ligne + atlas.decalage, 0))
