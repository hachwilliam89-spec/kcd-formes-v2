class_name PortraitTour
extends Control

var atlas: Fortifications
var type: String
var repli: Texture2D
var niveau: int = 1
var grand: bool = false
var anime: bool = false
## Part du cadre occupée par la tour quand `grand` est actif.
var remplissage: float = 0.9
var _temps: float = 0.0
var _image_socle: int = 0
var _image_arme: int = 0


func _ready() -> void:
	set_process(anime)


func _process(delta: float) -> void:
	if atlas.images <= 0 or atlas.texture == null:
		return
	_temps += delta
	var socle: int = int(fposmod(_temps, 1.5) / 1.5 * atlas.images)
	var phase_tir: float = clampf((fposmod(_temps, 3.0) - 2.16) / 0.84, 0.0, 1.0)
	var arme: int = int(phase_tir * (atlas.images - 1))
	if socle != _image_socle or arme != _image_arme:
		_image_socle = socle
		_image_arme = arme
		queue_redraw()


func _draw() -> void:
	var ligne: int = atlas.ligne(type, niveau)
	if ligne < 0:
		if repli != null:
			var cadre_repli: Rect2 = Rect2(Vector2(1, 5), Vector2(23, 18))
			if grand:
				var dimensions: Vector2 = repli.get_size()
				var facteur: float = minf(size.x / dimensions.x, size.y / dimensions.y) * 0.75
				cadre_repli.size = dimensions * facteur
				cadre_repli.position = (size - cadre_repli.size) * 0.5
			draw_texture_rect(repli, cadre_repli, false)
		return
	var cadre: Rect2 = Rect2(Vector2(2, 0), Vector2(20, 32))
	if grand:
		var facteur: float = minf(size.x / atlas.taille.x, size.y / atlas.taille.y) * remplissage
		cadre.size = Vector2(atlas.taille) * facteur
		cadre.position = (size - cadre.size) * 0.5
		if type == "MAGE" and anime:
			ligne += atlas.decalage
	draw_texture_rect_region(atlas.texture, cadre, atlas.cadre(ligne, _image_socle))
	if type != "MAGE":
		var echelle: float = cadre.size.y / atlas.taille.y if grand else 0.5
		cadre.position.y += (atlas.pivot(type, niveau) - atlas.taille.y * 0.5) * echelle
		draw_texture_rect_region(atlas.texture, cadre, atlas.cadre(ligne + atlas.decalage, _image_arme))
