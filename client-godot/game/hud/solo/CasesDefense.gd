class_name CasesDefense
extends TowerBar
## Cases de construction du solo (Defenses) : portrait, nom, prix ou vague de
## déblocage, touche du clavier. Une tour trop chère reste consultable : son prix
## passe au rouge, et la pose explique l'or manquant.

const OR_MANQUANT: Color = Color("ff8b79")
const OR: Color = Color("ffda90")
const VERROUILLEE: ShaderMaterial = preload("res://game/hud/solo/verrouillee.tres")

var _mesures: MesuresSolo
var _piece: Texture2D
var _compact: bool = false


func illustrer(atlas: Fortifications, visuels: VisualCatalog) -> void:
	_piece = Hud.extrait(TextureCache.get_texture(visuels.habillage.path_join("../accueil/icons.png")), 10, 12)
	for case_tour: CaseHud in get_children():
		var type: String = str(case_tour.get_meta("tower_type"))
		case_tour.illustrer(_portrait(type, atlas, visuels))
		var prix: HBoxContainer = HBoxContainer.new()
		prix.name = "Prix"
		prix.theme_type_variation = &"HudSerre"
		var piece: TextureRect = TextureRect.new()
		piece.name = "Piece"
		piece.texture = _piece
		piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		prix.add_child(piece)
		prix.add_child(_etiquette("Montant", &"HudPrix"))
		case_tour.ajouter_detail(prix)
		var raccourci: Label = _etiquette("Raccourci", &"HudRaccourci")
		raccourci.text = str(case_tour.get_index() + 1)
		case_tour.add_child(raccourci)
		raccourci.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
		raccourci.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_placer_raccourci(case_tour.button_pressed, raccourci)
		case_tour.toggled.connect(_placer_raccourci.bind(raccourci))
	if _mesures != null:
		adapter(_mesures)
	refresh()


func adapter(mesures: MesuresSolo) -> void:
	_mesures = mesures
	_compact = false
	columns = 1
	for case_tour: CaseHud in get_children():
		case_tour.empiler(false)
		case_tour.retablir_titre()
		case_tour.custom_minimum_size.y = 48 if mesures.tres_court else 60
		case_tour.espacer(mesures.retrait_defense, mesures.ecart_defense)
		if case_tour.illustration == null:
			continue
		var cote: float = mesures.portrait_defense
		var type: String = str(case_tour.get_meta("tower_type"))
		case_tour.illustration.custom_minimum_size = Vector2(cote if type == "WALL" else cote * 0.625, cote)
		(case_tour.find_child("Raccourci", true, false) as Control).show()
		var piece: TextureRect = case_tour.find_child("Piece", true, false)
		piece.custom_minimum_size = Vector2.ONE * mesures.prix * 1.75


## Formats étroits : cinq cases en colonne, ou côte à côte quand l'écran est en portrait.
func adapter_compact(mesures: MesuresSolo, portrait: bool) -> void:
	_mesures = mesures
	_compact = true
	columns = maxi(1, get_child_count()) if portrait else 1
	for case_tour: CaseHud in get_children():
		case_tour.custom_minimum_size.y = 0
		case_tour.empiler(portrait)
		case_tour.espacer(-3.0 if portrait else 0.0, 0.0 if portrait else 6.0)
		case_tour.ajuster_titre()
		if case_tour.illustration == null:
			continue
		case_tour.illustration.custom_minimum_size = Vector2(mesures.portrait_defense, mesures.portrait_defense)
		case_tour.illustration.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		(case_tour.find_child("Prix", true, false) as HBoxContainer).alignment = \
			BoxContainer.ALIGNMENT_CENTER if portrait else BoxContainer.ALIGNMENT_BEGIN
		(case_tour.find_child("Piece", true, false) as Control).custom_minimum_size = Vector2.ONE * mesures.prix * 1.4
		(case_tour.find_child("Raccourci", true, false) as Control).hide()


func refresh() -> void:
	for case_tour: CaseHud in get_children():
		var spec: TowerSpecDto = spec_of(str(case_tour.get_meta("tower_type", "")))
		if spec == null:
			continue
		var verrouillee: bool = _locked(spec)
		case_tour.intituler(TowerNames.label(spec.type), &"HudCaseDefense")
		case_tour.tooltip_text = indication(spec)
		case_tour.accessibility_name = TowerNames.label(spec.type)
		case_tour.disabled = busy or verrouillee
		if case_tour.illustration == null:
			continue
		case_tour.illustration.material = VERROUILLEE if verrouillee else null
		case_tour.find_child("Piece", true, false).visible = not verrouillee
		var montant: Label = case_tour.find_child("Montant", true, false)
		montant.text = "Vague %d" % spec.unlock_wave if verrouillee else str(spec.cost)
		montant.theme_type_variation = &"HudVerrou" if verrouillee else &"HudPrix"
		montant.modulate = OR_MANQUANT / OR if not verrouillee and gold < spec.cost else Color.WHITE


## L'ornement d'une case choisie couvre le coin, où le web laisse le chiffre à moitié caché.
func _placer_raccourci(choisie: bool, raccourci: Label) -> void:
	var retrait: float = 20 if choisie else 11
	raccourci.offset_right = -retrait
	raccourci.offset_left = -retrait
	raccourci.offset_top = 11
	raccourci.offset_bottom = 11


func _nouvelle_case() -> Button:
	var case_tour: CaseHud = CaseHud.new()
	case_tour.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Une case étroite réduit son nom ; celles du grand écran ont la place.
	case_tour.resized.connect(func() -> void:
		if _compact:
			case_tour.ajuster_titre())
	return case_tour


func _portrait(type: String, atlas: Fortifications, visuels: VisualCatalog) -> Control:
	if atlas.texture == null or atlas.ligne(type, 1) < 0:
		var image: TextureRect = TextureRect.new()
		image.texture = visuels.tower(type).base_texture()
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return image
	var portrait: PortraitTour = PortraitTour.new()
	portrait.type = type
	portrait.atlas = atlas
	portrait.grand = true
	portrait.remplissage = 1.0
	return portrait


func _etiquette(nom: String, style: StringName) -> Label:
	var etiquette: Label = Label.new()
	etiquette.name = nom
	etiquette.theme_type_variation = style
	etiquette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return etiquette
