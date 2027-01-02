class_name FanionAccueil
extends Button
## Fanion de la cour. Son nom reste écrit dessous : une icône seule demanderait de deviner.

@export var nom: String = ""

const BALANCEMENT: float = 0.035
const BALANCEMENT_VIF: float = 0.075

var _etiquette: Label = Label.new()
var _vent: ShaderMaterial = ShaderMaterial.new()


func _ready() -> void:
	accessibility_name = nom
	_vent.shader = preload("res://ui/home/fanion.gdshader")
	_vent.set_shader_parameter(&"phase", get_index() * 1.9)
	material = _vent
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_etiquette.text = nom
	_etiquette.theme_type_variation = &"NomFanion"
	_etiquette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_etiquette)
	for signal_actif: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		signal_actif.connect(_eclairer)
	_balancer(BALANCEMENT)


func _balancer(ampleur: float) -> void:
	_vent.set_shader_parameter(&"ampleur", 0.0 if AnimationAccueil.mouvement_reduit() else ampleur)


func adapter(taille_police: int) -> void:
	_etiquette.add_theme_font_size_override("font_size", taille_police)
	_etiquette.size = _etiquette.get_minimum_size()
	_etiquette.position = Vector2((size.x - _etiquette.size.x) * 0.5, size.y + 1.0)


func largeur_nom() -> float:
	return _etiquette.size.x


## Le nom se clique comme le fanion.
func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).merge(Rect2(_etiquette.position, _etiquette.size)).has_point(point)


func _eclairer() -> void:
	var actif: bool = is_hovered() or has_focus()
	_balancer(BALANCEMENT_VIF if actif else BALANCEMENT)
	self_modulate = Color(1.3, 1.3, 1.3) if actif else Color.WHITE
	_etiquette.modulate = Color(1.0, 0.87, 0.5) if actif else Color.WHITE
