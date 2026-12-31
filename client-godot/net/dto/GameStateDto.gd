class_name GameStateDto
extends RefCounted
## Miroir de backend/.../web/dto/GameResponse.java (état d'une partie solo).

const STATUS_IN_PROGRESS: String = "IN_PROGRESS"

var game_id: String = ""
var status: String = ""
var difficulte: String = ""
var wave_number: int = 0
var tours_disponibles: Array[String] = []
var dernier_bilan: Array[String] = []
var seuil: Dictionary = {}
var escouade: Array[FicheHeros] = []
var positions: Array[TickHerosDto] = []
var gold: int = 0
var castle_hp: int = 0
var castle_max_hp: int = 0
var towers: Array[TowerDto] = []
var awaiting_bonus_choice: bool = false
var available_bonuses: Array[BonusOptionDto] = []


static func from_variant(value: Variant) -> GameStateDto:
	var body: Dictionary = DtoParse.dict(value)
	if not body.has("gameId"):
		return null
	var dto: GameStateDto = GameStateDto.new()
	dto.seuil = DtoParse.dict(body.get("seuil"))
	dto.game_id = str(body["gameId"])
	dto.status = str(body.get("status", ""))
	if body.get("difficulte") != null:
		dto.difficulte = str(body["difficulte"])
	dto.dernier_bilan = DtoParse.strings(body.get("dernierBilan"))
	dto.wave_number = int(body.get("waveNumber", 0))
	for type: Variant in DtoParse.array(body.get("toursDisponibles")):
		dto.tours_disponibles.append(str(type))
	for element: Variant in DtoParse.array(body.get("escouade")):
		var fiche: Dictionary = DtoParse.dict(element)
		dto.escouade.append(FicheHeros.new(fiche))
		if fiche.get("position") is Dictionary:
			dto.positions.append(TickHerosDto.lire(fiche["position"]))
	dto.gold = int(body.get("gold", 0))
	dto.castle_hp = int(body.get("castleHp", 0))
	dto.castle_max_hp = int(body.get("castleMaxHp", 0))
	for item: Variant in DtoParse.array(DtoParse.dict(body.get("map")).get("towers")):
		var tower: TowerDto = TowerDto.from_variant(item)
		if tower != null:
			dto.towers.append(tower)
	dto.awaiting_bonus_choice = bool(body.get("awaitingBonusChoice", false))
	dto.available_bonuses = BonusOptionDto.list_from(body.get("availableBonuses"))
	return dto


func is_over() -> bool:
	return status != STATUS_IN_PROGRESS


func tower_at(cell: Vector2i) -> TowerDto:
	for tower: TowerDto in towers:
		if tower.cell == cell:
			return tower
	return null


class FicheHeros:
	var id: String
	var pv: int
	var pv_max: int
	var xp: int
	var prochain_seuil: int = 0
	var grade: String
	var riposte: int
	var degats: int
	var absence: int
	var ordre: String
	var possibles: Array[String]

	func _init(fiche: Dictionary) -> void:
		id = str(fiche["heros"])
		pv = int(fiche["pv"])
		pv_max = int(fiche["pvMax"])
		xp = int(fiche["xp"])
		if fiche.get("xpProchainGrade") != null:
			prochain_seuil = int(fiche["xpProchainGrade"])
		grade = str(fiche["grade"])
		riposte = int(fiche["riposte"])
		degats = int(fiche["degats"])
		absence = int(fiche["indisponibilite"])
		ordre = str(fiche["ordre"])
		possibles = DtoParse.strings(fiche["ordresPossibles"])
