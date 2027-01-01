extends SceneTree
## Vérifie les actions et les données affichées par les deux écrans de survie.

const ECRAN: String = "res://game/hud/BilanSolo.tscn"
var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var scene: PackedScene = load(ECRAN) as PackedScene
	if scene == null:
		quit(1)
		return
	var ecran: Control = scene.instantiate() as Control
	root.add_child(ecran)
	var options: VBoxContainer = ecran.get_node("%Options")
	var choix: Array[String] = []
	ecran.connect("renfort_choisi", func(type: String) -> void: choix.append(type))
	var etat: GameStateDto = GameStateDto.from_variant({
		"gameId": "survie", "status": "IN_PROGRESS", "waveNumber": 5,
		"awaitingBonusChoice": true, "availableBonuses": [
			{"type": "NOUVEAU", "label": "Secours", "description": "Description du serveur."},
			{"type": "CASTLE_REPAIR", "label": "Maçons", "description": "Répare le château."},
		],
	})
	ecran.call("presenter", etat, 9)
	_exiger(ecran.visible and options.get_child_count() == 2, "Les deux options du serveur sont visibles.")
	var premiere: Button = options.get_child(0) as Button
	_exiger(premiere.accessibility_name == "Secours", "Le libellé vient du serveur.")
	_exiger(premiere.accessibility_description == "Description du serveur.", "La description vient du serveur.")
	premiere.pressed.emit()
	_exiger(choix == ["NOUVEAU"], "L’action transmet l’identifiant du serveur.")
	ecran.call("occuper", true)
	_exiger(premiere.disabled, "Le choix est désactivé pendant la requête.")
	ecran.call("afficher_erreur", "Hors ligne", true)
	ecran.call("occuper", false)
	var relire: Button = ecran.get_node("%Relire")
	_exiger(premiere.disabled and relire.visible and not relire.disabled,
		"Une relecture en échec ne permet pas de soumettre un second choix.")

	etat = GameStateDto.from_variant({"gameId": "survie", "status": "DEFEAT", "waveNumber": 7})
	ecran.call("presenter", etat, 12)
	var fin: VBoxContainer = ecran.get_node("%Defaite")
	var vague: Label = ecran.get_node("%VagueAtteinte")
	var record: Label = ecran.get_node("%Record")
	var nouvelle: Button = ecran.get_node("%NouvellePartie")
	var classement: Button = ecran.get_node("%Classement")
	var actions: Array[String] = []
	ecran.connect("nouvelle_partie", func() -> void: actions.append("nouvelle"))
	ecran.connect("classement_demande", func() -> void: actions.append("classement"))
	nouvelle.pressed.emit()
	classement.pressed.emit()
	_exiger(fin.visible and not options.is_visible_in_tree(), "Le bilan remplace les renforts.")
	_exiger(vague.text.contains("vague 7") and record.text.contains("12"),
		"La vague atteinte est distincte du record du compte.")
	_exiger(actions == ["nouvelle", "classement"], "Les deux actions de défaite sont disponibles.")
	ecran.call("presenter", GameStateDto.from_variant({"gameId": "suite", "status": "IN_PROGRESS"}), 12)
	_exiger(not ecran.visible, "Une partie en préparation rend la main au plateau.")
	ecran.queue_free()
	quit(_echecs)


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
