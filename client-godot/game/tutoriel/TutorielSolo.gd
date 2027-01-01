class_name TutorielSolo
extends PanelContainer
## Conseils de la survie solo. La bulle reste à côté du plateau et ne retient ni le joueur ni
## la vague : une seule s'affiche par moment calme (ouverture, pose, fin de vague), et les
## suivantes attendent. Pendant une vague, un nouvel ennemi s'annonce dans le bestiaire.

signal reglage_modifie

const Conseils = preload("res://game/tutoriel/Conseils.gd")
const FICHIER: String = "user://tutoriel.cfg"
## Temps laissé pour lire l'annonce d'un ennemi avant la suivante (6 s).
const TICKS_PAR_ANNONCE: int = 50

var _compte: String = ""
var _preferences: ConfigFile = ConfigFile.new()
var _actif: bool = false
var _vus: PackedStringArray = []
var _file: Array[Dictionary] = []
var _affiche: Dictionary = {}
var _prochaine_annonce: int = 0

@onready var _rubrique: Label = %Rubrique
@onready var _titre: Label = %Titre
@onready var _texte: Label = %Texte
@onready var _compris: Button = %Compris
@onready var _desactiver: Button = %Desactiver


func _ready() -> void:
	ThemeAccueil.adoucir_textes(self, true)
	_compris.pressed.connect(fermer)
	_desactiver.pressed.connect(basculer)


func ouvrir_compte(compte: String) -> void:
	if compte.is_empty():
		return
	_compte = compte
	_preferences.load(FICHIER)
	_actif = bool(_preferences.get_value(_compte, "actif", true))
	var vus: Variant = _preferences.get_value(_compte, "vus", PackedStringArray())
	if vus is PackedStringArray:
		_vus = vus


func est_actif() -> bool:
	return _actif


func basculer() -> void:
	_actif = not _actif
	_sauvegarder()
	if not _actif:
		_file.clear()
		hide()
	reglage_modifie.emit()


func revoir() -> void:
	_actif = true
	_vus.clear()
	_sauvegarder()
	reglage_modifie.emit()


## Affiche le premier conseil en attente. L'écran choisit le moment.
func presenter() -> void:
	if visible or _file.is_empty():
		return
	_affiche = _file.pop_front()
	_rubrique.text = str(_affiche["rubrique"])
	_titre.text = str(_affiche["titre"])
	_texte.text = str(_affiche["texte"])
	show()


## Le conseil a été lu.
func fermer() -> void:
	_memoriser(str(_affiche["cle"]))
	hide()


## La vague commence : un conseil pas encore lu reviendra après, sauf s'il annonçait cette vague.
func suspendre() -> void:
	_prochaine_annonce = 0
	if visible:
		_file.push_front(_affiche)
		hide()
	_file.assign(_file.filter(func(bulle: Dictionary) -> bool: return not bulle["passagere"]))


func plateau(carte: MapLayoutDto) -> void:
	astuce("build")
	var regles: MapLayoutDto.SeasonalRules = carte.seasonal_rules
	match carte.terrain:
		"SPRING":
			astuce("spring", [carte.flood_waves_label(), _pourcentage(regles.fertile_gold_factor)])
		"AUTUMN":
			astuce("autumn", _chiffres_brume(regles))


func tour(spec: TowerSpecDto) -> void:
	if not _actif:
		return
	var entree: Array = Conseils.TOURS.get(spec.type, [])
	if not entree.is_empty():
		var precision: String = ""
		if spec.type == "WALL" and spec.max_count > 0:
			precision = " Max %d murs." % spec.max_count
		_proposer("tower:" + spec.type, "Nouvelle tour", [entree[0], entree[1] + precision], true)
	astuce("inspect")


## Premier ennemi encore inconnu du tick : son type et son conseil, ou rien. Chacun garde
## l'affichage le temps d'être lu.
func nouvel_ennemi(tick: TickDto, carte: String) -> Dictionary:
	if not _actif or tick.tick < _prochaine_annonce:
		return {}
	for ennemi: EnemyStateDto in tick.enemies:
		var cle: String = "enemy:" + ennemi.type
		var entree: Array = _conseil_ennemi(ennemi.type, carte)
		if entree.is_empty() or _vus.has(cle):
			continue
		_memoriser(cle)
		_prochaine_annonce = tick.tick + TICKS_PAR_ANNONCE
		return {"type": ennemi.type, "titre": entree[0], "texte": entree[1]}
	return {}


func _conseil_ennemi(type: String, carte: String) -> Array:
	if type != "BOSS_WARLORD":
		return Conseils.ENNEMIS.get(type, [])
	var gardien: Array = Conseils.GARDIENS.get(carte, Conseils.GARDIENS["autumn"])
	return [gardien[0], gardien[1] + Conseils.AURA_GARDIEN]


func prevision(carte: MapLayoutDto, terrain: TerrainForecastDto, tours: Array[TowerDto]) -> void:
	if not _actif or terrain == null:
		return
	if terrain.type == "SPRING":
		if terrain.flooded:
			_prevoir("flood")
		if terrain.hail:
			_prevoir("hail", [_pourcentage(carte.seasonal_rules.hail_damage_factor)])
	elif terrain.type == "AUTUMN":
		for tour_posee: TowerDto in tours:
			if tour_posee.type != "WALL" and terrain.fog_cells.has(tour_posee.cell):
				_prevoir("fogShield", _chiffres_brume(carte.seasonal_rules))
				break


func vague_survecue(carte: MapLayoutDto) -> void:
	astuce("combat")
	if carte.terrain == "SPRING":
		astuce("fertile", [_pourcentage(carte.seasonal_rules.fertile_gold_factor)])


## Un conseil prioritaire répond au geste que le joueur vient de faire.
func astuce(cle: String, chiffres: Array = [], prioritaire: bool = false) -> void:
	_proposer("tip:" + cle, "Astuce", _rediger(cle, chiffres), prioritaire)


## Annonce de la prochaine vague, sans objet une fois celle-ci lancée.
func _prevoir(cle: String, chiffres: Array = []) -> void:
	_proposer("tip:" + cle, "Astuce", _rediger(cle, chiffres), true, true)


func _rediger(cle: String, chiffres: Array) -> Array:
	var entree: Array = Conseils.ASTUCES[cle]
	return entree if chiffres.is_empty() else [entree[0], str(entree[1]) % chiffres]


func _proposer(cle: String, rubrique: String, entree: Array, prioritaire: bool = false, passagere: bool = false) -> void:
	if not _actif or _vus.has(cle) or _est_en_attente(cle):
		return
	var bulle: Dictionary = {"cle": cle, "rubrique": rubrique, "titre": entree[0], "texte": entree[1], "passagere": passagere}
	if prioritaire:
		_file.push_front(bulle)
	else:
		_file.append(bulle)


func _est_en_attente(cle: String) -> bool:
	if visible and _affiche["cle"] == cle:
		return true
	return _file.any(func(bulle: Dictionary) -> bool: return bulle["cle"] == cle)


func _memoriser(cle: String) -> void:
	_vus.append(cle)
	_sauvegarder()


func _sauvegarder() -> void:
	_preferences.set_value(_compte, "actif", _actif)
	_preferences.set_value(_compte, "vus", _vus)
	var erreur: Error = _preferences.save(FICHIER)
	if erreur != OK:
		push_warning("Conseils non sauvegardés : %s" % error_string(erreur))


static func _pourcentage(facteur: float) -> int:
	return roundi(absf(facteur - 1.0) * 100.0)


static func _chiffres_brume(regles: MapLayoutDto.SeasonalRules) -> Array:
	return [Nombres.francais(regles.fog_range_penalty), _pourcentage(regles.fog_damage_taken_factor)]
