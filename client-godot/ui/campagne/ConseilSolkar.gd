class_name ConseilSolkar
extends ColorRect

signal mission_choisie(ordre: String, heros: String)
signal annule

const CATALOGUE: VisualCatalog = preload("res://visuals/visual_catalog.tres")

const DialogueSouverain = preload("res://ui/dialogue/DialogueSouverain.gd")
const PORTRAIT_ECOUTE: Texture2D = preload("res://ui/dialogue/portraits/solkar-ecoute.tres")
const PORTRAIT_REACTION: Texture2D = preload("res://ui/dialogue/portraits/solkar-reaction.tres")

const REPLIQUES: Array[String] = [
	"Maréchal, vous arrivez juste à temps. J’allais demander à nos marchands combien ils comptaient payer pour une route en flammes.",
	"Les dernières caravanes sont rentrées. Idriss a reconnu les mêmes signes sur les pierres du palais et sur le seuil de la brèche.",
	"Tenez une vague. Choisissez votre recrue. Elle peut combattre sur la route ou rester au palais pendant que vos tours défendent Solkar."
]

var _index_replique: int = 0
var _heros: String = "zahir"

@onready var _dialogue: DialogueSouverain = %DialogueSouverain
@onready var _precedent: Button = %Precedent
@onready var _suivant: Button = %Suivant
@onready var _choix_heros: HBoxContainer = %ChoixHeros
@onready var _palais: Button = %Palais


func _ready() -> void:
	HabillageBataille.charger()
	Sound.music("menu")
	_precedent.pressed.connect(_revenir)
	_suivant.pressed.connect(_avancer)
	_illustrer_recrues()
	_palais.pressed.connect(_lancer_mission.bind("RESTER_AU_PALAIS"))
	%Quitter.pressed.connect(annule.emit)
	_afficher_replique()
	_suivant.grab_focus()


func _unhandled_input(evenement: InputEvent) -> void:
	if evenement.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		annule.emit()


func _revenir() -> void:
	if _index_replique == 0:
		return
	_index_replique -= 1
	_afficher_replique()


func _avancer() -> void:
	if _index_replique == REPLIQUES.size() - 1:
		_lancer_mission("DEPLOYER")
		return
	_index_replique += 1
	_afficher_replique()


func _afficher_replique() -> void:
	var portrait: Texture2D = PORTRAIT_ECOUTE if _index_replique == 0 else PORTRAIT_REACTION
	_dialogue.afficher_replique("Kaïran al-Sahir", REPLIQUES[_index_replique], portrait)
	if _index_replique == 0 and _precedent.has_focus():
		_suivant.grab_focus()
	_precedent.disabled = _index_replique == 0
	var choisir_ordre: bool = _index_replique == REPLIQUES.size() - 1
	%SelectionHeros.visible = choisir_ordre
	_palais.visible = choisir_ordre
	_suivant.text = "Suivant"
	if choisir_ordre:
		_actualiser_ordre(_heros)


func _illustrer_recrues() -> void:
	var groupe: ButtonGroup = ButtonGroup.new()
	for id: String in NomsHeros.SOLKAR:
		var carte: Button = Button.new()
		carte.theme_type_variation = &"CommandeBataille"
		carte.custom_minimum_size = Vector2(102, 72)
		carte.toggle_mode = true
		carte.button_group = groupe
		carte.button_pressed = id == _heros
		carte.pressed.connect(_actualiser_ordre.bind(id))
		carte.accessibility_name = NomsHeros.libelle(id)
		_choix_heros.add_child(carte)

		var contenu: VBoxContainer = VBoxContainer.new()
		contenu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contenu.alignment = BoxContainer.ALIGNMENT_CENTER
		contenu.add_theme_constant_override("separation", 0)
		carte.add_child(contenu)
		contenu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE)

		var portrait: TextureRect = TextureRect.new()
		portrait.custom_minimum_size = Vector2(0, 47)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var poses: SpriteFrames = CATALOGUE.heros.get(id)
		if poses != null:
			portrait.texture = poses.get_frame_texture(&"repos", 0)
		contenu.add_child(portrait)

		var nom: Label = Label.new()
		nom.text = NomsHeros.libelle(id)
		nom.theme_type_variation = &"TitreBataille"
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		contenu.add_child(nom)


func _actualiser_ordre(heros: String) -> void:
	_heros = heros
	_suivant.text = "Déployer %s" % NomsHeros.libelle(heros)


func _lancer_mission(ordre: String) -> void:
	mission_choisie.emit(ordre, _heros)
