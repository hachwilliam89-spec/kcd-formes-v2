class_name CadrePixel
extends StyleBox
## Cadre en pixel art dont les bords ont l’épaisseur voulue à l’écran. StyleBoxTexture
## les dessine toujours à la taille de l’image, trop fins sur un grand écran.

var texture: Texture2D
## Bord dans l’image, en pixels, et épaisseur affichée.
var bord: float
var epaisseur: float
var teinte: Color = Color.WHITE
## Filet tracé autour du cadre, pour l’élément en surbrillance. Nul : aucun filet.
var filet: float = 0.0


## Nul si l’image n’est pas synchronisée : le thème garde alors son style de repli.
static func creer(chemin: String, bord_image: float, epaisseur_affichee: float, marges: Vector2) -> CadrePixel:
	var image: Texture2D = TextureCache.get_texture(chemin)
	if image == null:
		return null
	var cadre: CadrePixel = CadrePixel.new()
	cadre.texture = image
	cadre.bord = bord_image
	cadre.epaisseur = epaisseur_affichee
	cadre.content_margin_left = marges.x
	cadre.content_margin_right = marges.x
	cadre.content_margin_top = marges.y
	cadre.content_margin_bottom = marges.y
	return cadre


func eclairer(facteur: float) -> CadrePixel:
	var cadre: CadrePixel = duplicate()
	cadre.texture = texture
	cadre.bord = bord
	cadre.epaisseur = epaisseur
	cadre.teinte = Color(facteur, facteur, facteur)
	return cadre


func _draw(toile: RID, place: Rect2) -> void:
	# Un cadre plus petit que ses deux bords les resserre au lieu de les croiser.
	var facteur: float = minf(epaisseur, minf(place.size.x, place.size.y) * 0.5) / bord
	if facteur <= 0.0:
		return
	RenderingServer.canvas_item_add_set_transform(toile, Transform2D(0.0, Vector2.ONE * facteur, 0.0, place.position))
	RenderingServer.canvas_item_add_nine_patch(toile, Rect2(Vector2.ZERO, place.size / facteur), Rect2(Vector2.ZERO, texture.get_size()),
		texture.get_rid(), Vector2.ONE * bord, Vector2.ONE * bord, RenderingServer.NINE_PATCH_STRETCH,
		RenderingServer.NINE_PATCH_STRETCH, true, teinte)
	RenderingServer.canvas_item_add_set_transform(toile, Transform2D.IDENTITY)
	if filet > 0.0:
		_tracer_filet(toile, place.grow(filet))


func _tracer_filet(toile: RID, place: Rect2) -> void:
	for bord_droit: Rect2 in [Rect2(place.position, Vector2(place.size.x, filet)), Rect2(place.position, Vector2(filet, place.size.y)),
		Rect2(place.position.x, place.end.y - filet, place.size.x, filet), Rect2(place.end.x - filet, place.position.y, filet, place.size.y)]:
		RenderingServer.canvas_item_add_rect(toile, bord_droit, ThemeAccueil.OR)
