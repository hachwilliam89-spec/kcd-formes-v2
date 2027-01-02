extends SceneTree


class Transport extends StompClient:
	var destinations: Array[String] = []

	func send(destination: String, _corps: Dictionary = {}) -> bool:
		destinations.append(destination)
		return true


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	for mode: String in ["Coop", "Versus"]:
		var scene: PackedScene = load("res://game/multi/%s.tscn" % mode)
		var jeu: Control = scene.instantiate()
		var doublure: String = "DuelFin" if mode == "Versus" else "PartieBonus"
		jeu.set_script(load("res://tests/doublures/%s.gd" % doublure))
		root.add_child(jeu)
		var transport: Transport = Transport.new()
		jeu.add_child(transport)
		jeu._stomp = transport
		jeu._carte = "desert"
		jeu._layout_id = "desert"
		var etat: Dictionary = {"mode":mode.to_upper(), "id":"essai", "code":"ABCDEF",
			"status":"RUNNING", "mapId":"desert", "wave":7}
		jeu._match = MatchStateDto.from_variant(etat)
		jeu._grille.afficher_partie(true)
		jeu._actualiser_bonus(1, BonusOptionDto.list_from([{"type":"GOLD_INJECTION"}]))
		jeu._on_connected()
		assert(transport.destinations == ["/app/match/join"], "Relire une fin manquée à la reconnexion")
		etat.status = "FINISHED"
		jeu._on_message("/user/queue/match", etat)
		assert(not jeu._bonus_box.visible and not jeu._grille.combat)
		assert(not jeu._chat._input.editable)
		if mode == "Coop":
			assert(jeu._end_panel.visible and jeu._ready_button.disabled)
			assert(not jeu.get_node("%Salon").visible, "Le bilan remplace le salon, dont les commandes ne servent plus")
			assert(jeu.get_node("%EndTitle").text == "Le château est tombé")
			assert("7" in jeu.get_node("%Explication").text)
			assert(jeu._home.is_visible_in_tree() and jeu._replay.is_visible_in_tree())
			jeu._on_ready_toggled(false)
			jeu._on_start()
		else:
			assert(jeu._end_panel.visible and jeu.get_node("%EndTitle").text == "Le duel est terminé")
			jeu._home.grab_focus()
			var source: String = jeu._game_topic("essai")
			jeu._on_message(source, {"status":"FINISHED", "winnerId":"autre", "score":24,
				"board":{"tick":70, "wave":6, "status":"FINISHED"},
				"opponent":{"username":"Ada", "wave":7, "score":32}})
			assert(jeu.get_node("%EndTitle").text == "Défaite" and jeu._home.has_focus())
			var score: Array = jeu.get_node("%Tableau").get_children().map(func(cellule: Label) -> String: return cellule.text)
			assert(score.slice(0, 9) == ["Toi", "", "Ada", "6", "Vague", "7", "24", "Ennemis tués", "32"], str(score))
			jeu._on_message(source, {"status":"RUNNING", "board":{"tick":69, "status":"RUNNING"}})
			assert(not jeu._ticks.playing and jeu._end_panel.visible)
		jeu._on_chat_submitted("Trop tard")
		jeu._on_bonus("GOLD_INJECTION")
		assert(transport.destinations.size() == 1)
		jeu._on_replay()
		jeu._on_replay()
		jeu._on_message("/user/queue/match", etat)
		assert(jeu._match == null)
		assert(transport.destinations.count("/app/match/essai/leave") == 1)
		assert(jeu._create.is_visible_in_tree() and not jeu._end_panel.visible)
		jeu.queue_free()
		await process_frame
	root.get_node("Sound").music("")
	await create_timer(1.0).timeout
	quit()
