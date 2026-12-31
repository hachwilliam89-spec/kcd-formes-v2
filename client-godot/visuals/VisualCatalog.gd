class_name VisualCatalog
extends Resource
## Catalogue des visuels du combat : tours, ennemis, effets. Une refonte
## graphique remplace ce catalogue (et les assets), pas le code de jeu.

@export_file("*.json") var bestiaire: String
@export_file("*.json") var fortifications: String
@export_dir var habillage: String
@export var duches: Array[String] = []
@export var saisons: Dictionary[String, String] = {}
@export var heros: Dictionary[String, SpriteFrames] = {}
@export var towers: Array[TowerVisual] = []
@export var enemies: Array[EnemyVisual] = []
@export var effects: Array[EffectVisual] = []
@export var fallback_tower: TowerVisual
@export var fallback_enemy: EnemyVisual

var _variantes: Dictionary = {}
var _towers: Dictionary = {}
var _enemies: Dictionary = {}
var _effects: Dictionary = {}


func poses_heros(id: String, grade: String) -> SpriteFrames:
	return heros.get(id + "_" + grade.to_lower(), heros.get(id))


func tower(type: String) -> TowerVisual:
	if _towers.is_empty():
		for visual: TowerVisual in towers:
			_towers[visual.type] = visual
	return _towers.get(type, fallback_tower)


func enemy(type: String) -> EnemyVisual:
	if _enemies.is_empty():
		for visual: EnemyVisual in enemies:
			_enemies[visual.type] = visual
	return _enemies.get(type, fallback_enemy)


## null si la clé est vide ou inconnue.
func effect(key: String) -> EffectVisual:
	if _effects.is_empty():
		for visual: EffectVisual in effects:
			_effects[visual.key] = visual
	return _effects.get(key)


## Même choix stable que variantFor et bossVariant dans le client web.
func combattant(type: String, id: String, carte: String) -> EnemyVisual:
	if type == "BRISEUR":
		return combattant("DARK_KNIGHT", "briseur", carte)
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
	if not _variantes.is_empty() or not FileAccess.file_exists(bestiaire):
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
			var visuel: EnemyVisual = enemy(type).duplicate()
			visuel.appliquer_fiche(chemin, fiche)
			variantes.append(visuel)
		if not variantes.is_empty():
			_variantes[type] = variantes
			_enemies[type] = variantes.front()
