class_name ChoixDuche
extends Control
## Choix du duché, devant le plateau en relief : un panneau sur le duché visé et la barre des
## quatre blasons. Il reçoit les cartes du serveur et émet des intentions, sans appel réseau.

signal duche_change(carte: String)
signal defendre_demande(carte: String)
signal mission_demandee
signal retour_demande
signal reessai_demande

const NIVEAUX: Array[String] = ["", "Abordable", "Rude", "Redoutable"]
const VISUELS: VisualCatalog = preload("res://visuals/visual_catalog.tres")
const DUREE_ENTREE: float = 0.55
const DUREE_CHANGEMENT: float = 0.2

var _cartes: Array[String] = []
var _carte: String = ""
var _unite: float = 4.0
var _blasons: Dictionary[String, BlasonDuche] = {}
var _libelle_action: Callable
var _mission_possible: bool = false
var _mouvement: Tween

@onready var _retour: Button = %RetourDuches
@onready var _panneau: PanelContainer = %PanneauDuche
@onready var _colonne: VBoxContainer = %ColonneDuche
@onready var _surtitre: Label = %Surtitre
@onready var _nom: Label = %NomDuche
@onready var _difficulte: HBoxContainer = %Difficulte
@onready var _cranes: Cranes = %Cranes
@onready var _niveau: Label = %Niveau
@onready var _description: Label = %Description
@onready var _gardien: VBoxContainer = %Gardien
@onready var _portrait: Hud.EnemyIcon = %PortraitGardien
@onready var _nom_gardien: Label = %NomGardien
@onready var _defendre: Button = %Defendre
@onready var _mission: Button = %MissionSolkar
@onready var _barre: HBoxContainer = %BarreDuches
@onready var _precedent: Button = %Precedent
@onready var _suivant: Button = %Suivant


func _ready() -> void:
	_retour.icon = TextureCache.icone_cour(TextureCache.get_texture("res://assets/accueil/icons.png"), 6)
	_retour.pressed.connect(retour_demande.emit)
	_defendre.pressed.connect(_valider)
	_mission.pressed.connect(mission_demandee.emit)
	_precedent.pressed.connect(_avancer.bind(-1))
	_suivant.pressed.connect(_avancer.bind(1))
	_precedent.icon = _fleche(-1)
	_suivant.icon = _fleche(1)
	_portrait.anime = not AnimationAccueil.mouvement_reduit()
	_portrait.set_process(_portrait.anime)
	VISUELS.charger_planches()


## `libelle_action` donne le texte du bouton rouge pour une carte.
func ouvrir(mode: String, carte: String, mission_possible: bool, libelle_action: Callable) -> void:
	_retour.text = mode
	_mission_possible = mission_possible
	_libelle_action = libelle_action
	show()
	if _cartes.is_empty():
		attendre()
	else:
		viser(carte if carte in _cartes else _cartes[0])
	_apparaitre(DUREE_ENTREE, 0.25)


func attendre() -> void:
	_annoncer("Les éclaireurs arrivent…", "")
	_defendre.hide()
	_retour.grab_focus()


func signaler(erreur: String) -> void:
	_annoncer("Duchés injoignables", erreur)
	_defendre.text = "Réessayer"
	_defendre.disabled = false
	_defendre.show()
	if is_visible_in_tree():
		_defendre.grab_focus()


func proposer(cartes: Array[String], carte: String) -> void:
	_cartes = cartes
	_dresser_barre()
	viser(carte if carte in cartes else cartes[0])


func carte_visee() -> String:
	return _carte


func viser(carte: String) -> void:
	_carte = carte
	for autre: String in _blasons:
		_blasons[autre].button_pressed = autre == carte
	_presenter()
	_defendre.disabled = false
	_defendre.show()
	if is_visible_in_tree():
		_defendre.grab_focus()
	duche_change.emit(carte)


func bloquer() -> void:
	_defendre.disabled = true
	_mission.disabled = true


func _valider() -> void:
	if _cartes.is_empty():
		reessai_demande.emit()
	else:
		defendre_demande.emit(_carte)


func _avancer(pas: int) -> void:
	_changer(_cartes[posmod(_cartes.find(_carte) + pas, _cartes.size())])


func _changer(carte: String) -> void:
	if carte == _carte:
		_blasons[carte].button_pressed = true
		_defendre.grab_focus()
		return
	Sound.play("ui_click", 0.5)
	viser(carte)
	_apparaitre(DUREE_CHANGEMENT, 0.0)


## Gauche et droite changent de duché, où que soit la surbrillance.
func _input(evenement: InputEvent) -> void:
	if not is_visible_in_tree() or _cartes.size() < 2:
		return
	for sens: int in [-1, 1]:
		var action: StringName = &"ui_left" if sens < 0 else &"ui_right"
		if not evenement.is_action_pressed(action):
			continue
		# Un stick envoie plusieurs mesures pendant une même poussée.
		if not evenement is InputEventJoypadMotion or Input.is_action_just_pressed(action):
			_avancer(sens)
		get_viewport().set_input_as_handled()


func _annoncer(titre: String, texte: String) -> void:
	_surtitre.text = "Les duchés"
	_surtitre.remove_theme_color_override("font_color")
	_nom.text = titre
	_description.text = texte
	_description.visible = not texte.is_empty()
	_difficulte.hide()
	_gardien.hide()
	_mission.hide()
	_barre.hide()


func _presenter() -> void:
	var duche: Dictionary = DecorAccueil.duche_de(_carte)
	_surtitre.text = str(duche.get("titre", "Terre inconnue"))
	_surtitre.add_theme_color_override("font_color", Color(str(duche.get("couleur", "fff1d2"))))
	_nom.text = MapNames.label(_carte)
	var niveau: int = duche.get("niveau", 0)
	_difficulte.visible = niveau > 0
	_cranes.niveau = niveau
	_niveau.text = NIVEAUX[niveau]
	_description.text = str(duche.get("terrain", ""))
	_description.visible = not _description.text.is_empty()
	_equilibrer_description()
	_presenter_gardien()
	_defendre.text = _libelle_action.call(_carte)
	_mission.visible = _mission_possible and _carte == Router.CARTE_SOLKAR
	_mission.disabled = false
	_barre.visible = true


func _presenter_gardien() -> void:
	var bestiaire: Dictionary = DtoParse.dict(DecorSet.lire_presentation(_carte).get("bestiaire"))
	var fiche: Dictionary = DtoParse.dict(bestiaire.get("BOSS_WARLORD"))
	_gardien.visible = fiche.has("title")
	_nom_gardien.text = str(fiche.get("title", ""))
	_portrait.visual = VISUELS.combattant("BOSS_WARLORD", "", _carte)
	_portrait.queue_redraw()


func _dresser_barre() -> void:
	for blason: BlasonDuche in _blasons.values():
		_barre.remove_child(blason)
		blason.queue_free()
	_blasons.clear()
	var groupe: ButtonGroup = ButtonGroup.new()
	for carte: String in _cartes:
		var blason: BlasonDuche = BlasonDuche.new()
		blason.presenter(carte)
		blason.button_group = groupe
		blason.pressed.connect(_changer.bind(carte))
		_barre.add_child(blason)
		_blasons[carte] = blason
	_barre.move_child(_suivant, -1)
	_precedent.visible = _cartes.size() > 1
	_suivant.visible = _cartes.size() > 1
	_disposer()


func adapter(unite: float) -> void:
	_unite = unite
	_disposer()


func _disposer() -> void:
	var portrait: bool = size.x < size.y
	_retour.size = Vector2.ZERO
	_retour.position = Vector2(4.0, 3.0) * _unite
	_portrait.custom_minimum_size = Vector2.ONE * 9.0 * _unite
	_cranes.adapter(1.9 * _unite)
	_colonne.add_theme_constant_override("separation", roundi(0.3 * _unite))
	_barre.add_theme_constant_override("separation", roundi(1.4 * _unite))
	for blason: BlasonDuche in _blasons.values():
		blason.adapter(_unite)
	for fleche: Button in [_precedent, _suivant]:
		fleche.custom_minimum_size = Vector2(3.0, 6.0) * _unite
		fleche.add_theme_constant_override("icon_max_width", roundi(1.2 * _unite))
	_placer_panneau(portrait)
	_equilibrer_description()
	_barre.size = _barre.get_combined_minimum_size()
	var place: float = size.x if portrait else size.x - 36.0 * _unite
	_barre.position = Vector2((place - _barre.size.x) * 0.5, size.y - 5.2 * _unite - _barre.size.y)


## Des lignes de longueur voisine se lisent mieux qu’un dernier mot seul sur la sienne.
func _equilibrer_description() -> void:
	var police: Font = _description.get_theme_font(&"font")
	var taille: int = _description.get_theme_font_size(&"font_size")
	var longueur: float = police.get_string_size(_description.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	var place: float = minf(24.0 * _unite, _panneau.custom_minimum_size.x * 0.8)
	var lignes: int = ceili(longueur / place)
	_description.custom_minimum_size.x = minf(place, longueur / lignes * 1.12 + _unite) if lignes > 1 else 0.0


func _placer_panneau(portrait: bool) -> void:
	var largeur: float = minf(size.x * 0.9, 46.0 * _unite) if portrait else 31.0 * _unite
	_panneau.custom_minimum_size.x = largeur
	_panneau.anchor_left = 0.5 if portrait else 1.0
	_panneau.anchor_right = _panneau.anchor_left
	_panneau.anchor_top = 1.0 if portrait else 0.5
	_panneau.anchor_bottom = _panneau.anchor_top
	_panneau.grow_vertical = Control.GROW_DIRECTION_BEGIN if portrait else Control.GROW_DIRECTION_BOTH
	_panneau.offset_left = -largeur * 0.5 if portrait else -36.0 * _unite
	_panneau.offset_right = _panneau.offset_left + largeur
	# Le panneau grandit autour de son milieu, un peu sous celui de l’écran à cause du titre.
	_panneau.offset_top = -17.0 * _unite if portrait else 1.4 * _unite
	_panneau.offset_bottom = _panneau.offset_top


func _apparaitre(duree: float, attente: float) -> void:
	if _mouvement != null:
		_mouvement.kill()
	modulate.a = 1.0
	_panneau.modulate.a = 1.0
	if AnimationAccueil.mouvement_reduit():
		return
	var cible: Control = self if attente > 0.0 else _panneau
	cible.modulate.a = 0.0
	_mouvement = create_tween()
	_mouvement.tween_interval(attente)
	_mouvement.tween_property(cible, "modulate:a", 1.0, duree)


static func _fleche(sens: int) -> Texture2D:
	var image: Image = Image.create_empty(7, 9, false, Image.FORMAT_RGBA8)
	for colonne: int in 5:
		var x: int = 1 + colonne if sens < 0 else 5 - colonne
		image.fill_rect(Rect2i(x, 4 - colonne, 1, colonne * 2 + 1), ThemeAccueil.OR)
	return ImageTexture.create_from_image(image)
