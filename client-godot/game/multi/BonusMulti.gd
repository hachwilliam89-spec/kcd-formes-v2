class_name BonusMulti
extends PanelContainer

signal choisi(type: String)

const NOMS_COURTS: Dictionary = {
	"GOLD_INJECTION": "Or", "CASTLE_REPAIR": "Château", "TOWER_REPAIR": "Tours",
}
@export var reliques: Reliques
@onready var _ligne: HBoxContainer = $Ligne
var _types: Array[String] = []
var _en_ligne: bool = false


func presenter(nombre: int, options: Array[BonusOptionDto]) -> void:
	visible = nombre > 0 and not options.is_empty()
	$Ligne/Titre.text = "Bonus x%d !" % nombre if nombre > 1 else "Bonus !"
	# Conserver les mêmes boutons entre deux ticks pour préserver le focus.
	for indice: int in options.size():
		var option: BonusOptionDto = options[indice]
		if indice == _types.size():
			_ajouter()
		var bouton: Button = _ligne.get_child(indice + 1)
		_types[indice] = option.type
		bouton.icon = reliques.texture(option.type)
		bouton.text = NOMS_COURTS.get(option.type, option.label)
		bouton.accessibility_name = option.label
		bouton.tooltip_text = option.description
	while _types.size() > options.size():
		var ancien: Button = _ligne.get_child(_types.size())
		_ligne.remove_child(ancien)
		ancien.queue_free()
		_types.pop_back()


## Dans le pied, l'icône passe à gauche du texte pour tenir sur une ligne.
func adapter(en_ligne: bool) -> void:
	_en_ligne = en_ligne
	theme_type_variation = &"BonusEnLigne" if en_ligne else &"BandeauBonus"
	for indice: int in _types.size():
		_disposer(_ligne.get_child(indice + 1))


func _disposer(bouton: Button) -> void:
	bouton.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if _en_ligne else HORIZONTAL_ALIGNMENT_CENTER
	bouton.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if _en_ligne else VERTICAL_ALIGNMENT_TOP
	bouton.custom_minimum_size = Vector2(104, 26) if _en_ligne else Vector2(46, 56)


func _ajouter() -> void:
	var bouton: Button = Button.new()
	bouton.theme_type_variation = &"ChoixBonus"
	bouton.expand_icon = true
	_disposer(bouton)
	bouton.pressed.connect(_choisir.bind(bouton))
	_ligne.add_child(bouton)
	_types.append("")


func _choisir(bouton: Button) -> void:
	if visible and not bouton.disabled:
		choisi.emit(_types[bouton.get_index() - 1])


func activer(actif: bool) -> void:
	for indice: int in _types.size():
		var bouton: Button = _ligne.get_child(indice + 1)
		bouton.disabled = not actif
