class_name AvisPlateau
extends PanelContainer
## Message court en bas du plateau (BoardNotice). Il laisse passer les clics et
## s'efface seul, sauf si l'écran attend une action du joueur.

const DUREE: float = 4.0

@export var duree: float = DUREE
## Le message reste affiché tant que cet appel renvoie vrai.
var conserver: Callable = func() -> bool: return false

var text: String = "":
	set(valeur):
		text = valeur
		_actualiser()

var _delai: Timer
@onready var _message: Label = $Message


func _ready() -> void:
	_delai = Timer.new()
	# Le temps de lecture ne raccourcit pas quand la vague est accélérée.
	_delai.ignore_time_scale = true
	_delai.one_shot = true
	_delai.timeout.connect(_expirer)
	add_child(_delai)
	(get_parent() as Control).resized.connect(_cadrer)
	# Avant sa première mise en page, le libellé compte une ligne par lettre : le
	# panneau doit se resserrer quand sa vraie hauteur est connue.
	minimum_size_changed.connect(_ancrer)
	_actualiser()


func _actualiser() -> void:
	if not is_node_ready():
		return
	visible = not text.is_empty()
	if not visible:
		return
	_message.text = text
	_cadrer()
	_delai.start(duree)


## Le texte ne va à la ligne qu'au-delà de 94 % du plateau.
func _cadrer() -> void:
	var limite: float = (get_parent() as Control).size.x * 0.94 - 28
	var police: Font = _message.get_theme_font(&"font")
	var corps: int = _message.get_theme_font_size(&"font_size")
	var naturelle: float = police.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, corps).x
	_message.custom_minimum_size.x = maxf(0, minf(ceilf(naturelle) + 1, limite))
	_ancrer()


func _ancrer() -> void:
	# Recalculer les bords : un simple changement de taille garde le coin gauche.
	var marge_basse: float = offset_bottom
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE)
	position.y += marge_basse


func _expirer() -> void:
	if conserver.call():
		_delai.start(duree)
		return
	hide()
