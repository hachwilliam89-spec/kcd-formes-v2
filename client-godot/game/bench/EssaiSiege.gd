extends Control
## Visionneuse hors ligne. Les événements sont des exemples fixes, sans simulation
## ni partie enregistrée. Les mêmes DTO, TickPlayer et BattleView servent en jeu.

@export_file("*.json") var fichier: String
@export var catalogue: VisualCatalog
@export var palette: MapPalette

var _scenes: Array = []
var _cartes: Array[String] = []
var _choix: Array[Button] = []
var _numero: int = 0
var _carte: String = "spring"
var _cadre: Rect2
var _plateau: MapView
var _lecteur: TickPlayer
var _combat: BattleView
var _vitesse_initiale: float
var _gardien: BarreGardien = BarreGardien.new()

@onready var _zone: Control = %Zone
@onready var _pause: Button = %Pause
@onready var _auto: Button = %Auto


func _ready() -> void:
	_vitesse_initiale = Engine.time_scale
	HabillageBataille.charger(catalogue.habillage)
	Sound.music("")
	%Entete.add_child(_gardien)
	%Retour.pressed.connect(_retour)
	var donnees: Dictionary = DtoParse.dict(JSON.parse_string(FileAccess.get_file_as_string(fichier)))
	_cartes = DtoParse.strings(donnees.get("cartes"))
	_scenes = DtoParse.array(donnees.get("scenes"))
	if _cartes.is_empty() or _scenes.is_empty():
		%Titre.text = "Séquences de siège introuvables"
		return
	var groupe: ButtonGroup = ButtonGroup.new()
	for carte: String in _cartes:
		var presentation: Dictionary = DecorSet.lire_presentation(carte)
		var nom: String = presentation.get("bestiaire", {}).get("BOSS_WARLORD", {}).get("title", MapNames.label(carte))
		_ajouter_choix(nom, groupe)
	for indice: int in range(1, _scenes.size()):
		_ajouter_choix(_scenes[indice]["titre"], groupe)
	_zone.resized.connect(_cadrer)
	_pause.pressed.connect(_basculer_pause)
	%Rejouer.pressed.connect(_rejouer)
	%Ralenti.toggled.connect(_ralentir)
	_lire(0)


func _ajouter_choix(nom: String, groupe: ButtonGroup) -> void:
	var bouton: Button = Button.new()
	bouton.theme_type_variation = &"SmallButton"
	bouton.text = "%d   %s" % [_choix.size() + 1, nom]
	bouton.toggle_mode = true
	bouton.button_group = groupe
	bouton.pressed.connect(_choisir.bind(_choix.size()))
	%Choix.add_child(bouton)
	_choix.append(bouton)


func _choisir(numero: int) -> void:
	_auto.button_pressed = false
	_lire(numero)


func _lire(numero: int) -> void:
	_numero = numero
	_choix[numero].button_pressed = true
	var indice: int = maxi(0, numero - _cartes.size() + 1)
	var scene: Dictionary = _scenes[indice]
	if indice == 0:
		_carte = _cartes[numero]
	var lieu: String = scene.get("carte", _carte)
	var decor: DecorSet = DecorSet.load_for(lieu)
	var cadre: Array = scene["cadre"]
	var origine: Vector2i = Vector2i(int(cadre[0]), int(cadre[1]))
	var taille: Vector2i = Vector2i(int(cadre[2]), int(cadre[3]))
	_cadre = Rect2(Grid.cell_origin(origine), Grid.map_size(taille))
	%Titre.text = scene["titre"]
	_pause.text = "Pause"
	_gardien.hide()
	_gardien.presenter(decor)
	_preparer_plateau(lieu, scene, decor)
	_lecteur.play(_sequence(scene))


func _preparer_plateau(lieu: String, scene: Dictionary, decor: DecorSet) -> void:
	# Les particules et les tirs de la séquence interrompue ne doivent pas
	# réapparaître sur le plateau suivant, même après un changement rapide.
	if _plateau != null:
		_lecteur.stop()
		_plateau.hide()
		_plateau.queue_free()
	var disposition: MapLayoutDto = MapLayoutDto.from_variant({"id": lieu, "width": 20, "height": 16,
		"castle": scene.get("chateau", {"x": 0, "y": 0})})
	_plateau = MapView.new()
	_plateau.palette = palette
	_zone.add_child(_plateau)
	_plateau.show_layout(disposition, decor.ground if decor != null else null)
	_lecteur = TickPlayer.new()
	_plateau.add_child(_lecteur)
	_lecteur.tick_played.connect(_afficher)
	_lecteur.finished.connect(_fin)
	_combat = BattleView.new()
	_combat.catalog = catalogue
	_plateau.add_child(_combat)
	_combat.bind(_lecteur)
	_combat.setup(disposition, decor)
	var tours: Array[TowerDto] = []
	for fiche: Dictionary in scene["tours"]:
		tours.append(TowerDto.from_variant(fiche))
	_combat.show_towers(tours)
	_cadrer()


func _cadrer() -> void:
	if _plateau == null or _zone.size.x <= 0 or _zone.size.y <= 0:
		return
	var rapport: Vector2 = _zone.size / _cadre.size
	_plateau.scale = Vector2.ONE * minf(rapport.x, rapport.y)
	# Au bord de la carte, le château doit rester dans le cadre sans
	# découvrir le vide à droite ou sous le décor sur les écrans larges.
	var decalage: Vector2 = _zone.size * 0.5 - _cadre.get_center() * _plateau.scale
	var limite: Vector2 = _zone.size - _plateau.local_size() * _plateau.scale
	for axe: int in 2:
		if limite[axe] > 0:
			decalage[axe] = limite[axe] * 0.5
		else:
			decalage[axe] = clampf(decalage[axe], limite[axe], 0)
	_plateau.position = decalage.round()


func _sequence(scene: Dictionary) -> Array[TickDto]:
	var ennemis: Array[Dictionary] = []
	for type: String in scene["ennemis"]:
		var point: Array = scene["ennemis"][type]
		ennemis.append({"id": type, "type": type, "x": point[0], "y": point[1], "hp": 100, "maxHp": 100})
	var cibles: Dictionary = {}
	for tour: Dictionary in scene["tours"]:
		cibles[tour["id"]] = [tour["x"], tour["y"]]
	var ticks: Array[TickDto] = []
	var pv: int = 100
	var etourdies: Array = []
	for numero: int in int(scene["duree"]):
		var evenement: Dictionary = scene["evenements"].get(str(numero), {})
		pv = int(evenement.get("castleHp", pv))
		etourdies = evenement.get("stunnedTowers", etourdies)
		var donnees: Dictionary = evenement.duplicate()
		donnees.merge({"tick": numero, "enemies": ennemis, "castleHp": pv, "stunnedTowers": etourdies})
		var tick: TickDto = TickDto.from_variant(donnees)
		for frappe: Array in evenement.get("frappes", []):
			var origine: Array = scene["ennemis"][frappe[0]]
			var cible: Array = cibles.get(frappe[2], origine)
			tick.ajouter_trace(TraceSiege.lire({"enemyId": frappe[0], "type": frappe[0], "kind": frappe[1],
				"x": origine[0], "y": origine[1], "tx": cible[0], "ty": cible[1],
				"radius": frappe[3] if frappe.size() > 3 else 0}))
		ticks.append(tick)
	return ticks


func _afficher(tick: TickDto) -> void:
	_gardien.actualiser(tick.enemies)
	_combat.afficher_etat_chateau(tick.castle_hp, 100)


func _fin() -> void:
	var suivant: int = (_numero + 1) % _choix.size() if _auto.button_pressed else _numero
	_lire.call_deferred(suivant)


func _rejouer() -> void:
	_lire(_numero)


func _basculer_pause() -> void:
	if _lecteur.est_en_pause():
		_lecteur.reprendre()
		_pause.text = "Pause"
	else:
		_lecteur.pause()
		_pause.text = "Reprendre"


func _ralentir(actif: bool) -> void:
	Engine.time_scale = _vitesse_initiale * (0.25 if actif else 1.0)


func _exit_tree() -> void:
	Engine.time_scale = _vitesse_initiale


func _retour() -> void:
	if Session.is_logged_in():
		Router.goto_home()
	else:
		Router.goto_login()


func _input(evenement: InputEvent) -> void:
	if not evenement is InputEventKey or not evenement.pressed or evenement.echo or _choix.is_empty():
		return
	var touche: int = evenement.keycode
	# Sur AZERTY, la rangée numérique reste utilisable sans Maj.
	var numero: int = evenement.physical_keycode - KEY_1
	if numero >= 0 and numero < _choix.size():
		_choisir(numero)
	elif touche == KEY_SPACE:
		_basculer_pause()
	elif touche == KEY_R:
		_rejouer()
	elif touche == KEY_ESCAPE:
		_retour()
	else:
		return
	get_viewport().set_input_as_handled()
