extends SceneTree


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	for mode: String in ["Coop", "Versus"]:
		var scene: PackedScene = load("res://game/multi/%s.tscn" % mode)
		var partie: Control = scene.instantiate()
		partie.set_script(load("res://tests/doublures/PartieBonus.gd"))
		root.add_child(partie)
		var transport: StompClient = partie._stomp
		var bandeau: Control = partie.get_node("%BonusBox")
		var options: Array[BonusOptionDto] = BonusOptionDto.list_from([
			{"type":"CASTLE_REPAIR", "label":"Maçons", "description":"Soins"},
			{"type":"NOUVEAU", "label":"Secours"},
		])
		partie._actualiser_bonus(2, options)
		# Sur grand écran, le choix tient dans le pied ; en haut du plateau, il couvrait des cases.
		partie._grille.adapter_format(Vector2(1440, 810))
		assert(partie.get_node("%Pied").is_ancestor_of(bandeau), "Le choix se range dans le pied")
		partie._grille.adapter_format(Vector2(854, 480))
		await process_frame
		await process_frame
		var cadre: Control = partie.get_node("%Surface")
		var origine: Vector2 = cadre.get_global_transform().affine_inverse() * bandeau.global_position
		assert(absf(origine.y) <= 4, "Le bandeau suit le haut du plateau")
		assert(absf(origine.x + bandeau.size.x / 2 - cadre.size.x / 2) <= 1)
		assert(bandeau.size.y <= 78)
		var boutons: Array[Node] = bandeau.find_children("*", "Button", true, false)
		assert(boutons.size() == 2)
		var premier: Button = boutons[0]
		assert(premier.text == "Château" and premier.accessibility_name == "Maçons")
		assert(premier.tooltip_text == "Soins" and boutons[1].text == "Secours")
		premier.grab_focus()
		partie._actualiser_bonus(2, options)
		assert(premier.has_focus())
		var touche: InputEventKey = InputEventKey.new()
		touche.pressed = true
		touche.keycode = KEY_ENTER
		root.push_input(touche)
		boutons[1].pressed.emit()
		assert(transport.choix == ["CASTLE_REPAIR"] and premier.disabled)
		partie._actualiser_bonus(2, options)
		assert(premier.disabled, "Un état identique ne confirme pas le choix")
		partie._actualiser_bonus(3, options)
		assert(premier.disabled, "Un nouveau bonus gagné ne confirme pas le choix")
		partie._on_message("/user/queue/errors", {"error":"Bonus refusé"})
		assert(not premier.disabled)
		touche.keycode = KEY_TAB
		root.push_input(touche)
		assert(boutons[1].has_focus(), "Tab parcourt les reliques")
		var validation: InputEventJoypadButton = InputEventJoypadButton.new()
		validation.button_index = JOY_BUTTON_A
		validation.pressed = true
		root.push_input(validation)
		root.push_input(validation)
		partie._set_online(false)
		partie._set_online(true)
		assert(premier.disabled, "Attendre le premier état de reprise")
		partie._actualiser_bonus(1, options)
		assert(not premier.disabled and transport.choix == ["CASTLE_REPAIR", "NOUVEAU"])
		var chat: ChatBox = partie.get_node("%Chat")
		partie._grille.ouvrir(true)
		chat._input.grab_focus()
		partie._actualiser_bonus(1, BonusOptionDto.list_from([{"type":"GOLD_INJECTION"}]))
		assert(chat._input.has_focus())
		assert(bandeau.find_children("*", "Button", true, false)[0].text == "Or")
		partie._actualiser_bonus(0, BonusOptionDto.list_from([]))
		assert(not bandeau.visible)
		partie.queue_free()
		await process_frame
	print("Bonus coop et versus vérifiés")
	quit()
