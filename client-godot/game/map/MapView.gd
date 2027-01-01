class_name MapView
extends Node2D
## Le plateau reçoit les coordonnées locales de la zone écoutée, marges comprises.

signal case_activee(cellule: Vector2i)

const HORS_CARTE: Vector2i = Vector2i(-1, -1)

@export var palette: MapPalette
@export var en_relief: bool = false
var plateau: PlateauHd

var survol: Vector2i = HORS_CARTE
var _cellule: Vector2i = Vector2i(9, 5)
var _repere: Node2D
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


func installer_relief(catalogue: VisualCatalog, lecteur: TickPlayer, histoire: bool) -> void:
	if plateau != null:
		remove_child(plateau)
		plateau.queue_free()
		plateau = null
	if not en_relief or _layout == null or not SaisonHd.FICHES.has(_layout.id):
		return
	plateau = PlateauHd.new()
	add_child(plateau)
	plateau.installer(_layout, catalogue, lecteur, histoire)
	queue_redraw()


func repere(cellule: Vector2i, debout: bool = false) -> Transform2D:
	return plateau.repere(cellule, debout) if plateau != null else Transform2D.IDENTITY


func ecouter(zone: Control) -> void:
	zone.gui_input.connect(_viser.bind(zone))
	zone.mouse_exited.connect(effacer_survol)


func viser(direction: Vector2i, valider: bool) -> void:
	if _layout == null:
		return
	if valider and _repere != null and _repere.visible:
		case_activee.emit(_cellule)
		return
	# La première ligne reste sous le décor du bandeau comme dans GameScene.
	var debut: Vector2i = Vector2i(0, mini(1, _layout.height - 1))
	_cellule = (_cellule + direction).clamp(debut, _layout.size() - Vector2i.ONE)
	if _repere == null:
		_repere = Node2D.new()
		_repere.z_index = 2
		add_child(_repere)
		_repere.draw.connect(_dessiner_repere)
	_repere.transform = repere(_cellule).translated_local(Grid.cell_origin(_cellule))
	_repere.show()
	survol = _cellule


func _dessiner_repere() -> void:
	for i: int in 2:
		for j: int in 2:
			var coin: Vector2 = Vector2(i, j) * (Grid.CELL_SIZE - 4)
			for taille: Vector2 in [Vector2(12, 4), Vector2(4, 12)]:
				var barre: Rect2 = Rect2(coin - Vector2(i, j) * (taille - Vector2(4, 4)), taille)
				_repere.draw_rect(barre.grow(1), Color("160f22"))
				_repere.draw_rect(barre, Color("ffdf75"))
			_repere.draw_rect(Rect2(coin, Vector2(4, 4)), Color("fffce1"))


func effacer_survol() -> void:
	if _repere != null:
		_repere.hide()
	survol = HORS_CARTE
	_pression = HORS_CARTE


func _viser(evenement: InputEvent, zone: Control) -> void:
	var souris: InputEventMouse = evenement as InputEventMouse
	if souris == null or _layout == null:
		return
	if _repere != null:
		_repere.hide()
	# La carte peut être rangée dans un conteneur intermédiaire, lui-même décalé dans la zone.
	var vers_carte: Transform2D = get_global_transform().affine_inverse() * zone.get_global_transform()
	var point: Vector2 = vers_carte * souris.position
	var cellule: Vector2i = plateau.case_sous(point) if plateau != null else Grid.local_to_cell(point)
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
	if plateau != null:
		draw_texture_rect(plateau.get_texture(), Rect2(Vector2.ZERO, local_size()), false)
		if _voies_surlignees:
			_draw_lanes()
		return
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
			points.append(repere(cell) * Grid.cell_center(cell))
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
