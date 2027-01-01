extends Hud
## BattleHeader du web, sans pause dans les parties en temps réel.

signal menu_demande

const MENU: Texture2D = preload("res://game/hud/solo/icones/menu.svg")

@onready var _ligne: BoxContainer = BoxContainer.new()
@onready var _accueil: HBoxContainer = HBoxContainer.new()
@onready var _vie: VBoxContainer = VBoxContainer.new()
@onready var _commandes: HBoxContainer = HBoxContainer.new()
@onready var _volume: HSlider = HSlider.new()
var _mode: Label
var _blason: TextureRect
var _piece: TextureRect
var _banniere: Control
var _ruban: TextureRect
var _chateau: Label
var _joueur: Label
var _revenu: Label


func construire(catalogue: VisualCatalog, mode: String, joueur: String) -> void:
	_catalog = catalogue
	add_child(_ligne)
	_ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	_blason = _icone(null, Vector2(40, 42))
	_accueil.size_flags_horizontal = SIZE_EXPAND_FILL
	_ligne.add_child(_accueil)
	_accueil.add_child(_blason)
	_vie.size_flags_vertical = SIZE_SHRINK_CENTER
	_accueil.add_child(_vie)
	var mesures: HBoxContainer = HBoxContainer.new()
	_vie.add_child(mesures)
	_chateau = _texte(mesures, "Château")
	mesures.add_child(_spacer())
	_hp = _texte(mesures, "", &"DetailsBataille")
	_bar = CastleBar.new()
	_bar.custom_minimum_size.y = 11
	_vie.add_child(_bar)
	_mode = _texte(_accueil, mode, &"ModeBataille")
	_mode.size_flags_horizontal = SIZE_SHRINK_CENTER
	# L’emplacement réserve la largeur. Le ruban garde ses proportions et peut
	# dépasser du bandeau, comme .hud-banner sur le web.
	_banniere = Control.new()
	_banniere.mouse_filter = MOUSE_FILTER_IGNORE
	_ligne.add_child(_banniere)
	_ruban = _icone(_texture("banner"), Vector2.ZERO)
	_ruban.stretch_mode = TextureRect.STRETCH_SCALE
	_ruban.mouse_filter = MOUSE_FILTER_IGNORE
	_banniere.add_child(_ruban)
	_ruban.set_anchors_preset(PRESET_HCENTER_WIDE)
	var titres: VBoxContainer = VBoxContainer.new()
	titres.theme_type_variation = &"BanniereBataille"
	titres.alignment = BoxContainer.ALIGNMENT_CENTER
	_ruban.add_child(titres)
	titres.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	titres.offset_bottom = -5
	_wave = _texte(titres, "", &"VagueBataille")
	_phase = _texte(titres, "EN COMBAT", &"PhaseBataille")
	_commandes.alignment = BoxContainer.ALIGNMENT_CENTER
	_commandes.size_flags_horizontal = SIZE_EXPAND_FILL
	_ligne.add_child(_commandes)
	_joueur = _texte(_commandes, joueur, &"DetailsBataille")
	_piece = _icone(_texture("coin"), Vector2(32, 30))
	_commandes.add_child(_piece)
	_gold = _texte(_commandes, "", &"OrBataille")
	_revenu = _texte(_commandes, "", &"Rubrique")
	_volume.custom_minimum_size.x = 78
	_volume.size_flags_vertical = SIZE_SHRINK_CENTER
	_volume.value = Sound.volume * 100
	_volume.value_changed.connect(func(valeur: float) -> void: Sound.set_volume(valeur / 100))
	_commandes.add_child(_volume)
	var son: Button = _commande(_commandes, "Son")
	son.pressed.connect(func() -> void: Sound.set_muted(not Sound.muted))
	Sound.changed.connect(_actualiser_son.bind(son))
	_actualiser_son(son)
	var menu: Button = _commande(_commandes, "")
	menu.icon = MENU
	menu.accessibility_name = "Menu de partie"
	menu.tooltip_text = "Menu de partie"
	menu.pressed.connect(menu_demande.emit)


func terrain(carte: String, decor: DecorSet) -> void:
	_carte = carte
	var indice: int = maxi(0, _catalog.duches.find(carte))
	%Saison.text = DUCHES[indice]
	presenter_carte(decor)
	var blasons: Texture2D = _texture("crests")
	if blasons != null:
		var largeur: float = blasons.get_width() / float(_catalog.duches.size())
		_blason.texture = _region(blasons, Rect2(largeur * indice, 0, largeur, blasons.get_height()))
	var image: Texture2D = _texture("duches")
	if image != null:
		var dimensions: Vector2 = Vector2(1, 0.17) * image.get_width() / 4.8
		%Panorama.texture = _region(image, Rect2((image.get_size() - dimensions) * CADRAGES[indice], dimensions))


func _region(image: Texture2D, cadre: Rect2) -> AtlasTexture:
	var extrait: AtlasTexture = AtlasTexture.new()
	extrait.atlas = image
	extrait.region = cadre
	return extrait


func adapter(fenetre: Vector2, vertical: bool, large: bool) -> void:
	_ligne.vertical = vertical
	_ligne.move_child(_banniere, 0 if vertical else 1)
	_commandes.alignment = BoxContainer.ALIGNMENT_CENTER if vertical else BoxContainer.ALIGNMENT_END
	_blason.visible = large
	_mode.visible = large and fenetre.x > 1250
	_chateau.visible = large
	_joueur.visible = large and fenetre.x >= 1600
	_volume.visible = not vertical and fenetre.x >= 700
	_piece.visible = not vertical or fenetre.x - 1.25 * fenetre.y >= 380
	_revenu.visible = large
	_vie.custom_minimum_size.x = clampf(fenetre.x * 0.17, 140, 310) if large else 86
	_vie.size_flags_horizontal = SIZE_EXPAND_FILL if vertical else SIZE_FILL
	var largeur: float = clampf(0.27 * fenetre.x, 120, 210)
	if vertical:
		largeur = 110
	if large:
		largeur = minf(fenetre.x * 0.32, fenetre.y * 0.44)
	_banniere.custom_minimum_size = Vector2(largeur, 54 if large else 40)
	var hauteur: float = largeur * 84 / 416 if large else 40.0
	_ruban.offset_top = -hauteur * 0.5
	_ruban.offset_bottom = hauteur * 0.5
	_banniere.size_flags_horizontal = SIZE_FILL if vertical else SIZE_SHRINK_CENTER
	_gold.theme_type_variation = &"OrBataille" if large else &"TitreBataille"
	_wave.theme_type_variation = &"VagueBataille" if large else &"TitreBataille"


func revenu(valeur: int) -> void:
	_revenu.text = "+%d/vague" % valeur
