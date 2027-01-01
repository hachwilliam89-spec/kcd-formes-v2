extends SceneTree
## Une case visée à la souris, au doigt ou à la manette est celle qui est dessinée
## sous le pointeur. Les événements passent par la fenêtre, comme en jeu, pour
## traverser tous les conteneurs placés entre l'écran et la carte.

const REGLAGE_API: String = "war_seasons/network/api_base_url"
const DELAI_MS: int = 8000
const FENETRES: Array[Vector2i] = [Vector2i(1100, 665), Vector2i(1280, 720), Vector2i(1440, 810),
	Vector2i(1920, 1080), Vector2i(3440, 1440)]
## Coins et centre : un décalage ou une mauvaise échelle se voit sur au moins une case.
const CASES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(8, 6), Vector2i(19, 1), Vector2i(0, 15), Vector2i(19, 15)]

var _serveur: Node
var _jeu: Control
var _carte: MapView
var _activees: Array[Vector2i] = []
var _echecs: int = 0


func _initialize() -> void:
	_verifier.call_deferred()


func _verifier() -> void:
	var son: Node = root.get_node("Sound")
	son.muted = true
	await _ouvrir()
	for fenetre: Vector2i in FENETRES:
		root.size = fenetre
		for image: int in 3:
			await process_frame
		_exiger(_jeu.get_node("Layout").mesures.taille == MesuresSolo.surface(fenetre), "La disposition suit %s" % fenetre)
		for cellule: Vector2i in CASES:
			_cliquer(cellule, fenetre)
			_toucher(cellule, fenetre)
		_viser_a_la_manette(fenetre)
	_jeu.queue_free()
	_serveur.queue_free()
	son.music("")
	await create_timer(0.8).timeout
	quit(1 if _echecs else 0)


func _cliquer(cellule: Vector2i, fenetre: Vector2i) -> void:
	_activees.clear()
	for appui: bool in [true, false]:
		var clic: InputEventMouseButton = InputEventMouseButton.new()
		clic.button_index = MOUSE_BUTTON_LEFT
		clic.pressed = appui
		clic.position = _ecran(cellule)
		clic.global_position = clic.position
		root.push_input(clic)
	_exiger(_carte.survol == cellule, "La souris vise %s au lieu de %s en %s" % [_carte.survol, cellule, fenetre])
	_exiger(_activees == [cellule], "Le clic active %s au lieu de %s en %s" % [_activees, cellule, fenetre])


## Godot traduit le doigt en souris : on passe par Input pour garder cette traduction.
func _toucher(cellule: Vector2i, fenetre: Vector2i) -> void:
	_activees.clear()
	for appui: bool in [true, false]:
		var doigt: InputEventScreenTouch = InputEventScreenTouch.new()
		doigt.pressed = appui
		doigt.position = _ecran(cellule)
		Input.parse_input_event(doigt)
		Input.flush_buffered_events()
	_exiger(_activees == [cellule], "Le doigt active %s au lieu de %s en %s" % [_activees, cellule, fenetre])


func _viser_a_la_manette(fenetre: Vector2i) -> void:
	_bouton(JOY_BUTTON_DPAD_LEFT)
	var visee: Vector2i = _carte.survol
	_exiger(visee != MapView.HORS_CARTE, "La croix vise une case en %s" % fenetre)
	_activees.clear()
	_bouton(JOY_BUTTON_A)
	_exiger(_activees == [visee], "A active la case visée en %s" % fenetre)
	# Le repère doré est dessiné sur la case que la souris trouve au même endroit.
	var centre: Vector2 = _carte._repere.get_global_transform_with_canvas() * (Vector2.ONE * Grid.CELL_SIZE * 0.5)
	_exiger((root.get_final_transform() * centre).distance_to(_ecran(visee)) < 0.5, "Le repère couvre la case en %s" % fenetre)
	_cliquer(visee, fenetre)


## Position, en pixels de la fenêtre, où la case est réellement dessinée.
func _ecran(cellule: Vector2i) -> Vector2:
	return root.get_final_transform() * (_carte.get_global_transform_with_canvas() * Grid.cell_center(cellule))


func _bouton(code: JoyButton) -> void:
	for appui: bool in [true, false]:
		var bouton: InputEventJoypadButton = InputEventJoypadButton.new()
		bouton.button_index = code
		bouton.pressed = appui
		root.push_input(bouton)


func _ouvrir() -> void:
	_serveur = load("res://tests/doublures/ServeurSolo.gd").new()
	_serveur.taille = Vector2i(20, 16)
	root.add_child(_serveur)
	ProjectSettings.set_setting(REGLAGE_API, _serveur.demarrer())
	root.get_node("Session").player_id = "essai"
	root.get_node("Router").current_map_id = "hiver"
	_jeu = load("res://game/Game.tscn").instantiate()
	root.add_child(_jeu)
	_carte = _jeu._map_view
	_carte.case_activee.connect(func(cellule: Vector2i) -> void: _activees.append(cellule))
	if _jeu._tutoriel.est_actif():
		_jeu._tutoriel.basculer()
	var limite: int = Time.get_ticks_msec() + DELAI_MS
	while _jeu._state == null or _jeu._wave_button.disabled or root.get_node("Api").get_child_count() > 0:
		if Time.get_ticks_msec() > limite:
			_exiger(false, "Attente trop longue : " + _jeu._info.text)
			return
		await process_frame


func _exiger(condition: bool, message: String) -> void:
	if condition:
		return
	_echecs += 1
	push_error(message)
