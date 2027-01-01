class_name AtelierTour
extends ScrollContainer
## Atelier d'une tour posée (TowerWorkshop) : caractéristiques, amélioration et
## priorité de tir. Il affiche les valeurs du serveur et émet des intentions.
## Les boutons restent en place entre deux états pour garder le focus.

signal ferme
signal amelioration_demandee
signal priorite_demandee(mode: String)

const PRIORITES: Array[Dictionary] = [
	{"mode": "CLOSEST", "titre": "Proche", "icone": preload("res://game/hud/solo/icones/cible.svg"),
		"conseil": "Vise l’ennemi le plus proche de la tour."},
	{"mode": "FIRST", "titre": "Avancé", "icone": preload("res://game/hud/solo/icones/avance.svg"),
		"conseil": "Intercepte l’ennemi le plus près du château."},
	{"mode": "STRONGEST", "titre": "Solide", "icone": preload("res://game/hud/solo/icones/solide.svg"),
		"conseil": "Vise la cible qui a le plus de points de vie."},
]
const STATISTIQUES: Array[Dictionary] = [
	{"nom": "Dégâts", "icone": preload("res://game/hud/solo/icones/degats.svg")},
	{"nom": "Portée", "icone": preload("res://game/hud/solo/icones/cible.svg")},
	{"nom": "Solidité", "icone": preload("res://game/hud/solo/icones/solidite.svg")},
]
const FLECHE: Texture2D = preload("res://game/hud/solo/icones/ameliorer.svg")
const CROIX: Texture2D = preload("res://game/hud/solo/icones/fermer.svg")
const COTE_FERMER: float = 26
## Débord du bouton dans la marge du cadre.
const DEBORD_FERMER: float = 6
const CORPS_MINIMAL: int = 7
const COTE_FLECHE: float = 18.0
const ECART_FLECHE: float = 6.0
const TEINTE_ICONE: Color = Color("d7be82")
const PORTEE_FUTURE: Color = Color("7ef8da")

var _mesures: MesuresSolo
var _atlas: Fortifications
var _visuels: VisualCatalog
var _tour: TowerDto
var _modele: TowerSpecDto
## Niveau regardé dans la vitrine, sans effet sur la tour.
var _apercu: int = 0
var _penalite: float = 0
## Une amélioration possible étend la portée, dessinée en pointillés sur le plateau.
var _portee_augmente: bool = false
var _amelioration_en_cours: bool = false
## Textes entiers, avant leur répartition en lignes.
var _libelle_bouton: String = ""
var _libelle_surtitre: String = ""
var _mise_en_lignes: bool = false

var _vitrine: VitrineTour = VitrineTour.new()
var _surtitre: Label
var _nom: Label
var _niveaux: HBoxContainer = HBoxContainer.new()
var _entetes: Array[Label] = []
var _valeurs: Array[Label] = []
var _valeurs_suivantes: Array[Label] = []
var _pv: Label
var _brume: Label
var _berge: Label
var _legende_portee: HBoxContainer = HBoxContainer.new()
var _ameliorer: Button = Button.new()
var _maximum: Label
var _avis: Label
var _manque: Label
var _priorites: Array[Button] = []
var _conseil: Label


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var cadre: PanelContainer = PanelContainer.new()
	cadre.theme_type_variation = &"AtelierCadre"
	cadre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(cadre)
	var fiche: VBoxContainer = _colonne(cadre, &"AtelierColonne")
	_construire_entete(fiche)
	_construire_statistiques(fiche)
	_construire_amelioration(fiche)
	_construire_priorites(fiche)
	_construire_fermeture(cadre)


func preparer(atlas: Fortifications, visuels: VisualCatalog) -> void:
	_atlas = atlas
	_visuels = visuels


func adapter(mesures: MesuresSolo) -> void:
	_mesures = mesures
	_vitrine.custom_minimum_size = Vector2(mesures.atelier_portrait, mesures.atelier_vitrine)
	_conseil.visible = mesures.atelier_conseil_visible
	_montrer_legende()


## `penalite` : portée perdue dans la brume. `berge` : avertissement de crue, ou vide.
func presenter(tour: TowerDto, modele: TowerSpecDto, penalite: float, berge: String) -> void:
	var autre_tour: bool = _tour == null or _tour.id != tour.id or _tour.level != tour.level
	_tour = tour
	_modele = modele
	_penalite = penalite
	if autre_tour:
		_construire_niveaux()
		_regarder(tour.level)
		scroll_vertical = 0
	_montrer_statistiques()
	_brume.visible = penalite > 0
	_brume.text = "Brume comprise · −%s de portée" % Nombres.francais(penalite)
	_berge.visible = not berge.is_empty()
	_berge.text = berge
	_montrer_priorite()


## `combat` : réglages suspendus pendant la vague. `occupe` : une demande est partie.
func actualiser(or_disponible: int, combat: bool, occupe: bool) -> void:
	if _tour == null:
		return
	_amelioration_en_cours = _amelioration_en_cours and occupe
	var suivant: TowerSpecDto.Level = _niveau_suivant()
	var cout: int = _modele.level(_tour.level).upgrade_cost
	var manque: int = cout - or_disponible
	_ameliorer.visible = suivant != null
	_maximum.visible = suivant == null
	# L'espace insécable évite de laisser « or » seul sur la deuxième ligne.
	_libelle_bouton = "%s · %d\u00a0or" % ["En cours…" if _amelioration_en_cours else "Améliorer", cout]
	_ajuster_bouton()
	_ameliorer.disabled = combat or occupe or manque > 0
	_avis.visible = combat
	_manque.visible = suivant != null and manque > 0 and not combat
	_manque.text = "Manque %d or" % manque
	_portee_augmente = suivant != null and not combat \
		and suivant.range_cells > _modele.level(_tour.level).range_cells
	_montrer_legende()
	_pv.text = "%d / %d" % [_tour.hp, _tour.max_hp]
	for bouton: Button in _priorites:
		bouton.disabled = combat or occupe


func _montrer_legende() -> void:
	_legende_portee.visible = _portee_augmente and (_mesures == null or _mesures.atelier_legende_visible)


func _construire_entete(fiche: VBoxContainer) -> void:
	var entete: HBoxContainer = HBoxContainer.new()
	entete.theme_type_variation = &"AtelierEntete"
	fiche.add_child(entete)
	entete.add_child(_vitrine)
	var identite: VBoxContainer = _colonne(entete, &"AtelierIdentite")
	identite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_surtitre = _paragraphe(identite, &"AtelierSurtitre")
	_nom = _paragraphe(identite, &"AtelierNom")
	_niveaux.theme_type_variation = &"HudRangeeSerree"
	identite.add_child(_niveaux)
	_surtitre.resized.connect(_ajuster_surtitre)
	_nom.resized.connect(_ajuster_nom)


func _construire_statistiques(fiche: VBoxContainer) -> void:
	var cadre: PanelContainer = PanelContainer.new()
	cadre.theme_type_variation = &"AtelierFilet"
	fiche.add_child(cadre)
	var grille: GridContainer = GridContainer.new()
	grille.theme_type_variation = &"AtelierGrille"
	grille.columns = 3
	cadre.add_child(grille)
	var rubrique: Label = _texte(grille, "CARACTÉRISTIQUES", &"AtelierRubrique")
	rubrique.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# La rubrique laisse la place aux valeurs, puis réduit son corps au lieu d'élargir le panneau.
	rubrique.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rubrique.resized.connect(func() -> void: _tenir(rubrique, rubrique.text, rubrique.size.x))
	for colonne: int in 2:
		_entetes.append(_valeur(grille, &"AtelierRubrique"))
	for statistique: Dictionary in STATISTIQUES:
		var ligne: HBoxContainer = HBoxContainer.new()
		ligne.theme_type_variation = &"AtelierLigne"
		grille.add_child(ligne)
		ligne.add_child(_icone(statistique["icone"]))
		_texte(ligne, statistique["nom"], &"AtelierTexte")
		_valeurs.append(_valeur(grille, &"AtelierValeur"))
		_valeurs_suivantes.append(_valeur(grille, &"AtelierValeurSuivante"))
	var vie: HBoxContainer = HBoxContainer.new()
	fiche.add_child(vie)
	_texte(vie, "PV actuels", &"AtelierVie").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pv = _texte(vie, "", &"AtelierVieValeur")


func _construire_amelioration(fiche: VBoxContainer) -> void:
	_brume = _paragraphe(fiche, &"AtelierNote")
	_berge = _paragraphe(fiche, &"AtelierNote")
	_legende_portee.theme_type_variation = &"AtelierLigne"
	fiche.add_child(_legende_portee)
	var pointilles: Control = Control.new()
	pointilles.custom_minimum_size = Vector2(22, 2)
	pointilles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pointilles.draw.connect(func() -> void:
		for trait_court: int in 3:
			pointilles.draw_rect(Rect2(trait_court * 8, 0, 6, 2), PORTEE_FUTURE))
	_legende_portee.add_child(pointilles)
	var legende: Label = _paragraphe(_legende_portee, &"AtelierNote")
	legende.text = "Portée après amélioration"
	legende.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ameliorer.theme_type_variation = &"AtelierAmeliorer"
	_ameliorer.draw.connect(_dessiner_fleche)
	_ameliorer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ameliorer.resized.connect(_ajuster_bouton)
	_ameliorer.pressed.connect(_demander_amelioration)
	fiche.add_child(_ameliorer)
	_maximum = _paragraphe(fiche, &"AtelierMaximum")
	_maximum.text = "Niveau maximum"
	_maximum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avis = _paragraphe(fiche, &"AtelierNote")
	_avis.text = "Réglages disponibles entre les vagues."
	_manque = _paragraphe(fiche, &"AtelierManque")
	_manque.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _construire_priorites(fiche: VBoxContainer) -> void:
	var groupe: VBoxContainer = _colonne(fiche, &"AtelierPriorites")
	_texte(groupe, "Priorité de tir", &"AtelierLegende")
	var rangee: HBoxContainer = HBoxContainer.new()
	rangee.theme_type_variation = &"HudRangeeSerree"
	groupe.add_child(rangee)
	for priorite: Dictionary in PRIORITES:
		var bouton: Button = Button.new()
		bouton.theme_type_variation = &"AtelierPriorite"
		bouton.toggle_mode = true
		bouton.text = priorite["titre"]
		bouton.icon = priorite["icone"]
		bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bouton.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		bouton.tooltip_text = priorite["conseil"]
		bouton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bouton.custom_minimum_size.x = 1
		bouton.clip_text = true
		bouton.pressed.connect(_demander_priorite.bind(str(priorite["mode"])))
		rangee.add_child(bouton)
		_priorites.append(bouton)
	_conseil = _paragraphe(groupe, &"AtelierNote")


## Posée sur le coin du cadre, au-dessus de la fiche.
func _construire_fermeture(cadre: PanelContainer) -> void:
	var calque: Control = Control.new()
	calque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(calque)
	var bouton: Button = Button.new()
	bouton.theme_type_variation = &"AtelierFermer"
	bouton.icon = CROIX
	bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bouton.tooltip_text = "Fermer"
	bouton.accessibility_name = "Fermer"
	calque.add_child(bouton)
	bouton.anchor_left = 1
	bouton.anchor_right = 1
	bouton.offset_left = DEBORD_FERMER - COTE_FERMER
	bouton.offset_right = DEBORD_FERMER
	bouton.offset_top = -DEBORD_FERMER
	bouton.offset_bottom = COTE_FERMER - DEBORD_FERMER
	bouton.pressed.connect(ferme.emit)


func _construire_niveaux() -> void:
	for ancien: Node in _niveaux.get_children():
		_niveaux.remove_child(ancien)
		ancien.queue_free()
	for niveau: TowerSpecDto.Level in _modele.levels:
		var bouton: Button = Button.new()
		bouton.theme_type_variation = &"AtelierNiveauConstruit" if niveau.level <= _tour.level else &"AtelierNiveau"
		bouton.toggle_mode = true
		bouton.custom_minimum_size = Vector2(28, 42)
		bouton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bouton.tooltip_text = "Voir le niveau %d" % niveau.level
		bouton.accessibility_name = bouton.tooltip_text
		bouton.pressed.connect(_regarder.bind(niveau.level))
		_niveaux.add_child(bouton)
		var portrait: PortraitTour = PortraitTour.new()
		_illustrer(portrait, niveau.level)
		portrait.grand = true
		portrait.remplissage = 1.0
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bouton.add_child(portrait)
		portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		var rang: Label = _texte(bouton, str(niveau.level), &"AtelierRang")
		rang.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		rang.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		rang.grow_vertical = Control.GROW_DIRECTION_BEGIN
		rang.offset_right = 2
		rang.offset_bottom = 3


func _illustrer(portrait: PortraitTour, niveau: int) -> void:
	portrait.atlas = _atlas
	portrait.type = _tour.type
	portrait.niveau = niveau
	portrait.repli = _visuels.tower(_tour.type).base_texture()
	portrait.queue_redraw()


func _regarder(niveau: int) -> void:
	_apercu = niveau
	_illustrer(_vitrine.portrait, niveau)
	var origine: String = TowerNames.label(_tour.type) if niveau == _tour.level else "Aperçu"
	_libelle_surtitre = ("%s · Niv.\u00a0%d" % [origine, niveau]).to_upper()
	_ajuster_surtitre()
	_ajuster_nom()
	for bouton: Button in _niveaux.get_children():
		bouton.set_pressed_no_signal(bouton.get_index() + 1 == niveau)


func _ajuster_surtitre() -> void:
	# La croix mord sur le coin de la fiche, à la hauteur du surtitre des noms longs.
	_tenir(_surtitre, _libelle_surtitre, _surtitre.size.x - COTE_FERMER + DEBORD_FERMER - 2)


func _ajuster_nom() -> void:
	if _tour != null:
		_tenir(_nom, TowerNames.niveau(_tour.type, _apercu), _nom.size.x)


func _ajuster_bouton() -> void:
	_tenir(_ameliorer, _libelle_bouton, _ameliorer.size.x - _ameliorer.get_theme_stylebox(&"normal").get_minimum_size().x)


## Répartit le texte en lignes entières, et réduit son corps si un mot seul ne tient pas.
## Godot couperait ce mot en deux. L'export web, sans données de langue, coupe aussi aux
## espaces insécables : les lignes sont donc décidées ici.
func _tenir(element: Control, libelle: String, largeur: float) -> void:
	if libelle.is_empty() or _mise_en_lignes:
		return
	# Changer le corps ou le texte redimensionne aussitôt l'élément, et rappellerait cette fonction.
	_mise_en_lignes = true
	element.remove_theme_font_size_override(&"font_size")
	var corps: int = element.get_theme_font_size(&"font_size")
	var mots: PackedStringArray = libelle.split(" ")
	# Avant la première mise en page, la place est inconnue : texte entier, corps normal.
	if largeur <= 0:
		largeur = INF
	while corps > CORPS_MINIMAL and _plus_large(element, mots, corps) > largeur:
		corps -= 1
	var lignes: PackedStringArray = PackedStringArray([mots[0]])
	for mot: String in mots.slice(1):
		var suite: String = "%s %s" % [lignes[-1], mot]
		if _largeur_texte(element, suite, corps) <= largeur:
			lignes[-1] = suite
		else:
			lignes.append(mot)
	element.add_theme_font_size_override(&"font_size", corps)
	element.set(&"text", "\n".join(lignes))
	_mise_en_lignes = false


func _plus_large(element: Control, mots: PackedStringArray, corps: int) -> float:
	var largeur: float = 0
	for mot: String in mots:
		largeur = maxf(largeur, _largeur_texte(element, mot, corps))
	return largeur


## Arrondi au pixel supérieur, comme la mise en page de Godot.
func _largeur_texte(element: Control, texte: String, corps: int) -> float:
	return ceilf(element.get_theme_font(&"font").get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, corps).x)


func _montrer_statistiques() -> void:
	var actuel: TowerSpecDto.Level = _modele.level(_tour.level)
	var suivant: TowerSpecDto.Level = _niveau_suivant()
	_entetes[0].text = "NIV. %d" % _tour.level
	_entetes[1].text = "NIV. %d" % (_tour.level + 1)
	_remplir(_valeurs, actuel)
	if suivant != null:
		_remplir(_valeurs_suivantes, suivant)
	for colonne_suivante: Label in [_entetes[1]] + _valeurs_suivantes:
		colonne_suivante.visible = suivant != null
	(_valeurs[0].get_parent() as GridContainer).columns = 3 if suivant != null else 2


## Nul au dernier niveau du catalogue.
func _niveau_suivant() -> TowerSpecDto.Level:
	return _modele.level(_tour.level + 1) if _tour.level < _modele.levels.size() else null


func _remplir(cases: Array[Label], niveau: TowerSpecDto.Level) -> void:
	cases[0].text = str(niveau.damage)
	cases[1].text = Nombres.francais(niveau.range_cells - _penalite)
	cases[2].text = str(niveau.max_hp)


func _demander_amelioration() -> void:
	_amelioration_en_cours = true
	amelioration_demandee.emit()


## Le bouton choisi suit la tour du serveur, pas l'appui.
func _demander_priorite(mode: String) -> void:
	_montrer_priorite()
	priorite_demandee.emit(mode)


func _montrer_priorite() -> void:
	for rang: int in PRIORITES.size():
		var choisie: bool = PRIORITES[rang]["mode"] == _tour.targeting_mode
		_priorites[rang].set_pressed_no_signal(choisie)
		# Button oublie l'état enfoncé quand il est hors service : le choix reste lisible en combat.
		_priorites[rang].theme_type_variation = &"AtelierPrioriteChoisie" if choisie else &"AtelierPriorite"
		if choisie:
			_conseil.text = PRIORITES[rang]["conseil"]
	if _tour.type == "BALLISTA":
		_conseil.text += " Les grosses cibles restent prioritaires."


func _colonne(parent: Control, style: StringName) -> VBoxContainer:
	var colonne: VBoxContainer = VBoxContainer.new()
	colonne.theme_type_variation = style
	parent.add_child(colonne)
	return colonne


func _texte(parent: Control, valeur: String, style: StringName) -> Label:
	var texte: Label = Label.new()
	texte.text = valeur
	texte.theme_type_variation = style
	parent.add_child(texte)
	return texte


func _paragraphe(parent: Control, style: StringName) -> Label:
	var texte: Label = _texte(parent, "", style)
	texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return texte


func _valeur(parent: Control, style: StringName) -> Label:
	var texte: Label = _texte(parent, "", style)
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return texte


func _icone(image: Texture2D) -> TextureRect:
	var icone: TextureRect = TextureRect.new()
	icone.texture = image
	icone.modulate = TEINTE_ICONE
	icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icone.custom_minimum_size = Vector2(14, 14)
	return icone


## Button colle son icône au bord gauche quand le texte peut passer à la ligne.
## Le web la garde contre le texte, l'ensemble étant centré.
func _dessiner_fleche() -> void:
	var fond: StyleBox = _ameliorer.get_theme_stylebox(&"normal")
	var gauche: float = fond.get_margin(SIDE_LEFT)
	var place: float = _ameliorer.size.x - gauche - fond.get_margin(SIDE_RIGHT)
	var police: Font = _ameliorer.get_theme_font(&"font")
	var texte: float = police.get_multiline_string_size(_ameliorer.text, HORIZONTAL_ALIGNMENT_CENTER,
			place, _ameliorer.get_theme_font_size(&"font_size")).x
	var coin: Vector2 = Vector2(gauche + (place - texte) / 2.0 - ECART_FLECHE - COTE_FLECHE,
			(_ameliorer.size.y - COTE_FLECHE) / 2.0)
	var couleur: StringName = &"font_disabled_color" if _ameliorer.disabled else &"font_color"
	_ameliorer.draw_texture_rect(FLECHE, Rect2(coin.round(), Vector2.ONE * COTE_FLECHE), false,
			_ameliorer.get_theme_color(couleur))
