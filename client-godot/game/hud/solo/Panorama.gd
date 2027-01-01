class_name Panorama
extends Control
## Vue du duché tirée de la fresque des quatre saisons, fondue dans le panneau
## (`background: 480% auto` et `mask-image` de `.hud-panorama`).

## Part de la hauteur où l'image reste entière.
const DEBUT_FONDU: float = 0.6

var fresque: Texture2D
var cadrage: Vector2


func presenter(image: Texture2D, position_css: Vector2) -> void:
	fresque = image
	cadrage = position_css
	queue_redraw()


func _draw() -> void:
	if fresque == null or size.x <= 0:
		return
	var vue: Vector2 = Vector2(1, size.y / size.x) * fresque.get_width() / 4.8
	var origine: Vector2 = (fresque.get_size() - vue) * cadrage
	var haut: float = size.y * DEBUT_FONDU
	draw_texture_rect_region(fresque, Rect2(0, 0, size.x, haut), Rect2(origine, vue * Vector2(1, DEBUT_FONDU)))
	var opaque: Color = Color.WHITE
	var transparent: Color = Color(1, 1, 1, 0)
	var uv_haut: Vector2 = (origine + Vector2(0, vue.y * DEBUT_FONDU)) / fresque.get_size()
	var uv_bas: Vector2 = (origine + vue) / fresque.get_size()
	draw_polygon([Vector2(0, haut), Vector2(size.x, haut), size, Vector2(0, size.y)],
		[opaque, opaque, transparent, transparent],
		[uv_haut, Vector2(uv_bas.x, uv_haut.y), uv_bas, Vector2(uv_haut.x, uv_bas.y)], fresque)
