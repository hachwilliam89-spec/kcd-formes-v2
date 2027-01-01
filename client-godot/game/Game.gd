extends Control
## Écran de jeu solo : bandeau (or, château, vague, aperçu de la suivante), carte,
## pose de tours au tap, replay des vagues, classement.
##
## Contrôleur : il relaie les intentions du joueur à l'API et transmet les
## réponses aux vues. Le serveur décide de tout (pose, combat, or, bonus,
## déblocages) ; MapView/BattleView dessinent, TickPlayer rejoue, Grid convertit.
## La barre de construction vient du catalogue du serveur (GET /api/v1/towers).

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

var _sauvegarde: RepriseSolo
var _layout: MapLayoutDto
var _state: GameStateDto
## Meilleure vague du compte (GET /players/me) : déblocage des tours.
var _best_wave: int = 0
var _busy: bool = false
var _upgrade_button: Button
var _targeting_buttons: Array[Button] = []
## Aperçu de la prochaine vague (null : indisponible, en combat ou partie finie).
var _preview: WavePreviewDto
## Vague en cours de rejeu (bilan affiché à la fin).
var _wave: WaveResultDto
## Réponse de lancement perdue : la vague a peut-être été jouée, à relire avant tout autre envoi.
var _vague_a_verifier: bool = false
## « Recommencer » demande une seconde touche pour confirmer.
var _restart_armed: bool = false

@onready var _reprendre: Button = %Reprendre
@onready var _map_area: Control = %MapArea
@onready var _map_view: MapView = %MapView
@onready var _cadre_carte: NinePatchRect = %CadreCarte
@onready var _battle: BattleView = %BattleView
@onready var _season: SeasonView = %SeasonView
@onready var _ticks: TickPlayer = %TickPlayer
@onready var _title: Label = %MapTitle
@onready var _hud: Hud = %Hud
@onready var _tower_bar: TowerBar = %TowerBar
@onready var _wave_button: Button = %WaveButton
@onready var _bilan: BilanSolo = %BilanSolo
@onready var _tower_card: VBoxContainer = %TowerCard
@onready var _info: Label = %Info
@onready var _back: Button = %Back
@onready var _board_button: Button = %Board
@onready var _restart: Button = %Restart
@onready var _leaderboard: LeaderboardPanel = %Leaderboard
@onready var _tutoriel: TutorielSolo = %TutorielSolo
@onready var _conseils: Button = %Conseils
@onready var _revoir_tutoriel: Button = %RevoirTutoriel
@onready var _fps: Label = %Fps

var _gardien: BarreGardien = BarreGardien.new()
var _fps_timer: float = 0.0


func _ready() -> void:
	resized.connect(_adapter_plateau)
	_adapter_plateau()
	_back.pressed.connect(_on_quit)
	_board_button.visible = not Router.est_campagne_solkar()
	_board_button.pressed.connect(_ouvrir_classement)
	_bilan.classement_demande.connect(_ouvrir_classement)
	_bilan.nouvelle_partie.connect(_new_game)
	_bilan.renfort_choisi.connect(_on_bonus_chosen)
	_bilan.relecture_demandee.connect(_relire_apres_renfort)
	_bilan.visibility_changed.connect(_actualiser_focus)
	_leaderboard.visibility_changed.connect(_actualiser_focus)
	_tutoriel.visibility_changed.connect(_actualiser_focus)
	_restart.pressed.connect(_on_restart_pressed)
	_hud.setup(_battle.catalog, Router.current_map_id)
	_hud.bouton_pause.pressed.connect(_basculer_pause)
	_reprendre.pressed.connect(_basculer_pause)
	_wave_button.pressed.connect(_on_wave_pressed)
	_cadre_carte.texture = TextureCache.get_texture(_battle.catalog.habillage.path_join("panel.png"))
	_map_area.resized.connect(_fit_map)
	_map_view.ecouter(_map_area)
	_map_view.case_activee.connect(_on_cell_tapped)
	%Resume.get_parent().add_child(_gardien)
	_battle.bind(_ticks)
	_ticks.tick_played.connect(_on_tick)
	_ticks.finished.connect(_on_wave_finished)
	var reprise: bool = Router.reprise_solo != null
	if not Router.est_campagne_solkar() and not Session.player_id.is_empty():
		_sauvegarde = Router.reprise_solo
		Router.reprise_solo = null
		if _sauvegarde == null:
			_sauvegarde = RepriseSolo.new(Config.api_base_url(), Session.player_id)
		_tutoriel.ouvrir_compte(Session.player_id)
		_tutoriel.ferme.connect(_fermer_conseil)
		_tutoriel.reglage_modifie.connect(_actualiser_conseils)
		_conseils.pressed.connect(_tutoriel.basculer)
		_revoir_tutoriel.pressed.connect(_on_revoir_tutoriel)
		_conseils.show()
		_revoir_tutoriel.show()
		_actualiser_conseils()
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
	_gardien.presenter(decor)
	_hud.presenter_carte(decor)
	_season.setup(_layout, _battle)
	_battle.apercu.configurer(_layout, _map_view, _tower_bar, _season)
	_fit_map()

	var catalog_result: ApiResult = await Api.get_tower_catalog()
	if not catalog_result.ok:
		_info.text = catalog_result.error
		return
	var catalog: Array[TowerSpecDto] = TowerSpecDto.list_from(catalog_result.data)
	if catalog.is_empty():
		_info.text = "Catalogue des tours illisible"
		return
	await _refresh_best_wave()
	_tower_bar.tower_selected.connect(_on_tower_selected)
	_tower_bar.setup(catalog)
	_tower_bar.illustrer(_battle.defenses, _battle.catalog)
	# Clic seulement sur un choix du joueur (pas sur la tour présélectionnée).
	_tower_bar.tower_selected.connect(func(_spec: TowerSpecDto) -> void: Sound.play("ui_click", 0.5))
	if Router.preparer_mission_solkar:
		_ouvrir_conseil_solkar()
		return
	if reprise:
		await _reprendre_partie()
		return
	await _new_game()


func _reprendre_partie() -> void:
	_set_busy(true)
	_info.text = "Reprise de la partie…"
	if _sauvegarde == null or not _sauvegarde.correspond(Config.api_base_url(), Session.player_id):
		Router.goto_home()
		return
	var resultat: ApiResult = await Api.get_game(_sauvegarde.partie)
	if not _sauvegarde.correspond(Config.api_base_url(), Session.player_id):
		if Session.is_logged_in():
			Router.goto_home()
		return
	var etat: GameStateDto = _sauvegarde.lire(resultat)
	if etat == null:
		_info.text = _sauvegarde.erreur
		_wave_button.text = "Accueil" if _sauvegarde.partie.is_empty() else "Réessayer"
		_wave_button.disabled = false
		return
	_afficher_etat(etat)
	_set_busy(false)
	Sound.music("game")
	_info.text = "Choisis un bonus." if etat.awaiting_bonus_choice else "Partie reprise."
	await _refresh_preview()


func _ouvrir_conseil_solkar() -> void:
	_set_busy(false)
	_info.text = "Conseil de Solkar"
	_hud.phase("MISSION")
	Sound.music("menu")
	var conseil: ConseilSolkar = CONSEIL_SOLKAR.instantiate() as ConseilSolkar
	conseil.mission_choisie.connect(_engager_mission.bind(conseil))
	conseil.annule.connect(Router.goto_atlas)
	add_child(conseil)
	# Le clavier reste dans le conseil durant le choix de recrue.
	$Layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func _engager_mission(ordre: String, heros: String, conseil: ConseilSolkar) -> void:
	Router.preparer_mission_solkar = false
	Router.ordre_mission = ordre
	Router.heros_mission = heros
	conseil.hide()
	conseil.queue_free()
	$Layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	%Menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	await _new_game()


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
	if _busy:
		return
	_set_busy(true)
	_bilan.afficher_erreur("", false)
	_map_view.effacer_survol()
	_battle.apercu.selection = ""
	_hud.phase("PRÉPARATION")
	_ticks.reset()
	Sound.music("game")
	_preview = null
	_hud.show_preview(null)
	_info.text = "Création de la partie…"
	var result: ApiResult = await Api.create_game("Château de %s" % Session.username, _layout.id)
	if not _apply_state_result(result):
		_bilan.afficher_erreur(_info.text, false)
		_set_busy(false)
		return
	if _sauvegarde != null and not _state.is_over() and _sauvegarde.correspond(
			Config.api_base_url(), Session.player_id):
		_sauvegarde.enregistrer(_state.game_id, _layout.id)
	_set_busy(false)
	if Router.ordre_mission.is_empty():
		_info.text = "Choisis une défense, puis une case."
		_tutoriel.plateau(_layout)
	else:
		var ordre: String = "en première ligne" if Router.ordre_mission == "DEPLOYER" else "au palais"
		var nom: String = NomsHeros.libelle(Router.heros_mission)
		_info.text = "%s %s · Place tes tours et défends le palais pendant une vague." % [nom, ordre]
	await _refresh_preview()


## Compteur de perf du spike (réglage war_seasons/debug/show_fps).
func _process(delta: float) -> void:
	if not _fps.visible:
		return
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.5
		_fps.text = "%d fps · %d ennemis" % [Engine.get_frames_per_second(), _battle.enemy_count()]


# --- Entrées du joueur -------------------------------------------------------

func _input(evenement: InputEvent) -> void:
	if not _hud.bouton_pause.visible or %Menu.visible or _leaderboard.visible or _tutoriel.visible:
		return
	var commande: bool = false
	if evenement is InputEventKey:
		if evenement.ctrl_pressed or evenement.alt_pressed or evenement.meta_pressed:
			return
		var code: Key = evenement.physical_keycode if evenement.physical_keycode != KEY_NONE else evenement.keycode
		commande = code == KEY_P or (_reprendre.visible and code in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER])
	elif evenement is InputEventJoypadButton:
		commande = evenement.button_index == JOY_BUTTON_START
		if _reprendre.visible and evenement.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X]:
			commande = true
	if commande and evenement.is_pressed():
		get_viewport().set_input_as_handled()
		if not evenement.is_echo():
			_basculer_pause()


func _basculer_pause() -> void:
	if not _ticks.playing or _tutoriel.visible or Router.est_campagne_solkar():
		return
	if _reprendre.visible:
		_ticks.reprendre()
	else:
		_ticks.pause()
	_actualiser_pause()


func _fermer_conseil() -> void:
	if not _reprendre.visible:
		_ticks.reprendre()
	_actualiser_pause()


func _actualiser_pause() -> void:
	var combat: bool = _ticks.playing and not Router.est_campagne_solkar()
	var manuelle: bool = combat and _ticks.est_en_pause() and not _tutoriel.visible
	_hud.bouton_pause.visible = combat and not _tutoriel.visible
	_hud.bouton_pause.text = "▶" if manuelle else "Ⅱ"
	_hud.bouton_pause.tooltip_text = "Reprendre (P)" if manuelle else "Pause (P)"
	_reprendre.visible = manuelle
	# Les animations saisonnières incluent des tweens liés aux enfants de la carte.
	_map_view.process_mode = Node.PROCESS_MODE_DISABLED if _ticks.est_en_pause() else Node.PROCESS_MODE_INHERIT
	if combat:
		_hud.phase("PAUSE" if manuelle else "COMBAT")


func _unhandled_key_input(event: InputEvent) -> void:
	if Router.preparer_mission_solkar:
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
	if _state == null or _state.is_over() or _busy or _ticks.playing or _leaderboard.visible or _bilan.visible:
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
	if raison.is_empty() and not _battle.apercu.selection.is_empty():
		_select_tower("")
	if not raison.is_empty():
		_info.text = raison
	get_viewport().set_input_as_handled()


func _revenir_en_arriere() -> void:
	if _leaderboard.visible:
		_leaderboard.hide()
	elif _bilan.visible:
		return
	elif _restart_armed:
		_disarm_restart()
	elif not _battle.apercu.selection.is_empty():
		_select_tower("")
	else:
		_tower_bar.clear_selection()
		_hud.presenter_tour(null)
		_map_view.effacer_survol()


func _on_cell_tapped(cell: Vector2i) -> void:
	if _state == null or _state.is_over() or _bilan.visible or (_busy and not _ticks.playing):
		return
	var tower: TowerDto = _battle.tour_affichee(cell)
	if _battle.apercu.inspecter(tower):
		_select_tower(_battle.apercu.selection)
		_info.text = "Choisis une défense, puis une case."
		if not _battle.apercu.selection.is_empty():
			_info.text = "Touche une case libre pour fermer la fiche."
			if not _ticks.playing:
				_tutoriel.astuce("upgrade")
		return
	var spec: TowerSpecDto = _tower_bar.selected_spec()
	if _tower_bar.busy or spec == null:
		_info.text = "Case (%d, %d) : %s%s" % [cell.x, cell.y, CELL_LABELS.get(_layout.kind_at(cell), "?"), _season.cell_note(cell)]
		return
	var reason: String = _tower_bar.motif_refus(spec, _layout, cell)
	if not reason.is_empty():
		_info.text = reason
		return
	await _place_tower(cell, spec)


func _on_tower_selected(spec: TowerSpecDto) -> void:
	if not _battle.apercu.selection.is_empty():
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
	_tutoriel.tour(spec)
	_conseils_prevision()


func _on_wave_pressed() -> void:
	if _wave != null:
		_wave_button.disabled = true
		await _on_wave_finished()
		return
	if _vague_a_verifier:
		await _verifier_vague()
		return
	if _state == null:
		if _sauvegarde == null or _sauvegarde.partie.is_empty():
			Router.goto_home()
		else:
			await _reprendre_partie()
		return
	if _state.is_over():
		if not Router.ordre_mission.is_empty():
			Router.goto_conseil_solkar()
			return
		await _new_game()
		return
	if _busy or _state.awaiting_bonus_choice:
		return
	_set_busy(true)
	_info.text = "Vague %d…" % (_state.wave_number + 1)
	_disarm_restart()
	Sound.play("wave_start")
	Sound.music("game")
	var result: ApiResult
	var mission: bool = not Router.ordre_mission.is_empty()
	if mission:
		result = await Api.jouer_mission(_state.game_id, Router.ordre_mission, Router.heros_mission)
	else:
		result = await Api.start_wave(_state.game_id)
	if result.est_incertain():
		await _verifier_vague()
		return
	if not result.ok:
		_set_busy(false)
		_info.text = result.error
		return
	var wave: WaveResultDto = WaveResultDto.lire_mission(result.data) if mission else WaveResultDto.from_variant(result.data)
	if wave == null:
		await _verifier_vague()
		return
	_wave = wave
	_info.text = "Vague %d en cours…" % wave.number
	if mission and Router.ordre_mission == "RESTER_AU_PALAIS":
		_info.text += " · %s au palais" % NomsHeros.libelle(Router.heros_mission)
	_hud.set_wave(wave.number)
	_preview = null
	_hud.phase("COMBAT")
	_wave_button.hide()
	if _sauvegarde != null and wave.game_status == "DEFEAT":
		_sauvegarde.oublier()
	_ticks.play(wave.ticks)
	_actualiser_pause()


## Le serveur joue la vague avant de répondre : sans réponse, seul l'état de la
## partie dit si elle a eu lieu. Relancer à l'aveugle jouerait la suivante.
func _verifier_vague() -> void:
	_vague_a_verifier = true
	_set_busy(true)
	_info.text = "Connexion perdue. Vérification de la vague…"
	var avant: GameStateDto = _state
	var apercu: WavePreviewDto = _preview
	_preview = null
	if not _apply_state_result(await Api.get_game(avant.game_id)):
		_preview = apercu
		_info.text = "Connexion perdue. Réessaie pour savoir si la vague a été jouée."
		_wave_button.text = "Réessayer"
		_wave_button.disabled = false
		return
	_vague_a_verifier = false
	if _state.wave_number == avant.wave_number:
		_set_busy(false)
		_info.text = "La vague n'a pas été lancée : la connexion a coupé. Tu peux la relancer."
		await _refresh_preview()
		return
	if not Router.ordre_mission.is_empty():
		_terminer_mission(_state)
		return
	await _conclure_vague(_state.gold - avant.gold, avant.castle_hp - _state.castle_hp)


func _on_tick(tick: TickDto) -> void:
	if tick.destroyed_towers.has(_battle.apercu.selection):
		_select_tower("")
	_actualiser_gardien(tick.enemies)
	_season.render(tick.terrain)
	if tick.heros != null:
		_info.text = "%s · %d/%d PV" % [NomsHeros.libelle(tick.heros.id), tick.heros.pv, tick.heros.pv_max]
	# PV du château en direct (siège) ; le reste du bandeau ne bouge qu'en fin de vague.
	_battle.afficher_etat_chateau(tick.castle_hp, _state.castle_max_hp)
	_hud.set_castle(tick.castle_hp, _state.castle_max_hp)
	if _tutoriel.ennemis(tick, _layout.id):
		_ticks.pause()
		_actualiser_pause()


func _actualiser_gardien(ennemis: Array[EnemyStateDto]) -> void:
	_gardien.actualiser(ennemis)
	%Resume.visible = not _gardien.visible
	%Apercu.visible = not _gardien.visible


func _on_wave_finished() -> void:
	_actualiser_pause()
	_actualiser_gardien([])
	_hud.phase("PRÉPARATION")
	_wave_button.show()
	if not Router.ordre_mission.is_empty():
		_terminer_mission(_wave.partie_finale)
		return
	if not _apply_state_result(await Api.get_game(_state.game_id)):
		_wave_button.text = "Réessayer le bilan"
		_wave_button.disabled = false
		return
	await _conclure_vague(_wave.gold_earned, _wave.castle_damage_taken)


## Bilan de la vague (mêmes messages que le web). Sans `_wave`, une coupure a
## emporté les ticks : le joueur n'a pas vu la vague.
func _conclure_vague(earned: int, lost: int) -> void:
	var previous_best: int = _best_wave
	await _refresh_best_wave()
	var number: int = _state.wave_number
	if _state.is_over():
		Sound.music("")
		Sound.play("defeat")
		_info.text = "Le château est tombé à la vague %d. Partie terminée." % number
	elif _wave == null:
		var degats: String = "−%d PV" % lost if lost > 0 else "château intact"
		_info.text = "Vague %d jouée pendant la coupure, sans animation : +%d or, %s." % [number, earned, degats]
	elif lost > 0:
		_info.text = "Vague %d : des ennemis ont atteint le château (−%d PV). +%d or." % [number, lost, earned]
	else:
		_info.text = "Vague %d repoussée — +%d or !" % [number, earned]
	var repoussee: bool = lost <= 0 if _wave == null else _wave.status == "VICTORY"
	if not _state.is_over() and repoussee:
		Sound.play("victory")
	if _state.awaiting_bonus_choice:
		_info.text += "\nPalier atteint : choisis un bonus."
	for spec: TowerSpecDto in _tower_bar.catalog:
		if not spec.is_unlocked(previous_best) and spec.is_unlocked(_best_wave):
			_info.text += "\nNouvelle tour : %s !" % TowerNames.label(spec.type)
	if not _state.is_over():
		_tutoriel.vague_survecue(_layout)
	_wave = null
	_set_busy(false)
	await _refresh_preview()


func _terminer_mission(partie: GameStateDto) -> void:
	_hud.phase("BILAN")
	_state = partie
	_battle.show_towers(_state.towers)
	_rebuild_tower_card()
	_refresh_hud()
	_set_busy(false)
	Sound.music("")
	if _state.status == "MISSION_ACCOMPLIE":
		Sound.play("victory")
		_info.text = "Solkar tient ! Palais à %d/%d PV." % [_state.castle_hp, _state.castle_max_hp]
	else:
		Sound.play("defeat")
		_info.text = "Le palais est tombé."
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
	if not result.ok or _ticks.playing or _state.game_id != partie or _state.wave_number != vague:
		return
	_preview = WavePreviewDto.from_variant(result.data)
	_hud.show_preview(_preview)
	_season.render(null, _preview.terrain if _preview != null else null)
	if not _battle.apercu.selection.is_empty():
		_rebuild_tower_card()
	_refresh_hud()
	_conseils_prevision()


func _conseils_prevision() -> void:
	if _preview != null and not _busy:
		_tutoriel.prevision(_layout, _preview.terrain, _state.towers)


func _actualiser_conseils() -> void:
	_conseils.text = "Conseils : activés" if _tutoriel.est_actif() else "Conseils : désactivés"


func _on_revoir_tutoriel() -> void:
	_tutoriel.revoir()
	%Menu.hide()
	if not _state.is_over():
		_tutoriel.plateau(_layout)
		_conseils_prevision()


## Première touche : demande confirmation ; seconde : abandonne et relance une partie.
func _on_restart_pressed() -> void:
	if not _restart_armed:
		_restart_armed = true
		_restart.text = "Confirmer ?"
		get_tree().create_timer(3.0).timeout.connect(_disarm_restart)
		return
	_disarm_restart()
	await _new_game()


func _disarm_restart() -> void:
	_restart_armed = false
	_restart.text = "Recommencer"


func _on_bonus_chosen(bonus_type: String) -> void:
	if _busy or not _bilan.visible or not _state.awaiting_bonus_choice:
		return
	_set_busy(true)
	_bilan.afficher_erreur("", false)
	var result: ApiResult = await Api.choose_bonus(_state.game_id, bonus_type)
	if not result.ok:
		# Une coupure peut masquer une réponse à un choix déjà enregistré.
		_bilan.afficher_erreur(result.error, result.est_incertain())
		_set_busy(false)
		return
	await _relire_apres_renfort()


func _relire_apres_renfort() -> void:
	_set_busy(true)
	_bilan.afficher_erreur("", true)
	var result: ApiResult = await Api.get_game(_state.game_id)
	if not _apply_state_result(result):
		_bilan.afficher_erreur(_info.text, true)
		_set_busy(false)
		return
	if not _state.awaiting_bonus_choice:
		_info.text = "Bonus appliqué — la prochaine vague peut être lancée."
	_set_busy(false)
	await _refresh_preview()


func _ouvrir_classement() -> void:
	_leaderboard.open(Router.current_map_id)


func _actualiser_focus() -> void:
	if Router.est_campagne_solkar():
		return
	var occupe: bool = _bilan.visible or _leaderboard.visible or _tutoriel.visible
	var mode: Control.FocusBehaviorRecursive = Control.FOCUS_BEHAVIOR_DISABLED if occupe else Control.FOCUS_BEHAVIOR_INHERITED
	$Layout.focus_behavior_recursive = mode
	%Menu.focus_behavior_recursive = mode
	var au_premier_plan: bool = not _leaderboard.visible and not _tutoriel.visible
	_bilan.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if au_premier_plan else Control.FOCUS_BEHAVIOR_DISABLED
	_bilan.cadrer_focus()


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
	if state == null or state.status.is_empty():
		_info.text = "État de partie illisible"
		return false
	if state.is_over() and _sauvegarde != null and _sauvegarde.partie == state.game_id:
		_sauvegarde.oublier()
	_afficher_etat(state)
	return true


func _afficher_etat(state: GameStateDto) -> void:
	_state = state
	_battle.show_towers(_state.towers)
	_rebuild_tower_card()
	_refresh_hud()


## Relit la meilleure vague du compte ; garde la valeur connue si l'appel échoue.
func _refresh_best_wave() -> void:
	var result: ApiResult = await Api.me()
	if result.ok:
		_best_wave = int(DtoParse.dict(result.data).get("bestWave", _best_wave))


func _refresh_hud() -> void:
	_battle.afficher_etat_chateau(_state.castle_hp, _state.castle_max_hp)
	var affichee: int = _preview.wave_number if _preview != null else _state.wave_number
	_hud.show_state(_state.gold, _state.castle_hp, _state.castle_max_hp, affichee)
	var next: int = _preview.wave_number if _preview != null else _state.wave_number + 1
	if _state.is_over():
		_wave_button.text = "Nouvelle partie" if Router.ordre_mission.is_empty() else "Retour au conseil"
	elif _state.awaiting_bonus_choice:
		_wave_button.text = "★ Choisis un bonus"
	else:
		_wave_button.text = "⚔ Lancer la vague %d" % next
	_set_busy(_busy)


func _set_busy(busy: bool) -> void:
	_busy = busy
	var waiting_bonus: bool = _state != null and _state.awaiting_bonus_choice
	_wave_button.disabled = busy or _state == null or waiting_bonus
	# La défaite propose déjà une nouvelle partie dans le bilan.
	_restart.disabled = busy or _ticks.playing or _state == null or _state.is_over()
	_revoir_tutoriel.disabled = busy or _state == null
	_sync_tower_bar()
	_refresh_tower_card()
	_bilan.occuper(busy)
	if not Router.est_campagne_solkar() and not busy and not _ticks.playing:
		_bilan.presenter(_state, _best_wave)
		_bilan.cadrer_focus()


# --- Fiche de la tour sélectionnée -------------------------------------------

func _select_tower(tower_id: String) -> void:
	_battle.apercu.selection = tower_id
	_rebuild_tower_card()
	if _tower_card.visible:
		# Le panneau latéral défile : amener la fiche à l'écran une fois mise en page.
		await get_tree().process_frame
		var scroll: ScrollContainer = _tower_card.get_parent().get_parent() as ScrollContainer
		if scroll != null and _tower_card.visible:
			scroll.ensure_control_visible(_tower_card)


func _selected_tower() -> TowerDto:
	if _state == null or _battle.apercu.selection.is_empty():
		return null
	for tower: TowerDto in _state.towers:
		if tower.id == _battle.apercu.selection:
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
		_battle.apercu.selection = ""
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
	var fog: float = _season.fog_penalty_at(tower.cell)
	if tower.damage > 0:
		lines.append("Dégâts %d%s · portée %.1f%s" % [tower.damage, " → %d" % next.damage if next != null else "",
			tower.range_cells - fog, " → %.1f" % (next.range_cells - fog) if next != null else ""])
	lines.append("PV %d/%d%s" % [tower.hp, tower.max_hp, " → %d" % next.max_hp if next != null else ""])
	if fog > 0.0 and tower.range_cells > 0.0:
		lines.append("Dans la brume : portée −%s." % SeasonView.format_cells(fog))
	if _layout.is_bank(tower.cell):
		lines.append("Berge inondable : hors service pendant les crues (v. %s)." % _layout.flood_waves_label())
	stats.text = "\n".join(lines)
	_tower_card.add_child(stats)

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
	_tower_bar.best_wave = _best_wave
	_tower_bar.gold = _state.gold if _state != null else 0
	_tower_bar.placed = _state.towers if _state != null else ([] as Array[TowerDto])
	_tower_bar.busy = _busy or _ticks.playing or _state == null or _state.is_over() or _state.awaiting_bonus_choice
	_tower_bar.refresh()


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
	_map_view.scale = Vector2(factor, factor)
	_map_view.position = (marge + (avail - local * factor) * 0.5).floor()
	_cadre_carte.position = _map_view.position - marge
	_cadre_carte.size = local * factor + marge * 2
