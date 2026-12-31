class_name BilanSolo
extends ColorRect
## Écrans de survie issus de frontend-web/app/game/page.tsx.

signal renfort_choisi(type: String)
signal relecture_demandee
signal nouvelle_partie
signal classement_demande

## Correspondance visuelle de RewardIcon.tsx. Les options viennent du serveur.
@export var reliques: Dictionary[String, String] = {}
@export_file("*.png") var relique_par_defaut: String
@export_file("*.png") var icone_trophee: String
@export_file("*.png") var icone_defaite: String
@export_file("*.png") var icone_record: String
@export_file("*.svg") var filigrane: String
@export_file("*.png") var bouton_dore: String

var _etat: GameStateDto
var _occupe: bool = false

@onready var _defaite: VBoxContainer = %Defaite
@onready var _renforts: VBoxContainer = %Renforts
@onready var _options: VBoxContainer = %Options
@onready var _erreur: Label = %Erreur
@onready var _relire: Button = %Relire
@onready var _nouvelle: Button = %NouvellePartie
@onready var _classement: Button = %Classement
@onready var _defilement: ScrollContainer = %Defilement
@onready var _contenu: MarginContainer = %Marges


func _ready() -> void:
	_relire.pressed.connect(func() -> void: relecture_demandee.emit())
	_nouvelle.pressed.connect(func() -> void: nouvelle_partie.emit())
	_classement.pressed.connect(func() -> void: classement_demande.emit())
	HabillageBataille.habiller_bilan(filigrane, bouton_dore)
	_classement.icon = TextureCache.icone_cour(TextureCache.get_texture(icone_trophee), 3)
	%Trophee.texture = _classement.icon
	%ChateauTombe.texture = TextureCache.get_texture(icone_defaite)
	%Etoile.texture = TextureCache.get_texture(icone_record)
	resized.connect(_adapter_fenetre)
	_contenu.minimum_size_changed.connect(_adapter_fenetre)


func presenter(etat: GameStateDto, record: int) -> void:
	if _etat == etat:
		return
	_etat = etat
	var perdu: bool = etat != null and etat.status == "DEFEAT"
	var choix: bool = etat != null and not etat.is_over() and etat.awaiting_bonus_choice
	if not perdu and not choix:
		hide()
		return
	_erreur.hide()
	_relire.hide()
	_defaite.visible = perdu
	_renforts.visible = choix
	color.a = 0.75 if perdu else 0.7
	if perdu:
		%VagueAtteinte.text = "Tu as tenu jusqu’à la vague %d." % etat.wave_number
		%Record.text = "Meilleure vague : %d" % record
	else:
		%VagueRepoussee.text = "Vague %d repoussée" % etat.wave_number
		_remplir_options(etat.available_bonuses)
		if etat.available_bonuses.is_empty():
			afficher_erreur("Choix de renforts incomplet.", true)
	_actualiser_boutons()
	show()
	_defilement.scroll_vertical = 0
	_adapter_fenetre()


func _remplir_options(options: Array[BonusOptionDto]) -> void:
	for enfant: Node in _options.get_children():
		_options.remove_child(enfant)
		enfant.queue_free()
	for option: BonusOptionDto in options:
		var carte: Button = Button.new()
		carte.theme_type_variation = &"CarteRenfort"
		carte.accessibility_name = option.label
		carte.tooltip_text = option.description
		carte.pressed.connect(func() -> void: renfort_choisi.emit(option.type))
		_options.add_child(carte)

		var corps: HBoxContainer = HBoxContainer.new()
		corps.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		corps.theme_type_variation = &"LigneRenfort"
		carte.add_child(corps)
		corps.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		corps.offset_left = 12
		corps.offset_top = 12
		corps.offset_right = -12
		corps.offset_bottom = -12
		var relique: TextureRect = TextureRect.new()
		var illustration: String = reliques.get(option.type, relique_par_defaut)
		relique.texture = TextureCache.get_texture(illustration)
		relique.custom_minimum_size = Vector2(48, 48)
		relique.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		relique.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		corps.add_child(relique)
		var textes: VBoxContainer = VBoxContainer.new()
		textes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		textes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		corps.add_child(textes)
		var titre: Label = Label.new()
		titre.text = option.label
		titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		titre.theme_type_variation = &"TexteBilan"
		textes.add_child(titre)
		var description: Label = Label.new()
		description.text = option.description
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.theme_type_variation = &"DescriptionRenfort"
		textes.add_child(description)
		corps.minimum_size_changed.connect(
			func() -> void: carte.custom_minimum_size.y = corps.get_combined_minimum_size().y + 24)
		carte.custom_minimum_size.y = 72


func afficher_erreur(message: String, relire: bool) -> void:
	_erreur.text = message
	_erreur.visible = not message.is_empty()
	_relire.visible = relire
	_actualiser_boutons()


func occuper(occupe: bool) -> void:
	_occupe = occupe
	_actualiser_boutons()


func _actualiser_boutons() -> void:
	_nouvelle.disabled = _occupe
	_classement.disabled = _occupe
	_relire.disabled = _occupe
	for enfant: Node in _options.get_children():
		(enfant as Button).disabled = _occupe or _relire.visible


func cadrer_focus() -> void:
	if not visible or _occupe or focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED:
		return
	var focus: BaseButton = get_viewport().gui_get_focus_owner() as BaseButton
	if focus != null and is_ancestor_of(focus) and not focus.disabled:
		return
	if _defaite.visible:
		_nouvelle.grab_focus()
	elif _relire.visible:
		_relire.grab_focus()
	elif _options.get_child_count() > 0:
		(_options.get_child(0) as Button).grab_focus()


func _adapter_fenetre() -> void:
	var largeur: float = 400 if _defaite.visible else 480
	var hauteur: float = _contenu.get_combined_minimum_size().y
	_defilement.custom_minimum_size = Vector2(minf(largeur, size.x * 0.92), minf(hauteur, size.y * 0.92))
