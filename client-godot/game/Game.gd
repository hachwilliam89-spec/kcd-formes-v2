extends Control
## Écran de jeu solo : pose de tours au tap, replay des vagues, renforts, classement.
## GrilleSolo dispose les panneaux du HUD (game/hud/solo/) autour du plateau.
##
## Contrôleur : il relaie les intentions du joueur à l'API et transmet les
## réponses aux vues. Le serveur décide de tout (pose, combat, or, bonus,
## déblocages) ; MapView/BattleView dessinent, TickPlayer rejoue, Grid convertit.
## La barre de construction vient du catalogue du serveur (GET /api/v1/towers).

const CONSEIL_SOLKAR: PackedScene = preload("res://ui/campagne/ConseilSolkar.tscn")

const CELL_LABELS: Dictionary = {
	MapLayoutDto.CellKind.DEAD: "décor",
	MapLayoutDto.CellKind.ROAD: "route",
	MapLayoutDto.CellKind.BUILDABLE: "case constructible",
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
## Aperçu de la prochaine vague (null : indisponible, en combat ou partie finie).
var _preview: WavePreviewDto
## Vague en cours de rejeu (bilan affiché à la fin).
var _wave: WaveResultDto
## Réponse de lancement perdue : la vague a peut-être été jouée, à relire avant tout autre envoi.
var _vague_a_verifier: bool = false
var _vitesse: VitesseCombat = VitesseCombat.new()
## « Recommencer » demande une seconde touche pour confirmer.
var _restart_armed: bool = false

@onready var _reprendre: Button = %Reprendre
@onready var _map_area: CadrePlateau = %MapArea
@onready var _map_view: MapView = %MapView
@onready var _battle: BattleView = %BattleView
@onready var _season: SeasonView = %SeasonView
@onready var _ticks: TickPlayer = %TickPlayer
@onready var _hud: BandeauSolo = %Hud
@onready var _duche: PanneauDuche = %Duche
@onready var _livre: LivreBestiaire = %Livre
@onready var _defenses: PanneauDefenses = %Droite
@onready var _pied: PiedSolo = %Pied
@onready var _tower_bar: TowerBar = %TowerBar
@onready var _wave_button: Button = %WaveButton
@onready var _bilan: BilanSolo = %BilanSolo
@onready var _atelier: AtelierTour = %Atelier
@onready var _info: AvisPlateau = %Info
@onready var _back: Button = %Back
@onready var _board_button: Button = %Board
@onready var _restart: Button = %Restart
@onready var _leaderboard: LeaderboardPanel = %Leaderboard
@onready var _tutoriel: TutorielSolo = %TutorielSolo
@onready var _conseils: Button = %Conseils
@onready var _revoir_tutoriel: Button = %RevoirTutoriel
@onready var _fps: Label = %Fps

var _fps_timer: float = 0.0


func _ready() -> void:
	_back.pressed.connect(_on_quit)
	_board_button.visible = not Router.est_campagne_solkar()
	_board_button.pressed.connect(_ouvrir_classement)
	_bilan.classement_demande.connect(_ouvrir_classement)
	_bilan.compte_demande.connect(Router.goto_login)
	_bilan.nouvelle_partie.connect(_new_game)
	_bilan.renfort_choisi.connect(_on_bonus_chosen)
	_bilan.relecture_demandee.connect(_relire_apres_renfort)
	_bilan.visibility_changed.connect(_actualiser_focus)
	_leaderboard.visibility_changed.connect(_actualiser_focus)
	_restart.pressed.connect(_on_restart_pressed)
	_info.conserver = _attend_une_action
	_presenter_panneaux(null)
	_hud.menu_demande.connect(func() -> void: %Menu.visible = not %Menu.visible)
	_hud.bouton_pause.pressed.connect(_basculer_pause)
	_hud.bouton_vitesse.pressed.connect(_basculer_vitesse)
	# La campagne se rejoue telle quelle, sans pause ni accélération.
	_hud.bouton_vitesse.visible = not Router.est_campagne_solkar()
	tree_exited.connect(VitesseCombat.retablir)
	_reprendre.pressed.connect(_basculer_pause)
	%CommandesSolo.tour_demandee.connect(_on_tour_demandee)
	%CommandesSolo.retour_demande.connect(_revenir_en_arriere)
	_wave_button.pressed.connect(_on_wave_pressed)
	_map_area.surface_changee.connect(_placer_carte)
	_map_view.ecouter(_map_area)
	_map_view.case_activee.connect(_on_cell_tapped)
	_atelier.ferme.connect(_select_tower.bind(""))
	_atelier.amelioration_demandee.connect(_on_upgrade_pressed)
	_atelier.priorite_demandee.connect(_on_targeting_pressed)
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
		_tutoriel.reglage_modifie.connect(_actualiser_conseils)
		_conseils.pressed.connect(_tutoriel.basculer)
		_revoir_tutoriel.pressed.connect(_on_revoir_tutoriel)
		_conseils.show()
		_revoir_tutoriel.show()
		_actualiser_conseils()
	_fps.visible = bool(ProjectSettings.get_setting("war_seasons/debug/show_fps", false))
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
	_battle.setup(_layout, decor, Router.est_campagne_solkar())
	_presenter_panneaux(decor)
	_season.setup(_layout, _battle)
	_battle.apercu.configurer(_layout, _map_view, _tower_bar, _season)
	_placer_carte(_map_area.surface)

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
	_atelier.preparer(_battle.defenses, _battle.catalog)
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


func _engager_mission(ordre: String, heros: String, conseil: ConseilSolkar) -> void:
	Router.preparer_mission_solkar = false
	Router.ordre_mission = ordre
	Router.heros_mission = heros
	conseil.hide()
	conseil.queue_free()
	$Layout.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	await _new_game()


func _presenter_panneaux(decor: DecorSet) -> void:
	var carte: String = Router.current_map_id
	_duche.presenter(_battle.catalog, carte, decor)
	_livre.presenter(_battle.catalog, carte, decor)
	_defenses.presenter(_battle.catalog, decor)
	_pied.presenter(_battle.catalog, carte, decor)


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
	_annoncer_vague()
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
		_info.text = ""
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

func _basculer_pause() -> void:
	if not _ticks.playing or Router.est_campagne_solkar():
		return
	if _reprendre.visible:
		_ticks.reprendre()
	else:
		_ticks.pause()
	_actualiser_pause()


func _basculer_vitesse() -> void:
	_vitesse.basculer()
	_hud.presenter_vitesse(_vitesse.rapide)
	_actualiser_pause()


func _actualiser_pause() -> void:
	var combat: bool = _ticks.playing and not Router.est_campagne_solkar()
	var manuelle: bool = combat and _ticks.est_en_pause()
	_hud.presenter_pause(combat, manuelle)
	_reprendre.visible = manuelle
	_vitesse.appliquer(combat and not manuelle, _battle)
	# Les animations saisonnières incluent des tweens liés aux enfants de la carte.
	_map_view.process_mode = Node.PROCESS_MODE_DISABLED if _ticks.est_en_pause() else Node.PROCESS_MODE_INHERIT
	if combat:
		_hud.phase("PAUSE" if manuelle else "EN COMBAT")


func _on_tour_demandee(index: int) -> void:
	if _state == null or _state.is_over() or _busy or _ticks.playing or _state.awaiting_bonus_choice:
		return
	if index >= _tower_bar.catalog.size():
		return
	var raison: String = _tower_bar.select_slot(index)
	if raison.is_empty() and not _battle.apercu.selection.is_empty():
		_select_tower("")
	if not raison.is_empty():
		_info.text = raison


func _revenir_en_arriere() -> void:
	if _leaderboard.visible:
		_leaderboard.hide()
	elif _bilan.visible:
		return
	elif _restart_armed:
		_disarm_restart()
	elif %Menu.visible:
		%Menu.hide()
	elif not _battle.apercu.selection.is_empty():
		_select_tower("")
	else:
		_tower_bar.clear_selection()
		_defenses.choisir(null)
		_map_view.effacer_survol()


func _on_cell_tapped(cell: Vector2i) -> void:
	if _state == null or _state.is_over() or _bilan.visible or (_busy and not _ticks.playing):
		return
	var tower: TowerDto = _battle.tour_affichee(cell)
	if _battle.apercu.inspecter(tower):
		_select_tower(_battle.apercu.selection)
		if not _battle.apercu.selection.is_empty() and not _ticks.playing:
			_tutoriel.astuce("upgrade", [], true)
			_presenter_conseil()
		return
	var spec: TowerSpecDto = _tower_bar.selected_spec()
	if _tower_bar.busy or spec == null:
		_info.text = "Ici : %s%s." % [CELL_LABELS.get(_layout.kind_at(cell), "?"), _season.cell_note(cell)]
		return
	var reason: String = _tower_bar.motif_refus(spec, _layout, cell)
	if not reason.is_empty():
		_info.text = reason
		return
	await _place_tower(cell, spec)


func _on_tower_selected(spec: TowerSpecDto) -> void:
	if not _battle.apercu.selection.is_empty():
		_select_tower("")
	_defenses.choisir(spec)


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
	_info.text = "%s posé%s." % [TowerNames.label(spec.type), _season.cell_note(cell)]
	_tutoriel.tour(spec)
	_conseils_prevision()
	_presenter_conseil()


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
	_info.text = ""
	if mission and Router.ordre_mission == "RESTER_AU_PALAIS":
		_info.text = "%s au palais" % NomsHeros.libelle(Router.heros_mission)
	_hud.set_wave(wave.number)
	_preview = null
	_hud.phase("EN COMBAT")
	_wave_button.hide()
	_tutoriel.suspendre()
	if _sauvegarde != null and wave.game_status == "DEFEAT":
		_sauvegarde.oublier()
	_ticks.play(wave.ticks)
	_actualiser_atelier()
	_actualiser_consigne()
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
	_blesser_les_tours(tick)
	if tick.destroyed_towers.has(_battle.apercu.selection):
		_select_tower("")
	_pied.actualiser_gardien(tick.enemies)
	_season.render(tick.terrain)
	if tick.heros != null:
		_pied.consigne("%s · %d/%d PV" % [NomsHeros.libelle(tick.heros.id), tick.heros.pv, tick.heros.pv_max])
	# PV du château en direct (siège) ; le reste du bandeau ne bouge qu'en fin de vague.
	_battle.afficher_etat_chateau(tick.castle_hp, _state.castle_max_hp)
	_hud.set_castle(tick.castle_hp, _state.castle_max_hp)
	var nouveau: Dictionary = _tutoriel.nouvel_ennemi(tick, _layout.id)
	if not nouveau.is_empty():
		_livre.signaler_nouveau(nouveau["type"], nouveau["titre"], nouveau["texte"])


## Les jauges du plateau et l'atelier suivent le siège sans attendre la fin de la vague.
func _blesser_les_tours(tick: TickDto) -> void:
	if tick.degats_tours.is_empty():
		return
	for tour: TowerDto in _state.towers:
		tour.hp = maxi(0, tour.hp - int(tick.degats_tours.get(tour.id, 0)))
	_actualiser_atelier()


func _on_wave_finished() -> void:
	_actualiser_pause()
	_pied.actualiser_gardien([])
	_actualiser_consigne()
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
	_presenter_atelier()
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
	if _ticks.playing or _state.game_id != partie or _state.wave_number != vague:
		return
	if result.ok:
		_afficher_prevision(result)
	_presenter_conseil()


func _afficher_prevision(result: ApiResult) -> void:
	_preview = WavePreviewDto.from_variant(result.data)
	_annoncer_vague()
	_season.render(null, _preview.terrain if _preview != null else null)
	if not _battle.apercu.selection.is_empty():
		_presenter_atelier()
	_refresh_hud()
	_conseils_prevision()


func _annoncer_vague() -> void:
	_duche.prevoir(_preview.terrain if _preview != null else null)
	_livre.annoncer(_preview)
	var noms: PackedStringArray = []
	if _preview != null:
		for type: String in _preview.enemy_types:
			noms.append(_livre.nom(type))
	_pied.annoncer(_preview, noms)


func _conseils_prevision() -> void:
	if _preview != null and not _busy:
		_tutoriel.prevision(_layout, _preview.terrain, _state.towers)


## Un seul conseil par moment calme : jamais pendant une vague ni devant un choix de renfort.
func _presenter_conseil() -> void:
	if not _busy and not _ticks.playing and not _bilan.visible and not _state.is_over():
		_tutoriel.presenter()


func _actualiser_conseils() -> void:
	_conseils.text = "Conseils : activés" if _tutoriel.est_actif() else "Conseils : désactivés"


func _on_revoir_tutoriel() -> void:
	_tutoriel.revoir()
	%Menu.hide()
	if not _state.is_over():
		_tutoriel.plateau(_layout)
		_conseils_prevision()
		_presenter_conseil()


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
	var occupe: bool = _bilan.visible or _leaderboard.visible
	var mode: Control.FocusBehaviorRecursive = Control.FOCUS_BEHAVIOR_DISABLED if occupe else Control.FOCUS_BEHAVIOR_INHERITED
	$Layout.focus_behavior_recursive = mode
	_bilan.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED if _leaderboard.visible else Control.FOCUS_BEHAVIOR_INHERITED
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
	_presenter_atelier()
	_refresh_hud()


## Relit la meilleure vague du compte ; garde la valeur connue si l'appel échoue.
func _refresh_best_wave() -> void:
	var result: ApiResult = await Api.me()
	if result.ok:
		_best_wave = int(DtoParse.dict(result.data).get("bestWave", _best_wave))


func _refresh_hud() -> void:
	_battle.afficher_etat_chateau(_state.castle_hp, _state.castle_max_hp)
	var next: int = _preview.wave_number if _preview != null else _state.wave_number + 1
	var affichee: int = _state.wave_number if _state.is_over() else next
	_hud.show_state(_state.gold, _state.castle_hp, _state.castle_max_hp, affichee)
	if _state.is_over():
		_wave_button.text = "Nouvelle partie" if Router.ordre_mission.is_empty() else "Retour au conseil"
	elif _state.awaiting_bonus_choice:
		_wave_button.text = "Choisis un bonus"
		_hud.phase("RÉCOMPENSE")
	else:
		_wave_button.text = "Lancer la vague %d" % next
		if not _ticks.playing and Router.ordre_mission.is_empty():
			_hud.phase("PRÉPARATION")
	_set_busy(_busy)


func _set_busy(busy: bool) -> void:
	_busy = busy
	var waiting_bonus: bool = _state != null and _state.awaiting_bonus_choice
	_wave_button.disabled = busy or _state == null or waiting_bonus
	# La défaite propose déjà une nouvelle partie dans le bilan.
	_restart.disabled = busy or _ticks.playing or _state == null or _state.is_over()
	_revoir_tutoriel.disabled = busy or _state == null
	_sync_tower_bar()
	_actualiser_atelier()
	if not busy:
		_actualiser_consigne()
	_bilan.occuper(busy)
	if not Router.est_campagne_solkar() and not busy and not _ticks.playing:
		_bilan.presenter(_state, _best_wave)
		_bilan.cadrer_focus()


# --- Fiche de la tour sélectionnée -------------------------------------------

func _select_tower(tower_id: String) -> void:
	_battle.apercu.selection = tower_id
	_presenter_atelier()
	_actualiser_consigne()


func _actualiser_consigne() -> void:
	if _ticks.playing:
		_pied.consigne(PiedSolo.COMBAT)
	elif _battle.apercu.selection.is_empty():
		_pied.consigne(_consigne_preparation())
	else:
		_pied.consigne("Touche une case libre pour fermer la fiche.")


## Rappelle l'or qui reste à dépenser, à côté du bouton de lancement, sans rien bloquer.
func _consigne_preparation() -> String:
	var achat_possible: bool = _tower_bar.catalog.any(
		func(modele: TowerSpecDto) -> bool: return _tower_bar.unavailable_reason(modele).is_empty())
	if _state == null or _state.towers.is_empty() or _state.awaiting_bonus_choice or not achat_possible:
		return PiedSolo.PREPARATION
	return "Il te reste %d or à dépenser." % _state.gold


## Un avis reste affiché quand le joueur doit répondre : rien d'autre ne le rappelle.
func _attend_une_action() -> bool:
	var bilan_en_attente: bool = _wave != null and not _ticks.playing
	return _state == null or _vague_a_verifier or bilan_en_attente or _state.status == "MISSION_ACCOMPLIE"


func _selected_tower() -> TowerDto:
	if _state == null or _battle.apercu.selection.is_empty():
		return null
	for tower: TowerDto in _state.towers:
		if tower.id == _battle.apercu.selection:
			return tower
	return null


## Les valeurs viennent du serveur : la tour (TowerResponse) et le catalogue pour
## les autres niveaux. L'atelier remplace le panneau des défenses.
func _presenter_atelier() -> void:
	var tour: TowerDto = _selected_tower()
	var modele: TowerSpecDto = _tower_bar.spec_of(tour.type) if tour != null else null
	var ouvert: bool = modele != null and modele.level(tour.level) != null
	_atelier.visible = ouvert
	_defenses.visible = not ouvert
	if not ouvert:
		# Tour détruite en combat ou partie relancée : la sélection tombe.
		_battle.apercu.selection = ""
		return
	var berge: String = ""
	if _layout.is_bank(tour.cell):
		berge = "Berge inondable : hors service pendant les crues (v. %s)." % _layout.flood_waves_label()
	_atelier.presenter(tour, modele, _season.fog_penalty_at(tour.cell), berge)
	_actualiser_atelier()


func _actualiser_atelier() -> void:
	if _atelier.visible:
		_atelier.actualiser(_state.gold, _ticks.playing or _state.is_over(), _busy)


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
	Sound.play("tower_place", 0.7)
	_annoncer_amelioration(tower)


func _annoncer_amelioration(avant: TowerDto) -> void:
	var apres: TowerDto = _selected_tower()
	if apres == null:
		return
	var modele: TowerSpecDto = _tower_bar.spec_of(avant.type)
	var niveau: String = "niveau %d" % apres.level
	if apres.level >= modele.levels.size():
		niveau = "niveau MAX — un vrai pilier !"
	_info.text = "%s : %s (-%d or)" % [TowerNames.label(avant.type), niveau, modele.level(avant.level).upgrade_cost]


func _on_targeting_pressed(mode: String) -> void:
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


# --- Barre de construction ---------------------------------------------------

## Transmet l'état de la partie à la barre (or, tours posées, déblocages, occupation).
func _sync_tower_bar() -> void:
	_tower_bar.best_wave = _best_wave
	_tower_bar.gold = _state.gold if _state != null else 0
	_tower_bar.placed = _state.towers if _state != null else ([] as Array[TowerDto])
	_tower_bar.busy = _busy or _ticks.playing or _state == null or _state.is_over() or _state.awaiting_bonus_choice
	_tower_bar.refresh()


## Met la carte à l'échelle de la surface que le HUD lui laisse.
func _placer_carte(surface: Rect2) -> void:
	var local: Vector2 = _map_view.local_size()
	if local.x <= 0.0 or local.y <= 0.0:
		return
	var facteur: float = minf(surface.size.x / local.x, surface.size.y / local.y)
	_map_view.scale = Vector2.ONE * facteur
	_map_view.position = (surface.size - local * facteur) * 0.5
