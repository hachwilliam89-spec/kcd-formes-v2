class_name CaseHud
extends Button
## Case illustrée commune au bestiaire et aux défenses (`.hud-slot`).

## L'or du web rapporté à l'ivoire des libellés.
const TEINTE_ACTIVE: Color = Color(1.0, 0.905, 0.686)

var illustration: Control
var _rangee: HBoxContainer = HBoxContainer.new()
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


func espacer(retrait: float, ecart: float) -> void:
	_rangee.offset_left = 6 + retrait
	_rangee.add_theme_constant_override(&"separation", roundi(ecart))


## Une case choisie reste allumée pendant la vague, quand les poses sont suspendues.
func _toggled(active: bool) -> void:
	theme_type_variation = &"HudCaseChoisie" if active else &"HudCase"


func _teinter() -> void:
	var actif: bool = button_pressed or (is_hovered() and not disabled)
	_titre.modulate = TEINTE_ACTIVE if actif else Color.WHITE
