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
const HERAUT: Color = Color("#ffda90")
const FOND_HERAUT: Color = Color("#691f2a")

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
	var titre: Label = Label.new()
	titre.text = "Chat"
	titre.theme_type_variation = &"TitreBataille"
	titre.size_flags_horizontal = SIZE_EXPAND_FILL
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	entete.add_child(titre)
	suivant.custom_minimum_size.y = 34
	passer.text = "Passer le tuto ×"
	passer.pressed.connect(_passer)
	passer.theme_type_variation = &"LienConseils"
	suivant.theme_type_variation = &"LancementBataille"
	entete.add_child(passer)
	_log = RichTextLabel.new()
	_log.custom_minimum_size = Vector2(0, 40)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.bbcode_enabled = false
	_log.theme_type_variation = &"ChatLog"
	_log.texture_filter = TEXTURE_FILTER_LINEAR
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
	_send.theme_type_variation = &"CommandeBataille"
	_send.pressed.connect(_submit)
	_ligne.add_child(_send)
	ThemeAccueil.adoucir_textes(self, true)
	_commandes()
	_input.text_changed.connect(_actualiser_envoi)


func add_message(message: ChatMessageDto, mine: bool) -> void:
	_messages.append({"message": message, "moi": mine})
	if _messages.size() > MAX_MESSAGES:
		_messages.pop_front()
		_redessiner()
	else:
		_ajouter(message, mine)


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
	_avancer()


func _avancer() -> void:
	_etape += 1
	if _etape >= _conseils.size():
		terminer()
		return
	suivant.text = "Compris" if _etape == _conseils.size() - 1 else "Suivant ›"
	_commandes()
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
	_commandes()
	_redessiner()
	cible_changee.emit("")


func _commandes() -> void:
	suivant.visible = _etape >= 0
	passer.visible = suivant.visible


func _redessiner() -> void:
	_log.clear()
	for index: int in range(_etape + 1):
		_log.push_bgcolor(FOND_HERAUT)
		_log.push_color(HERAUT)
		_log.add_text("Le Héraut : ")
		_log.pop()
		_log.add_text(str(_conseils[index][1]))
		_log.pop()
		_log.newline()
	for entree: Dictionary in _messages:
		_ajouter(entree.message, entree.moi)


func clear_messages() -> void:
	_messages.clear()
	_input.clear()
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
	# Les touches reviennent au jeu : sinon 1 à 5 s'écriraient dans le chat.
	get_viewport().gui_release_focus()
