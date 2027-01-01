class_name VisualCatalog
extends Resource
## Catalogue des visuels du combat : tours, ennemis et héros. Une refonte
## graphique remplace ce catalogue (et les assets), pas le code de jeu.

@export_file("*.json") var bestiaire: String
@export_file("*.json") var fortifications: String
@export_dir var habillage: String
@export var duches: Array[String] = []
@export var saisons: Dictionary[String, String] = {}
@export var heros: Dictionary[String, SpriteFrames] = {}
@export var towers: Array[TowerVisual] = []
@export var enemies: Array[EnemyVisual] = []
@export var fallback_tower: TowerVisual
@export var fallback_enemy: EnemyVisual

var _variantes: Dictionary = {}
var _towers: Dictionary = {}
var _enemies: Dictionary = {}
var _planches_chargees: bool = false


func tower(type: String) -> TowerVisual:
	if _towers.is_empty():
		for visual: TowerVisual in towers:
			_towers[visual.type] = visual
	return _towers.get(type, fallback_tower)


## Un menu peut lire un portrait avant l’ouverture du plateau : les planches se chargent à la demande.
func enemy(type: String) -> EnemyVisual:
	charger_planches()
	return _visuel_ennemi(type)


func _visuel_ennemi(type: String) -> EnemyVisual:
	if _enemies.is_empty():
		for visual: EnemyVisual in enemies:
			_enemies[visual.type] = visual
	return _enemies.get(type, fallback_enemy)


## Même choix stable que variantFor et bossVariant dans le client web.
func combattant(type: String, id: String, carte: String) -> EnemyVisual:
	charger_planches()
	var variantes: Array = _variantes.get(type, [])
	if variantes.is_empty():
		return enemy(type)
	var indice: int = 0
	if type == "BOSS_WARLORD":
		indice = duches.find(carte)
		if indice < 0:
			indice = 0
	else:
		for i: int in id.length():
			indice = (indice * 31 + id.unicode_at(i)) & 0xffffffff
	return variantes[indice % variantes.size()]


func charger_planches() -> void:
	if _planches_chargees:
		return
	_planches_chargees = true
	if not FileAccess.file_exists(bestiaire):
		return
	var fiches: Dictionary = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(bestiaire)))
	for type: String in fiches["types"]:
		var fiche: Dictionary = fiches["types"][type]
		var variantes: Array[EnemyVisual] = []
		for i: int in fiche["origins"].size():
			var nom: String = type if i == 0 else "%s-%d" % [type, i]
			var chemin: String = bestiaire.get_base_dir().path_join(nom + ".png")
			if not ResourceLoader.exists(chemin):
				continue
			var visuel: EnemyVisual = _visuel_ennemi(type).duplicate()
			visuel.appliquer_fiche(chemin, fiche, i)
			variantes.append(visuel)
		if not variantes.is_empty():
			_variantes[type] = variantes
			_enemies[type] = variantes.front()
