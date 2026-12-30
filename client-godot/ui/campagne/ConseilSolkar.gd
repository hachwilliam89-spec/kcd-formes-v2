extends Panel

const DialogueSouverain = preload("res://ui/dialogue/DialogueSouverain.gd")
const PORTRAIT_ECOUTE: Texture2D = preload("res://ui/dialogue/portraits/solkar-ecoute.tres")
const PORTRAIT_REACTION: Texture2D = preload("res://ui/dialogue/portraits/solkar-reaction.tres")

const REPLIQUES: Array[String] = [
	"Maréchal, vous arrivez juste à temps. J’allais demander à nos marchands combien ils comptaient payer pour une route en flammes.",
	"Les dernières caravanes sont rentrées. Idriss a reconnu les mêmes signes sur les pierres du palais et sur le seuil de la brèche.",
	"Tenez une vague. Choisissez Zahir ou Nayla. Votre recrue peut combattre sur la route ou rester au palais pendant que vos tours défendent Solkar."
]

var _index_replique: int = 0

@onready var _dialogue: DialogueSouverain = %DialogueSouverain
@onready var _precedent: Button = %Precedent
@onready var _suivant: Button = %Suivant
@onready var _choix_heros: OptionButton = %ChoixHeros
@onready var _palais: Button = %Palais


func _ready() -> void:
	HabillageBataille.charger()
	Sound.music("menu")
	_precedent.pressed.connect(_revenir)
	_suivant.pressed.connect(_avancer)
	for id: String in NomsHeros.SOLKAR:
		_choix_heros.add_item(NomsHeros.libelle(id))
		_choix_heros.set_item_metadata(_choix_heros.item_count - 1, id)
	_choix_heros.select(0)
	_choix_heros.item_selected.connect(_actualiser_ordre)
	_palais.pressed.connect(_lancer_mission.bind("RESTER_AU_PALAIS"))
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
		_lancer_mission("DEPLOYER")
		return
	_index_replique += 1
	_afficher_replique()


func _afficher_replique() -> void:
	var portrait: Texture2D = PORTRAIT_ECOUTE if _index_replique == 0 else PORTRAIT_REACTION
	_dialogue.afficher_replique("Kaïran al-Sahir", REPLIQUES[_index_replique], portrait)
	if _index_replique == 0 and _precedent.has_focus():
		_suivant.grab_focus()
	_precedent.disabled = _index_replique == 0
	var choisir_ordre: bool = _index_replique == REPLIQUES.size() - 1
	%SelectionHeros.visible = choisir_ordre
	_palais.visible = choisir_ordre
	_suivant.text = "Suivant"
	if choisir_ordre:
		_actualiser_ordre(_choix_heros.selected)


func _actualiser_ordre(_index: int) -> void:
	_suivant.text = "Déployer %s" % NomsHeros.libelle(_heros_choisi())


func _heros_choisi() -> String:
	return str(_choix_heros.get_selected_metadata())


func _lancer_mission(ordre: String) -> void:
	Router.goto_game("desert", ordre, _heros_choisi())
