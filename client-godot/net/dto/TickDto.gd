class_name TickDto
extends RefCounted
## Un tick de vague tel que simulé par le serveur (WaveResponse.TickResponse).
var heros: TickHerosDto
var tick: int = 0
var enemies: Array[EnemyStateDto] = []
var hits: Array[HitDto] = []
var visees: Dictionary[String, TraceSiege] = {}
var ondes: Array[TraceSiege] = []
var impacts: Array[TraceSiege] = []
var tours_etourdies: Array[String] = []
var tirs_chateau: Array[String] = []
var attackers: Array[String] = []
var deaths: Array[String] = []
var reached_castle: Array[String] = []
## PV perdus pendant ce tick, par tour.
var degats_tours: Dictionary[String, int] = {}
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
		var tour: String = str(coup.get("towerId", ""))
		dto.degats_tours[tour] = dto.degats_tours.get(tour, 0) + int(coup.get("damage", 0))
		var trace: TraceSiege = TraceSiege.lire(coup.get("trace"))
		if trace != null:
			dto.ajouter_trace(trace)
		elif coup.has("enemyId"):
			dto.attackers.append(str(coup["enemyId"]))
	for evenement: Variant in DtoParse.array(body.get("bossAbilityEvents")):
		dto.ajouter_trace(TraceSiege.lire(DtoParse.dict(evenement).get("aura")))
	dto.tours_etourdies = DtoParse.strings(body.get("stunnedTowers"))
	dto.tirs_chateau = DtoParse.strings(body.get("castleAttacks"))
	dto.deaths = DtoParse.strings(body.get("deaths"))
	dto.reached_castle = DtoParse.strings(body.get("reachedCastle"))
	dto.destroyed_towers = DtoParse.strings(body.get("destroyedTowers"))
	dto.castle_hp = int(body.get("castleHp", 0))
	dto.terrain = TerrainSnapshotDto.from_variant(body.get("terrain"))
	return dto


func ajouter_trace(trace: TraceSiege) -> void:
	if trace == null:
		return
	if trace.genre == "BURST" or trace.genre == "AURA":
		# Une même explosion est rapportée pour chaque tour touchée.
		if trace.genre == "BURST":
			impacts.append(trace)
		for onde: TraceSiege in ondes:
			if onde.id == trace.id and onde.genre == trace.genre:
				return
		ondes.append(trace)
		return
	# Le rayon reste prioritaire même si la marche rencontre aussi un mur.
	if trace.genre == "RAY" or not visees.has(trace.id):
		visees[trace.id] = trace
