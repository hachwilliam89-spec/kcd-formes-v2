class_name Estrade
extends Control
## Ennemi en marche sur son socle (`.hud-dais`).

var socle: Texture2D
var cote: float = 85.0:
	set(valeur):
		cote = valeur
		_placer()
var _ennemi: Hud.EnemyIcon = Hud.EnemyIcon.new()


func _init() -> void:
	_ennemi.anime = true
	_ennemi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ennemi)
	resized.connect(_placer)


func presenter(visuel: EnemyVisual) -> void:
	_ennemi.visual = visuel
	_ennemi.queue_redraw()


func _placer() -> void:
	_ennemi.size = Vector2.ONE * cote
	_ennemi.position = (size - _ennemi.size) * 0.5 - Vector2(0, cote * 0.08)
	queue_redraw()


func _draw() -> void:
	if socle == null:
		return
	var dimensions: Vector2 = size * Vector2(0.8, 0.22)
	draw_texture_rect(socle, Rect2(Vector2(size.x * 0.1, size.y - dimensions.y), dimensions), false)
