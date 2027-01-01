extends Control
## Maquette hors ligne. Seules les positions et les variantes à afficher sont
## modifiables. Les caractéristiques proviennent de l’export du catalogue serveur.

@export_file("*.json") var fichier: String

var _cartes: Array[MapLayoutDto] = []
var _carte: MapLayoutDto
var _maquette: MatchSnapshotDto = MatchSnapshotDto.new()

@onready var _zone: Control = %Zone
@onready var _plan: MapView = %Plan
@onready var _combat: BattleView = %Combat
@onready var _barre: TowerBar = %Tours
@onready var _saison: SeasonView = %Saison
@onready var _info: Label = %Info


func _ready() -> void:
	HabillageBataille.charger(_combat.catalog.habillage)
	%Retour.pressed.connect(_retour)
	var donnees: Dictionary = {}
	if FileAccess.file_exists(fichier):
		donnees = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(fichier)))
	var modeles: Array[TowerSpecDto] = TowerSpecDto.list_from(donnees.get("towers"))
	for source: Variant in DtoParse.array(donnees.get("maps")):
		var carte: MapLayoutDto = MapLayoutDto.from_variant(source)
		if carte != null:
			_cartes.append(carte)
			%Cartes.add_item(MapNames.label(carte.id))
	if _cartes.is_empty() or modeles.is_empty():
		_info.text = "Catalogue d’essai absent. Synchronise les ressources Godot."
		return
	# Pas de compte ni de portefeuille dans l’essai. Le prix reste visible.
	_barre.check_unlocks = false
	for modele: TowerSpecDto in modeles:
		_barre.gold = maxi(_barre.gold, modele.cost)
	_barre.setup(modeles)
	_barre.tower_selected.connect(_choisir)
	_plan.ecouter(_zone)
	_plan.case_activee.connect(_activer)
	_zone.resized.connect(_cadrer)
	%Cartes.item_selected.connect(_changer_carte)
	%Niveau.pressed.connect(_niveau_suivant)
	%Annuler.pressed.connect(_annuler)
	%Vider.pressed.connect(_vider)
	_changer_carte(0)


func _changer_carte(indice: int) -> void:
	_carte = _cartes[indice]
	var decor: DecorSet = DecorSet.load_for(_carte.id)
	_plan.show_layout(_carte, decor.ground if decor != null else null)
	_combat.setup(_carte, decor)
	_saison.setup(_carte, _combat)
	_combat.apercu.configurer(_carte, _plan, _barre, _saison)
	_vider()
	_cadrer()


func _cadrer() -> void:
	if _carte == null or _zone.size.x <= 0 or _zone.size.y <= 0:
		return
	var rapport: Vector2 = _zone.size / _plan.local_size()
	_plan.scale = Vector2.ONE * minf(rapport.x, rapport.y)
	_plan.position = ((_zone.size - _plan.local_size() * _plan.scale) * 0.5).round()
	_plan.effacer_survol()


func _choisir(modele: TowerSpecDto) -> void:
	_combat.apercu.selection = ""
	%Niveau.disabled = true
	%Niveau.text = "Sélectionne une tour posée"
	_info.text = "Pose libre · aucun débit\n%s\n%s" % [TowerNames.label(modele.type), _barre.fiche(modele)]


func _activer(cellule: Vector2i) -> void:
	var presente: TowerDto = _combat.tour_affichee(cellule)
	if _combat.apercu.inspecter(presente):
		_actualiser()
		return
	var modele: TowerSpecDto = _barre.selected_spec()
	if modele == null:
		return
	var motif: String = _barre.motif_refus(modele, _carte, cellule)
	if not motif.is_empty():
		_info.text = motif
		return
	var piece: MatchSnapshotDto.TowerView = MatchSnapshotDto.TowerView.new()
	piece.id = str(cellule)
	piece.cell = cellule
	piece.type = modele.type
	_maquette.towers.append(piece)
	_actualiser()
	Sound.play("ui_click", 0.5)


func _actualiser() -> void:
	_barre.placed = SnapshotFeed.towers_of(_maquette, _barre.catalog)
	_barre.refresh()
	_combat.show_towers(_barre.placed)
	%Annuler.disabled = _barre.placed.is_empty()
	%Vider.disabled = _barre.placed.is_empty()
	for tour: TowerDto in _barre.placed:
		if tour.id == _combat.apercu.selection:
			var modele: TowerSpecDto = _barre.spec_of(tour.type)
			%Niveau.disabled = tour.level >= modele.levels.size()
			%Niveau.text = "Niveau maximum" if %Niveau.disabled else "Passer au niveau %d" % (tour.level + 1)
			_info.text = "%s · niv. %d\nPortée %s · dégâts %d\nClique à côté pour fermer." % [
				TowerNames.niveau(tour.type, tour.level), tour.level, Nombres.francais(tour.range_cells), tour.damage]
			return
	var choix: TowerSpecDto = _barre.selected_spec()
	if choix != null:
		_choisir(choix)


func _niveau_suivant() -> void:
	for piece: MatchSnapshotDto.TowerView in _maquette.towers:
		if piece.id == _combat.apercu.selection and piece.level < _barre.spec_of(piece.type).levels.size():
			piece.level += 1
			_actualiser()
			return


func _annuler() -> void:
	_maquette.towers.pop_back()
	_combat.apercu.selection = ""
	_actualiser()


func _vider() -> void:
	_maquette.towers.clear()
	_combat.apercu.selection = ""
	_actualiser()


func _retour() -> void:
	if Session.is_logged_in():
		Router.goto_home()
	else:
		Router.goto_login()
