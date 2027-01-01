class_name CommandesBataille
extends Node
## Commandes clavier et manette communes au solo et au multijoueur (GameControls.tsx).
## Un seul destinataire par appui, avant les actions ui_accept de Godot.
##
## Chaque mode précise sa fenêtre active et ses actions propres en redéfinissant
## les fonctions de la section « À préciser par mode ».

const DIRECTIONS: Dictionary = {
	KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN, KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT,
	KEY_W: Vector2i.UP, KEY_S: Vector2i.DOWN, KEY_A: Vector2i.LEFT, KEY_D: Vector2i.RIGHT,
}
const CROIX: Dictionary = {
	JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN,
	JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT,
}

@onready var _racine: Control = get_parent()
@onready var _carte: MapView = %MapView
@onready var _plateau: Control = %MapArea
@onready var _tours: TowerBar = %TowerBar
@onready var _audio: AudioMenu = %Audio
@onready var _aide: AideCommandes = %Aide
var _contour: Node2D
var _stick: Vector2 = Vector2.ZERO
var _direction: Vector2i = Vector2i.ZERO
var _prochain: int = 0
var _appuis: Dictionary = {}
var _gachette: bool = false
var _gachette_droite: bool = false


func _ready() -> void:
	_plateau.focus_mode = Control.FOCUS_CLICK
	_plateau.focus_exited.connect(_carte.effacer_survol)
	%Menu.visibility_changed.connect(_liberer)
	get_window().focus_exited.connect(_relacher)
	Input.joy_connection_changed.connect(_connexion)
	set_process(false)


func _connexion(_numero: int, _active: bool) -> void:
	_relacher()


func _relacher() -> void:
	_appuis.clear()
	_stick = Vector2.ZERO
	_gachette = false
	_gachette_droite = false
	_direction = Vector2i.ZERO
	set_process(false)


func _liberer() -> void:
	get_viewport().gui_release_focus()


# --- À préciser par mode -----------------------------------------------------

## Fenêtre qui reçoit les commandes à la place du plateau, null s'il n'y en a pas.
func _fenetre() -> Control:
	if _audio.is_open():
		return _audio
	if _aide.visible:
		return _aide
	if %Menu.visible:
		return %Menu
	return null


## Faux tant que le plateau n'est pas à l'écran.
func _en_partie() -> bool:
	return true


## Les raccourcis de partie attendent la fermeture de la fenêtre active.
func _raccourcis_suspendus() -> bool:
	return _fenetre() != null or not _en_partie()


## Ferme la fenêtre active. Faux si l'appui concerne le plateau.
func _fermer_fenetre() -> bool:
	var panneau: Control = _fenetre()
	if panneau == null:
		return false
	if panneau == _audio:
		_audio.close()
	elif panneau in [_aide, %Menu]:
		panneau.hide()
	return true


func _choisir_tour(indice: int) -> void:
	_tours.select_slot(indice)


## Espace au clavier, X à la manette.
func _lancer(_manette_active: bool) -> void:
	pass


## P au clavier.
func _basculer_pause() -> void:
	pass


## V au clavier, RT à la manette. Sans effet dans une partie en direct.
func _changer_vitesse() -> void:
	pass


## Start à la manette.
func _demarrer() -> void:
	%Menu.show()


# --- Répartition des appuis --------------------------------------------------

func _input(evenement: InputEvent) -> void:
	if evenement is InputEventMouseButton and evenement.pressed:
		if is_instance_valid(_contour):
			_contour.queue_free()
		if _clic_hors_fenetre(evenement.position):
			get_viewport().set_input_as_handled()
		return
	if evenement is InputEventKey:
		if evenement.pressed and _clavier(evenement):
			get_viewport().set_input_as_handled()
	elif evenement is InputEventJoypadButton or evenement is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		_manette(evenement)


## Un clic à côté du menu le ferme sans atteindre le plateau.
func _clic_hors_fenetre(position: Vector2) -> bool:
	if _fenetre() != %Menu or %Menu.get_global_rect().has_point(position):
		return false
	%Menu.hide()
	return true


func _clavier(touche: InputEventKey) -> bool:
	if touche.ctrl_pressed or touche.meta_pressed or touche.alt_pressed:
		return false
	var code: Key = touche.physical_keycode if touche.physical_keycode else touche.keycode
	var actif: Control = get_viewport().gui_get_focus_owner()
	if code == KEY_TAB:
		_parcourir(touche.shift_pressed)
		return true
	if actif is LineEdit:
		if touche.echo and code in [KEY_ENTER, KEY_KP_ENTER]:
			return true
		if code == KEY_ESCAPE:
			_liberer()
			_fermer_fenetre()
			return true
		return false
	if code == KEY_M and _en_partie():
		if not touche.echo:
			Sound.set_muted(not Sound.muted)
		return true
	if actif is Slider and code != KEY_ESCAPE:
		return false
	if code == KEY_ESCAPE:
		if not touche.echo:
			_retour()
		return true
	if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		if touche.echo:
			return true
		if code != KEY_SPACE or actif is BaseButton:
			_valider()
		elif not _raccourcis_suspendus():
			_lancer(false)
		return true
	if DIRECTIONS.has(code):
		if _fenetre() == null and _en_partie():
			_viser(DIRECTIONS[code])
		elif code in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
			_parcourir(code in [KEY_UP, KEY_LEFT])
		return true
	if _raccourcis_suspendus():
		return false
	if code == KEY_P:
		if not touche.echo:
			_basculer_pause()
		return true
	if code == KEY_V:
		if not touche.echo:
			_changer_vitesse()
		return true
	if touche.unicode == "?".unicode_at(0) or code == KEY_QUESTION:
		if not touche.echo:
			_aide.ouvrir()
		return true
	for premier: int in [KEY_1, KEY_KP_1]:
		if code >= premier and code < premier + 9:
			if not touche.echo:
				_choisir_tour(code - premier)
			return true
	return false


func _manette(evenement: InputEvent) -> void:
	if evenement is InputEventJoypadButton:
		var bouton: JoyButton = evenement.button_index
		if evenement.pressed:
			if _appuis.has(bouton):
				return
			_appuis[bouton] = true
			if not CROIX.has(bouton):
				_action(bouton)
		else:
			_appuis.erase(bouton)
	else:
		match evenement.axis:
			JOY_AXIS_LEFT_X: _stick.x = evenement.axis_value
			JOY_AXIS_LEFT_Y: _stick.y = evenement.axis_value
			JOY_AXIS_TRIGGER_LEFT:
				var active: bool = evenement.axis_value >= 0.55
				if active and not _gachette and _en_partie() and not get_viewport().gui_get_focus_owner() is LineEdit:
					Sound.set_muted(not Sound.muted)
				_gachette = active
			JOY_AXIS_TRIGGER_RIGHT:
				var enfoncee: bool = evenement.axis_value >= 0.55
				if enfoncee and not _gachette_droite and not _raccourcis_suspendus():
					_changer_vitesse()
				_gachette_droite = enfoncee
			_: return
	var nouvelle: Vector2i = _lire_direction()
	if nouvelle == _direction:
		return
	_direction = nouvelle
	set_process(_direction != Vector2i.ZERO)
	if is_processing():
		_prochain = Time.get_ticks_msec() + 315
		_deplacer()


func _lire_direction() -> Vector2i:
	if _gachette:
		return Vector2i.ZERO
	for bouton: int in _appuis:
		if not CROIX.has(bouton):
			return Vector2i.ZERO
	for bouton: int in CROIX:
		if _appuis.has(bouton):
			return CROIX[bouton]
	if maxf(absf(_stick.x), absf(_stick.y)) < 0.55:
		return Vector2i.ZERO
	if absf(_stick.x) > absf(_stick.y):
		return Vector2i(int(signf(_stick.x)), 0)
	return Vector2i(0, int(signf(_stick.y)))


func _process(_delta: float) -> void:
	var maintenant: int = Time.get_ticks_msec()
	if maintenant >= _prochain:
		_prochain = maintenant + 110
		_deplacer()


func _deplacer() -> void:
	var actif: Control = get_viewport().gui_get_focus_owner()
	if actif is LineEdit:
		return
	if actif is Slider and _direction.x != 0:
		actif.value += _direction.x * actif.step
	elif _fenetre() != null or not _en_partie() or (actif != null and actif != _plateau):
		_parcourir(_direction.x + _direction.y < 0)
	else:
		_viser(_direction)


func _action(bouton: JoyButton) -> void:
	var actif: Control = get_viewport().gui_get_focus_owner()
	if actif is LineEdit:
		if bouton == JOY_BUTTON_B:
			_liberer()
		return
	if bouton == JOY_BUTTON_B:
		_retour()
		return
	if bouton == JOY_BUTTON_A:
		_valider()
		return
	if _raccourcis_suspendus():
		return
	match bouton:
		JOY_BUTTON_BACK: _aide.ouvrir()
		JOY_BUTTON_START: _demarrer()
		JOY_BUTTON_X: _lancer(true)
		JOY_BUTTON_Y:
			if actif == null or actif == _plateau:
				_parcourir(false)
			else:
				_viser()
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var choix: Array[Control] = []
			_recenser(_tours, choix)
			if choix.is_empty():
				return
			var indice: int = 0
			for i: int in choix.size():
				if (choix[i] as Button).button_pressed:
					indice = posmod(i + (1 if bouton == JOY_BUTTON_RIGHT_SHOULDER else -1), choix.size())
					break
			_tours.select_slot(choix[indice].get_index())
			_viser()


func _retour() -> void:
	if _fermer_fenetre():
		return
	if _plateau.has_focus() or get_viewport().gui_get_focus_owner() is Slider:
		_liberer()
	else:
		_viser()


func _valider() -> void:
	var actif: Control = get_viewport().gui_get_focus_owner()
	var panneau: Control = _fenetre()
	if actif is BaseButton and (panneau == null or panneau.is_ancestor_of(actif)):
		if actif.disabled:
			return
		if _tours.is_ancestor_of(actif):
			_tours.select_slot(actif.get_index())
			_viser()
			return
		if actif.toggle_mode:
			actif.button_pressed = actif.button_group != null or not actif.button_pressed
		actif.pressed.emit()
	elif panneau != null or not _en_partie():
		_parcourir(false)
	elif actif == null or actif == _plateau:
		_viser(Vector2i.ZERO, true)


func _viser(direction: Vector2i = Vector2i.ZERO, valider: bool = false) -> void:
	_plateau.grab_focus()
	_carte.viser(direction, valider)


func _recenser(parent: Node, liste: Array[Control]) -> void:
	for enfant: Node in parent.get_children():
		if enfant is Control and not enfant.is_visible_in_tree():
			continue
		if enfant is BaseButton:
			if not enfant.disabled:
				liste.append(enfant)
		elif enfant is Slider or (enfant is LineEdit and enfant.editable):
			liste.append(enfant)
		else:
			_recenser(enfant, liste)


func _parcourir(inverse: bool, zone: Control = null) -> void:
	var racine: Control = zone if zone != null else _fenetre()
	var choix: Array[Control] = []
	_recenser(racine if racine != null else _racine, choix)
	if choix.is_empty():
		return
	var indice: int = choix.find(get_viewport().gui_get_focus_owner())
	if indice >= 0:
		indice = posmod(indice + (-1 if inverse else 1), choix.size())
	else:
		indice = 0
		for i: int in choix.size():
			var bouton: Button = choix[i] as Button
			if bouton != null and bouton.button_pressed and _est_un_choix(bouton):
				indice = i
				break
	_encadrer(choix[indice])


## Le parcours commence par l'élément déjà choisi de ces listes.
func _est_un_choix(bouton: Button) -> bool:
	return _tours.is_ancestor_of(bouton)


func _encadrer(cible: Control) -> void:
	cible.grab_focus()
	if not cible.has_focus():
		return
	if is_instance_valid(_contour):
		_contour.queue_free()
	_contour = Node2D.new()
	cible.add_child(_contour)
	var ligne: Node2D = _contour
	ligne.z_index = 1
	ligne.draw.connect(func() -> void:
		var cadre: Rect2 = Rect2(Vector2.ZERO, cible.size)
		ligne.draw_rect(cadre.grow(-2), Color("382026"), false, 4)
		ligne.draw_rect(cadre.grow(-1.5), Color("ffdc72"), false, 3)
	)
	cible.resized.connect(ligne.queue_redraw)
	cible.focus_exited.connect(ligne.queue_free, CONNECT_ONE_SHOT)
