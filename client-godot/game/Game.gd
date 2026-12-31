extends Control
## Écran de jeu solo : bandeau (or, château, vague, aperçu de la suivante), carte,
## pose de tours au tap, replay des vagues, classement.
##
## Contrôleur : il relaie les intentions du joueur à l'API et transmet les
## réponses aux vues. Le serveur décide de tout (pose, combat, or, bonus,
## déblocages) ; MapView/BattleView dessinent, TickPlayer rejoue, Grid convertit.
## La barre de construction vient du catalogue du serveur (GET /api/v1/towers).

const PROMOTIONS = preload("res://ui/campagne/PromotionsSolkar.gd")
const REPLIQUES_SOLKAR = preload("res://ui/campagne/RepliquesSolkar.gd")
const CONSEIL_SOLKAR: PackedScene = preload("res://ui/campagne/ConseilSolkar.tscn")

## Priorités de tir (TargetingMode côté serveur) : libellés de présentation.
const TARGETING_MODES: Array[Dictionary] = [
	{"mode": "CLOSEST", "label": "Le plus proche"},
	{"mode": "FIRST", "label": "Le plus avancé"},
	{"mode": "STRONGEST", "label": "Le plus solide"},
]

const CELL_LABELS: Dictionary = {
	MapLayoutDto.CellKind.DEAD: "zone morte (décor)",
	MapLayoutDto.CellKind.ROAD: "route",
	MapLayoutDto.CellKind.BUILDABLE: "constructible",
	MapLayoutDto.CellKind.WATER: "eau",
	MapLayoutDto.CellKind.SPAWN: "entrée ennemie",
	MapLayoutDto.CellKind.CASTLE: "ton château",
}

var _dialogue_ouvert: bool = false
var _file_repliques: Array[String] = []
var _annonce: PanelContainer
var _travelling: Tween
var _grossissement: float = 1.0
var _lecture_restante: float = 0.0
var _layout: MapLayoutDto
var _state: GameStateDto
var _busy: bool = false
## Tour posée sélectionnée (fiche : amélioration, priorité de tir) ; "" = aucune.
var _selected_tower_id: String = ""
var _upgrade_button: Button
var _targeting_buttons: Array[Button] = []
## Aperçu de la prochaine vague (null : indisponible, en combat ou partie finie).
var _preview: WavePreviewDto
## Vague en cours de rejeu (bilan affiché à la fin).
var _wave: WaveResultDto
## « Recommencer » demande une seconde touche pour confirmer.
var _restart_armed: bool = false

@onready var _map_area: Control = %MapArea
@onready var _map_view: MapView = %MapView
@onready var _cadre_carte: NinePatchRect = %CadreCarte
@onready var _battle: BattleView = %BattleView
@onready var _season: SeasonView = %SeasonView
@onready var _ticks: TickPlayer = %TickPlayer
@onready var _title: Label = %MapTitle
@onready var _hud: Hud = %Hud
@onready var _tower_bar: TowerBar = %TowerBar
@onready var _escouade: VBoxContainer = %Escouade
var _ordres: Dictionary = {}
var _heros_a_la_borne: String = ""
var _difficulte: String = ""
var _boutons_heros: Dictionary[String, Button] = {}
const ORDRES: Dictionary = {"DEPLOYER": "Avancer", "TENIR": "Tenir", "RESTER_AU_PALAIS": "Palais"}
const GRADES: Dictionary = {"RECRUE": "Recrue", "RARE": "Rare", "LEGENDAIRE": "Légendaire", "DIVIN": "Divin"}
@onready var _wave_button: Button = %WaveButton
@onready var _bonus_box: VBoxContainer = %BonusBox
@onready var _tower_card: VBoxContainer = %TowerCard
@onready var _info: Label = %Info
@onready var _back: Button = %Back
@onready var _board_button: Button = %Board
@onready var _restart: Button = %Restart
@onready var _leaderboard: LeaderboardPanel = %Leaderboard
@onready var _fps: Label = %Fps

var _fps_timer: float = 0.0


func _ready() -> void:
	resized.connect(_adapter_plateau)
	_adapter_plateau()
	_back.pressed.connect(_on_quit)
	_board_button.visible = not Router.est_campagne_solkar()
	_board_button.pressed.connect(func() -> void: _leaderboard.open(Router.current_map_id))
	_restart.pressed.connect(_on_restart_pressed)
	_hud.setup(_battle.catalog, Router.current_map_id)
	_wave_button.pressed.connect(_on_wave_pressed)
	_cadre_carte.texture = TextureCache.get_texture(_battle.catalog.habillage.path_join("panel.png"))
	_map_area.resized.connect(_fit_map)
	_map_area.gui_input.connect(_on_map_input)
	_battle.bind(_ticks)
	_ticks.tick_played.connect(_on_tick)
	_ticks.finished.connect(_on_wave_finished)
	_fps.visible = bool(ProjectSettings.get_setting("war_seasons/debug/show_fps", false))
	_title.text = "Solkar" if Router.est_campagne_solkar() else MapNames.label(Router.current_map_id)
	_info.text = "Chargement de la carte…"

	var layout_result: ApiResult = await Api.get_map_layout(Router.current_map_id)
	if not layout_result.ok:
		_info.text = layout_result.error
		return
	_layout = MapLayoutDto.from_variant(layout_result.data)
	if _layout == null:
		_info.text = "Carte illisible"
		return
	# Décor exporté du web (scripts/visual-export) ; absent → cases colorées.
	var decor: DecorSet = DecorSet.load_for(_layout.id)
	_map_view.show_layout(_layout, decor.ground if decor != null else null)
	_battle.setup(_layout, decor)
	_hud.presenter_carte(decor)
	_season.setup(_layout, _battle)
	_fit_map()

	var catalog_result: ApiResult = await Api.get_tower_catalog()
	if not catalog_result.ok:
		_info.text = catalog_result.error
		return
	var catalog: Array[TowerSpecDto] = TowerSpecDto.list_from(catalog_result.data)
	if catalog.is_empty():
		_info.text = "Catalogue des tours illisible"
		return
	_tower_bar.tower_selected.connect(_on_tower_selected)
	_tower_bar.setup(catalog)
	_tower_bar.illustrer(_battle.defenses, _battle.catalog)
	# Clic seulement sur un choix du joueur (pas sur la tour présélectionnée).
	_tower_bar.tower_selected.connect(func(_spec: TowerSpecDto) -> void: Sound.play("ui_click", 0.5))
	if Router.preparer_mission_solkar:
		await _reprendre_ou_ouvrir_conseil()
		return
	await _new_game()


func _reprendre_ou_ouvrir_conseil() -> void:
	var resultat: ApiResult = await Api.reprendre_solkar()
	if resultat.status == 204:
		_ouvrir_conseil_solkar()
		return
	if not _apply_state_result(resultat):
		return
	Router.preparer_mission_solkar = false
	Sound.music("game")
	_set_busy(true)
	await _afficher_bilan_mission(0)


func _changer_ordre(fiche: GameStateDto.FicheHeros) -> void:
	var index: int = fiche.possibles.find(_ordres[fiche.id])
	_ordres[fiche.id] = fiche.possibles[(index + 1) % fiche.possibles.size()]
	_afficher_ordre(fiche, fiche.pv)
	_info.text = "%s · %s · %d dégâts · Riposte subie : %d PV" % [
		NomsHeros.libelle(fiche.id), GRADES[fiche.grade], fiche.degats, fiche.riposte]
	if _ordres[fiche.id] == "RESTER_AU_PALAIS":
		_info.text += " · Retour sans soin, terrain perdu."


func _afficher_ordre(fiche: GameStateDto.FicheHeros, pv: int, action: String = "") -> void:
	var bouton: Button = _boutons_heros[fiche.id]
	if action.is_empty():
		action = ORDRES[_ordres[fiche.id]]
	if fiche.absence > 0:
		action = "Repos %d" % fiche.absence
	var xp := "%d XP" % fiche.xp
	if fiche.prochain_seuil > 0:
		xp = "%d/%d XP" % [fiche.xp, fiche.prochain_seuil]
	bouton.text = "%s · %s\n%s · %s\n%d/%d PV" % [
		NomsHeros.libelle(fiche.id), action, GRADES[fiche.grade], xp, pv, fiche.pv_max]
	bouton.tooltip_text = "%s · %d dégâts · −%d PV par riposte" % [GRADES[fiche.grade], fiche.degats, fiche.riposte]


func _promotions(avant: GameStateDto) -> void:
	var tableau := PROMOTIONS.new()
	_map_area.add_child(tableau)
	var changement := false
	for fiche: GameStateDto.FicheHeros in _state.escouade:
		for ancienne: GameStateDto.FicheHeros in avant.escouade:
			if fiche.id != ancienne.id or fiche.grade == ancienne.grade:
				continue
			changement = true
			tableau.ajouter(NomsHeros.libelle(fiche.id), "%s → %s" % [GRADES[ancienne.grade], GRADES[fiche.grade]],
				fiche.degats - ancienne.degats, _battle.catalog.poses_heros(fiche.id, ancienne.grade),
				_battle.catalog.poses_heros(fiche.id, fiche.grade))
	if changement:
		_annonce = tableau
	else:
		tableau.queue_free()


## Le bandeau reste hors de la route du Dragon et laisse passer les clics sur le plateau.
func _annoncer(titre: String, texte: String, duree: float) -> void:
	if is_instance_valid(_annonce):
		_annonce.queue_free()
	var panneau := PanelContainer.new()
	_annonce = panneau
	panneau.theme_type_variation = &"PanneauBataille"
	panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_area.add_child(panneau)
	var colonne := VBoxContainer.new()
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panneau.add_child(colonne)
	for contenu: String in [titre, texte]:
		var ligne := Label.new()
		ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.theme_type_variation = &"RepliqueConseil"
		ligne.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ligne.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ligne.text = contenu
		if contenu == titre:
			ligne.add_theme_color_override("font_color", Color("ffcf71"))
			ligne.add_theme_font_size_override("font_size", 18)
		colonne.add_child(ligne)
	panneau.anchor_left = 0.22
	panneau.anchor_right = 0.94
	panneau.offset_left = 0
	panneau.offset_right = 0
	panneau.modulate.a = 0.0
	panneau.position.y = -18
	var entree := panneau.create_tween()
	entree.tween_property(panneau, "position:y", 10.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	entree.parallel().tween_property(panneau, "modulate:a", 1.0, 0.16)
	entree.tween_interval(duree - 0.46)
	entree.tween_property(panneau, "modulate:a", 0.0, 0.22)
	entree.tween_callback(panneau.queue_free)


func _preparer_sortie() -> void:
	_hud.phase("PRÉPARATION")
	_info.text = "%s · Avancez pour briser les deux bornes avant la fin de la vague %d. Tenir couvre l’assaut." % [
		_state.difficulte.capitalize(), int(_state.seuil["limite"])]
	_escouade.show()
	for enfant: Node in _escouade.get_children():
		_escouade.remove_child(enfant)
		enfant.queue_free()
	_boutons_heros.clear()
	for fiche: GameStateDto.FicheHeros in _state.escouade:
		if not fiche.possibles.has(_ordres.get(fiche.id, "")):
			_ordres[fiche.id] = fiche.ordre
		var bouton: Button = Button.new()
		bouton.theme_type_variation = &"CommandeBataille"
		bouton.custom_minimum_size = Vector2(0, 68)
		bouton.add_theme_font_size_override("font_size", 14)
		bouton.expand_icon = true
		bouton.add_theme_constant_override("icon_max_width", 42)
		var poses: SpriteFrames = _battle.catalog.poses_heros(fiche.id, fiche.grade)
		if poses != null:
			bouton.icon = poses.get_frame_texture(&"repos", 0)
		bouton.pressed.connect(_changer_ordre.bind(fiche))
		bouton.set_meta("modifiable", fiche.possibles.size() > 1)
		_boutons_heros[fiche.id] = bouton
		_escouade.add_child(bouton)
		_afficher_ordre(fiche, fiche.pv)
	_battle.montrer_escouade(_state)
	_refresh_hud()
	_set_busy(false)


func _ouvrir_conseil_solkar() -> void:
	_set_busy(false)
	_info.text = "Conseil de Solkar"
	_hud.phase("MISSION")
	Sound.music("menu")
	var conseil: ConseilSolkar = CONSEIL_SOLKAR.instantiate() as ConseilSolkar
	conseil.mission_choisie.connect(_engager_mission.bind(conseil))
	conseil.annule.connect(Router.goto_atlas)
	add_child(conseil)
	# Le clavier reste dans le conseil pendant la composition de l’escouade.
	$Layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func _engager_mission(ordres: Dictionary, difficulte: String, conseil: ConseilSolkar) -> void:
	Router.preparer_mission_solkar = false
	_difficulte = difficulte
	_ordres = ordres
	conseil.hide()
	conseil.queue_free()
	var lignes: Array = []
	for id: String in ordres:
		if ordres[id] == "DEPLOYER":
			lignes.append_array(REPLIQUES_SOLKAR.lire("choix_" + id))
	await _dialogue_solkar("L’escouade", lignes)
	$Layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	await _new_game()


func _dialogue_solkar(titre: String, lignes: Array) -> void:
	if lignes.is_empty():
		return
	_dialogue_ouvert = true
	$Layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var scene: ConseilSolkar = CONSEIL_SOLKAR.instantiate() as ConseilSolkar
	scene.lignes = lignes
	scene.titre = titre
	add_child(scene)
	await scene.termine
	scene.hide()
	scene.queue_free()
	$Layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_dialogue_ouvert = false


func _interventions(instant: int) -> void:
	for id: String in _wave.interventions.get(instant, []):
		_file_repliques.append(id)
	if _lecture_restante <= 0.0 and not _file_repliques.is_empty():
		_lire_intervention()


func _lire_intervention() -> void:
	var lignes: Array = REPLIQUES_SOLKAR.lire(_file_repliques.pop_front())
	if lignes.is_empty():
		return
	var ligne: Array = lignes[0]
	var texte := str(ligne[1])
	# À 17 caractères par seconde, la phrase du Chevalier disparaissait avant la fin de la lecture.
	_lecture_restante = clampf(texte.length() / 14.0, 2.5, 7.0)
	_annoncer(str(ligne[0]), texte, _lecture_restante)


func _dialogues_bilan() -> void:
	if _lecture_restante > 0.0:
		await get_tree().create_timer(_lecture_restante).timeout
	var lignes: Array = []
	# Un événement du dernier tick reste lisible même si le rejeu s’achève aussitôt.
	for id: String in _file_repliques:
		lignes.append_array(REPLIQUES_SOLKAR.lire(id))
	_file_repliques.clear()
	_lecture_restante = 0.0
	for id: String in _state.dernier_bilan:
		lignes.append_array(REPLIQUES_SOLKAR.lire(id))
	await _dialogue_solkar("Solkar · Vague %d" % _state.wave_number, lignes)


## Le HUD web mesure 665 pixels de haut sur la capture de référence.
func _adapter_plateau() -> void:
	var facteur: float = minf(size.y / 665.0, size.x / 1100.0)
	if facteur <= 0:
		return
	$Layout.scale = Vector2.ONE * facteur
	var taille: Vector2 = size / facteur - Vector2.ONE * 10
	var largeur: float = clampf(taille.x * 0.152, 196, 264)
	# Comme sur le web en grand paysage, les panneaux restent près du plateau.
	taille.x = minf(taille.x, maxf(1100, taille.y * 1.1 + largeur * 2.0))
	$Layout.position = Vector2((size.x - taille.x * facteur) * 0.5, 5 * facteur)
	$Layout.size = taille
	$Layout/Milieu/Gauche.custom_minimum_size.x = largeur
	$Layout/Milieu/Droite.custom_minimum_size.x = largeur


func _new_game() -> void:
	_selected_tower_id = ""
	_hud.phase("PRÉPARATION")
	_ticks.reset()
	_battle.montrer_escouade(null)
	Sound.music("game")
	_preview = null
	_hud.show_preview(null)
	_info.text = "Création de la partie…"
	var mode: String = "HISTOIRE" if Router.est_campagne_solkar() else "SURVIE"
	var result: ApiResult = await Api.create_game("Château de %s" % Session.username, _layout.id, mode, _difficulte)
	if not _apply_state_result(result):
		return
	if not Router.est_campagne_solkar():
		_info.text = "Choisis une défense, puis une case."
	else:
		_preparer_sortie()
	await _refresh_preview()


## Compteur de perf du spike (réglage war_seasons/debug/show_fps).
func _process(delta: float) -> void:
	if _lecture_restante > 0.0 and _ticks.playing:
		_lecture_restante -= delta
		if _lecture_restante <= 0.0:
			if not _file_repliques.is_empty():
				_lire_intervention()
			elif _wave != null:
				_info.text = "Vague %d en cours…" % _wave.number
	if not _fps.visible:
		return
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.5
		_fps.text = "%d fps · %d ennemis" % [Engine.get_frames_per_second(), _battle.enemy_count()]


# --- Entrées du joueur -------------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	if Router.preparer_mission_solkar or _dialogue_ouvert:
		return
	var touche: InputEventKey = event as InputEventKey
	if touche == null or not touche.pressed or touche.echo:
		return
	if touche.ctrl_pressed or touche.meta_pressed or touche.alt_pressed:
		return
	if touche.is_action_pressed("ui_cancel"):
		_revenir_en_arriere()
		get_viewport().set_input_as_handled()
		return
	if _state == null or _state.is_over() or _busy or _ticks.playing or _leaderboard.visible:
		return
	if _state.awaiting_bonus_choice:
		return
	var code: Key = touche.physical_keycode
	var index: int = code - KEY_1
	if code >= KEY_KP_1 and code <= KEY_KP_9:
		index = code - KEY_KP_1
	if index < 0 or index >= _tower_bar.catalog.size():
		return
	var raison: String = _tower_bar.select_slot(index)
	if not raison.is_empty():
		_info.text = raison
	get_viewport().set_input_as_handled()


func _revenir_en_arriere() -> void:
	if _leaderboard.visible:
		_leaderboard.hide()
	elif _restart_armed:
		_disarm_restart()
	elif not _selected_tower_id.is_empty():
		_select_tower("")
	else:
		_tower_bar.clear_selection()
		_hud.presenter_tour(null)
		_map_view.set_selected(Vector2i(-1, -1))


func _on_map_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if _layout == null or _state == null:
		return
	var cell: Vector2i = Grid.local_to_cell(_map_view.transform.affine_inverse() * click.position)
	if not _layout.contains(cell):
		return
	_map_view.set_selected(cell)
	_on_cell_tapped(cell)


func _on_cell_tapped(cell: Vector2i) -> void:
	var tower: TowerDto = _state.tower_at(cell)
	if tower != null:
		# Toucher une tour posée la sélectionne (fiche) : jamais d'or dépensé par surprise.
		_select_tower(tower.id)
		_info.text = "Touche une case libre pour construire, ou une autre tour."
		return
	_select_tower("")
	var spec: TowerSpecDto = _tower_bar.selected_spec()
	if _busy or _ticks.playing or _state.is_over() or spec == null or not TowerBar.fits_cell(spec, _layout, cell):
		_info.text = "Case (%d, %d) : %s%s" % [cell.x, cell.y, CELL_LABELS.get(_layout.kind_at(cell), "?"), _season.cell_note(cell)]
		return
	var reason: String = _tower_bar.unavailable_reason(spec)
	if not reason.is_empty():
		_info.text = reason
		return
	await _place_tower(cell, spec)


func _on_tower_selected(spec: TowerSpecDto) -> void:
	if not _selected_tower_id.is_empty():
		_select_tower("")
	_hud.presenter_tour(spec)
	_info.text = "Choisis une défense, puis une case."


func _place_tower(cell: Vector2i, spec: TowerSpecDto) -> void:
	_set_busy(true)
	var placed: ApiResult = await Api.place_tower(_state.game_id, spec.type, cell)
	if not placed.ok:
		_set_busy(false)
		_info.text = placed.error
		Sound.play("error", 0.6)
		return
	Sound.play("tower_place")
	# TowerResponse ne contient pas l'or restant : on relit l'état complet.
	_apply_state_result(await Api.get_game(_state.game_id))
	_set_busy(false)
	_info.text = "%s posé en (%d, %d)%s." % [TowerNames.label(spec.type), cell.x, cell.y, _season.cell_note(cell)]


func _on_wave_pressed() -> void:
	if is_instance_valid(_annonce):
		_annonce.queue_free()
	if _state != null and _state.is_over():
		if Router.est_campagne_solkar():
			_nouveau_conseil()
			return
		await _new_game()
		return
	_set_busy(true)
	_info.text = "Vague %d…" % (_state.wave_number + 1)
	_disarm_restart()
	Sound.play("wave_start")
	Sound.music("game")
	var result: ApiResult
	var mission: bool = Router.est_campagne_solkar()
	if mission:
		result = await Api.jouer_mission(_state.game_id, _ordres, _state.wave_number + 1)
	else:
		result = await Api.start_wave(_state.game_id)
	if not result.ok:
		# La réponse a pu se perdre après l’enregistrement de la vague.
		if mission and Session.is_logged_in():
			var relu: ApiResult = await Api.get_game(_state.game_id)
			var avant: int = _state.wave_number
			if _apply_state_result(relu) and _state.wave_number > avant:
				_preview = null
				_hud.show_preview(null)
				await _afficher_bilan_mission(0)
				return
		_set_busy(false)
		_info.text = result.error
		return
	var wave: WaveResultDto = WaveResultDto.lire_mission(result.data) if mission else WaveResultDto.from_variant(result.data)
	if wave == null:
		_set_busy(false)
		_info.text = "Réponse du serveur illisible"
		return
	_wave = wave
	_info.text = "Vague %d en cours…" % wave.number
	_hud.set_wave(wave.number)
	_preview = null
	_hud.phase("COMBAT")
	_wave_button.hide()
	if mission:
		_interventions(0)
	_heros_a_la_borne = ""
	_ticks.play(wave.ticks)


func _on_tick(tick: TickDto) -> void:
	_season.render(tick.terrain)
	if _wave != null and _wave.interventions.has(tick.tick):
		_interventions(tick.tick)
	if tick.dragon.get("phase") == "ALERTE":
		_cadrer_dragon()
	if tick.dragon.get("phase") in ["FRAPPE", "RUPTURE"]:
		_heros_a_la_borne = str(tick.dragon["heros"])
	if not tick.heros.is_empty():
		for fiche: GameStateDto.FicheHeros in _state.escouade:
			if tick.heros.has(fiche.id):
				var etat: TickHerosDto = tick.heros[fiche.id]
				var action := ""
				if fiche.id == _heros_a_la_borne:
					action = "Borne"
				elif not etat.duel.is_empty():
					action = "Duel"
				elif etat.charge >= 0:
					action = "Éclipse %d%%" % etat.charge
				_afficher_ordre(fiche, etat.pv, action)
	# PV du château en direct (siège) ; le reste du bandeau ne bouge qu'en fin de vague.
	_battle.afficher_etat_chateau(tick.castle_hp, _state.castle_max_hp)
	_hud.set_castle(tick.castle_hp, _state.castle_max_hp)


func _on_wave_finished() -> void:
	if _travelling != null:
		_travelling.kill()
		_travelling = null
		_regler_plan(1.0)
	_hud.phase("PRÉPARATION")
	_wave_button.show()
	if Router.est_campagne_solkar():
		var avant := _state
		_state = _wave.partie_finale
		await _afficher_bilan_mission(_wave.gold_earned, avant)
		return
	var disponibles: Array[String] = _state.tours_disponibles
	_apply_state_result(await Api.get_game(_state.game_id))
	_set_busy(false)
	# Bilan de la vague (mêmes messages que le web).
	var number: int = _wave.number if _wave != null else _state.wave_number
	var earned: int = _wave.gold_earned if _wave != null else 0
	var lost: int = _wave.castle_damage_taken if _wave != null else 0
	if _state.is_over():
		Sound.music("")
		Sound.play("defeat")
		_info.text = "Le château est tombé à la vague %d. Partie terminée." % number
	elif lost > 0:
		_info.text = "Vague %d : des ennemis ont atteint le château (−%d PV). +%d or." % [number, lost, earned]
	else:
		_info.text = "Vague %d repoussée — +%d or !" % [number, earned]
	if not _state.is_over() and _wave != null and _wave.status == "VICTORY":
		Sound.play("victory")
	if _state.awaiting_bonus_choice:
		_info.text += "\nPalier atteint : choisis un bonus."
	for spec: TowerSpecDto in _tower_bar.catalog:
		if not disponibles.has(spec.type) and _state.tours_disponibles.has(spec.type):
			_info.text += "\nNouvelle tour : %s !" % TowerNames.label(spec.type)
	_wave = null
	await _refresh_preview()


# Écart entre les deux instantanés du serveur. À la reprise, seul le bilan est disponible.
func _reparation_affichee() -> int:
	if _wave == null or _wave.ticks.is_empty():
		return 0
	var dernier: TickDto = _wave.ticks.back()
	var zahir: TickHerosDto = dernier.heros.get("zahir")
	if zahir == null or zahir.pv == 0:
		return 0
	for fiche: GameStateDto.FicheHeros in _state.escouade:
		if fiche.id == zahir.id:
			return fiche.pv - zahir.pv
	return 0


func _afficher_bilan_mission(or_gagne: int, avant: GameStateDto = null) -> void:
	_hud.phase("BILAN")
	_battle.montrer_escouade(_state)
	_battle.show_towers(_state.towers)
	await _dialogues_bilan()
	if avant != null:
		_promotions(avant)
	_rebuild_tower_card()
	if not _state.is_over():
		_preparer_sortie()
		var reparation := _reparation_affichee()
		if reparation > 0:
			_info.text += " · Cuirasse +%d PV" % reparation
		if or_gagne > 0:
			_info.text += " · +%d or" % or_gagne
		_wave = null
		await _refresh_preview()
		return
	_battle.montrer_escouade(null)
	_refresh_hud()
	_set_busy(false)
	Sound.music("")
	if _state.status == "MISSION_ACCOMPLIE":
		Sound.play("victory")
		_info.text = "Solkar tient ! Palais à %d/%d PV." % [_state.castle_hp, _state.castle_max_hp]
		if bool(_state.seuil.get("ferme", false)):
			_info.text = "Brèche fermée · " + _info.text
	else:
		Sound.play("defeat")
		_info.text = "Le palais est tombé." if _state.castle_hp == 0 else "La brèche est restée ouverte."
	_wave = null


## Entre deux vagues : aperçu de la suivante (bandeau : ennemis, nouveautés, Boss ;
## bouton de lancement) et son annonce saisonnière sur le plateau (berges qui
## clignotent, bruine, grêlons, boue et brume à venir).
func _refresh_preview() -> void:
	if _state == null or _state.is_over():
		return
	var partie: String = _state.game_id
	var vague: int = _state.wave_number
	var result: ApiResult = await Api.get_next_wave(partie)
	if not result.ok or _ticks.playing or _state == null or _state.game_id != partie or _state.wave_number != vague:
		return
	_preview = WavePreviewDto.from_variant(result.data)
	_hud.show_preview(_preview)
	_season.render(null, _preview.terrain if _preview != null else null)
	_refresh_hud()


## Première touche : demande confirmation ; seconde : abandonne et relance une partie.
func _on_restart_pressed() -> void:
	if not _restart_armed:
		_restart_armed = true
		_restart.text = "Confirmer ?"
		get_tree().create_timer(3.0).timeout.connect(_disarm_restart)
		return
	_disarm_restart()
	if Router.est_campagne_solkar():
		_nouveau_conseil()
		return
	await _new_game()


## Un retour explicite au conseil ne doit pas redemander le bilan final au serveur.
func _nouveau_conseil() -> void:
	_state = null
	_preview = null
	_ordres.clear()
	_escouade.hide()
	_battle.montrer_escouade(null)
	_battle.show_towers([] as Array[TowerDto])
	Router.preparer_mission_solkar = true
	_ouvrir_conseil_solkar()


func _disarm_restart() -> void:
	_restart_armed = false
	_restart.text = "Recommencer"


func _on_bonus_chosen(bonus_type: String) -> void:
	_set_busy(true)
	var result: ApiResult = await Api.choose_bonus(_state.game_id, bonus_type)
	if not result.ok:
		_set_busy(false)
		_info.text = result.error
		return
	_apply_state_result(await Api.get_game(_state.game_id))
	_set_busy(false)
	_info.text = "Bonus appliqué."


func _on_quit() -> void:
	_ticks.stop()
	if Router.est_campagne_solkar():
		Router.goto_atlas()
	else:
		Router.goto_home()


# --- État et affichage -------------------------------------------------------

## Applique un GameResponse ; renvoie false (et affiche l'erreur) en cas d'échec.
func _apply_state_result(result: ApiResult) -> bool:
	if not result.ok:
		_info.text = result.error
		return false
	var state: GameStateDto = GameStateDto.from_variant(result.data)
	if state == null:
		_info.text = "État de partie illisible"
		return false
	_state = state
	_difficulte = state.difficulte
	_battle.show_towers(_state.towers)
	_rebuild_tower_card()
	_refresh_hud()
	return true


func _refresh_hud() -> void:
	_battle.afficher_etat_chateau(_state.castle_hp, _state.castle_max_hp)
	var affichee: int = _preview.wave_number if _preview != null else _state.wave_number
	_hud.show_state(_state.gold, _state.castle_hp, _state.castle_max_hp, affichee)
	var next: int = _preview.wave_number if _preview != null else _state.wave_number + 1
	if _state.is_over():
		_escouade.hide()
		_wave_button.text = "Nouvelle partie" if not Router.est_campagne_solkar() else "Retour au conseil"
	elif _state.awaiting_bonus_choice:
		_wave_button.text = "★ Choisis un bonus"
	else:
		_wave_button.text = "⚔ Lancer la vague %d" % next
	_rebuild_bonus_box()
	_set_busy(_busy)


func _rebuild_bonus_box() -> void:
	for child: Node in _bonus_box.get_children():
		child.queue_free()
	_bonus_box.visible = _state.awaiting_bonus_choice and not _state.available_bonuses.is_empty()
	for option: BonusOptionDto in _state.available_bonuses:
		var button: Button = Button.new()
		button.text = option.label
		button.tooltip_text = option.description
		button.theme_type_variation = &"CommandeBataille"
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.pressed.connect(_on_bonus_chosen.bind(option.type))
		_bonus_box.add_child(button)


func _set_busy(busy: bool) -> void:
	_busy = busy
	var waiting_bonus: bool = _state != null and _state.awaiting_bonus_choice
	for bouton: Button in _boutons_heros.values():
		bouton.disabled = busy or not bool(bouton.get_meta("modifiable"))
	_wave_button.disabled = busy or _state == null or waiting_bonus
	# Recommencer : pas pendant une vague ni un appel, inutile une fois la partie finie
	# (le bouton de vague propose alors une nouvelle partie).
	_restart.disabled = busy or _ticks.playing or _state == null or _state.is_over()
	_sync_tower_bar()
	_refresh_tower_card()
	for child: Node in _bonus_box.get_children():
		(child as Button).disabled = busy


# --- Fiche de la tour sélectionnée -------------------------------------------

func _select_tower(tower_id: String) -> void:
	_selected_tower_id = tower_id
	_rebuild_tower_card()
	if _tower_card.visible:
		# Le panneau latéral défile : amener la fiche à l'écran une fois mise en page.
		await get_tree().process_frame
		var scroll: ScrollContainer = _tower_card.get_parent().get_parent() as ScrollContainer
		if scroll != null and _tower_card.visible:
			scroll.ensure_control_visible(_tower_card)


func _selected_tower() -> TowerDto:
	if _state == null or _selected_tower_id.is_empty():
		return null
	for tower: TowerDto in _state.towers:
		if tower.id == _selected_tower_id:
			return tower
	return null


## Fiche : niveau, stats (→ niveau suivant), amélioration, priorité de tir.
## Valeurs du serveur : la tour (TowerResponse) et le catalogue pour le niveau suivant.
func _rebuild_tower_card() -> void:
	for child: Node in _tower_card.get_children():
		_tower_card.remove_child(child)
		child.queue_free()
	_upgrade_button = null
	_targeting_buttons.clear()
	var tower: TowerDto = _selected_tower()
	_tower_card.visible = tower != null
	_tower_bar.visible = tower == null
	if tower == null:
		# Tour détruite en combat ou partie relancée : la sélection tombe.
		_selected_tower_id = ""
		return
	var spec: TowerSpecDto = _tower_bar.spec_of(tower.type)
	var max_level: int = spec.levels.size() if spec != null and not spec.levels.is_empty() else tower.level
	var next: TowerSpecDto.Level = spec.level(tower.level + 1) if spec != null and tower.level < max_level else null

	var title: Label = Label.new()
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.theme_type_variation = &"TitreBataille"
	title.text = "%s · niv. %d/%d" % [TowerNames.label(tower.type), tower.level, max_level]
	var retour: Button = Button.new()
	retour.text = "‹ Défenses"
	retour.theme_type_variation = &"CommandeBataille"
	retour.pressed.connect(_select_tower.bind(""))
	_tower_card.add_child(retour)
	_tower_card.add_child(title)

	var stats: Label = Label.new()
	stats.theme_type_variation = &"SmallLabel"
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var lines: PackedStringArray = []
	if tower.damage > 0:
		lines.append("Dégâts %d%s · portée %.1f%s" % [tower.damage, " → %d" % next.damage if next != null else "",
			tower.range_cells, " → %.1f" % next.range_cells if next != null else ""])
	lines.append("PV %d/%d%s" % [tower.hp, tower.max_hp, " → %d" % next.max_hp if next != null else ""])
	var fog: float = _season.fog_penalty_at(tower.cell)
	if fog > 0.0 and tower.range_cells > 0.0:
		lines.append("Dans la brume : portée −%s." % SeasonView.format_cells(fog))
	if _layout.is_bank(tower.cell):
		lines.append("Berge inondable : hors service pendant les crues (v. %s)." % _layout.flood_waves_label())
	stats.text = "\n".join(lines)
	_tower_card.add_child(stats)

	# Mur : structure sans tir, ni amélioration ni priorité (comme sur le web).
	if spec != null and spec.on_corridor:
		return

	if next != null:
		var cost: int = spec.level(tower.level).upgrade_cost
		_upgrade_button = Button.new()
		_upgrade_button.text = "Améliorer : %d or" % cost
		_upgrade_button.theme_type_variation = &"CommandeBataille"
		_upgrade_button.set_meta("cost", cost)
		_upgrade_button.pressed.connect(_on_upgrade_pressed)
		_tower_card.add_child(_upgrade_button)
	else:
		var top: Label = Label.new()
		top.theme_type_variation = &"SmallLabel"
		top.text = "Niveau maximum atteint."
		_tower_card.add_child(top)

	var heading: Label = Label.new()
	heading.theme_type_variation = &"SmallLabel"
	heading.text = "Priorité de tir"
	_tower_card.add_child(heading)
	for option: Dictionary in TARGETING_MODES:
		var mode: String = str(option["mode"])
		var button: Button = Button.new()
		button.text = ("✓ " if tower.targeting_mode == mode else "") + str(option["label"])
		button.theme_type_variation = &"CommandeBataille"
		button.pressed.connect(_on_targeting_pressed.bind(mode, str(option["label"])))
		_tower_card.add_child(button)
		_targeting_buttons.append(button)
	_refresh_tower_card()


## Actions de la fiche : bloquées pendant une vague, un appel en cours ou une partie finie.
func _refresh_tower_card() -> void:
	var locked: bool = _busy or _ticks.playing or _state == null or _state.is_over()
	if _upgrade_button != null:
		_upgrade_button.disabled = locked or _state.gold < int(_upgrade_button.get_meta("cost", 0))
	for button: Button in _targeting_buttons:
		button.disabled = locked


func _on_upgrade_pressed() -> void:
	var tower: TowerDto = _selected_tower()
	if tower == null:
		return
	_set_busy(true)
	var result: ApiResult = await Api.upgrade_tower(_state.game_id, tower.id)
	if not result.ok:
		_set_busy(false)
		_info.text = result.error
		return
	# TowerResponse ne contient pas l'or restant : on relit l'état complet.
	_apply_state_result(await Api.get_game(_state.game_id))
	_set_busy(false)
	var upgraded: TowerDto = _selected_tower()
	_info.text = "%s amélioré au niveau %d." % [TowerNames.label(tower.type), upgraded.level if upgraded != null else tower.level + 1]


func _on_targeting_pressed(mode: String, label: String) -> void:
	var tower: TowerDto = _selected_tower()
	if tower == null or tower.targeting_mode == mode:
		return
	_set_busy(true)
	var result: ApiResult = await Api.set_targeting_mode(_state.game_id, tower.id, mode)
	if not result.ok:
		_set_busy(false)
		_info.text = result.error
		return
	_apply_state_result(await Api.get_game(_state.game_id))
	_set_busy(false)
	_info.text = "Priorité de tir : %s." % label.to_lower()


# --- Barre de construction ---------------------------------------------------

## Transmet l'état de la partie à la barre (or, tours posées, déblocages, occupation).
func _sync_tower_bar() -> void:
	if _state != null:
		_tower_bar.tours_disponibles = _state.tours_disponibles
	_tower_bar.gold = _state.gold if _state != null else 0
	_tower_bar.placed = _state.towers if _state != null else ([] as Array[TowerDto])
	_tower_bar.busy = _busy or _state == null or _state.is_over()
	_tower_bar.refresh()


## Gros plan bref au premier avertissement. La vue large revient même si la cible tombe.
func _cadrer_dragon() -> void:
	if _travelling != null:
		_travelling.kill()
	_travelling = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_travelling.tween_method(_regler_plan, 1.0, 1.48, 0.48)
	_travelling.tween_interval(1.13)
	_travelling.tween_method(_regler_plan, 1.48, 1.0, 0.55)


func _regler_plan(valeur: float) -> void:
	_grossissement = valeur
	_fit_map()


## Centre la carte dans la zone disponible, à la plus grande échelle qui tient.
func _fit_map() -> void:
	if _layout == null:
		return
	var local: Vector2 = _map_view.local_size()
	var marge: Vector2 = Vector2(6, 6) if _cadre_carte.texture != null else Vector2.ZERO
	var avail: Vector2 = _map_area.size - marge * 2
	if local.x <= 0.0 or local.y <= 0.0 or avail.x <= 0.0 or avail.y <= 0.0:
		return
	var factor: float = minf(avail.x / local.x, avail.y / local.y)
	# À Solkar le Dragon est en haut à gauche. Ancrer ce coin pendant le gros plan
	# et garder le cadre à la limite du plateau pour ne pas couper les personnages.
	_map_view.scale = Vector2.ONE * factor * _grossissement
	var surface := (local * _map_view.scale).min(avail)
	_map_view.position = (marge + (avail - surface) * 0.5).floor()
	_cadre_carte.position = _map_view.position - marge
	_cadre_carte.size = surface + marge * 2
