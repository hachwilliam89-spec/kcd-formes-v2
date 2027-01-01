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

@onready var _jauge: Hud.CastleBar = Hud.CastleBar.new()

@onready var _send_box: PanelContainer = %SendBox
@onready var _send_bar: SendBar = %SendBar
@onready var _opp_box: VBoxContainer = %OppBox
@onready var _opp_info: Label = %OppInfo
@onready var _mini: MiniBoard = %MiniBoard


func _ready() -> void:
	_jauge.custom_minimum_size.y = 10
	_opp_box.add_child(_jauge)
	_opp_box.move_child(_jauge, 1)
	_send_bar.send_requested.connect(_on_send)
	_send_box.visible = false
	_opp_box.visible = false
	super()


func _cible(nom: String) -> Control:
	match nom:
		"envois": return _send_box
		"adversaire": return _opp_box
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


func _extra_stats() -> String:
	if _view == null:
		return ""
	var texte: String = "Revenu +%d · %d tués" % [_view.income, _view.score]
	var adverse: VersusViewDto.Opponent = _view.opponent
	if adverse != null:
		if _stats.size.x < 260:
			texte += "\nV%d · %d PV · %d tués" % [adverse.wave, adverse.castle_hp, adverse.score]
		else:
			texte += "   %s · V%d · %d PV · %d tués" % [adverse.username, adverse.wave, adverse.castle_hp, adverse.score]
	return texte


func _after_snapshot(snap: MatchSnapshotDto) -> void:
	if _view != null:
		%Entete.revenu(_view.income)
	_send_bar.gold = snap.gold
	_send_bar.busy = snap.status != "RUNNING" or (_view != null and _view.defeated)
	_send_bar.refresh()


func _on_board_shown(shown: bool) -> void:
	_send_box.visible = shown
	_opp_box.visible = shown
	if shown:
		_mini.setup(_layout)
	else:
		_view = null
		_mini.show_opponent(null)
		_opp_info.text = ""


func _presenter_fin() -> void:
	%Salon.hide()
	%AccueilSalon.hide()
	_end_panel.presenter(_match.winner_id, Session.player_id, _match.wave, _view)


func _show_opponent() -> void:
	if _view == null or _view.opponent == null:
		return
	var opp: VersusViewDto.Opponent = _view.opponent
	_opp_info.text = "Contre %s%s\nChâteau %d/%d · Vague %d · %d tués" % [
		opp.username, " (vaincu)" if opp.defeated else "",
		maxi(opp.castle_hp, 0), opp.castle_max_hp, opp.wave, opp.score]
	_jauge.ratio = float(opp.castle_hp) / maxi(1, opp.castle_max_hp)
	_jauge.queue_redraw()
	var noms: PackedStringArray = []
	for tour: VersusViewDto.Blip in opp.towers:
		var nom: String = TowerNames.label(tour.type)
		if not noms.has(nom):
			noms.append(nom)
	%Legende.text = "Aucune tour posée" if noms.is_empty() else " · ".join(noms)
	_mini.show_opponent(opp)


func _set_online(online: bool) -> void:
	super(online)
	if not online:
		_send_bar.busy = true
		_send_bar.refresh()


func _on_send(type: String) -> void:
	if _match == null or _match.status != "RUNNING" or not _stomp.is_open():
		return
	_stomp.send("/app/match/%s/send" % _match.id, {"type": type})
