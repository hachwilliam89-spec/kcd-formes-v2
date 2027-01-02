class_name MiniBoard
extends Control
## Aperçu du plateau adverse : son sol assombri, la route éclaircie, le château coloré
## selon ses PV, les tours et les ennemis par type. Redessiné à chaque état reçu.

const SOL: Color = Color("#2b3a22")
const ROUTE: Color = Color("#8c6b42")
## Le décor recule : les points doivent rester plus vifs que lui.
const SOL_ASSOMBRI: Color = Color(0.42, 0.44, 0.54)
const ROUTE_ECLAIRCIE: Color = Color(1, 0.9, 0.7, 0.3)
const PORTAIL: Color = Color("#c25bff")
const CERNE: Color = Color("#0b0f1a")
const FILET: Color = Color("#a8793f")

## Couleurs des tours par type (légende du jeu web).
const TOWER_COLOR: Dictionary = {
	"ARCHER": Color("#6fe04a"),
	"MAGE": Color("#7db8ff"),
	"CATAPULT": Color("#ffa04a"),
	"BALLISTA": Color("#f0f4f8"),
	"WALL": Color("#c9ad78"),
}
## Ennemis : couleur et rayon (en cases) ; les grosses menaces ressortent.
const ENEMY_STYLE: Dictionary = {
	"GOBLIN": [Color("#ff6a5a"), 0.30],
	"ORC": [Color("#ff6a5a"), 0.38],
	"SAPEUR": [Color("#ff9a3c"), 0.36],
	"TROLL": [Color("#ff5577"), 0.46],
	"DARK_KNIGHT": [Color("#b18cff"), 0.46],
	"CHARIOT": [Color("#5fd0ff"), 0.48],
	"BOSS_WARLORD": [Color("#ffd23f"), 0.75],
}
const ENEMY_DEFAULT: Array = [Color("#ff6a5a"), 0.34]

var _layout: MapLayoutDto
var _sol: Texture2D
var _opponent: VersusViewDto.Opponent


func setup(layout: MapLayoutDto, sol: Texture2D = null) -> void:
	_layout = layout
	_sol = sol
	queue_redraw()


func show_opponent(opponent: VersusViewDto.Opponent) -> void:
	_opponent = opponent
	queue_redraw()


func _draw() -> void:
	if _layout == null or _layout.width <= 0 or _layout.height <= 0:
		return
	var plan: Vector2 = Vector2(_layout.width, _layout.height)
	var cote: float = minf((size.x - 2) / plan.x, (size.y - 2) / plan.y)
	if cote <= 0:
		return
	var cadre: Rect2 = Rect2(((size - plan * cote) * 0.5).floor(), plan * cote)
	_dessiner_terrain(cadre, cote)
	_dessiner_chateau(cadre.position, cote)
	if _opponent != null:
		_dessiner_forces(cadre.position, cote)
	draw_rect(cadre, FILET, false, 1)


func _dessiner_terrain(cadre: Rect2, cote: float) -> void:
	if _sol != null:
		draw_texture_rect(_sol, cadre, false, SOL_ASSOMBRI)
	else:
		draw_rect(cadre, SOL)
	for cellule: Vector2i in _layout.corridor_cells:
		draw_rect(Rect2(cadre.position + Vector2(cellule) * cote, Vector2.ONE * cote), ROUTE_ECLAIRCIE if _sol != null else ROUTE)
	for entree: Vector2i in _layout.spawns:
		var centre: Vector2 = cadre.position + (Vector2(entree) + Vector2(0.5, 0.5)) * cote
		_pastille(centre, cote * 0.7, PORTAIL)


func _dessiner_chateau(origine: Vector2, cote: float) -> void:
	var ratio: float = 1.0
	if _opponent != null and _opponent.castle_max_hp > 0:
		ratio = clampf(float(_opponent.castle_hp) / _opponent.castle_max_hp, 0.0, 1.0)
	var couleur: Color = Color("#4fd69e")
	if ratio <= 0.25:
		couleur = Color("#eb493b")
	elif ratio <= 0.5:
		couleur = Color("#ffc53d")
	# Une tour crénelée se reconnaît même sans la couleur.
	var bas: Vector2 = origine + (Vector2(_layout.castle) + Vector2(0.5, 1.3)) * cote
	var largeur: float = cote * 2.2
	bas.x = clampf(bas.x, origine.x + largeur * 0.5 + 2, origine.x + _layout.width * cote - largeur * 0.5 - 2)
	bas.y = minf(bas.y, origine.y + _layout.height * cote - 2)
	var formes: Array[Rect2] = [Rect2(bas.x - largeur * 0.5, bas.y - cote * 1.5, largeur, cote * 1.5)]
	for creneau: int in 3:
		formes.append(Rect2(bas.x - largeur * 0.5 + creneau * largeur * 0.38, bas.y - cote * 2.1, largeur * 0.24, cote * 0.7))
	for forme: Rect2 in formes:
		draw_rect(forme.grow(1.5), CERNE)
	for forme: Rect2 in formes:
		draw_rect(forme, couleur)


func _dessiner_forces(origine: Vector2, cote: float) -> void:
	for tour: VersusViewDto.Blip in _opponent.towers:
		var cadre: Rect2 = Rect2(origine + (tour.pos + Vector2(0.08, 0.08)) * cote, Vector2(0.84, 0.84) * cote)
		draw_rect(cadre.grow(1), CERNE)
		draw_rect(cadre, TOWER_COLOR.get(tour.type, Color("#cccccc")))
	for ennemi: VersusViewDto.Blip in _opponent.enemies:
		var style: Array = ENEMY_STYLE.get(ennemi.type, ENEMY_DEFAULT)
		_pastille(origine + (ennemi.pos + Vector2(0.5, 0.5)) * cote, maxf(2.0, float(style[1]) * cote), style[0])


func _pastille(centre: Vector2, rayon: float, couleur: Color) -> void:
	draw_circle(centre, rayon + 1, CERNE)
	draw_circle(centre, rayon, couleur)
