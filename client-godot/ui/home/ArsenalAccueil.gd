class_name ArsenalAccueil
extends VBoxContainer
## Consultation seule. Les niveaux, prix et prérequis viennent du catalogue
## serveur, les illustrations et les noms de l’arsenal du web.

const VISUELS: VisualCatalog = preload("res://visuals/visual_catalog.tres")
## Mesure de la maquette : un centième de la largeur de l’image.
var unite: float = 4.0

var _atlas: Fortifications = Fortifications.new()
var _defenses: HFlowContainer
var _niveaux: GridContainer
var _saisons: HFlowContainer
var _role: Label
var _etat: Label
var _reessayer: Button
var _boutons_defense: Dictionary[String, Button] = {}
var _defense: TowerSpecDto
var _saison: String = "spring"
var _mouvements: bool


func _ready() -> void:
	_mouvements = not AnimationAccueil.mouvement_reduit()
	_etat = _libelle(self, "", &"DetailsBataille")
	_reessayer = Button.new()
	_reessayer.text = "Recharger l’arsenal"
	_reessayer.theme_type_variation = &"BoutonDiscret"
	_reessayer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reessayer.pressed.connect(charger)
	_reessayer.hide()
	add_child(_reessayer)

	_defenses = _rangee()
	_role = _libelle(self, "", &"DetailsBataille")
	_role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_niveaux = GridContainer.new()
	resized.connect(_disposer_niveaux)
	add_child(_niveaux)
	_saisons = _rangee()


## Trois niveaux côte à côte, ou l’un sous l’autre sur un écran en hauteur.
func _disposer_niveaux() -> void:
	var ecran: Vector2 = get_viewport_rect().size
	_niveaux.columns = 3 if ecran.x > ecran.y else 1


func charger() -> void:
	_reessayer.hide()
	_etat.text = "Ouverture de l’arsenal…"
	_etat.show()
	var resultat: ApiResult = await Api.get_tower_catalog()
	if not is_inside_tree():
		return
	var defenses: Array[TowerSpecDto] = TowerSpecDto.list_from(resultat.data)
	if not resultat.ok or defenses.is_empty():
		_signaler(resultat.error if not resultat.ok else "Catalogue des défenses illisible.")
		return

	var resultat_cartes: ApiResult = await Api.list_maps()
	if not is_inside_tree():
		return
	var cartes: Array = DtoParse.array(resultat_cartes.data)
	if not resultat_cartes.ok or cartes.is_empty():
		_signaler(resultat_cartes.error if not resultat_cartes.ok else "Aucun terrain disponible.")
		return
	presenter(defenses, cartes)


func presenter(defenses: Array[TowerSpecDto], cartes: Array) -> void:
	_reessayer.hide()
	_etat.hide()
	if not _saison in cartes:
		_saison = str(cartes.front())

	var groupe_defenses: ButtonGroup = ButtonGroup.new()
	for defense: TowerSpecDto in defenses:
		var bouton: Button = _choix(_defenses, groupe_defenses, TowerNames.label(defense.type))
		bouton.expand_icon = true
		bouton.add_theme_constant_override("icon_max_width", roundi(3.0 * unite))
		bouton.pressed.connect(_selectionner_defense.bind(defense))
		_boutons_defense[defense.type] = bouton
		if _defense == null or defense.type == "ARCHER":
			_defense = defense
	_boutons_defense[_defense.type].button_pressed = true

	var groupe_saisons: ButtonGroup = ButtonGroup.new()
	for carte: Variant in cartes:
		if carte is String:
			var bouton: Button = _choix(_saisons, groupe_saisons, MapNames.SAISONS.get(carte, MapNames.label(carte)))
			bouton.button_pressed = carte == _saison
			bouton.pressed.connect(_selectionner_saison.bind(carte))
	_selectionner_saison(_saison)


func _selectionner_defense(defense: TowerSpecDto) -> void:
	_defense = defense
	_afficher_defense()


func _selectionner_saison(carte: String) -> void:
	_saison = carte
	_atlas.charger(VISUELS.fortifications, VISUELS.saisons.get(carte, "desert"))
	for type: String in _boutons_defense:
		var bouton: Button = _boutons_defense[type]
		var ligne: int = _atlas.ligne(type, 1)
		bouton.icon = VISUELS.tower(type).base_texture()
		if ligne >= 0:
			var icone: AtlasTexture = AtlasTexture.new()
			icone.atlas = _atlas.texture
			icone.region = _atlas.cadre(ligne, 0)
			bouton.icon = icone
	_afficher_defense()


func _afficher_defense() -> void:
	for enfant: Node in _niveaux.get_children():
		_niveaux.remove_child(enfant)
		enfant.queue_free()
	var mur: bool = _defense.type == "WALL"
	_saisons.visible = not mur
	_niveaux.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if mur else Control.SIZE_FILL
	_role.text = TowerNames.role(_defense.type)
	if _defense.unlock_wave > 0:
		_role.text += " Déblocage à la vague %d." % _defense.unlock_wave
	if _defense.levels.is_empty():
		_role.text += " Aucun niveau disponible."
		return
	var nombre: int = 1 if mur else _defense.levels.size()
	for index: int in nombre:
		var prix: int = _defense.cost if index == 0 else _defense.levels[index - 1].upgrade_cost
		_ajouter_niveau(_defense.levels[index], prix, mur)


func _ajouter_niveau(niveau: TowerSpecDto.Level, prix: int, mur: bool) -> void:
	var panneau: PanelContainer = PanelContainer.new()
	panneau.theme_type_variation = &"PanneauArsenal"
	panneau.custom_minimum_size.x = 19.0 * unite
	panneau.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_niveaux.add_child(panneau)
	var fiche: VBoxContainer = VBoxContainer.new()
	fiche.add_theme_constant_override("separation", roundi(0.3 * unite))
	panneau.add_child(fiche)
	_ligne(fiche, "%d murs maximum" % _defense.max_count if mur else "Niveau %d" % niveau.level, "%d or" % prix, &"Rubrique")

	var illustration: VignetteDuche = VignetteDuche.new()
	illustration.carte = _saison
	illustration.ombre = 0.4
	illustration.custom_minimum_size.y = 8.0 * unite
	illustration.adapter(unite)
	fiche.add_child(illustration)
	var portrait: PortraitTour = PortraitTour.new()
	portrait.atlas = _atlas
	portrait.type = _defense.type
	portrait.niveau = niveau.level
	portrait.repli = VISUELS.tower(_defense.type).base_texture()
	portrait.grand = true
	portrait.anime = _mouvements and not mur
	illustration.add_child(portrait)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var titre: Label = _libelle(fiche, TowerNames.niveau(_defense.type, niveau.level), &"TitreBataille")
	titre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titre.custom_minimum_size.y = 2.4 * unite
	var sommet: TowerSpecDto.Level = _defense.levels.back()
	if not mur:
		_mesure(fiche, "Dégâts", str(niveau.damage), float(niveau.damage) / maxf(sommet.damage, 1.0))
		_mesure(fiche, "Portée", Nombres.francais(niveau.range_cells), niveau.range_cells / maxf(sommet.range_cells, 1.0))
	_mesure(fiche, "PV", str(niveau.max_hp), float(niveau.max_hp) / maxf(sommet.max_hp, 1.0))


## La barre compare le niveau au dernier de la même défense.
func _mesure(parent: Control, nom: String, valeur: String, part: float) -> void:
	var ligne: HBoxContainer = HBoxContainer.new()
	ligne.add_theme_constant_override("separation", roundi(0.9 * unite))
	parent.add_child(ligne)
	var titre: Label = _libelle(ligne, nom, &"DetailsBataille")
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	titre.custom_minimum_size.x = 5.0 * unite
	var barre: ProgressBar = ProgressBar.new()
	barre.theme_type_variation = &"MesureArsenal"
	barre.show_percentage = false
	barre.max_value = 1.0
	barre.step = 0.01
	barre.value = part
	barre.custom_minimum_size.y = 0.5 * unite
	barre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ligne.add_child(barre)
	var chiffre: Label = _libelle(ligne, valeur, &"DetailsBataille")
	chiffre.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	chiffre.custom_minimum_size.x = 3.4 * unite


func _signaler(message: String) -> void:
	# Une réponse tardive ne doit pas recouvrir un catalogue déjà affiché.
	if _defense != null:
		return
	_etat.text = message
	_reessayer.show()


func _rangee() -> HFlowContainer:
	var rangee: HFlowContainer = HFlowContainer.new()
	rangee.alignment = FlowContainer.ALIGNMENT_CENTER
	add_child(rangee)
	return rangee


func _choix(parent: Control, groupe: ButtonGroup, texte: String) -> Button:
	var bouton: Button = Button.new()
	bouton.text = texte
	bouton.theme_type_variation = &"CommandeBataille"
	bouton.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bouton.custom_minimum_size.y = 3.2 * unite
	bouton.toggle_mode = true
	bouton.button_group = groupe
	parent.add_child(bouton)
	return bouton


func _libelle(parent: Control, texte: String, style: StringName) -> Label:
	var etiquette: Label = Label.new()
	etiquette.text = texte
	etiquette.theme_type_variation = style
	etiquette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(etiquette)
	return etiquette


func _ligne(parent: Control, nom: String, valeur: String, style: StringName) -> void:
	var ligne: HBoxContainer = HBoxContainer.new()
	parent.add_child(ligne)
	var titre: Label = _libelle(ligne, nom, style)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_libelle(ligne, valeur, style)
