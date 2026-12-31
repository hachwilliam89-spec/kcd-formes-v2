extends Control
## Connexion / inscription.
##
## Seule vérification locale : champs non vides. Les contraintes (longueur du
## pseudo, du mot de passe, format de l'email) restent au backend, qui renvoie
## un message d'erreur affiché tel quel — pas de règle dupliquée côté client.

enum Mode { LOGIN, REGISTER }

var _mode: Mode = Mode.LOGIN
var _busy: bool = false

@onready var _username: LineEdit = %Username
@onready var _email: LineEdit = %Email
@onready var _password: LineEdit = %Password
@onready var _error: Label = %Error
@onready var _submit: Button = %Submit
@onready var _accueil: VBoxContainer = %Accueil
@onready var _decor: DecorAccueil = %DecorAccueil
@onready var _formulaire: ColorRect = %Formulaire
@onready var _connexion: Button = %Connexion
@onready var _inscription: Button = %Inscription
@onready var _onglet_connexion: Button = %OngletConnexion
@onready var _onglet_inscription: Button = %OngletInscription
@onready var _fermer: Button = %Fermer


func _ready() -> void:
	%TestBoss.visible = OS.is_debug_build()
	%TestBoss.pressed.connect(Router.ouvrir_essai_siege)
	%TestTours.visible = OS.is_debug_build()
	%TestTours.pressed.connect(Router.ouvrir_essai_placement)
	var bench: Button = %Bench
	bench.visible = bool(ProjectSettings.get_setting("war_seasons/debug/show_fps", false))
	bench.pressed.connect(Router.goto_bench)
	_submit.pressed.connect(_on_submit)
	_connexion.pressed.connect(_choisir_mode.bind(Mode.LOGIN))
	_inscription.pressed.connect(_choisir_mode.bind(Mode.REGISTER))
	_onglet_connexion.pressed.connect(_choisir_mode.bind(Mode.LOGIN))
	_onglet_inscription.pressed.connect(_choisir_mode.bind(Mode.REGISTER))
	_fermer.pressed.connect(_replier)
	_password.text_submitted.connect(_on_text_submitted)
	_decor.suivre_commandes(_accueil)
	_connexion.grab_focus()
	Sound.music("menu")


func _choisir_mode(mode: Mode) -> void:
	if _formulaire.visible and _mode == mode:
		_on_submit()
		return
	Sound.play("ui_click", 0.5)
	_mode = mode
	_accueil.hide()
	_formulaire.show()
	_appliquer_mode()
	_username.grab_focus()


func _appliquer_mode() -> void:
	var inscription: bool = _mode == Mode.REGISTER
	_email.visible = inscription
	%LibelleCourriel.visible = inscription
	_onglet_connexion.theme_type_variation = &"LancementBataille" if not inscription else &"BoutonArdoise"
	_onglet_inscription.theme_type_variation = &"LancementBataille" if inscription else &"BoutonArdoise"
	_apply_submit_label()
	_show_error("")


func _replier() -> void:
	_formulaire.hide()
	_accueil.show()
	_password.clear()
	_show_error("")
	var bouton: Button = _connexion if _mode == Mode.LOGIN else _inscription
	bouton.grab_focus()


func _unhandled_key_input(evenement: InputEvent) -> void:
	if _formulaire.visible and not _busy and evenement.is_action_pressed("ui_cancel"):
		_replier()
		get_viewport().set_input_as_handled()


func _on_text_submitted(_text: String) -> void:
	_on_submit()


func _on_submit() -> void:
	if _busy:
		return
	Sound.play("ui_click", 0.5)
	var missing: String = _missing_field()
	if not missing.is_empty():
		_show_error(missing)
		return

	_set_busy(true)
	var result: ApiResult
	if _mode == Mode.REGISTER:
		result = await Api.register(_username.text.strip_edges(), _email.text.strip_edges(), _password.text)
	else:
		result = await Api.login(_username.text.strip_edges(), _password.text)
	_set_busy(false)

	if not result.ok:
		_show_error(result.error)
		return
	var auth: AuthResponseDto = AuthResponseDto.from_variant(result.data)
	if auth == null:
		_show_error("Réponse du serveur inattendue")
		return
	Session.open(auth)
	Router.goto_home()


func _missing_field() -> String:
	if _username.text.strip_edges().is_empty():
		return "Pseudo requis"
	if _mode == Mode.REGISTER and _email.text.strip_edges().is_empty():
		return "Email requis"
	if _password.text.is_empty():
		return "Mot de passe requis"
	return ""


func _set_busy(busy: bool) -> void:
	_busy = busy
	_submit.disabled = busy
	_onglet_connexion.disabled = busy
	_onglet_inscription.disabled = busy
	_fermer.disabled = busy
	if busy:
		_submit.text = "Chargement…"
	else:
		_apply_submit_label()


func _apply_submit_label() -> void:
	_submit.text = "Créer mon compte" if _mode == Mode.REGISTER else "Entrer dans le royaume"


func _show_error(message: String) -> void:
	_error.text = message
	_error.visible = not message.is_empty()
