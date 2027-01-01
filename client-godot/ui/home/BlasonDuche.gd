class_name BlasonDuche
extends Button
## Blason d’une saison dans la barre du choix du duché. Le duché visé se soulève et s’éclaire.

const HAUTEUR_LEVEE: float = 0.8

var _image: Texture2D
var _nom: String = ""
var _unite: float = 4.0


func presenter(carte: String) -> void:
	_nom = MapNames.SAISONS.get(carte, MapNames.label(carte))
	accessibility_name = MapNames.label(carte)
	tooltip_text = accessibility_name
	toggle_mode = true
	# Les flèches changent déjà de duché : la surbrillance reste sur le bouton rouge.
	focus_mode = Control.FOCUS_NONE
	theme_type_variation = &"SaisonBlason"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var planche: Texture2D = TextureCache.get_texture("res://assets/hud/crests.png")
	var index: int = TerrainDuches.SAISONS.find(carte)
	if planche == null or index < 0:
		return
	var decoupe: AtlasTexture = AtlasTexture.new()
	decoupe.atlas = planche
	var largeur: float = planche.get_width() / float(TerrainDuches.SAISONS.size())
	decoupe.region = Rect2(largeur * index, 0, largeur, planche.get_height())
	_image = decoupe


func adapter(unite: float) -> void:
	_unite = unite
	custom_minimum_size = Vector2(8.0 * unite, 4.95 * unite + _taille() * 1.5)
	queue_redraw()


func _taille() -> int:
	return get_theme_font_size(&"font_size", &"SaisonBlason")


func _draw() -> void:
	var vise: bool = button_pressed
	var clair: bool = vise or is_hovered()
	var haut: float = -HAUTEUR_LEVEE * _unite if vise else 0.0
	var dimensions: Vector2 = Vector2(4.4, 4.95) * _unite
	var place: Rect2 = Rect2(Vector2((size.x - dimensions.x) * 0.5, haut), dimensions)
	if _image != null:
		if vise:
			_eclairer(place)
		draw_texture_rect(_image, place, false, Color.WHITE if clair else Color(0.85, 0.85, 0.85))
	var police: Font = get_theme_font(&"font", &"SaisonBlason")
	var taille: int = _taille()
	var largeur: float = police.get_string_size(_nom, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var pied: Vector2 = Vector2((size.x - largeur) * 0.5, haut + dimensions.y + taille * 1.15)
	draw_string_outline(police, pied, _nom, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, maxi(2, roundi(taille * 0.3)), ThemeAccueil.ENCRE)
	draw_string(police, pied, _nom, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, ThemeAccueil.OR if clair else ThemeAccueil.IVOIRE)


func _eclairer(place: Rect2) -> void:
	for anneau: int in 5:
		var rayon: float = place.size.y * (0.42 + anneau * 0.07)
		draw_circle(place.get_center(), rayon, Color(1.0, 0.9, 0.44, 0.09))
