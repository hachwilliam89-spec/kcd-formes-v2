extends SceneTree
## Vague accélérée : mêmes ticks, même ordre et même bilan qu'à la vitesse normale,
## choix gardé à la vague suivante et bruitages répétés plus espacés.

const REGLAGE_API: String = "war_seasons/network/api_base_url"
const DELAI_MS: int = 15000
const TICKS: int = 24
const ESPACE_MS: int = 60

var _serveur: Node
var _jeu: Control
var _joues: Array[TickDto] = []
var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var son: Node = root.get_node("Sound")
	son.muted = true
	await _ouvrir()
	var normale: Dictionary = await _jouer_une_vague()
	_jeu._hud.bouton_vitesse.pressed.emit()
	_exiger(is_equal_approx(Engine.time_scale, 1.0), "La préparation garde le rythme normal")
	var rapide: Dictionary = await _jouer_une_vague()
	_exiger(rapide.ticks == normale.ticks and normale.ticks == TICKS, "Tous les ticks sont joués : %s et %s" % [normale, rapide])
	_exiger(rapide.or == normale.or and rapide.pertes == normale.pertes, "Le bilan ne change pas : %s et %s" % [normale, rapide])
	_exiger(rapide.duree < normale.duree * 0.7, "La vague dure environ deux fois moins : %s et %s" % [normale, rapide])
	_exiger(is_equal_approx(Engine.time_scale, 1.0), "La fin de vague rend la vitesse normale")
	var suivante: Dictionary = await _jouer_une_vague()
	_exiger(suivante.duree < normale.duree * 0.7, "Le choix est gardé à la vague suivante")
	await _espacer_les_bruitages(son)
	_jeu.queue_free()
	_serveur.queue_free()
	await process_frame
	_exiger(is_equal_approx(Engine.time_scale, 1.0), "Quitter la partie rend la vitesse normale")
	son.music("")
	await create_timer(0.8).timeout
	if _echecs == 0:
		print("Vitesse x2 du solo validée")
	quit(1 if _echecs else 0)


func _ouvrir() -> void:
	_serveur = load("res://tests/doublures/ServeurSolo.gd").new()
	_serveur.ticks = TICKS
	root.add_child(_serveur)
	ProjectSettings.set_setting(REGLAGE_API, _serveur.demarrer())
	root.get_node("Session").player_id = "essai"
	root.get_node("Router").current_map_id = "hiver"
	_jeu = load("res://game/Game.tscn").instantiate()
	root.add_child(_jeu)
	if _jeu._tutoriel.est_actif():
		_jeu._tutoriel.basculer()
	_jeu._ticks.tick_played.connect(_joues.append)
	await _attendre_la_main()


func _jouer_une_vague() -> Dictionary:
	_joues.clear()
	var pv_avant: int = _jeu._state.castle_hp
	_jeu._wave_button.pressed.emit()
	await _attendre(func() -> bool: return _jeu._ticks.playing)
	var gain: int = _jeu._wave.gold_earned
	var debut: int = Time.get_ticks_msec()
	await _attendre(func() -> bool: return not _jeu._ticks.playing)
	var duree: int = Time.get_ticks_msec() - debut
	await _attendre_la_main()
	return {"ticks": _joues.size(), "duree": duree, "or": gain, "pertes": pv_avant - _jeu._state.castle_hp}


## Deux coups identiques séparés de 90 ms : tous deux audibles à la vitesse normale, un seul en accéléré.
func _espacer_les_bruitages(son: Node) -> void:
	son._streams["essai"] = AudioStreamWAV.new()
	son.muted = false
	_exiger(await _coups_entendus(son) == 2, "La vitesse normale garde tous les bruitages")
	_jeu._vitesse.appliquer(true, _jeu._battle)
	_exiger(await _coups_entendus(son) == 1, "La vague accélérée espace les bruitages répétés")
	_jeu._vitesse.appliquer(false, _jeu._battle)
	son.muted = true


func _coups_entendus(son: Node) -> int:
	son._last_played.erase("essai")
	var premiere_voix: int = son._next_voice
	_jeu._battle._sound("essai", 1.0, 1.0, ESPACE_MS)
	OS.delay_msec(90)
	_jeu._battle._sound("essai", 1.0, 1.0, ESPACE_MS)
	await process_frame
	return posmod(son._next_voice - premiere_voix, son.VOICES)


func _attendre_la_main() -> void:
	await _attendre(func() -> bool:
		return _jeu._state != null and not _jeu._wave_button.disabled and root.get_node("Api").get_child_count() == 0)


func _attendre(condition: Callable) -> void:
	var limite: int = Time.get_ticks_msec() + DELAI_MS
	while not condition.call():
		if Time.get_ticks_msec() > limite:
			_exiger(false, "Attente trop longue : " + _jeu._info.text)
			return
		await process_frame


func _exiger(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		_echecs += 1
