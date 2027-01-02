extends MatchScreen
## Écran versus (rush, 1 contre 1) : chacun défend son château sur son propre
## plateau et dépense son or pour envoyer des ennemis chez l'adversaire, ce qui
## augmente son revenu passif. Le dernier château debout gagne.
##
## Le socle (MatchScreen) gère lobby, connexion, pose, bonus, chat et reprise ;
## ici : envois (catalogue serveur), aperçu de la grille adverse et bilan du duel.
## L'état de jeu arrive par joueur sur /topic/match/{id}/player/{playerId}
## (VersusPlayerView côté serveur).

var _view: VersusViewDto

@onready var _send_box: PanelContainer = %SendBox
@onready var _send_bar: SendBar = %SendBar
@onready var _adversaire: PanneauAdversaire = %Adversaire


func _ready() -> void:
	_send_bar.send_requested.connect(_on_send)
	_send_box.visible = false
	super()


func _cible(nom: String) -> Control:
	match nom:
		"envois": return _send_box
		"adversaire": return _adversaire
	return super(nom)


func _mode() -> String:
	return "VERSUS"


func _mode_label() -> String:
	return "Versus"


func _create_label() -> String:
	return "Créer un duel"


func _partner() -> String:
	return "adversaire"


func _load_mode_catalog() -> String:
	var result: ApiResult = await Api.get_send_catalog()
	if not result.ok:
		return result.error
	_send_bar.setup(SendSpecDto.list_from(result.data), _battle.catalog)
	return ""


func _load_layout(map_id: String) -> void:
	await super(map_id)
	_send_bar.terrain(_layout_id)


func _game_topic(match_id: String) -> String:
	return "/topic/match/%s/player/%s" % [match_id, Session.player_id]


func _read_game(body: Variant) -> MatchSnapshotDto:
	var view: VersusViewDto = VersusViewDto.from_variant(body)
	if view == null:
		return null
	# Le canal du salon peut précéder la vue privée du dernier tick.
	if view.status == "FINISHED" or not view.winner_id.is_empty():
		if view.board != null and view.opponent != null:
			_view = view
		if not view.winner_id.is_empty():
			_match.winner_id = view.winner_id
		if _match.status == "FINISHED":
			_presenter_fin()
		else:
			_end_board()
		return null
	if _match.status == "FINISHED":
		return null
	_view = view
	_show_opponent()
	return view.board


func _presenter_pied() -> void:
	if _view != null:
		%Pied.marquer(Session.username, _view)


func _after_snapshot(snap: MatchSnapshotDto) -> void:
	if _view != null:
		%Entete.revenu(_view.income)
	_send_bar.gold = snap.gold
	_send_bar.busy = snap.status != "RUNNING" or (_view != null and _view.defeated)
	_send_bar.refresh()


func _on_board_shown(shown: bool) -> void:
	_send_box.visible = shown
	if shown:
		_adversaire.presenter(_battle.catalog, _battle.defenses, _layout, _sol)
	else:
		_view = null
		_adversaire.montrer(null)


func _presenter_fin() -> void:
	_end_panel.presenter(_match.winner_id, Session.player_id, _match.wave, _view)


func _show_opponent() -> void:
	if _view != null and _view.opponent != null:
		_adversaire.montrer(_view.opponent)


func _set_online(online: bool) -> void:
	super(online)
	if not online:
		_send_bar.busy = true
		_send_bar.refresh()


func _on_send(type: String) -> void:
	if _match == null or _match.status != "RUNNING" or not _stomp.is_open():
		return
	_stomp.send("/app/match/%s/send" % _match.id, {"type": type})
	Sound.play("ui_click", 0.5)
