class_name VueDuche
extends Control
## Vue d'un duché, cadrée sur son château dans la fresque des quatre saisons.

## Centre du château et largeur montrée, en pixels de la fresque.
const CADRES: Dictionary[String, Vector3] = {
	"spring": Vector3(322, 650, 360), "desert": Vector3(745, 655, 360),
	"autumn": Vector3(1180, 665, 360), "fourche": Vector3(1490, 640, 360),
}

var _fresque: Texture2D
var _cadre: Vector3


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func presenter(fresque: Texture2D, carte: String) -> void:
	_fresque = fresque if CADRES.has(carte) else null
	_cadre = CADRES.get(carte, Vector3.ZERO)
	visible = _fresque != null
	queue_redraw()


func _draw() -> void:
	if _fresque == null or size.x <= 0 or size.y <= 0:
		return
	var vue: Vector2 = Vector2(_cadre.z, _cadre.z * size.y / size.x)
	var origine: Vector2 = Vector2(_cadre.x, _cadre.y) - vue * 0.5
	origine = origine.clamp(Vector2.ZERO, _fresque.get_size() - vue)
	draw_texture_rect_region(_fresque, Rect2(Vector2.ZERO, size), Rect2(origine, vue))
