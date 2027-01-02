class_name BestiaireAccueil
extends VBoxContainer
## Les textes et les quatre variantes du Gardien sont repris du manifeste
## de présentation exporté par le web, comme dans le bestiaire de bataille.

const VISUELS: VisualCatalog = preload("res://visuals/visual_catalog.tres")

## Mesure de la maquette : un centième de la largeur de l’image.
var unite: float = 4.0

var _carte: String
var _entrees: Dictionary
var _portrait: Hud.EnemyIcon
var _nom: Label
var _description: Label


func presenter(carte: String) -> void:
	_carte = carte
	_entrees = DtoParse.dict(DecorSet.lire_presentation(carte).get("bestiaire"))
	VISUELS.charger_planches()

	_presenter_la_fiche()
	var liste: HFlowContainer = HFlowContainer.new()
	liste.alignment = FlowContainer.ALIGNMENT_CENTER
	add_child(liste)
	var groupe: ButtonGroup = ButtonGroup.new()
	for visuel: EnemyVisual in VISUELS.enemies:
		var type: String = visuel.type
		var fiche: Dictionary = DtoParse.dict(_entrees.get(type))
		var bouton: Button = Button.new()
		bouton.theme_type_variation = &"CommandeBataille"
		bouton.toggle_mode = true
		bouton.button_group = groupe
		bouton.custom_minimum_size = Vector2.ONE * 7.0 * unite
		bouton.tooltip_text = str(fiche.get("title", EnemyNames.label(type)))
		bouton.accessibility_name = bouton.tooltip_text
		liste.add_child(bouton)
		var icone: Hud.EnemyIcon = Hud.EnemyIcon.new()
		icone.visual = VISUELS.combattant(type, "", _carte)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bouton.add_child(icone)
		icone.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		bouton.pressed.connect(_selectionner.bind(type))
		if liste.get_child_count() == 1:
			bouton.button_pressed = true
			_selectionner(type)


## Portrait à gauche et texte à droite : la fiche et la liste tiennent sans défiler.
func _presenter_la_fiche() -> void:
	var fiche: HBoxContainer = HBoxContainer.new()
	fiche.add_theme_constant_override("separation", roundi(2.0 * unite))
	add_child(fiche)
	_portrait = Hud.EnemyIcon.new()
	_portrait.anime = not AnimationAccueil.mouvement_reduit()
	var vignette: VignetteDuche = VignetteDuche.new()
	vignette.carte = _carte
	vignette.ombre = 0.5
	vignette.custom_minimum_size = Vector2(23.0, 17.0) * unite
	vignette.adapter(unite)
	fiche.add_child(vignette)
	_portrait.size = Vector2.ONE * 15.0 * unite
	_portrait.position = (vignette.custom_minimum_size - _portrait.size) * Vector2(0.5, 0.75)
	vignette.add_child(_portrait)

	var textes: VBoxContainer = VBoxContainer.new()
	textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fiche.add_child(textes)
	_nom = Label.new()
	_nom.theme_type_variation = &"TitreAtlas"
	textes.add_child(_nom)
	_description = Label.new()
	_description.theme_type_variation = &"DetailsBataille"
	_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_description.custom_minimum_size.y = 6.0 * unite
	textes.add_child(_description)
	ThemeAccueil.adoucir_textes(fiche)


func _selectionner(type: String) -> void:
	var fiche: Dictionary = DtoParse.dict(_entrees.get(type))
	_nom.text = str(fiche.get("title", EnemyNames.label(type)))
	_description.text = str(fiche.get("body", ""))
	_portrait.visual = VISUELS.combattant(type, "", _carte)
	_portrait.queue_redraw()
