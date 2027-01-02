class_name SendBar
extends GridContainer
## Barre d'envoi du versus : une case par ennemi du catalogue serveur
## (GET /api/v1/versus/sends), avec son coût en or et le revenu gagné à chaque vague.
##
## L'écran renseigne l'or et l'état (busy) puis appelle refresh(). Affichage
## seulement : le serveur revalide l'or à l'envoi (MatchService.sendCreep).

signal send_requested(type: String)

const TERNI: Color = Color(0.5, 0.52, 0.6)
## En dessous, on ne reconnaît plus la créature.
const PORTRAIT_MINIMAL: float = 24.0
const ECLAT: Color = Color(1.7, 1.55, 1.2)

var catalog: Array[SendSpecDto] = []
var gold: int = 0
## Partie absente, finie, ou château tombé : boutons grisés.
var busy: bool = true

var _visuels: VisualCatalog
var _carte: String = ""
var _cote_portrait: float = 36.0


func setup(specs: Array[SendSpecDto], visuels: VisualCatalog) -> void:
	catalog = specs
	_visuels = visuels
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var piece: Texture2D = Hud.extrait(TextureCache.get_texture(visuels.habillage.path_join("../accueil/icons.png")), 10, 12)
	for spec: SendSpecDto in catalog:
		add_child(_creer_case(spec, visuels, piece))
	refresh()


## Le Seigneur prend l’apparence du gardien du duché joué, connu seulement avec la carte.
func terrain(carte: String) -> void:
	_carte = carte
	for case_envoi: CaseHud in get_children():
		var portrait: Hud.EnemyIcon = case_envoi.illustration as Hud.EnemyIcon
		portrait.visual = _visuels.combattant(str(case_envoi.get_meta("send_type")), "", _carte)
		portrait.queue_redraw()


func refresh() -> void:
	for child: Node in get_children():
		var case_envoi: CaseHud = child as CaseHud
		var spec: SendSpecDto = spec_of(str(case_envoi.get_meta("send_type", "")))
		if spec == null:
			continue
		var manque: int = spec.cost - gold
		case_envoi.disabled = busy or manque > 0
		case_envoi.tooltip_text = "Revenu +%d par vague" % spec.income
		if manque > 0:
			case_envoi.tooltip_text = "Il te manque %d or" % manque
		case_envoi.illustration.modulate = TERNI if case_envoi.disabled else Color.WHITE
		var montant: Label = case_envoi.find_child("Montant", true, false)
		montant.modulate = CasesDefense.OR_MANQUANT / CasesDefense.OR if manque > 0 else Color.WHITE


func spec_of(type: String) -> SendSpecDto:
	for spec: SendSpecDto in catalog:
		if spec.type == type:
			return spec
	return null


func disposer(mesures: MesuresMulti) -> void:
	var vertical: bool = not mesures.large and not mesures.portrait
	columns = 1 if vertical else maxi(1, catalog.size())
	_cote_portrait = 54 * mesures.unite if mesures.large else 36.0
	for case_envoi: CaseHud in get_children():
		case_envoi.custom_minimum_size = Vector2(0, 42)
		if mesures.portrait:
			case_envoi.custom_minimum_size.x = 118
		case_envoi.espacer(0.0 if mesures.large else -3.0, 6.0 if mesures.large else 2.0)
		(case_envoi.find_child("Piece", true, false) as Control).custom_minimum_size = Vector2.ONE * (20 * mesures.unite if mesures.large else 15.0)
	_ajuster_cases()


## Une fenêtre étroite réduit les portraits, tous du même pas, plutôt que de couper le revenu.
func _ajuster_cases() -> void:
	var cote: float = _cote_portrait
	for case_envoi: CaseHud in get_children():
		if case_envoi.size.x > 0:
			cote = minf(cote, case_envoi.place_illustration())
	for case_envoi: CaseHud in get_children():
		case_envoi.illustration.custom_minimum_size = Vector2.ONE * maxf(cote, PORTRAIT_MINIMAL)
		case_envoi.ajuster_titre()


func _creer_case(spec: SendSpecDto, visuels: VisualCatalog, image_piece: Texture2D) -> CaseHud:
	var case_envoi: CaseHud = CaseHud.new()
	case_envoi.toggle_mode = false
	case_envoi.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	case_envoi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	case_envoi.intituler(EnemyNames.short(spec.type), &"EnvoiNom")
	case_envoi.accessibility_name = EnemyNames.label(spec.type)
	case_envoi.set_meta("send_type", spec.type)
	var portrait: Hud.EnemyIcon = Hud.EnemyIcon.new()
	portrait.visual = visuels.combattant(spec.type, "", _carte)
	case_envoi.illustrer(portrait)
	var prix: HBoxContainer = HBoxContainer.new()
	prix.theme_type_variation = &"HudRangeeSerree"
	var piece: TextureRect = TextureRect.new()
	piece.name = "Piece"
	piece.texture = image_piece
	piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	piece.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	prix.add_child(piece)
	_etiquette(prix, "Montant", str(spec.cost), &"EnvoiPrix")
	_etiquette(prix, "Revenu", "+%d" % spec.income, &"EnvoiRevenu")
	case_envoi.ajouter_detail(prix)
	case_envoi.resized.connect(_ajuster_cases)
	# Le corps du texte change après la disposition, avec le thème du nouveau format.
	prix.minimum_size_changed.connect(_ajuster_cases)
	case_envoi.pressed.connect(_envoyer.bind(case_envoi, spec.type))
	return case_envoi


func _etiquette(parent: Control, nom: String, texte: String, style: StringName) -> void:
	var etiquette: Label = Label.new()
	etiquette.name = nom
	etiquette.text = texte
	etiquette.theme_type_variation = style
	etiquette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	etiquette.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(etiquette)


func _envoyer(case_envoi: CaseHud, type: String) -> void:
	if not MouvementReduit.actif:
		case_envoi.modulate = ECLAT
		case_envoi.create_tween().tween_property(case_envoi, "modulate", Color.WHITE, 0.28)
	send_requested.emit(type)
