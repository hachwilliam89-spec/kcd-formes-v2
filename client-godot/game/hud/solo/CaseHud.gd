class_name CaseHud
extends Button
## Case illustrée commune au bestiaire et aux défenses (`.hud-slot`).

## L'or du web rapporté à l'ivoire des libellés.
const TEINTE_ACTIVE: Color = Color(1.0, 0.905, 0.686)

## Place gardée à droite d'un nom ajusté, pour l'ornement de la case choisie.
const BORD_DROIT: float = 12.0

var illustration: Control
var _rangee: BoxContainer = BoxContainer.new()
var _titre: Label = Label.new()
var _details: VBoxContainer = VBoxContainer.new()


func _init() -> void:
	theme_type_variation = &"HudCase"
	toggle_mode = true
	clip_contents = true
	_rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rangee.theme_type_variation = &"HudRangeeSerree"
	add_child(_rangee)
	_rangee.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rangee.offset_right = -6
	_details.theme_type_variation = &"HudSerre"
	_details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rangee.add_child(_details)
	_details.add_child(_titre)
	_titre.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	draw.connect(_teinter)


func intituler(nom: String, style: StringName) -> void:
	_titre.text = nom
	_titre.theme_type_variation = style


func illustrer(image: Control) -> void:
	illustration = image
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rangee.add_child(image)
	_rangee.move_child(image, 0)


func ajouter_detail(detail: Control) -> void:
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_details.add_child(detail)


## Réduit le corps d'un nom trop long pour la case, plutôt que de le couper.
func ajuster_titre() -> void:
	_titre.remove_theme_font_size_override(&"font_size")
	var libre: float = size.x - _rangee.offset_left - BORD_DROIT
	if illustration != null and not _rangee.vertical:
		libre -= illustration.get_combined_minimum_size().x + _rangee.get_theme_constant(&"separation")
	var naturelle: float = _titre.get_minimum_size().x
	if libre > 0 and naturelle > libre:
		var corps: int = _titre.get_theme_font_size(&"font_size")
		_titre.add_theme_font_size_override(&"font_size", floori(corps * libre / naturelle))


## Largeur laissée à l'illustration par les détails sous le nom, qui ne rétrécissent pas.
func place_illustration() -> float:
	var details: float = 0.0
	for detail: Control in _details.get_children():
		if detail != _titre:
			details = maxf(details, detail.get_combined_minimum_size().x)
	return size.x - _rangee.offset_left - BORD_DROIT - _rangee.get_theme_constant(&"separation") - details


func retablir_titre() -> void:
	_titre.remove_theme_font_size_override(&"font_size")


## Illustration au-dessus du nom, pour une rangée de cases étroites.
func empiler(empilee: bool) -> void:
	_rangee.vertical = empilee
	_rangee.alignment = BoxContainer.ALIGNMENT_CENTER if empilee else BoxContainer.ALIGNMENT_BEGIN
	_details.size_flags_horizontal = Control.SIZE_FILL if empilee else Control.SIZE_EXPAND_FILL
	_titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if empilee else HORIZONTAL_ALIGNMENT_LEFT


func espacer(retrait: float, ecart: float) -> void:
	_rangee.offset_left = 6 + retrait
	_rangee.add_theme_constant_override(&"separation", roundi(ecart))


## Une case choisie reste allumée pendant la vague, quand les poses sont suspendues.
func _toggled(active: bool) -> void:
	theme_type_variation = &"HudCaseChoisie" if active else &"HudCase"


func _teinter() -> void:
	var actif: bool = button_pressed or (is_hovered() and not disabled)
	_titre.modulate = TEINTE_ACTIVE if actif else Color.WHITE
