class_name ConseilSolkar
extends ColorRect

signal mission_choisie(ordres: Dictionary, difficulte: String)
signal annule
signal termine

const CATALOGUE: VisualCatalog = preload("res://visuals/visual_catalog.tres")

const DialogueSouverain = preload("res://ui/dialogue/DialogueSouverain.gd")
const PORTRAIT_ECOUTE: Texture2D = preload("res://ui/dialogue/portraits/solkar-ecoute.tres")
const PORTRAIT_REACTION: Texture2D = preload("res://ui/dialogue/portraits/solkar-reaction.tres")

const REPLIQUES: Array[String] = [
	"Mes marchands veulent me louer vingt cavaliers. À ce prix-là, j’espère que les chevaux savent tirer à l’arc.",
	"Je les ai payés. Il reste trois chariots sur la route. Le dernier a perdu une roue.",
	"Les tours couvriront les chariots. Vous, remontez la route. Brisez les deux bornes avant la fin du dixième assaut."
]

## Une liste vide ouvre le conseil avec les trois ordres de départ.
var lignes: Array = []
var titre: String = "Conseil de Solkar"
var _interprete: AnimatedSprite2D
var _entree: Tween
var _silence: bool = false
var _index_replique: int = 0
var _cartes: Dictionary[String, Button] = {}

@onready var _dialogue: DialogueSouverain = %DialogueSouverain
@onready var _precedent: Button = %Precedent
@onready var _suivant: Button = %Suivant
@onready var _choix_heros: HBoxContainer = %ChoixHeros
@onready var _palais: Button = %Palais


func _ready() -> void:
	HabillageBataille.charger()
	$Centrage/Panneau/Contenu/Entete/Titre.text = titre
	_precedent.pressed.connect(_revenir)
	_suivant.pressed.connect(_avancer)
	if lignes.is_empty():
		Sound.music("menu")
		_illustrer_recrues()
		%Facile.toggled.connect(func(facile: bool) -> void:
			%Facile.text = "Difficulté · Facile" if facile else "Difficulté · Normal")
		_palais.pressed.connect(_lancer_mission.bind("RESTER_AU_PALAIS"))
		%Quitter.pressed.connect(annule.emit)
	else:
		%Quitter.text = "Passer"
		%Quitter.pressed.connect(termine.emit)
	_afficher_replique()
	_suivant.grab_focus()


func _unhandled_input(evenement: InputEvent) -> void:
	if evenement.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if lignes.is_empty():
			annule.emit()
		else:
			termine.emit()


func _revenir() -> void:
	if _index_replique == 0:
		return
	_index_replique -= 1
	_afficher_replique()


func _exit_tree() -> void:
	if _silence:
		Sound.silence_narratif(false)


func _avancer() -> void:
	if not lignes.is_empty() and lignes[_index_replique].size() > 2:
		_silence = true
		$Centrage.hide()
		Sound.silence_narratif(true)
		await get_tree().create_timer(float(lignes[_index_replique][2])).timeout
		Sound.silence_narratif(false)
		_silence = false
		$Centrage.show()
		_suivant.grab_focus()
	if not lignes.is_empty() and _index_replique == lignes.size() - 1:
		termine.emit()
		return
	if lignes.is_empty() and _index_replique == REPLIQUES.size() - 1:
		_lancer_mission("DEPLOYER")
		return
	_index_replique += 1
	_afficher_replique()


func _afficher_replique() -> void:
	if _entree != null:
		_entree.kill()
	_dialogue.modulate.a = 0.4
	_entree = create_tween()
	_entree.tween_property(_dialogue, "modulate:a", 1.0, 0.18)
	if not lignes.is_empty():
		var ligne: Array = lignes[_index_replique]
		var nom: String = str(ligne[0])
		_dialogue.afficher_replique(nom, str(ligne[1]), _portrait(nom))
		_animer_interprete(nom)
		_precedent.disabled = _index_replique == 0
		_suivant.text = "Continuer" if _index_replique == lignes.size() - 1 else "Suivant"
		return
	_dialogue.afficher_replique("Kaïran al-Sahir", REPLIQUES[_index_replique], _portrait("Kaïran"))
	if _index_replique == 0 and _precedent.has_focus():
		_suivant.grab_focus()
	_precedent.disabled = _index_replique == 0
	var choisir_ordre: bool = _index_replique == REPLIQUES.size() - 1
	%SelectionHeros.visible = choisir_ordre
	_palais.visible = choisir_ordre
	_suivant.text = "Suivant"
	if choisir_ordre:
		_actualiser_ordre()


func _animer_interprete(nom: String) -> void:
	var cadre := _dialogue.get_node("%Portrait") as TextureRect
	if _interprete == null:
		_interprete = AnimatedSprite2D.new()
		_interprete.position = Vector2(48, 42)
		_interprete.scale = Vector2(1.9, 1.9)
		cadre.add_child(_interprete)
	_interprete.hide()
	var poses: SpriteFrames = CATALOGUE.heros.get(nom.to_lower())
	if poses == null:
		return
	cadre.texture = null
	_interprete.sprite_frames = poses
	_interprete.show()
	_interprete.play(&"repos")


func _portrait(nom: String) -> Texture2D:
	if nom == "Kaïran":
		return PORTRAIT_ECOUTE if _index_replique == 0 else PORTRAIT_REACTION
	if nom in ["Le Briseur", "Le Dragon solaire"]:
		var type := "BRISEUR" if nom == "Le Briseur" else "BOSS_WARLORD"
		var visuel := CATALOGUE.combattant(type, "dragon_solkar", "desert")
		if visuel.texture() == null:
			return null
		var portrait := AtlasTexture.new()
		portrait.atlas = visuel.texture()
		portrait.region = visuel.frame_rect(visuel.walk_frames.x)
		return portrait
	var poses: SpriteFrames = CATALOGUE.heros.get(nom.to_lower())
	if poses == null:
		return null
	return poses.get_frame_texture(&"repos", 0)


func _illustrer_recrues() -> void:
	for id: String in NomsHeros.SOLKAR:
		var carte: Button = Button.new()
		carte.theme_type_variation = &"CommandeBataille"
		carte.custom_minimum_size = Vector2(125, 72)
		carte.toggle_mode = true
		_cartes[id] = carte
		carte.button_pressed = true
		carte.pressed.connect(_actualiser_ordre)
		carte.accessibility_name = NomsHeros.libelle(id)
		_choix_heros.add_child(carte)

		var contenu: VBoxContainer = VBoxContainer.new()
		contenu.name = "Contenu"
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
		nom.name = "Nom"
		nom.text = NomsHeros.libelle(id)
		nom.theme_type_variation = &"TitreBataille"
		nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		contenu.add_child(nom)


func _actualiser_ordre() -> void:
	for id: String in _cartes:
		var carte: Button = _cartes[id]
		var nom: Label = carte.get_node("Contenu/Nom") as Label
		var poste: String = "Route" if carte.button_pressed else "Palais"
		nom.text = "%s · %s" % [NomsHeros.libelle(id), poste]
		carte.accessibility_name = nom.text
	_suivant.text = "Préparer"


func _lancer_mission(ordre: String) -> void:
	var ordres: Dictionary = {}
	for id: String in _cartes:
		ordres[id] = ordre if _cartes[id].button_pressed else "RESTER_AU_PALAIS"
	mission_choisie.emit(ordres, "FACILE" if %Facile.button_pressed else "NORMAL")
