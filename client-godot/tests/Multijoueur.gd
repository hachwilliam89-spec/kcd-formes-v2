extends SceneTree


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	for mode: String in ["Coop", "Versus"]:
		var scene: PackedScene = load("res://game/multi/%s.tscn" % mode)
		var ecran: Node = scene.instantiate()
		assert(ecran.get_node("%Invitation") is Invitation)
		assert(ecran.get_node("%Chat") is ChatBox)
		ecran.free()
	var invitation: Invitation = Invitation.new()
	root.add_child(invitation)
	invitation.presenter("ABCD", "spring")
	assert(invitation.code.text == "ABCD" and not invitation.code.editable)
	assert(invitation.duche.text.contains("Printemps"))
	invitation.resultat_copie(false)
	assert(invitation.aide.visible)
	invitation.resultat_copie(true)
	invitation.presenter("ABCD", "spring")
	assert(invitation.copier.text == "Copié")
	invitation.presenter("EFGH", "fourche")
	assert(invitation.copier.text == "Copier" and not invitation.aide.visible)
	assert(invitation.duche.text.contains("Hiver"))

	var chat: ChatBox = ChatBox.new()
	chat.preference = "user://essai_heraut_%d" % Time.get_ticks_usec()
	root.add_child(chat)
	var cibles: Array[String] = []
	chat.cible_changee.connect(func(cible: String) -> void: cibles.append(cible))
	chat.add_message(ChatMessageDto.from_variant({"senderId": "ami", "username": "A", "text": "[b]Salut"}), false)
	chat.commencer("COOP")
	for i: int in range(4):
		chat.suivant.pressed.emit()
	assert(cibles == ["plateau", "tours", "plateau", "chat", ""])
	assert(chat._log.get_parsed_text().contains("[b]Salut"))
	assert(not chat._log.get_parsed_text().contains("Héraut"))
	cibles.clear()
	chat.commencer("VERSUS")
	chat.set_enabled(false)
	for i: int in range(4):
		chat.suivant.pressed.emit()
	assert(chat.suivant.text.begins_with("Compris"))
	chat.passer.pressed.emit()
	assert(cibles == ["plateau", "tours", "envois", "plateau", "adversaire", ""])
	var autre: ChatBox = ChatBox.new()
	autre.preference = chat.preference
	root.add_child(autre)
	autre.commencer("COOP")
	assert(not autre.suivant.visible)
	DirAccess.remove_absolute(chat.preference)
	quit()
