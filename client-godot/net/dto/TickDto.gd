class_name TickDto
extends RefCounted
## Un tick de vague tel que simulé par le serveur (WaveResponse.TickResponse).
## Champs pas encore exploités par le client (siège, boss…) : à ajouter ici quand
## une vue en aura besoin.

var dragon: Dictionary = {}
var heros: Dictionary[String, TickHerosDto] = {}
var tick: int = 0
var enemies: Array[EnemyStateDto] = []
var hits: Array[HitDto] = []
## Ennemis qui frappent une tour ce tick (siège) : animation d'attaque.
var pv_tours: Dictionary[String, int] = {}
var tirs_briseur: Array[Dictionary] = []
var sieges: Dictionary[String, String] = {}
var tirs_chateau: Array[String] = []
var attackers: Array[String] = []
var deaths: Array[String] = []
var reached_castle: Array[String] = []
var destroyed_towers: Array[String] = []
var castle_hp: int = 0
## État saisonnier du tick (null hors printemps / automne).
var terrain: TerrainSnapshotDto


static func from_variant(value: Variant) -> TickDto:
	var body: Dictionary = DtoParse.dict(value)
	if not body.has("tick"):
		return null
	var dto: TickDto = TickDto.new()
	dto.tick = int(body["tick"])
	for item: Variant in DtoParse.array(body.get("enemies")):
		var enemy: EnemyStateDto = EnemyStateDto.from_variant(item)
		if enemy != null:
			dto.enemies.append(enemy)
	dto.hits = HitDto.list_from(body.get("damageEvents"))
	for item: Variant in DtoParse.array(body.get("towerDamageEvents")):
		var coup: Dictionary = DtoParse.dict(item)
		var attaquant: String = str(coup.get("enemyId", ""))
		dto.attackers.append(attaquant)
		if coup.has("hpAfter"):
			dto.pv_tours[str(coup["towerId"])] = int(coup["hpAfter"])
		var trace: Dictionary = DtoParse.dict(coup.get("trace"))
		var genre: String = str(trace.get("kind", ""))
		if trace.get("type") == "BRISEUR" and genre == "RAY":
			dto.tirs_briseur.append(trace)
		if genre == "CONTACT" or genre == "RAY":
			dto.sieges[attaquant] = genre
	dto.tirs_chateau = DtoParse.strings(body.get("castleAttacks"))
	dto.deaths = DtoParse.strings(body.get("deaths"))
	dto.reached_castle = DtoParse.strings(body.get("reachedCastle"))
	dto.destroyed_towers = DtoParse.strings(body.get("destroyedTowers"))
	dto.castle_hp = int(body.get("castleHp", 0))
	dto.terrain = TerrainSnapshotDto.from_variant(body.get("terrain"))
	return dto
