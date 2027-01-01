class_name MatchScreen
extends Control
## Socle des écrans multijoueur (coop, versus) : lobby (créer / rejoindre par code /
## prêt / démarrer), partie live, pose de tours, bonus, chat et écran de fin.
##
## Contrôleur : relaie les intentions du joueur au serveur par STOMP (StompClient)
## et passe l'état reçu aux vues. Le serveur simule tout (MatchEngine, un tick toutes
## les 120 ms) ; le plateau rejoue ses snapshots avec le même rendu qu'en solo
## (SnapshotFeed → TickPlayer en direct → BattleView). Destinations : voir
## backend MatchStompController et StompMatchBroadcaster.
##
## Robustesse (docs/CLIENT_GODOT.md §4) : reconnexion automatique après une coupure,
## chien de garde si les snapshots cessent d'arriver sur une connexion restée
## ouverte (réseau mobile, appli en arrière-plan), et reprise après un arrêt de
## l'appli : le code de la partie en cours est gardé, rejoindre une partie dont on
## est membre la reprend (Match.addPlayer).
##
## Chaque mode (Coop.gd, Versus.gd) précise ce qui lui est propre en redéfinissant
## les méthodes de la section « Propre au mode ».

## Après une coupure, nouvel essai de connexion au bout de ce délai.
const RECONNECT_SECONDS: float = 3.0
## Partie en cours sans snapshot depuis ce délai : connexion rouverte.
const STALE_SECONDS: float = 4.0
## Code de la partie en cours, gardé pour la reprendre après un arrêt de l'appli
## (une clé par mode : la reprise d'un duel ne s'affiche pas dans la coop).
const RESUME_FILE: String = "user://multi.cfg"

const CELL_LABELS: Dictionary = {
	MapLayoutDto.CellKind.DEAD: "décor",
	MapLayoutDto.CellKind.ROAD: "route",
	MapLayoutDto.CellKind.BUILDABLE: "case constructible",
	MapLayoutDto.CellKind.WATER: "eau",
	MapLayoutDto.CellKind.SPAWN: "entrée ennemie",
	MapLayoutDto.CellKind.CASTLE: "château",
}

## Le cadre du Héraut attire l'œil, puis laisse le plateau libre.
const DUREE_CADRE: float = 6.0

var _cadre: Node2D
## Partie en cours coupée du serveur : rien ne peut être posé avant le prochain état.
var _coupure: bool = false
var _stomp: StompClient
var _match: MatchStateDto
@onready var _gardien: BarreGardien = BarreGardien.new()
var _layout: MapLayoutDto
var _carte: String
var _apercu: Texture2D
var _layout_id: String = ""
var _feed: SnapshotFeed = SnapshotFeed.new()
## Tours du dernier snapshot, au format du rendu.
var _towers: Array[TowerDto] = []
var _subscribed_match: String = ""
## Abonnements propres au match courant (résiliés en le quittant).
var _match_subs: Array[String] = []
var _bonus_count: int = 0
var _choix_en_attente: bool = false
var _attente_snapshot: bool = true
var _dernier_match_quitte: String = ""
var _since_state: float = 0.0
var _reconnect_pending: bool = false
var _leaving: bool = false
var _fps_timer: float = 0.0

@onready var _map_area: Control = %MapArea
@onready var _map_view: MapView = %MapView
@onready var _battle: BattleView = %BattleView
@onready var _season: SeasonView = %SeasonView
@onready var _ticks: TickPlayer = %TickPlayer
@onready var _title: Label = %Title
@onready var _status: Label = %Status
@onready var _lobby: VBoxContainer = %Lobby
@onready var _create: Button = %Create
@onready var _join_row: HBoxContainer = %JoinRow
@onready var _code: LineEdit = %Code
@onready var _join: Button = %Join
@onready var _invitation: Invitation = %Invitation
@onready var _quitter_salon: Button = %QuitterSalon
@onready var _defilement: ScrollContainer = %Scroll
@onready var _players: Label = %Players
@onready var _ready_button: Button = %Ready
@onready var _start: Button = %Start
@onready var _grille: GrilleMulti = $Layout
@onready var _stats: Label = %Stats
@onready var _tower_bar: TowerBar = %TowerBar
@onready var _bonus_box: BonusMulti = %BonusBox
@onready var _chat: ChatBox = %Chat
## Erreur du salon, puis AvisPlateau pendant la partie.
@onready var _info: Control = %ErreurSalon
@onready var _back: Button = %Back
@onready var _fps: Label = %Fps
@onready var _end_panel: Control = %EndPanel
@onready var _replay: Button = %Replay
@onready var _home: Button = %Home


func _ready() -> void:
	Sound.music("menu")
	_back.pressed.connect(_on_quit)
	_home.pressed.connect(_on_quit)
	_replay.pressed.connect(_on_replay)
	_create.pressed.connect(_on_create)
	_join.pressed.connect(_on_join)
	_code.text_submitted.connect(func(_text: String) -> void: _on_join())
	_ready_button.toggled.connect(_on_ready_toggled)
	_start.pressed.connect(_on_start)
	_quitter_salon.pressed.connect(_on_replay)
	_chat.cible_changee.connect(_surligner)
	_chat.message_submitted.connect(_on_chat_submitted)
	_map_area.resized.connect(_fit_map)
	_map_view.ecouter(_map_area)
	_map_view.case_activee.connect(_on_cell_tapped)
	HabillageBataille.charger(_battle.catalog.habillage)
	%CadreCarte.texture = TextureCache.get_texture(_battle.catalog.habillage.path_join("panel.png"))
	%Entete.construire(_battle.catalog, _mode_label(), Session.username)
	%Marque.text = "War Seasons · %s     %s" % [_mode_label(), Session.username]
	%Quitter.pressed.connect(_on_quit)
	%Equipe.add_child(_gardien)
	%Equipe.move_child(_gardien, 0)
	_grille.afficher_partie(false)
	_carte = Router.current_map_id
	_refresh_lobby()
	_ticks.tick_played.connect(func(tick: TickDto) -> void: _gardien.actualiser(tick.enemies))
	_battle.bind(_ticks)
	_fps.visible = bool(ProjectSettings.get_setting("war_seasons/debug/show_fps", false))
	# Le multijoueur n'applique pas les déblocages par vague (MatchService) : tout est proposé.
	_tower_bar.check_unlocks = false
	_tower_bar.busy = true
	_battle.apercu.multijoueur = true
	_tower_bar.tower_selected.connect(func(spec: TowerSpecDto) -> void:
		_battle.apercu.selection = ""
		_presenter_tour(spec)
	)
	_title.text = "Duel des royaumes" if _mode() == "VERSUS" else "Défense en coopération"
	_create.text = _create_label()
	_code.text = _load_resume_code()
	_set_online(false)
	_status.text = "Chargement…"

	var catalog_result: ApiResult = await Api.get_tower_catalog()
	if not catalog_result.ok:
		_status.text = catalog_result.error
		return
	_preparer_defenses(TowerSpecDto.list_from(catalog_result.data))
	_tower_bar.tower_selected.connect(func(_spec: TowerSpecDto) -> void: Sound.play("ui_click", 0.5))
	var error: String = await _load_mode_catalog()
	if not error.is_empty():
		_status.text = error
		return
	# Aperçu de la carte choisie à l'accueil (celle d'une partie créée ici).
	var cartes: ApiResult = await Api.list_maps()
	if not cartes.ok:
		_status.text = cartes.error
		return
	var disponibles: Array = DtoParse.array(cartes.data)
	if disponibles.is_empty():
		_status.text = "Aucun terrain disponible."
		return
	if not disponibles.has(_carte):
		_carte = str(disponibles.front())
	_proposer_cartes(disponibles)
	await _load_layout(_carte)

	_stomp = StompClient.new()
	add_child(_stomp)
	_stomp.connected.connect(_on_connected)
	_stomp.disconnected.connect(_on_disconnected)
	_stomp.message_received.connect(_on_message)
	_stomp.stomp_error.connect(func(text: String) -> void: _grille.afficher_avis("Serveur : %s" % text))
	_stomp.subscribe("/user/queue/match")
	_stomp.subscribe("/user/queue/errors")
	var err: Error = _stomp.open(Config.ws_url(), Session.token)
	_status.text = "Connexion au serveur…" if err == OK else "Connexion impossible (%s)" % error_string(err)
	if err != OK:
		_schedule_reconnect()


func _proposer_cartes(cartes: Array) -> void:
	var groupe: ButtonGroup = ButtonGroup.new()
	for id: String in cartes:
		var bouton: Button = Button.new()
		bouton.theme_type_variation = &"CommandeBataille"
		bouton.disabled = true
		bouton.toggle_mode = true
		bouton.button_group = groupe
		bouton.button_pressed = id == _carte
		bouton.size_flags_horizontal = SIZE_EXPAND_FILL
		bouton.text = "%s\n%s" % [MapNames.SAISONS.get(id, ""), MapNames.label(id)]
		bouton.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bouton.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		bouton.expand_icon = true
		bouton.custom_minimum_size.y = 132
		var decor: DecorSet = DecorSet.load_for(id)
		if decor != null:
			bouton.icon = decor.ground
		bouton.pressed.connect(func() -> void:
			_carte = id
			_load_layout(id)
		)
		%Cartes.add_child(bouton)


func _preparer_defenses(catalogue: Array[TowerSpecDto]) -> void:
	var chiffres: PackedStringArray = []
	for spec: TowerSpecDto in catalogue:
		chiffres.append(_chiffres(spec))
	%Chiffres.possibles = chiffres
	_tower_bar.setup(catalogue)


func _presenter_tour(spec: TowerSpecDto) -> void:
	%Entete.presenter_tour(spec)
	%Chiffres.text = _chiffres(spec)


func _chiffres(spec: TowerSpecDto) -> String:
	if spec.levels.is_empty():
		return ""
	var niveau: TowerSpecDto.Level = spec.levels[0]
	var chiffres: String = "Solidité      %d PV" % niveau.max_hp
	if spec.type != "WALL":
		var cadences: Dictionary = {"ARCHER": "Rapide", "MAGE": "Continue", "CATAPULT": "Lente", "BALLISTA": "Lente"}
		chiffres += "\nDégâts      %d\nPortée      %s\nCadence      %s" % [
			niveau.damage, Nombres.francais(niveau.range_cells), cadences.get(spec.type, "—")]
	return chiffres


func _cible(nom: String) -> Control:
	match nom:
		"plateau": return _map_area
		"tours": return %Defenses
		"chat": return _chat
	return null


func _surligner(nom: String) -> void:
	%Plus.text = "Chat · Duel" if _mode() == "VERSUS" else "Chat"
	if not nom.is_empty() and _grille.size.x <= _grille.size.y:
		%Plus.text = "Conseils du Héraut · " + %Plus.text
	_eteindre_cadre()
	var cible: Control = _cible(nom)
	if cible == null:
		return
	# Le cadre partage le défilement et le rognage de la cible sans participer au placement.
	var cadre: Node2D = Node2D.new()
	_cadre = cadre
	cible.get_parent().add_child(cadre)
	cadre.z_index = 2
	var marge: float = 2.0 if cible == _chat else -2.0
	cadre.draw.connect(func() -> void:
		cadre.draw_rect(cible.get_rect().grow(marge), Color("#facc15"), false, 3)
	)
	cible.item_rect_changed.connect(cadre.queue_redraw)
	cadre.create_tween().tween_callback(cadre.queue_free).set_delay(DUREE_CADRE)


func _eteindre_cadre() -> void:
	if is_instance_valid(_cadre):
		_cadre.queue_free()


func _process(delta: float) -> void:
	_watch_feed(delta)
	if not _fps.visible:
		return
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.5
		_fps.text = "%d fps · %d ennemis" % [Engine.get_frames_per_second(), _battle.enemy_count()]


# --- Propre au mode (redéfini par Coop.gd et Versus.gd) -------------------------

## Mode envoyé à la création du match (MatchMode côté serveur).
func _mode() -> String:
	return "COOP"


## Nom de l'écran, en tête du panneau.
func _mode_label() -> String:
	return "Coop"


func _create_label() -> String:
	return "Créer une partie"


## L'autre joueur, dans les messages (« ton allié », « ton adversaire »).
func _partner() -> String:
	return "allié"


## Données de jeu propres au mode à charger avant de se connecter ; renvoie
## un message d'erreur, vide si tout va bien.
func _load_mode_catalog() -> String:
	return ""


## Destination des états de jeu destinés à ce joueur.
func _game_topic(match_id: String) -> String:
	return "/topic/match/%s/state" % match_id


## Décode un état de jeu reçu sur _game_topic : renvoie le plateau à afficher
## (null s'il n'y en a pas) et met à jour ce que le mode affiche en plus.
func _read_game(body: Variant) -> MatchSnapshotDto:
	return MatchSnapshotDto.from_variant(body)


## Lignes ajoutées sous « Vague · Or · Château ».
func _extra_stats() -> String:
	var joueurs: PackedStringArray = []
	for joueur: MatchStateDto.Player in _match.players:
		joueurs.append(joueur.username)
	return "Or partagé · " + " et ".join(joueurs)


## Appelé après chaque snapshot appliqué (or, état de partie à jour).
func _after_snapshot(_snap: MatchSnapshotDto) -> void:
	pass


func _presenter_fin() -> void:
	_refresh_lobby()
	_status.text = "Partie terminée."
	if _match.wave > 0:
		_status.text = "Partie terminée · Vague %d" % _match.wave


## Le plateau démarre (true) ou le joueur quitte le match (false).
func _on_board_shown(_shown: bool) -> void:
	pass


# --- Connexion -----------------------------------------------------------------

func _on_connected() -> void:
	_set_online(true)
	_since_state = 0.0
	if _match == null:
		_status.text = "Défendez le même château, or partagé. Créez une partie et donnez le code à un ami — ou rejoignez la sienne."
		if _mode() == "VERSUS":
			_status.text = "Chacun défend son château. Dépense ton or pour envoyer des ennemis chez l’adversaire. Dernier debout gagne."
		if not _code.text.is_empty():
			_status.text = "Partie interrompue : son code %s est prérempli, touche Rejoindre pour la reprendre." % _code.text
	elif _match.status == "FINISHED":
		_presenter_fin()
	else:
		# Les abonnements ne rejouent pas la fin diffusée pendant la coupure.
		_stomp.send("/app/match/join", {"code": _match.code})


func _on_disconnected(reason: String) -> void:
	if _leaving:
		return
	_set_online(false)
	# Code 0 ou -1 : fermeture sans motif (réseau coupé), rien d'utile à afficher.
	var detail: String = "" if reason.is_empty() or reason.begins_with("code 0") or reason.begins_with("code -1") else " (%s)" % reason
	_status.text = "Connexion perdue%s. Nouvel essai…" % detail
	_schedule_reconnect()


## Un seul essai programmé à la fois ; les abonnements (match compris) sont
## renvoyés par StompClient à la reconnexion.
func _schedule_reconnect() -> void:
	if _reconnect_pending:
		return
	_reconnect_pending = true
	await get_tree().create_timer(RECONNECT_SECONDS).timeout
	_reconnect_pending = false
	if _leaving or not is_inside_tree() or _stomp.is_open():
		return
	if _stomp.reopen() != OK:
		_schedule_reconnect()


## Chien de garde : une connexion peut rester « ouverte » sans plus rien recevoir
## (réseau mobile coupé sans fermeture, appli suspendue). En partie, le serveur
## diffuse un état toutes les 120 ms : un silence prolongé force la reconnexion.
func _watch_feed(delta: float) -> void:
	if _stomp == null or _leaving or _match == null or _match.status != "RUNNING" or not _ticks.playing:
		return
	if _stomp.state == StompClient.State.IDLE:
		return # coupure déjà détectée, reconnexion programmée
	_since_state += delta
	if _since_state < STALE_SECONDS:
		return
	_since_state = 0.0
	_set_online(false)
	_status.text = "Plus de nouvelles du serveur. Reconnexion…"
	if _stomp.reopen() != OK:
		_schedule_reconnect()


func _on_message(destination: String, body: Variant) -> void:
	if _leaving:
		return
	if destination == "/user/queue/errors":
		_grille.afficher_avis(str(DtoParse.dict(body).get("error", "Action refusée par le serveur")))
		if _choix_en_attente:
			_choix_en_attente = false
			_bonus_box.activer(not _attente_snapshot)
		return
	if _match != null and destination == _game_topic(_match.id):
		_since_state = 0.0
		var snap: MatchSnapshotDto = _read_game(body)
		if snap != null:
			_apply_snapshot(snap)
		return
	if _match != null and _match.status == "RUNNING" and destination == "/topic/match/%s/chat" % _match.id:
		var message: ChatMessageDto = ChatMessageDto.from_variant(body)
		if message != null:
			_chat.add_message(message, message.sender_id == Session.player_id)
		return
	if destination == "/user/queue/match" or (_match != null and destination == "/topic/match/%s" % _match.id):
		var state: MatchStateDto = MatchStateDto.from_variant(body)
		if state != null:
			await _apply_match(state)


# --- Lobby -----------------------------------------------------------------------

func _on_create() -> void:
	_info.text = ""
	_stomp.send("/app/match/create", {"mode": _mode(), "mapId": _carte})


func _on_join() -> void:
	var code: String = _code.text.strip_edges().to_upper()
	if _join.disabled or _match != null:
		return
	if code.length() < 4:
		_info.text = "Entre le code donné par ton %s." % _partner()
		return
	_info.text = ""
	_dernier_match_quitte = ""
	_stomp.send("/app/match/join", {"code": code})


func _on_ready_toggled(pressed: bool) -> void:
	if _match != null and _match.status == "LOBBY":
		_stomp.send("/app/match/%s/ready" % _match.id, {"ready": pressed})


func _on_start() -> void:
	if _match != null and _match.status == "LOBBY":
		_stomp.send("/app/match/%s/start" % _match.id)


func _on_chat_submitted(text: String) -> void:
	if _match != null and _match.status == "RUNNING":
		_stomp.send("/app/match/%s/chat" % _match.id, {"text": text})


func _apply_match(state: MatchStateDto) -> void:
	if state.id == _dernier_match_quitte or (_match != null and state.id != _match.id):
		return
	if state.mode != _mode():
		# Code d'une partie de l'autre mode : on ne la rejoint pas depuis cet écran.
		_info.text = "Ce code est celui d'une partie %s : rejoins-la depuis son écran." % ("coop" if state.mode == "COOP" else "versus")
		# Le serveur vient de nous ajouter à son lobby : on en ressort. (Une partie
		# en cours dont on est déjà membre n'est pas quittée pour autant.)
		if state.status == "LOBBY":
			_stomp.send("/app/match/%s/leave" % state.id)
		return
	if _match != null and _match.status == "FINISHED":
		if state.status != "FINISHED":
			return
		if state.winner_id.is_empty():
			state.winner_id = _match.winner_id
		_match = state
		_presenter_fin()
		return
	_match = state
	if _subscribed_match != state.id:
		_subscribed_match = state.id
		_match_subs.append(_stomp.subscribe("/topic/match/%s" % state.id))
		_match_subs.append(_stomp.subscribe(_game_topic(state.id)))
		_match_subs.append(_stomp.subscribe("/topic/match/%s/chat" % state.id))
	if state.status == "FINISHED":
		_end_board()
		return
	_save_resume_code(state.code)
	if state.map_id != _layout_id:
		await _load_layout(state.map_id)
		if state != _match or state.status == "FINISHED":
			return
	_refresh_lobby()
	if state.status == "RUNNING" and not _ticks.playing and _layout_id == state.map_id:
		_start_board()


func _refresh_lobby() -> void:
	var in_match: bool = _match != null
	var in_lobby: bool = in_match and _match.status in ["LOBBY", "FINISHED"]
	_lobby.visible = not in_match or in_lobby
	_create.visible = not in_match
	_join_row.visible = not in_match
	if _invitation.visible != in_lobby:
		_invitation.visible = in_lobby
		if not _grille.combat:
			_grille.disposer()
	_quitter_salon.visible = in_lobby
	_ready_button.visible = in_lobby
	_start.visible = in_lobby and _match.is_host(Session.player_id)
	%Cartes.visible = not in_match
	%Ou.visible = not in_match
	if not in_match:
		_players.text = ""
		return
	var lines: PackedStringArray = []
	for player: MatchStateDto.Player in _match.players:
		var state: String = "Prêt" if player.ready else "En attente"
		if not player.connected:
			state = "déconnecté"
		var nom: String = player.username
		if _match.is_host(player.id):
			nom = "Hôte · " + nom
		if player.id == Session.player_id:
			nom += " (toi)"
		lines.append("%s · %s" % [nom, state])
	if _match.status == "LOBBY" and _match.players.size() < _match.max_players:
		lines.append("En attente d’un second joueur…")
	_players.text = "\n".join(lines)
	var me: MatchStateDto.Player = _match.player(Session.player_id)
	_ready_button.set_pressed_no_signal(me != null and me.ready)
	_ready_button.text = "Prêt" if _ready_button.button_pressed else "Je suis prêt"
	_start.disabled = _match.status != "LOBBY" or not _match.can_start
	if in_lobby:
		_invitation.presenter(_match.code, _match.map_id, _apercu if _layout_id == _match.map_id else null)
		_status.text = "Il faut deux joueurs prêts pour démarrer." if not _match.can_start else "Tout le monde est prêt !"


## Actions réseau possibles seulement connecté.
func _set_online(online: bool) -> void:
	if not online:
		_attente_snapshot = true
		# Chaque nouvel essai repasse ici : l'explication d'une pose refusée doit rester lisible.
		if _grille.combat and not _coupure:
			_coupure = true
			%Info.conserver = func() -> bool: return _coupure
			_grille.afficher_avis("Connexion perdue. Nouvel essai…")
		_bonus_box.activer(false)
		_tower_bar.busy = true
		_tower_bar.refresh()
	_create.disabled = not online
	_join.disabled = not online
	_ready_button.disabled = not online or (_match != null and _match.status == "FINISHED")
	_start.disabled = not online or _match == null or _match.status != "LOBBY" or not _match.can_start
	_chat.set_enabled(online and (_match == null or _match.status != "FINISHED"))
	%Entete.phase("EN COMBAT" if online else "RECONNEXION")
	for choix: Button in %Cartes.get_children():
		choix.disabled = not online


# --- Partie live ---------------------------------------------------------------

func _start_board() -> void:
	_battle.apercu.selection = ""
	_map_view.effacer_survol()
	_feed = SnapshotFeed.new()
	_feed.castle = _layout.castle if _layout != null else Vector2i(-1, -1)
	_attente_snapshot = true
	_since_state = 0.0
	_lobby.visible = false
	_end_panel.visible = false
	_info = %Info
	_info.text = ""
	_coupure = false
	_grille.afficher_partie(true)
	_ticks.play_live()
	Sound.music("game")
	_on_board_shown(true)
	_defilement.scroll_vertical = 0
	_chat.commencer(_mode())


func _end_board() -> void:
	_match.status = "FINISHED"
	_ticks.stop()
	_battle.apercu.selection = ""
	_map_view.effacer_survol()
	_chat.terminer()
	_chat.set_enabled(false)
	_grille.afficher_partie(false)
	_defilement.scroll_vertical = 0
	_info = %ErreurSalon
	_info.text = ""
	_gardien.hide()
	_tower_bar.busy = true
	_tower_bar.refresh()
	_actualiser_bonus(0, [])
	_clear_resume_code()
	Sound.music("menu")
	_ready_button.disabled = true
	_presenter_fin()


func _apply_snapshot(snap: MatchSnapshotDto) -> void:
	if _match == null or _match.status == "FINISHED":
		return
	if snap.status == "FINISHED":
		_match.wave = snap.wave
		_end_board()
		return
	if _layout == null or _layout_id != _match.map_id:
		return
	if snap.status == "RUNNING" and not _ticks.playing:
		_start_board()
	elif _feed.is_gap(snap):
		# Retour après une coupure : on repart du snapshot reçu, sans interpoler le trou.
		_ticks.play_live()
	if _feed.towers_changed(snap):
		_towers = SnapshotFeed.towers_of(snap, _tower_bar.catalog)
		_battle.show_towers(_towers)
		if not _battle.apercu.selection.is_empty() and _battle.tower_cell(_battle.apercu.selection) == MapView.HORS_CARTE:
			_battle.apercu.selection = ""
			_info.text = ""
	if _coupure:
		_coupure = false
		_grille.afficher_avis("Connexion rétablie.")
	_ticks.push(_feed.to_tick(snap, _towers))
	_season.render(snap.terrain)
	_battle.afficher_etat_chateau(snap.castle_hp, snap.castle_max_hp)
	%Entete.show_state(snap.gold, snap.castle_hp, snap.castle_max_hp, snap.wave)
	_stats.text = _extra_stats()
	_tower_bar.gold = snap.gold
	_tower_bar.placed = _towers
	_tower_bar.busy = snap.status != "RUNNING"
	_tower_bar.refresh()
	if snap.status == "RUNNING":
		_actualiser_bonus(snap.pending_bonuses, snap.bonus_options)
	_after_snapshot(snap)


## Après une coupure, seul le nouvel état du plateau fait foi. Aucun renvoi automatique.
func _actualiser_bonus(nombre: int, options: Array[BonusOptionDto]) -> void:
	if _attente_snapshot or nombre < _bonus_count:
		_choix_en_attente = false
	_attente_snapshot = false
	if nombre == 0 and _bonus_count == 0:
		return
	_bonus_count = nombre
	_bonus_box.presenter(nombre, options)
	_bonus_box.activer(not _choix_en_attente)


func _on_bonus(type: String) -> void:
	if _attente_snapshot or _choix_en_attente or _bonus_count <= 0:
		return
	if _match == null or _match.status != "RUNNING" or not _stomp.is_open():
		return
	_choix_en_attente = _stomp.send("/app/match/%s/bonus" % _match.id, {"type": type})
	_bonus_box.activer(not _choix_en_attente)


func _on_cell_tapped(cell: Vector2i) -> void:
	if _match == null or _match.status != "RUNNING" or not _ticks.playing:
		return
	if _coupure:
		_grille.afficher_avis("Connexion perdue : aucune tour posée. Nouvel essai…")
		return
	if _tower_bar.busy:
		return
	var tour: TowerDto = _battle.tour_affichee(cell)
	if _battle.apercu.inspecter(tour):
		_info.text = ""
		if not _battle.apercu.selection.is_empty():
			_grille.afficher_avis("%s niv. %d" % [TowerNames.label(tour.type), tour.level])
		return
	var spec: TowerSpecDto = _tower_bar.selected_spec()
	if spec == null:
		_info.text = "Ici : %s%s." % [CELL_LABELS.get(_layout.kind_at(cell), "?"), _season.cell_note(cell)]
		return
	var reason: String = _tower_bar.motif_refus(spec, _layout, cell)
	if not reason.is_empty():
		_grille.afficher_avis(reason)
		return
	# Le serveur valide et débite l'or ; la tour apparaît au snapshot suivant,
	# un refus arrive sur /user/queue/errors.
	_stomp.send("/app/match/%s/tower" % _match.id, {"type": spec.type, "x": cell.x, "y": cell.y})
	_info.text = ""
	_eteindre_cadre()


# --- Sortie --------------------------------------------------------------------

## Fin de partie → retour au lobby pour en créer ou rejoindre une autre.
func _on_replay() -> void:
	if _leaving or _match == null:
		return
	_leave_match()
	_defilement.scroll_vertical = 0
	_refresh_lobby()
	if _layout_id != _carte:
		_load_layout(_carte)
	_set_online(_stomp.is_open())
	_status.text = "Crée une nouvelle partie ou rejoins celle de ton %s avec son code." % _partner()


## Quitte le match courant (côté serveur aussi) et vide le plateau.
func _leave_match() -> void:
	Sound.music("menu")
	if _stomp != null:
		_stomp.send("/app/match/%s/leave" % _match.id)
		for id: String in _match_subs:
			_stomp.unsubscribe(id)
	_match_subs.clear()
	_dernier_match_quitte = _match.id
	_match = null
	_subscribed_match = ""
	_clear_resume_code()
	_code.text = ""
	_ticks.reset()
	_towers = []
	_battle.show_towers(_towers)
	_feed = SnapshotFeed.new()
	_actualiser_bonus(0, [])
	_chat.clear_messages()
	_end_panel.visible = false
	_grille.afficher_partie(false)
	_info = %ErreurSalon
	_info.text = ""
	_on_board_shown(false)


func _on_quit() -> void:
	if _leaving:
		return
	_leaving = true
	_ticks.stop()
	if _stomp != null:
		if _match != null:
			_stomp.send("/app/match/%s/leave" % _match.id)
		_stomp.close()
	_clear_resume_code()
	Router.goto_home()


# --- Reprise après un arrêt de l'appli -----------------------------------------

func _resume_section() -> String:
	return _mode().to_lower()


func _load_resume_code() -> String:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(RESUME_FILE) != OK:
		return ""
	return str(cfg.get_value(_resume_section(), "match_code", ""))


func _save_resume_code(code: String) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(RESUME_FILE) # absent la première fois : on part d'un fichier vide
	cfg.set_value(_resume_section(), "match_code", code)
	cfg.save(RESUME_FILE)


func _clear_resume_code() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(RESUME_FILE) != OK:
		return
	if cfg.has_section_key(_resume_section(), "match_code"):
		# Une valeur vide plutôt qu'un fichier vidé, que l'export web n'enregistre pas (RepriseSolo).
		cfg.set_value(_resume_section(), "match_code", "")
		cfg.save(RESUME_FILE)


# --- Carte -----------------------------------------------------------------------

func _load_layout(map_id: String) -> void:
	var result: ApiResult = await Api.get_map_layout(map_id)
	# Une réponse tardive de l’ancien salon ne doit pas remplacer le duché courant.
	var attendue: String = _match.map_id if _match != null else _carte
	if map_id != attendue:
		return
	if not result.ok:
		_info.text = result.error
		return
	var layout: MapLayoutDto = MapLayoutDto.from_variant(result.data)
	if layout == null:
		_info.text = "Carte illisible"
		return
	_layout = layout
	_layout_id = map_id
	# Décor exporté du web (scripts/visual-export) ; absent → cases colorées.
	var decor: DecorSet = DecorSet.load_for(layout.id)
	_map_view.show_layout(layout, decor.ground if decor != null else null)
	_battle.setup(layout, decor)
	_gardien.presenter(decor)
	_season.setup(layout, _battle)
	_battle.apercu.configurer(layout, _map_view, _tower_bar, _season)
	_feed.castle = layout.castle
	_apercu = decor.ground if decor != null else null
	%Entete.terrain(map_id, decor)
	if _tower_bar.get_child_count() > 0 and not _tower_bar.get_child(0).has_node("Libelle"):
		_tower_bar.illustrer(_battle.defenses, _battle.catalog)
	if _tower_bar.selected_spec() != null:
		_presenter_tour(_tower_bar.selected_spec())
	_fit_map()


## Centre la carte dans la zone disponible, à la plus grande échelle qui tient.
func _fit_map() -> void:
	if _layout == null:
		return
	var local: Vector2 = _map_view.local_size()
	var marge: Vector2 = Vector2(6, 6) if %CadreCarte.texture != null else Vector2.ZERO
	var avail: Vector2 = _map_area.size - 2 * marge
	if local.x <= 0.0 or local.y <= 0.0 or avail.x <= 0.0 or avail.y <= 0.0:
		return
	var factor: float = minf(avail.x / local.x, avail.y / local.y)
	_map_view.scale = Vector2(factor, factor)
	_map_view.position = (marge + (avail - local * factor) * 0.5).floor()
	%CadreCarte.position = _map_view.position - marge
	%CadreCarte.size = local * factor + 2 * marge
