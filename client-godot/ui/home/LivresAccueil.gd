class_name LivresAccueil
extends ColorRect

signal ferme

@onready var _titre: Label = %TitreLivre
@onready var _fermer: Button = %FermerLivre
@onready var _defilement: ScrollContainer = %DefilementLivre


func _ready() -> void:
	_fermer.pressed.connect(fermer)


func ouvrir_bestiaire(carte: String) -> void:
	var livre: BestiaireAccueil = BestiaireAccueil.new()
	_ouvrir("Bestiaire", livre, 420)
	livre.presenter(carte)


func ouvrir_arsenal() -> void:
	var livre: ArsenalAccueil = ArsenalAccueil.new()
	_ouvrir("Arsenal", livre, 548)
	livre.charger()


func fermer() -> void:
	hide()
	for enfant: Node in _defilement.get_children():
		_defilement.remove_child(enfant)
		enfant.queue_free()
	ferme.emit()


func _ouvrir(titre: String, corps: VBoxContainer, largeur: float) -> void:
	_titre.text = titre
	_defilement.custom_minimum_size = Vector2(largeur, 274)
	corps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_defilement.add_child(corps)
	show()
	_fermer.grab_focus()


func _gui_input(evenement: InputEvent) -> void:
	var clic: InputEventMouseButton = evenement as InputEventMouseButton
	if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
		fermer()
