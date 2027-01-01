extends SceneTree

var cases: Array[Vector2i] = []


func _initialize() -> void:
	_verifier.call_deferred()


func _touche(code: Key, repetition: bool = false) -> void:
	var touche: InputEventKey = InputEventKey.new()
	touche.physical_keycode = code
	touche.keycode = code
	touche.pressed = true
	touche.echo = repetition
	root.push_input(touche)


func _bouton(code: JoyButton, appui: bool = true) -> void:
	var bouton: InputEventJoypadButton = InputEventJoypadButton.new()
	bouton.button_index = code
	bouton.pressed = appui
	root.push_input(bouton)


func _axe(axe: JoyAxis, valeur: float) -> void:
	var mouvement: InputEventJoypadMotion = InputEventJoypadMotion.new()
	mouvement.axis = axe
	mouvement.axis_value = valeur
	root.push_input(mouvement)


func _verifier() -> void:
	for mode: String in ["Coop", "Versus"]:
		var scene: PackedScene = load("res://game/multi/%s.tscn" % mode)
		var ecran: Control = scene.instantiate()
		ecran.set_script(null)
		root.add_child(ecran)
		var grille: GrilleMulti = ecran.get_node("Layout")
		var catalogue: VisualCatalog = ecran.get_node("%BattleView").catalog
		ecran.get_node("%Entete").construire(catalogue, mode, "Essai")
		var carte: MapLayoutDto = MapLayoutDto.new()
		carte.width = 20
		carte.height = 16
		var vue: MapView = ecran.get_node("%MapView")
		vue.ecouter(ecran.get_node("%MapArea"))
		vue.show_layout(carte)
		vue.case_activee.connect(cases.append)
		var tours: TowerBar = ecran.get_node("%TowerBar")
		tours.setup([TowerSpecDto.from_variant({"type":"ARCHER"}), TowerSpecDto.from_variant({"type":"MAGE"})])
		grille.afficher_partie(true)
		grille.adapter_format(Vector2(844, 390))
		cases.clear()
		_touche(KEY_ENTER)
		assert(vue.survol == Vector2i(9, 5) and cases.is_empty(), "La première validation vise seulement")
		_touche(KEY_ENTER, true)
		_touche(KEY_W)
		_bouton(JOY_BUTTON_A)
		_bouton(JOY_BUTTON_A)
		_bouton(JOY_BUTTON_A, false)
		assert(cases == [Vector2i(9, 4)], "Un appui ne pose qu’une fois")
		for i: int in 10:
			_touche(KEY_UP)
		assert(vue.survol.y == 1)
		_axe(JOY_AXIS_LEFT_X, 0.18)
		assert(vue.survol == Vector2i(9, 1))
		_axe(JOY_AXIS_LEFT_Y, 0.8)
		assert(vue.survol == Vector2i(9, 2))
		_axe(JOY_AXIS_LEFT_Y, 0)
		_touche(KEY_KP_2)
		assert(tours.selected_spec().type == "MAGE")
		_bouton(JOY_BUTTON_RIGHT_SHOULDER)
		_bouton(JOY_BUTTON_RIGHT_SHOULDER, false)
		assert(tours.selected_spec().type == "ARCHER")
		_bouton(JOY_BUTTON_Y)
		_bouton(JOY_BUTTON_Y, false)
		assert(root.gui_get_focus_owner() == tours.get_child(0))
		_touche(KEY_QUESTION)
		assert(ecran.get_node("%Aide").visible)
		_touche(KEY_2)
		_touche(KEY_ESCAPE)
		assert(not ecran.get_node("%Aide").visible and tours.selected_spec().type == "ARCHER")
		grille.ouvrir(true)
		var chat: ChatBox = ecran.get_node("%Chat")
		chat.set_enabled(true)
		chat._input.grab_focus()
		var son: Node = root.get_node("Sound")
		var muet: bool = son.muted
		_touche(KEY_M)
		assert(son.muted == muet)
		_touche(KEY_2)
		_touche(KEY_QUESTION)
		assert(not ecran.get_node("%Aide").visible and tours.selected_spec().type == "ARCHER")
		_bouton(JOY_BUTTON_B)
		_bouton(JOY_BUTTON_B, false)
		assert(not chat._input.has_focus() and grille.panneau_ouvert)
		_touche(KEY_ESCAPE)
		assert(not grille.panneau_ouvert)
		grille.adapter_format(Vector2(1440, 810))
		chat._input.grab_focus()
		chat._input.text = "Je prends le nord"
		chat._actualiser_envoi(chat._input.text)
		_touche(KEY_ENTER)
		assert(chat._input.text.is_empty(), "Entrée envoie le message")
		_touche(KEY_2)
		assert(chat._input.text.is_empty() and tours.selected_spec().type == "MAGE", "Après l’envoi, les chiffres choisissent une tour")
		_touche(KEY_1)
		grille.adapter_format(Vector2(844, 390))
		_axe(JOY_AXIS_TRIGGER_LEFT, 0.7)
		_axe(JOY_AXIS_TRIGGER_LEFT, 1)
		assert(son.muted != muet)
		_axe(JOY_AXIS_TRIGGER_LEFT, 0)
		_touche(KEY_M)
		assert(son.muted == muet)
		_bouton(JOY_BUTTON_START)
		_bouton(JOY_BUTTON_START, false)
		assert(ecran.get_node("%Menu").visible)
		_touche(KEY_DOWN)
		_touche(KEY_ENTER)
		assert(ecran.get_node("%Aide").visible)
		_touche(KEY_ESCAPE)
		if mode == "Versus":
			var envois: Variant = ecran.get_node("%SendBar")
			var demandes: Array[String] = []
			envois.busy = false
			envois.setup(SendSpecDto.list_from([{"type":"ORC","cost":1}, {"type":"GOBLIN"}]), catalogue)
			envois.send_requested.connect(demandes.append)
			_bouton(JOY_BUTTON_X)
			_bouton(JOY_BUTTON_X, false)
			assert(root.gui_get_focus_owner() == envois.get_child(1))
			_bouton(JOY_BUTTON_A)
			_bouton(JOY_BUTTON_A)
			_bouton(JOY_BUTTON_A, false)
			assert(demandes == ["GOBLIN"] and cases.size() == 1)
		ecran.get_node("%EndPanel").show()
		_touche(KEY_ENTER)
		assert(root.gui_get_focus_owner() == ecran.get_node("%Replay"))
		assert(cases.size() == 1)
		ecran.queue_free()
		await process_frame
	quit()
