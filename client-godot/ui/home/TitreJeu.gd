class_name TitreJeu
extends TextureRect
## « War Seasons » et son écu, communs à l’écran de démarrage et à l’accueil.

const IMAGES: String = "res://assets/accueil/"
const FORMAT: float = 48.0 / 362.0
## Place de l’écu entre les deux mots, en part de la largeur du titre.
const ECU_GAUCHE: float = 0.3236
const ECU_LARGEUR: float = 0.1208
const ECU_FORMAT: float = 397.0 / 360.0

var _ecu: TextureRect = TextureRect.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture = TextureCache.get_texture(IMAGES + "war-seasons.png")
	_ecu.texture = TextureCache.get_texture(IMAGES + "logo.webp")
	_ecu.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ecu.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_ecu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ecu)


func poser(centre: float, haut: float, largeur: float) -> void:
	position = Vector2(centre - largeur * 0.5, haut)
	size = Vector2(largeur, largeur * FORMAT)
	_ecu.position = Vector2(largeur * ECU_GAUCHE, 0)
	_ecu.size = Vector2(largeur, largeur * ECU_FORMAT) * ECU_LARGEUR
