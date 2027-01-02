class_name ChatBox
extends VBoxContainer
## Chat de match (coop, puis versus) : fil des messages + saisie.
##
## Vue seulement : l'écran relaie la saisie au serveur (/app/match/{id}/chat) et
## lui passe les messages reçus (/topic/match/{id}/chat, ChatMessageDto). Le texte
## des joueurs est affiché tel quel par des Label, jamais interprété comme du BBCode.

signal message_submitted(text: String)
signal cible_changee(cible: String)

## Messages gardés à l'écran (les plus anciens disparaissent).
const MAX_MESSAGES: int = 100
## Même borne que le serveur (MatchService.sendChat) : rien n'est coupé en silence.
const MAX_LENGTH: int = 300
## Décalage d'une bulle : les miennes à droite, les autres à gauche.
const RETRAIT: int = 18
const INVITATION: String = "Écris un premier mot à l’autre joueur."

const ENVOYER: Texture2D = preload("res://game/hud/solo/icones/reprendre.svg")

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
@onready var _fil: VBoxContainer = VBoxContainer.new()
@onready var _defilement: ScrollContainer = ScrollContainer.new()
@onready var _vide: Label = Label.new()
## Le fil suit les nouveaux messages tant que le joueur ne remonte pas le lire.
var _suivre: bool = true
var _input: LineEdit
var _send: Button


func _ready() -> void:
	var entete: HBoxContainer = HBoxContainer.new()
	add_child(entete)
	var titre: Label = Label.new()
	titre.text = "DISCUSSION"
	titre.theme_type_variation = &"HudRubrique"
	titre.size_flags_horizontal = SIZE_EXPAND_FILL
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	entete.add_child(titre)
	passer.text = "Passer les conseils"
	passer.pressed.connect(_passer)
	passer.theme_type_variation = &"LienConseils"
	entete.add_child(passer)
	_construire_fil()
	suivant.custom_minimum_size.y = 34
	suivant.theme_type_variation = &"CommandeBataille"
	suivant.pressed.connect(_avancer)
	add_child(suivant)
	add_child(_ligne)
	_input = LineEdit.new()
	_input.placeholder_text = "Message…"
	_input.theme_type_variation = &"SaisieDiscussion"
	_input.max_length = MAX_LENGTH
	_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_input.text_submitted.connect(func(_text: String) -> void: _submit())
	_ligne.add_child(_input)
	_send = Button.new()
	_send.icon = ENVOYER
	_send.expand_icon = true
	_send.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_send.custom_minimum_size = Vector2(38, 34)
	_send.tooltip_text = "Envoyer le message"
	_send.accessibility_name = _send.tooltip_text
	_send.theme_type_variation = &"EnvoiMessage"
	_send.pressed.connect(_submit)
	_ligne.add_child(_send)
	ThemeAccueil.adoucir_textes(self, true)
	_commandes()
	_redessiner()
	_input.text_changed.connect(_actualiser_envoi)


func _construire_fil() -> void:
	_defilement.custom_minimum_size.y = 40
	_defilement.size_flags_vertical = SIZE_EXPAND_FILL
	_defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_defilement)
	_fil.theme_type_variation = &"FilDiscussion"
	_fil.size_flags_horizontal = SIZE_EXPAND_FILL
	_fil.size_flags_vertical = SIZE_EXPAND_FILL
	_defilement.add_child(_fil)
	_vide.text = INVITATION
	_vide.theme_type_variation = &"BulleVide"
	_vide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vide.size_flags_vertical = SIZE_EXPAND_FILL
	_fil.add_child(_vide)
	var barre: VScrollBar = _defilement.get_v_scroll_bar()
	barre.changed.connect(_descendre)
	barre.value_changed.connect(func(valeur: float) -> void: _suivre = valeur + barre.page >= barre.max_value - 4)


func _descendre() -> void:
	if _suivre:
		_defilement.scroll_vertical = ceili(_defilement.get_v_scroll_bar().max_value)


func add_message(message: ChatMessageDto, mine: bool) -> void:
	_messages.append({"message": message, "moi": mine})
	if _messages.size() > MAX_MESSAGES:
		_messages.pop_front()
		_redessiner()
	else:
		_ajouter(message, mine)
		_vide.hide()


## Textes affichés, un par ligne (lecture d'écran et tests).
func transcription() -> String:
	var lignes: PackedStringArray = []
	for texte: Node in _fil.find_children("*", "Label", true, false):
		if texte != _vide:
			lignes.append((texte as Label).text)
	return "\n".join(lignes)


func _ajouter(message: ChatMessageDto, moi: bool) -> void:
	_bulle("Toi" if moi else message.username, message.text, &"BulleMoi" if moi else &"BulleAutre",
		&"BulleNomMoi" if moi else &"BulleNomAutre", RETRAIT if moi else 0, 0 if moi else RETRAIT)


func _bulle(nom: String, texte: String, style: StringName, style_nom: StringName, gauche: int, droite: int) -> void:
	var marge: MarginContainer = MarginContainer.new()
	marge.theme_type_variation = &"BulleDecalee"
	marge.add_theme_constant_override(&"margin_left", gauche)
	marge.add_theme_constant_override(&"margin_right", droite)
	_fil.add_child(marge)
	var plaque: PanelContainer = PanelContainer.new()
	plaque.theme_type_variation = style
	marge.add_child(plaque)
	var colonne: VBoxContainer = VBoxContainer.new()
	colonne.theme_type_variation = &"BulleColonne"
	plaque.add_child(colonne)
	for ligne: Array in [[nom, style_nom], [texte, &"BulleTexte"]]:
		var libelle: Label = Label.new()
		libelle.text = ligne[0]
		libelle.theme_type_variation = ligne[1]
		libelle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		libelle.texture_filter = TEXTURE_FILTER_LINEAR
		colonne.add_child(libelle)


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
	for bulle: Node in _fil.get_children():
		if bulle != _vide:
			_fil.remove_child(bulle)
			bulle.queue_free()
	for entree: Dictionary in _messages:
		_ajouter(entree.message, entree.moi)
	# Un seul conseil à la fois, sous les messages déjà reçus.
	if _etape >= 0:
		_bulle("Le Héraut · %d/%d" % [_etape + 1, _conseils.size()], str(_conseils[_etape][1]), &"BulleHeraut", &"BulleNomAutre", 0, 0)
	_vide.visible = _messages.is_empty() and _etape < 0
	_suivre = true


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
