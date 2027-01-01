class_name PlaqueCss
extends StyleBox
## Fond CSS en dégradé vertical, avec sa bordure et ses filets intérieurs (`box-shadow: inset`).

var degrade: GradientTexture2D
## Du bord vers l'intérieur, un pixel chacun.
var filets: Array[Color] = []


static func creer(couleurs: Array[Color], arrets: Array[float], bords: Array[Color], marge: Vector2) -> PlaqueCss:
	var plaque: PlaqueCss = PlaqueCss.new()
	plaque.degrade = GradientTexture2D.new()
	plaque.degrade.width = 4
	plaque.degrade.fill_to = Vector2(0, 1)
	plaque.degrade.gradient = Gradient.new()
	plaque.degrade.gradient.colors = PackedColorArray(couleurs)
	plaque.degrade.gradient.offsets = PackedFloat32Array(arrets)
	plaque.filets = bords
	plaque.content_margin_left = marge.x
	plaque.content_margin_right = marge.x
	plaque.content_margin_top = marge.y
	plaque.content_margin_bottom = marge.y
	return plaque


func _draw(canevas: RID, zone: Rect2) -> void:
	RenderingServer.canvas_item_add_texture_rect(canevas, zone, degrade.get_rid())
	for rang: int in filets.size():
		_encadrer(canevas, zone.grow(-rang), filets[rang])


func _encadrer(canevas: RID, cadre: Rect2, couleur: Color) -> void:
	var largeur: Vector2 = Vector2(cadre.size.x, 1)
	var hauteur: Vector2 = Vector2(1, cadre.size.y - 2)
	for bord: Rect2 in [Rect2(cadre.position, largeur), Rect2(cadre.position + Vector2(0, cadre.size.y - 1), largeur),
			Rect2(cadre.position + Vector2(0, 1), hauteur), Rect2(cadre.position + Vector2(cadre.size.x - 1, 1), hauteur)]:
		RenderingServer.canvas_item_add_rect(canevas, bord, couleur)
