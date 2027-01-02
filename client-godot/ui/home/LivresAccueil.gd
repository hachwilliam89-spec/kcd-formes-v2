class_name LivresAccueil
extends ColorRect
## Classement, bestiaire et arsenal, ouverts dans la même feuille que le compte.

signal ferme

## Largeur des feuilles, en unités de la maquette.
const LARGEURS: Dictionary[String, float] = {"Classement": 58.0, "Bestiaire": 62.0, "Arsenal": 68.0}

var _unite: float = 4.0

@onready var _titre: Label = %TitreLivre
@onready var _retour: Button = %RetourLivre
@onready var _feuille: FeuilleAccueil = %FeuilleLivre
@onready var _defilement: ScrollContainer = %DefilementLivre


func _ready() -> void:
	_retour.icon = TextureCache.icone_cour(TextureCache.get_texture("res://assets/accueil/icons.png"), 6)
	_retour.pressed.connect(fermer)


func adapter(unite: float, pixel: float) -> void:
	_unite = unite
	_retour.size = Vector2.ZERO
	_retour.position = Vector2(4.0, 3.0) * unite
	%ColonneLivre.add_theme_constant_override("separation", roundi(0.5 * unite))
	_feuille.adapter(unite, pixel)


func ouvrir_classement(carte: String) -> void:
	var livre: TableauClassement = TableauClassement.new()
	_ouvrir("Classement", livre)
	livre.ouvrir(carte)


func ouvrir_bestiaire(carte: String) -> void:
	var livre: BestiaireAccueil = BestiaireAccueil.new()
	livre.unite = _unite
	_ouvrir("Bestiaire", livre)
	livre.presenter(carte)


func ouvrir_arsenal() -> void:
	var livre: ArsenalAccueil = ArsenalAccueil.new()
	livre.unite = _unite
	_ouvrir("Arsenal", livre)
	livre.charger()


func fermer() -> void:
	hide()
	for enfant: Node in _defilement.get_children():
		_defilement.remove_child(enfant)
		enfant.queue_free()
	ferme.emit()


func _ouvrir(titre: String, corps: VBoxContainer) -> void:
	_titre.text = titre
	_feuille.largeur = LARGEURS[titre]
	corps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	corps.add_theme_constant_override("separation", roundi(_unite * 0.9))
	_defilement.scroll_vertical = 0
	_defilement.add_child(corps)
	show()
	_feuille.apparaitre()
	_retour.grab_focus()


func _gui_input(evenement: InputEvent) -> void:
	var clic: InputEventMouseButton = evenement as InputEventMouseButton
	if clic != null and clic.pressed and clic.button_index == MOUSE_BUTTON_LEFT:
		fermer()
