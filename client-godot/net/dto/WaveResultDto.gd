class_name WaveResultDto
extends RefCounted
## Miroir de backend/.../web/dto/WaveResponse.java : la vague entière, déjà jouée par le serveur.

var interventions: Dictionary = {}
var partie_finale: GameStateDto
var number: int = 0
## VICTORY si aucun ennemi n'a atteint le château (WaveStatus).
var status: String = ""
var gold_earned: int = 0
var castle_hp: int = 0
var castle_max_hp: int = 0
## PV perdus par le château pendant la vague.
var castle_damage_taken: int = 0
var castle_destroyed: bool = false
var game_status: String = ""
var ticks: Array[TickDto] = []
var awaiting_bonus_choice: bool = false
var available_bonuses: Array[BonusOptionDto] = []


static func from_variant(value: Variant) -> WaveResultDto:
	var body: Dictionary = DtoParse.dict(value)
	if not body.has("ticks"):
		return null
	var dto: WaveResultDto = WaveResultDto.new()
	dto.number = int(body.get("number", 0))
	dto.status = str(body.get("status", ""))
	dto.gold_earned = int(body.get("goldEarned", 0))
	dto.castle_hp = int(body.get("castleHp", 0))
	dto.castle_max_hp = int(body.get("castleMaxHp", 0))
	dto.castle_damage_taken = int(body.get("castleDamageTaken", 0))
	dto.castle_destroyed = bool(body.get("castleDestroyed", false))
	dto.game_status = str(body.get("gameStatus", ""))
	for item: Variant in DtoParse.array(body["ticks"]):
		var tick: TickDto = TickDto.from_variant(item)
		if tick != null:
			dto.ticks.append(tick)
	dto.awaiting_bonus_choice = bool(body.get("awaitingBonusChoice", false))
	dto.available_bonuses = BonusOptionDto.list_from(body.get("availableBonuses"))
	return dto


## Les deux journaux partagent la même horloge. Au palais, le journal du héros est vide.
static func lire_mission(value: Variant) -> WaveResultDto:
	var reponse: Dictionary = DtoParse.dict(value)
	var vague: WaveResultDto = from_variant(reponse.get("vague"))
	if vague == null or vague.ticks.is_empty() or not reponse.get("heros") is Array:
		return null
	vague.partie_finale = GameStateDto.from_variant(reponse.get("partie"))
	if vague.partie_finale == null:
		return null
	for element: Variant in DtoParse.array(reponse.get("dialogues")):
		var ligne: Dictionary = DtoParse.dict(element)
		var id: String = str(ligne.get("id", ""))
		if ligne.get("tick") != null:
			var instant: int = int(ligne["tick"])
			if not vague.interventions.has(instant):
				vague.interventions[instant] = []
			vague.interventions[instant].append(id)
	var par_instant: Dictionary[int, TickDto] = {}
	for instantane: TickDto in vague.ticks:
		par_instant[instantane.tick] = instantane
	for element: Variant in DtoParse.array(reponse.get("dragon")):
		var action: Dictionary = DtoParse.dict(element)
		var instantane: TickDto = par_instant.get(int(action.get("tick", -1)))
		if instantane == null or not instantane.dragon.is_empty():
			return null
		instantane.dragon = action
	for element: Variant in DtoParse.array(reponse["heros"]):
		var etat: Dictionary = DtoParse.dict(element)
		var tick: TickDto = par_instant.get(int(etat.get("tick", -1)))
		var heros: TickHerosDto = TickHerosDto.lire(etat)
		if tick == null or heros.id.is_empty() or tick.heros.has(heros.id):
			return null
		tick.heros[heros.id] = heros
		if heros.blessure or heros.riposte_esquivee:
			tick.attackers.append(heros.cible)
	# Synchroniser l’armé avec le premier impact effectivement joué. Une attaque
	# annulée ne doit pas produire de projectile ni anticiper la cible suivante.
	var amorces: Dictionary[String, TickDto] = {}
	for instantane: TickDto in vague.ticks:
		for geste: TickHerosDto in instantane.heros.values():
			if geste.debut_attaque:
				amorces[geste.id] = instantane
			elif not geste.cible.is_empty() and amorces.has(geste.id):
				var debut: TickDto = amorces[geste.id]
				var pose: TickHerosDto = debut.heros[geste.id]
				pose.preparation = (instantane.tick - debut.tick) * TickPlayer.TICK_SECONDS
				pose.cible_visee = geste.cible
				amorces.erase(geste.id)
		if instantane.heros.size() != vague.ticks[0].heros.size():
			return null
	return vague
