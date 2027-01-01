class_name CommandesSolo
extends CommandesBataille
## Commandes de la survie solo. Comme GameControls sur le web, elles actionnent les
## boutons visibles du HUD ; l'écran garde les intentions qui n'ont pas de bouton.

signal tour_demandee(indice: int)
signal retour_demande


func _ready() -> void:
	super()
	for panneau: Control in _panneaux_plein_ecran():
		panneau.visibility_changed.connect(_ceder_la_place.bind(panneau))


func _input(evenement: InputEvent) -> void:
	# Le conseil de Solkar se choisit avec les commandes natives de Godot.
	if not Router.preparer_mission_solkar:
		super(evenement)


## Du premier plan vers le fond.
func _panneaux_plein_ecran() -> Array[Control]:
	return [%Leaderboard, %BilanSolo]


func _ceder_la_place(panneau: Control) -> void:
	if panneau.visible:
		_aide.hide()
		_audio.close()


func _fenetre() -> Control:
	for panneau: Control in _panneaux_plein_ecran():
		if panneau.visible:
			return panneau
	var fenetre: Control = super()
	if fenetre != null:
		return fenetre
	if %Reprendre.visible:
		return %Reprendre
	return %Atelier if %Atelier.visible else null


## L'atelier d'une tour reste à côté du plateau : il ne bloque que la visée.
func _raccourcis_suspendus() -> bool:
	return _fenetre() not in [null, %Atelier]


func _clavier(touche: InputEventKey) -> bool:
	var code: Key = touche.physical_keycode if touche.physical_keycode else touche.keycode
	var combinaison: bool = touche.ctrl_pressed or touche.meta_pressed or touche.alt_pressed
	if _fenetre() == %Reprendre and not combinaison and code in [KEY_P, KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		if not touche.echo:
			%Reprendre.pressed.emit()
		return true
	if not combinaison and not touche.echo and _conseil_repond(code == KEY_ESCAPE, code in [KEY_ENTER, KEY_KP_ENTER]):
		%TutorielSolo.fermer()
		return true
	return super(touche)


## Le conseil passe avant la visée, mais laisse un bouton parcouru recevoir la validation.
func _conseil_repond(retour: bool, validation: bool) -> bool:
	if not %TutorielSolo.visible or _raccourcis_suspendus():
		return false
	return retour or (validation and not get_viewport().gui_get_focus_owner() is BaseButton)


func _action(bouton: JoyButton) -> void:
	if _conseil_repond(bouton == JOY_BUTTON_B, bouton == JOY_BUTTON_A):
		%TutorielSolo.fermer()
	elif _fenetre() != %Reprendre:
		super(bouton)
	elif bouton in [JOY_BUTTON_START, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X]:
		%Reprendre.pressed.emit()


func _fermer_fenetre() -> bool:
	if _fenetre() in [null, _audio, _aide]:
		return super()
	retour_demande.emit()
	return true


func _retour() -> void:
	if _fenetre() == null:
		retour_demande.emit()
	super()


func _choisir_tour(indice: int) -> void:
	tour_demandee.emit(indice)


func _lancer(_manette_active: bool) -> void:
	_appuyer(%WaveButton)


func _basculer_pause() -> void:
	_appuyer(%Hud.bouton_pause)


func _changer_vitesse() -> void:
	_appuyer(%Hud.bouton_vitesse)


func _demarrer() -> void:
	if %Hud.bouton_pause.visible:
		_basculer_pause()
	else:
		super()


func _appuyer(bouton: Button) -> void:
	if bouton.is_visible_in_tree() and not bouton.disabled:
		bouton.pressed.emit()
