class_name TutorielSolo
extends ColorRect

signal ferme
signal reglage_modifie

const Conseils = preload("res://game/tutoriel/Conseils.gd")
const FICHIER: String = "user://tutoriel.cfg"

var _compte: String = ""
var _preferences: ConfigFile = ConfigFile.new()
var _actif: bool = false
var _vus: PackedStringArray = []
var _file: Array[Dictionary] = []

@onready var _rubrique: Label = %Rubrique
@onready var _titre: Label = %Titre
@onready var _texte: Label = %Texte
@onready var _compris: Button = %Compris
@onready var _desactiver: Button = %Desactiver
@onready var _rouleau_haut: TextureRect = %RouleauHaut
@onready var _rouleau_bas: TextureRect = %RouleauBas


func _ready() -> void:
	_rouleau_haut.texture = get_theme_icon(&"papier", &"RouleauTutoriel")
	_rouleau_bas.texture = _rouleau_haut.texture
	_compris.pressed.connect(_suivant)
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
	if not _actif and visible:
		_file.clear()
		_fermer()
	reglage_modifie.emit()


func revoir() -> void:
	_actif = true
	_vus.clear()
	_sauvegarder()
	reglage_modifie.emit()


func plateau(carte: MapLayoutDto) -> void:
	astuce("build")
	var regles: MapLayoutDto.SeasonalRules = carte.seasonal_rules
	match carte.terrain:
		"SPRING":
			astuce("spring", [_pourcentage(regles.fertile_gold_factor), carte.flood_waves_label()])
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
		_proposer("tower:" + spec.type, "Nouvelle tour", entree, precision)
	astuce("inspect")


func ennemis(tick: TickDto, carte: String) -> bool:
	if not _actif:
		return false
	var nouveaute: bool = false
	for ennemi: EnemyStateDto in tick.enemies:
		var cle: String = "enemy:" + ennemi.type
		if ennemi.type == "BOSS_WARLORD":
			var gardien: Array = Conseils.GARDIENS.get(carte, Conseils.GARDIENS["autumn"])
			if _proposer(cle, "Nouvel ennemi", gardien, Conseils.AURA_GARDIEN):
				nouveaute = true
		elif _proposer(cle, "Nouvel ennemi", Conseils.ENNEMIS.get(ennemi.type, [])):
			nouveaute = true
	return nouveaute


func prevision(carte: MapLayoutDto, terrain: TerrainForecastDto, tours: Array[TowerDto]) -> void:
	if not _actif or terrain == null:
		return
	if terrain.type == "SPRING":
		if terrain.flooded:
			astuce("flood")
		if terrain.hail:
			astuce("hail", [_pourcentage(carte.seasonal_rules.hail_damage_factor)])
	elif terrain.type == "AUTUMN":
		for tour_posee: TowerDto in tours:
			if tour_posee.type != "WALL" and terrain.fog_cells.has(tour_posee.cell):
				astuce("fogShield", _chiffres_brume(carte.seasonal_rules))
				break


func vague_survecue(carte: MapLayoutDto) -> void:
	astuce("combat")
	if carte.terrain == "SPRING":
		astuce("fertile", [_pourcentage(carte.seasonal_rules.fertile_gold_factor)])


func astuce(cle: String, chiffres: Array = []) -> void:
	if not _actif:
		return
	var entree: Array = Conseils.ASTUCES[cle]
	if not chiffres.is_empty():
		entree = [entree[0], str(entree[1]) % chiffres]
	_proposer("tip:" + cle, "Astuce", entree)


func _proposer(cle: String, rubrique: String, entree: Array, precision: String = "") -> bool:
	if not _actif or entree.is_empty() or _vus.has(cle):
		return false
	for bulle: Dictionary in _file:
		if bulle["cle"] == cle:
			return false
	_file.append({"cle": cle, "rubrique": rubrique, "titre": entree[0], "texte": str(entree[1]) + precision})
	if not visible:
		_afficher()
	return true


func _afficher() -> void:
	var bulle: Dictionary = _file.front()
	_rubrique.text = str(bulle["rubrique"])
	_titre.text = str(bulle["titre"])
	_texte.text = str(bulle["texte"])
	_vus.append(str(bulle["cle"]))
	_sauvegarder()
	show()
	_compris.grab_focus()


func _suivant() -> void:
	_file.pop_front()
	if not _file.is_empty():
		_afficher()
		return
	_fermer()


func _fermer() -> void:
	hide()
	ferme.emit()


func _gui_input(evenement: InputEvent) -> void:
	if evenement is InputEventMouseButton and evenement.button_index == MOUSE_BUTTON_LEFT and evenement.pressed:
		accept_event()
		_suivant()


func _input(evenement: InputEvent) -> void:
	if visible and evenement.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_suivant()


func _sauvegarder() -> void:
	_preferences.set_value(_compte, "actif", _actif)
	_preferences.set_value(_compte, "vus", _vus)
	var erreur: Error = _preferences.save(FICHIER)
	if erreur != OK:
		push_warning("Conseils non sauvegardés : %s" % error_string(erreur))


static func _pourcentage(facteur: float) -> int:
	return roundi(absf(facteur - 1.0) * 100.0)


static func _chiffres_brume(regles: MapLayoutDto.SeasonalRules) -> Array:
	return [SeasonView.format_cells(regles.fog_range_penalty), _pourcentage(regles.fog_damage_taken_factor)]
