extends Control
## Connexion / inscription.
##
## Seule vérification locale : champs non vides. Les contraintes (longueur du
## pseudo, du mot de passe, format de l'email) restent au backend, qui renvoie
## un message d'erreur affiché tel quel — pas de règle dupliquée côté client.

const AIDE_TITRE: Array[Array] = [["Entrée", "Jouer"]]
const AIDE_COMPTE: Array[Array] = [["Entrée", "Valider"], ["Échap", "Accueil"]]

const LEGENDE_TITRE: String = "Sans compte, ton score n’est pas classé."

## Milieu du formulaire quand le château tient à sa gauche, et place gardée au-dessus.
const CENTRE_FEUILLE: float = 0.728
const MARGE_DE_COTE: float = 3.0
const LARGEUR_DE_COTE: float = 37.0
const LARGEUR_CENTREE: float = 31.0
const OEIL: Texture2D = preload("res://ui/home/icones/oeil.svg")
const OEIL_BARRE: Texture2D = preload("res://ui/home/icones/oeil-barre.svg")
const MANQUES: Dictionary[StringName, String] = {
	&"Username": "Choisis un nom d’utilisateur.",
	&"Email": "Indique un email, même inventé.",
	&"Password": "Indique un mot de passe.",
}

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
@onready var _formulaire: Control = %Formulaire
@onready var _commencer: Button = %Commencer
@onready var _essayer: Button = %Essayer
@onready var _essayer_formulaire: Button = %EssayerFormulaire
@onready var _feuille: FeuilleAccueil = %Feuille
@onready var _titre: Label = %TitreCompte
@onready var _phrase: Label = %PhraseCompte
@onready var _onglet_inscription: Button = %OngletInscription
@onready var _onglet_connexion: Button = %OngletConnexion
@onready var _voir: Button = %VoirMotDePasse
@onready var _atouts: AtoutsCompte = %Atouts
@onready var _retour: Button = %RetourCompte


func _ready() -> void:
	%TestBoss.visible = OS.is_debug_build()
	%TestBoss.pressed.connect(Router.ouvrir_essai_siege)
	%TestTours.visible = OS.is_debug_build()
	%TestTours.pressed.connect(Router.ouvrir_essai_placement)
	var bench: Button = %Bench
	bench.visible = bool(ProjectSettings.get_setting("war_seasons/debug/show_fps", false))
	bench.pressed.connect(Router.goto_bench)
	_submit.pressed.connect(_on_submit)
	_commencer.pressed.connect(_choisir_mode.bind(Mode.LOGIN if Session.compte_connu else Mode.REGISTER))
	_essayer.pressed.connect(_essayer_sans_compte)
	_essayer_formulaire.pressed.connect(_essayer_sans_compte)
	_onglet_inscription.pressed.connect(_choisir_mode.bind(Mode.REGISTER))
	_onglet_connexion.pressed.connect(_choisir_mode.bind(Mode.LOGIN))
	for onglet: Button in [_onglet_inscription, _onglet_connexion]:
		onglet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_voir.toggled.connect(_montrer_mot_de_passe)
	_montrer_mot_de_passe(false)
	_retour.icon = TextureCache.icone_cour(TextureCache.get_texture("res://assets/accueil/icons.png"), 6)
	_retour.pressed.connect(_replier)
	(%Manette as ManetteAccueil).retour.connect(_replier)
	_decor.monde_redimensionne.connect(_adapter)
	_password.text_submitted.connect(_on_text_submitted)
	_accueil.visibility_changed.connect(func() -> void: %Essais.visible = _accueil.visible)
	_decor.suivre_commandes(_accueil)
	_adapter()
	if Session.invite:
		# Un invité déjà en jeu ne vient ici que pour créer son compte.
		_choisir_mode(Mode.REGISTER)
	else:
		_decor.aider(AIDE_TITRE)
		_decor.jouer_ouverture()
		_commencer.grab_focus()
	Sound.music("menu")


func _adapter() -> void:
	var unite: float = _decor.unite()
	theme = ThemeAccueil.creer(unite, _decor.pixel())
	ThemeAccueil.adoucir_textes(self)
	_retour.size = Vector2.ZERO
	_retour.position = Vector2(4.0, 3.0) * unite
	%Colonne.add_theme_constant_override("separation", roundi(0.75 * unite))
	var de_cote: bool = _decor.compte_de_cote()
	# Même coin que sur le menu.
	%Audio.size = Vector2.ZERO
	%Audio.position = Vector2(size.x - 4.0 * unite - %Audio.size.x, 2.4 * unite)
	%Onglets.add_theme_constant_override("separation", roundi(0.8 * unite))
	_atouts.visible = de_cote
	_atouts.adapter(unite, _decor.taille_texte(1.3, 14.0), DecorAccueil.CENTRE_DE_COTE)
	_voir.custom_minimum_size.x = 4.0 * unite
	_feuille.centre = CENTRE_FEUILLE if de_cote else 0.5
	_feuille.largeur = LARGEUR_DE_COTE if de_cote else LARGEUR_CENTREE
	_feuille.marge_haute = MARGE_DE_COTE if de_cote else FeuilleAccueil.MARGE_HAUTE
	_feuille.adapter(unite, _decor.pixel())
	if _formulaire.visible:
		_decor.montrer_compte(true, false)


func _choisir_mode(mode: Mode) -> void:
	Sound.play("ui_click", 0.5)
	_mode = mode
	if not _formulaire.visible:
		_accueil.hide()
		_formulaire.show()
		_decor.montrer_compte(true)
		_feuille.apparaitre()
	_decor.aider(AIDE_COMPTE)
	_appliquer_mode()
	_username.grab_focus()


func _montrer_mot_de_passe(visible_en_clair: bool) -> void:
	_password.secret = not visible_en_clair
	_voir.icon = OEIL if visible_en_clair else OEIL_BARRE
	_voir.tooltip_text = "Masquer le mot de passe" if visible_en_clair else "Afficher le mot de passe"
	_voir.accessibility_name = _voir.tooltip_text


func _appliquer_mode() -> void:
	var inscription: bool = _mode == Mode.REGISTER
	_email.visible = inscription
	%LibelleCourriel.visible = inscription
	%AideCourriel.visible = inscription
	_titre.text = "Rejoins le royaume" if inscription else "Bon retour"
	_phrase.text = _phrase_du_mode()
	_essayer_formulaire.visible = inscription and not Session.invite
	_onglet_inscription.set_pressed_no_signal(inscription)
	_onglet_connexion.set_pressed_no_signal(not inscription)
	_apply_submit_label()
	_show_error("")


func _phrase_du_mode() -> String:
	if _mode == Mode.LOGIN:
		return "Tes parties et ton classement t’attendent."
	if Session.invite:
		return "Garde ta progression et entre au classement."
	return "Ton compte garde ton classement."


func _replier() -> void:
	if _busy or not _formulaire.visible:
		return
	if Session.invite:
		Router.goto_home()
		return
	_formulaire.hide()
	_accueil.show()
	_decor.montrer_compte(false)
	_decor.aider(AIDE_TITRE)
	_password.clear()
	_voir.button_pressed = false
	_show_error("")
	_commencer.grab_focus()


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
	var manquant: LineEdit = _champ_manquant()
	if manquant != null:
		_refuser(MANQUES[manquant.name])
		manquant.grab_focus()
		return

	_set_busy(true)
	var result: ApiResult
	if _mode == Mode.REGISTER and Session.invite:
		result = await Api.create_account_from_guest(
			_username.text.strip_edges(), _email.text.strip_edges(), _password.text)
	elif _mode == Mode.REGISTER:
		result = await Api.register(_username.text.strip_edges(), _email.text.strip_edges(), _password.text)
	else:
		result = await Api.login(_username.text.strip_edges(), _password.text)
	_set_busy(false)

	if _ouvrir_session(result):
		Router.goto_home()


## Un clic mène droit à une survie : le visiteur découvre le jeu avant les menus.
func _essayer_sans_compte() -> void:
	if _busy:
		return
	Sound.play("ui_click", 0.5)
	_set_busy(true)
	var result: ApiResult = await Api.play_as_guest()
	_set_busy(false)
	if _ouvrir_session(result):
		Router.goto_game(Router.current_map_id)


func _ouvrir_session(result: ApiResult) -> bool:
	if not result.ok:
		_refuser(result.error)
		return false
	var auth: AuthResponseDto = AuthResponseDto.from_variant(result.data)
	if auth == null:
		_refuser("Réponse du serveur inattendue")
		return false
	Session.open(auth)
	return true


func _champ_manquant() -> LineEdit:
	if _username.text.strip_edges().is_empty():
		return _username
	if _mode == Mode.REGISTER and _email.text.strip_edges().is_empty():
		return _email
	if _password.text.is_empty():
		return _password
	return null


func _set_busy(busy: bool) -> void:
	_busy = busy
	_submit.disabled = busy
	_onglet_inscription.disabled = busy
	_onglet_connexion.disabled = busy
	_retour.disabled = busy
	_commencer.disabled = busy
	_essayer.disabled = busy
	_essayer_formulaire.disabled = busy
	if busy:
		_submit.text = "Chargement…"
	else:
		_apply_submit_label()


func _apply_submit_label() -> void:
	_submit.text = "Créer mon compte et jouer" if _mode == Mode.REGISTER else "Entrer dans le royaume"


func _refuser(message: String) -> void:
	_show_error(message)
	Sound.play("error", 0.6)
	if _formulaire.visible:
		_feuille.refuser()


func _show_error(message: String) -> void:
	_error.text = message
	_error.visible = not message.is_empty()
	# L’erreur prend la place du conseil : le formulaire garde sa hauteur.
	%AideMotDePasse.visible = _mode == Mode.REGISTER and message.is_empty()
	# Depuis le titre, le formulaire et son message d’erreur sont masqués.
	%LegendeTitre.text = LEGENDE_TITRE if message.is_empty() else message
