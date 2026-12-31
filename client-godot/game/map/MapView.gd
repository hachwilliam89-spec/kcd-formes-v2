class_name MapView
extends Node2D
## Le plateau reçoit les coordonnées locales du conteneur, marges comprises.

signal case_activee(cellule: Vector2i)

const HORS_CARTE: Vector2i = Vector2i(-1, -1)

@export var palette: MapPalette

var survol: Vector2i = HORS_CARTE
var _pression: Vector2i = HORS_CARTE

var _layout: MapLayoutDto
var _ground: Texture2D
var _voies_surlignees: bool = false


## `ground` : sol exporté du web (voir DecorSet) ; null = cases colorées.
func show_layout(layout: MapLayoutDto, ground: Texture2D = null) -> void:
	_layout = layout
	_ground = ground
	effacer_survol()
	queue_redraw()


func ecouter(zone: Control) -> void:
	zone.gui_input.connect(_viser)
	zone.mouse_exited.connect(effacer_survol)


func effacer_survol() -> void:
	survol = HORS_CARTE
	_pression = HORS_CARTE


func _viser(evenement: InputEvent) -> void:
	var souris: InputEventMouse = evenement as InputEventMouse
	if souris == null or _layout == null:
		return
	var cellule: Vector2i = Grid.local_to_cell(transform.affine_inverse() * souris.position)
	if not _layout.contains(cellule):
		effacer_survol()
		return
	survol = cellule if souris.device != InputEvent.DEVICE_ID_EMULATION else HORS_CARTE
	if cellule != _pression:
		_pression = HORS_CARTE
	var clic: InputEventMouseButton = souris as InputEventMouseButton
	if clic == null or clic.button_index != MOUSE_BUTTON_LEFT:
		return
	# Un glissement ou le second clic d'un double-clic ne doit pas acheter une tour.
	if clic.pressed:
		_pression = HORS_CARTE if clic.double_click else cellule
	elif _pression == cellule:
		_pression = HORS_CARTE
		if not clic.canceled:
			case_activee.emit(cellule)


func surligner_voies(actif: bool) -> void:
	_voies_surlignees = actif
	queue_redraw()


## Taille de la carte dans l'espace local (avant mise à l'échelle).
func local_size() -> Vector2:
	if _layout == null:
		return Vector2.ZERO
	return Grid.map_size(_layout.size())


func _draw() -> void:
	if _layout == null or palette == null:
		return
	if _ground != null:
		draw_texture_rect(_ground, Rect2(Vector2.ZERO, local_size()), false)
	else:
		for y: int in range(_layout.height):
			for x: int in range(_layout.width):
				var cell: Vector2i = Vector2i(x, y)
				draw_rect(Grid.cell_rect(cell), _color_for(_layout.kind_at(cell)))
		_draw_grid_lines()
	if _ground == null or _voies_surlignees:
		_draw_lanes()
	if _voies_surlignees:
		draw_circle(Grid.cell_center(_layout.castle), 11.0, Color("ffdb73"))


func _draw_grid_lines() -> void:
	var size: Vector2 = local_size()
	for x: int in range(_layout.width + 1):
		var px: float = x * Grid.CELL_SIZE
		draw_line(Vector2(px, 0), Vector2(px, size.y), palette.grid_line, 1.0)
	for y: int in range(_layout.height + 1):
		var py: float = y * Grid.CELL_SIZE
		draw_line(Vector2(0, py), Vector2(size.x, py), palette.grid_line, 1.0)


func _draw_lanes() -> void:
	for lane: Array in _layout.lane_paths:
		if lane.size() < 2:
			continue
		var points: PackedVector2Array = PackedVector2Array()
		for cell: Vector2i in lane:
			points.append(Grid.cell_center(cell))
		draw_polyline(points, Color("ffd66e") if _voies_surlignees else palette.lane_line,
			5.0 if _voies_surlignees else 1.0)


func _color_for(kind: MapLayoutDto.CellKind) -> Color:
	match kind:
		MapLayoutDto.CellKind.ROAD:
			return palette.road
		MapLayoutDto.CellKind.BUILDABLE:
			return palette.buildable
		MapLayoutDto.CellKind.WATER:
			return palette.water
		MapLayoutDto.CellKind.SPAWN:
			return palette.spawn
		MapLayoutDto.CellKind.CASTLE:
			return palette.castle
		_:
			return palette.dead
