class_name EnemyVisual
extends Resource
## Apparence d'un type d'ennemi (EnemyType côté serveur). Valeurs reprises de
## frontend-web/components/game/GameScene.ts (SPRITE_*, ENEMY_SCALE, drawEnemies).

@export var type: String = ""
@export var sheet_path: String = ""
@export var frame_size: Vector2i = Vector2i(96, 96)
@export var walk_frames: Vector2i = Vector2i(0, 11)
@export var die_frames: Vector2i = Vector2i(12, 21)
@export var attack_frames: Vector2i = Vector2i(22, 31)
@export var walk_fps: float = 12.0
@export var die_fps: float = 14.0
@export var attack_fps: float = 14.0
## Côté du carré affiché, en cases (ENEMY_SCALE).
@export var display_cells: float = 1.6
## Décalage vertical du sprite par rapport au centre de la case, en cases (pieds ~au centre).
@export var offset_cells: float = -0.25
## Largeur de la barre de vie, en cases.
@export var bar_cells: float = 0.8
## Rayon de référence pour placer la barre au-dessus de l'unité, en cases.
@export var bar_radius_cells: float = 0.3333
@export_group("Marche")
## Distance parcourue par cycle de marche, en pixels du plateau, une valeur par variante.
## Glissement minimal : 4,9 × demi-amplitude du pied sur la planche × échelle d’affichage.
## Zéro ou absent : l’ennemi vole, son cycle suit le temps (`walk_fps`).
@export var foulees: PackedFloat32Array = PackedFloat32Array()
## Planches dont le pied posé avance au lieu de reculer : le cycle se joue à l’envers.
@export var marche_inversee: bool = false
## Première image où les deux pieds sont au sol ; l’autre est un demi-cycle plus loin.
@export var image_appui: int = 0

@export_group("Forme de repli")
@export var color: Color = Color.WHITE
@export var radius_cells: float = 0.3333


var variante: int = 0
var foulee: float = 0.0
var origines: Array[Vector2] = []


func texture() -> Texture2D:
	return TextureCache.get_texture(sheet_path)


func frame_rect(index: int) -> Rect2:
	return TextureCache.frame_rect(texture(), frame_size, index)


## Image d'une animation (`range` = [première, dernière]) après `elapsed` secondes.
static func anim_frame(range: Vector2i, fps: float, elapsed: float, loop: bool) -> int:
	var count: int = range.y - range.x + 1
	var index: int = int(maxf(elapsed, 0.0) * fps)
	return range.x + (index % count if loop else mini(index, count - 1))


## Image de marche après `distance` pixels : les pieds suivent le sol, quelle que soit la vitesse.
func image_marche(distance: float, temps: float, arrete: bool) -> int:
	var images: int = walk_frames.y - walk_frames.x + 1
	if foulee <= 0:
		return anim_frame(walk_frames, walk_fps, temps, true)
	var image: int = posmod(floori(distance / foulee * images), images)
	if marche_inversee:
		image = images - 1 - image
	if arrete:
		var demi_cycle: int = floori(images * 0.5)
		image = (image_appui + demi_cycle * roundi(float(image - image_appui) / demi_cycle)) % images
		image = posmod(image, images)
	return walk_frames.x + image


func die_duration() -> float:
	return float(die_frames.y - die_frames.x + 1) / die_fps


func appliquer_fiche(chemin: String, fiche: Dictionary, indice: int) -> void:
	variante = indice
	foulee = foulees[mini(indice, foulees.size() - 1)] if not foulees.is_empty() else 0.0
	origines.clear()
	var unite: float = float(fiche["display"]) / float(fiche["size"])
	var centre: Vector2 = Vector2.ONE * float(fiche["size"]) * 0.5
	for point: Array in fiche["origins"][indice]:
		origines.append((Vector2(float(point[0]), float(point[1])) - centre) * unite)
	sheet_path = chemin
	frame_size = Vector2i.ONE * int(fiche["size"])
	walk_frames = Vector2i(0, int(fiche["walk"]) - 1)
	die_frames = Vector2i(walk_frames.y + 1, walk_frames.y + int(fiche["death"]))
	attack_frames = Vector2i(die_frames.y + 1, die_frames.y + int(fiche["attack"]))
	walk_fps = float(fiche["walkFps"])
	attack_fps = float(fiche["attackFps"])
	display_cells = float(fiche["display"]) / Grid.CELL_SIZE
	var pied: float = display_cells * float(fiche["foot"]) / frame_size.y
	offset_cells = 0.2 - pied + display_cells * 0.5
	# Six pixels sous le haut du cadre, treize pour les gardiens. La Veilleuse a un halo à dégager.
	var marge: float = 13.0 if type == "BOSS_WARLORD" and indice != 3 else 6.0
	bar_radius_cells = pied - marge / Grid.CELL_SIZE
