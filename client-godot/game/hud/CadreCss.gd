class_name CadreCss
extends StyleBox
## Équivalent de `border-image: url() <tranche> / <largeur>` : les bords sont
## redimensionnés à `largeur`, alors que StyleBoxTexture les dessine à leur taille
## dans l'image.

var texture: Texture2D
var tranche: float
var largeur: float
var rempli: bool = true
var teinte: Color = Color.WHITE


static func creer(image: Texture2D, decoupe: float, epaisseur: float, marge: float) -> CadreCss:
	var cadre: CadreCss = CadreCss.new()
	cadre.texture = image
	cadre.tranche = decoupe
	cadre.largeur = epaisseur
	cadre.set_content_margin_all(marge)
	return cadre


func _draw(canevas: RID, zone: Rect2) -> void:
	if texture == null:
		return
	var image: Vector2 = texture.get_size()
	# Comme en CSS, deux bords opposés ne se chevauchent pas dans un petit cadre.
	var bord: float = minf(largeur, minf(zone.size.x, zone.size.y) * 0.5)
	var source_x: Array[float] = [0.0, tranche, image.x - tranche, image.x]
	var source_y: Array[float] = [0.0, tranche, image.y - tranche, image.y]
	var cible_x: Array[float] = [0.0, bord, zone.size.x - bord, zone.size.x]
	var cible_y: Array[float] = [0.0, bord, zone.size.y - bord, zone.size.y]
	for colonne: int in 3:
		for ligne: int in 3:
			if not rempli and colonne == 1 and ligne == 1:
				continue
			var source: Rect2 = Rect2(source_x[colonne], source_y[ligne],
				source_x[colonne + 1] - source_x[colonne], source_y[ligne + 1] - source_y[ligne])
			var cible: Rect2 = Rect2(zone.position + Vector2(cible_x[colonne], cible_y[ligne]),
				Vector2(cible_x[colonne + 1] - cible_x[colonne], cible_y[ligne + 1] - cible_y[ligne]))
			if source.has_area() and cible.has_area():
				RenderingServer.canvas_item_add_texture_rect_region(canevas, cible, texture.get_rid(), source, teinte)
