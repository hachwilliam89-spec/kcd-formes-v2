extends SceneTree
## Parcours hors ligne avec des flux muets. Aucune piste privée requise.


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var son: Node = root.get_node("Sound")
	for nom: String in ["duchies", "seasons", "siege", "menu", "game"]:
		var silence: AudioStreamWAV = AudioStreamWAV.new()
		var donnees: PackedByteArray = PackedByteArray()
		donnees.resize(44100 * 10)
		silence.data = donnees
		silence.resource_name = nom
		son._streams["music_" + nom] = silence
	var lecteur: AudioStreamPlayer = son._music
	son.music("menu")
	if not _verifier_etape(lecteur.stream.resource_name == "duchies", "Premier thème du menu"):
		return
	lecteur.stop()
	lecteur.finished.emit()
	await create_timer(1.6).timeout
	if not _verifier_etape(lecteur.stream.resource_name == "seasons", "Alternance des thèmes"):
		return
	son.music("game")
	await create_timer(0.75).timeout
	if not _verifier_etape(lecteur.stream.resource_name == "siege", "Thème du siège"):
		return
	lecteur.stop()
	lecteur.finished.emit()
	son.music("game")
	await create_timer(7.8).timeout
	if not _verifier_etape(not lecteur.playing, "La vague suivante doit respecter la pause"):
		return
	await create_timer(0.35).timeout
	if not _verifier_etape(lecteur.playing, "Reprise du siège après huit secondes"):
		return
	lecteur.stop()
	lecteur.finished.emit()
	son.music("")
	son._streams["music_duchies"] = null
	son.music("menu")
	if not _verifier_etape(lecteur.stream.resource_name == "menu", "Ancien thème de secours"):
		return
	son.music("")
	await create_timer(0.8).timeout
	if not _verifier_etape(not lecteur.playing, "Arrêt après fondu"):
		return
	print("Musique validée")
	quit()


func _verifier_etape(valide: bool, message: String) -> bool:
	if not valide:
		push_error(message)
		quit(1)
	return valide
