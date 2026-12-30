extends Panel

const DialogueSouverain = preload("res://ui/dialogue/DialogueSouverain.gd")
const PORTRAIT_ECOUTE: Texture2D = preload("res://ui/dialogue/portraits/solkar-ecoute.tres")
const PORTRAIT_REACTION: Texture2D = preload("res://ui/dialogue/portraits/solkar-reaction.tres")

const REPLIQUES: Array[String] = [
	"Maréchal, vous arrivez juste à temps. J’allais demander à nos marchands combien ils comptaient payer pour une route en flammes.",
	"Les dernières caravanes sont rentrées. Idriss a reconnu les mêmes signes sur les pierres du palais et sur le seuil de la brèche.",
	"Tenez une vague. Zahir peut aller au contact sur la route ou rester au palais. Dans ce cas, seules vos tours défendront Solkar."
]

var _index_replique: int = 0

@onready var _dialogue: DialogueSouverain = %DialogueSouverain
@onready var _precedent: Button = %Precedent
@onready var _suivant: Button = %Suivant


func _ready() -> void:
	HabillageBataille.charger()
	Sound.music("menu")
	_precedent.pressed.connect(_revenir)
	_suivant.pressed.connect(_avancer)
	%Palais.pressed.connect(Router.goto_game.bind("desert", "RESTER_AU_PALAIS"))
	%Quitter.pressed.connect(Router.goto_home)
	_afficher_replique()
	_suivant.grab_focus()


func _unhandled_input(evenement: InputEvent) -> void:
	if evenement.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		Router.goto_home()


func _revenir() -> void:
	if _index_replique == 0:
		return
	_index_replique -= 1
	_afficher_replique()


func _avancer() -> void:
	if _index_replique == REPLIQUES.size() - 1:
		Router.goto_game("desert", "DEPLOYER")
		return
	_index_replique += 1
	_afficher_replique()


func _afficher_replique() -> void:
	var portrait: Texture2D = PORTRAIT_ECOUTE if _index_replique == 0 else PORTRAIT_REACTION
	_dialogue.afficher_replique("Kaïran al-Sahir", REPLIQUES[_index_replique], portrait)
	if _index_replique == 0 and _precedent.has_focus():
		_suivant.grab_focus()
	_precedent.disabled = _index_replique == 0
	%Palais.visible = _index_replique == REPLIQUES.size() - 1
	_suivant.text = "Déployer Zahir" if %Palais.visible else "Suivant"
