class_name ChatBox
extends VBoxContainer
## Chat de match (coop, puis versus) : fil des messages + saisie.
##
## Vue seulement : l'écran relaie la saisie au serveur (/app/match/{id}/chat) et
## lui passe les messages reçus (/topic/match/{id}/chat, ChatMessageDto). Le texte
## des joueurs est ajouté tel quel (add_text), jamais interprété comme du BBCode.

signal message_submitted(text: String)
signal cible_changee(cible: String)

## Messages gardés à l'écran (les plus anciens disparaissent).
const MAX_MESSAGES: int = 100
## Même borne que le serveur (MatchService.sendChat) : rien n'est coupé en silence.
const MAX_LENGTH: int = 300
const MINE_COLOR: Color = Color("#f2c14e")
const OTHER_COLOR: Color = Color("#8fc7ff")

const COOP: Array[Array] = [
	["plateau", "Bienvenue ! Défendez ensemble votre château contre les vagues."],
	["tours", "Posez vos tours depuis les défenses, sur les cases hors du chemin."],
	["plateau", "L'or est commun : concertez-vous avant de dépenser. Chaque vague est plus rude."],
	["chat", "Coordonnez-vous ici, dans le chat. Bonne défense, seigneurs !"],
]
const VERSUS: Array[Array] = [
	["plateau", "Bienvenue, seigneur ! Voici ton champ de bataille — protège ton château."],
	["tours", "Pose tes tours depuis les défenses, sur les cases hors du chemin."],
	["envois", "Dépense ton or ici pour envoyer des créatures chez l'adversaire — ton revenu grimpe."],
	["plateau", "Tous les 50 ennemis tués, un bonus t'attend sur le plateau."],
	["adversaire", "Garde un œil sur l'adversaire ici. Le dernier château debout l'emporte !"],
]

var preference: String = "user://heraut_desactive"
@onready var suivant: Button = Button.new()
@onready var passer: Button = Button.new()
@onready var _ouvrir: Button = Button.new()
var _messages: Array[Dictionary] = []
var _conseils: Array[Array] = []
var _etape: int = -1
@onready var _ligne: HBoxContainer = HBoxContainer.new()
var _log: RichTextLabel
var _input: LineEdit
var _send: Button


func _ready() -> void:
	var entete: HBoxContainer = HBoxContainer.new()
	add_child(entete)
	_ouvrir.text = "Chat"
	_ouvrir.toggle_mode = true
	_ouvrir.toggled.connect(_deplier)
	_ouvrir.size_flags_horizontal = SIZE_EXPAND_FILL
	passer.text = "Passer le tuto ×"
	passer.pressed.connect(_passer)
	for bouton: Button in [_ouvrir, passer, suivant]:
		bouton.theme_type_variation = &"SmallButton"
	entete.add_child(_ouvrir)
	entete.add_child(passer)
	_log = RichTextLabel.new()
	_log.custom_minimum_size = Vector2(0, 88)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.bbcode_enabled = false
	_log.theme_type_variation = &"ChatLog"
	add_child(_log)

	suivant.pressed.connect(_avancer)
	add_child(suivant)
	add_child(_ligne)
	_input = LineEdit.new()
	_input.placeholder_text = "Message…"
	_input.theme_type_variation = &"ChatInput"
	_input.max_length = MAX_LENGTH
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.text_submitted.connect(func(_text: String) -> void: _submit())
	_ligne.add_child(_input)
	_send = Button.new()
	_send.text = "Envoyer"
	_send.theme_type_variation = &"SmallButton"
	_send.pressed.connect(_submit)
	_ligne.add_child(_send)
	_deplier(false)
	_input.text_changed.connect(_actualiser_envoi)


func add_message(message: ChatMessageDto, mine: bool) -> void:
	_messages.append({"message": message, "moi": mine})
	if _messages.size() > MAX_MESSAGES:
		_messages.pop_front()
		_redessiner()
	else:
		_ajouter(message, mine)
	if not _ouvrir.button_pressed:
		_ouvrir.text = "Chat •"


func _ajouter(message: ChatMessageDto, moi: bool) -> void:
	_log.push_color(MINE_COLOR if moi else OTHER_COLOR)
	_log.add_text("Toi : " if moi else "%s : " % message.username)
	_log.pop()
	_log.add_text(message.text)
	_log.newline()


func commencer(mode: String) -> void:
	if FileAccess.file_exists(preference):
		return
	_conseils = VERSUS if mode == "VERSUS" else COOP
	_etape = -1
	_ouvrir.button_pressed = true
	_avancer()


func _avancer() -> void:
	_etape += 1
	if _etape >= _conseils.size():
		terminer()
		return
	suivant.text = "Compris ✓" if _etape == _conseils.size() - 1 else "Suivant →"
	_deplier(true)
	_redessiner()
	_log.scroll_to_paragraph.call_deferred(_etape)
	cible_changee.emit(_conseils[_etape][0])


func _passer() -> void:
	var fichier: FileAccess = FileAccess.open(preference, FileAccess.WRITE)
	if fichier != null:
		fichier.close()
	else:
		push_warning("Impossible de mémoriser le choix du tutoriel.")
	terminer()


func terminer() -> void:
	_etape = -1
	_deplier(_ouvrir.button_pressed)
	_redessiner()
	cible_changee.emit("")


func _deplier(ouvert: bool) -> void:
	_ouvrir.text = "Fermer" if ouvert else "Chat"
	_log.visible = ouvert
	_ligne.visible = ouvert
	suivant.visible = ouvert and _etape >= 0
	passer.visible = suivant.visible


func _unhandled_key_input(evenement: InputEvent) -> void:
	if is_visible_in_tree() and _ouvrir.button_pressed and evenement.is_action_pressed("ui_cancel"):
		_ouvrir.button_pressed = false
		get_viewport().set_input_as_handled()


func _redessiner() -> void:
	_log.clear()
	for index: int in range(_etape + 1):
		_log.push_bgcolor(Color("#e6d6ab"))
		_log.push_color(Color("#43310f"))
		_log.add_text("Le Héraut : " + str(_conseils[index][1]))
		_log.pop()
		_log.pop()
		_log.newline()
	for entree: Dictionary in _messages:
		_ajouter(entree.message, entree.moi)


func clear_messages() -> void:
	_messages.clear()
	_input.clear()
	_ouvrir.button_pressed = false
	terminer()


func set_enabled(enabled: bool) -> void:
	_input.editable = enabled
	_input.placeholder_text = "Message…" if enabled else "Reconnexion…"
	_actualiser_envoi(_input.text)


func _actualiser_envoi(texte: String) -> void:
	_send.disabled = not _input.editable or texte.strip_edges().is_empty()


func _submit() -> void:
	var text: String = _input.text.strip_edges()
	if text.is_empty() or _send.disabled:
		return
	_input.clear()
	_actualiser_envoi("")
	message_submitted.emit(text)
