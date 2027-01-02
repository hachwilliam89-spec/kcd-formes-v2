extends Control
## Écran de démarrage : vérifie la session enregistrée puis oriente vers
## l'accueil (token valide) ou la connexion. Le décor de l’accueil se prépare
## derrière cet écran, dont la jauge avance.
## Sur le web, l’écran d’attente de la page (web/page.html) reste devant : une seule jauge
## couvre le téléchargement puis cette préparation.

@onready var _status: Label = %Status
@onready var _retry: Button = %Retry
@onready var _jauge: ProgressBar = %Jauge
@onready var _titre: TitreJeu = %Titre
@onready var _chateau: TextureRect = %Chateau

## Absent hors du web.
var _attente_page: JavaScriptObject


func _ready() -> void:
	HabillageBataille.charger()
	_retry.pressed.connect(_check_session)
	ThemeAccueil.adoucir_textes(self)
	resized.connect(_disposer)
	_disposer()
	if OS.has_feature("web"):
		_attente_page = JavaScriptBridge.get_interface("attente")
	if Router.bench_requested():
		Router.goto_bench()
		return
	await _preparer_accueil()
	_check_session()


func _disposer() -> void:
	_titre.poser(size.x * 0.5, size.y * 0.06, minf(size.x * 0.84, size.y * 0.72))


## Le château flotte déjà, comme à l’accueil.
func _process(_delta: float) -> void:
	if not AnimationAccueil.mouvement_reduit():
		_chateau.position.y = size.y * (0.2 + 0.008 * sin(Time.get_ticks_msec() * 0.0011))


func _preparer_accueil() -> void:
	var preparation: PreparationAccueil = PreparationAccueil.new()
	add_child(preparation)
	preparation.avancee.connect(_avancer)
	await preparation.preparer(Router.HOME if Session.is_logged_in() else Router.LOGIN)


func _avancer(part: float) -> void:
	_jauge.value = part
	if _attente_page != null:
		_attente_page.avancer(part)


## À la sortie, l’écran suivant est déjà en place : la page le découvre sans image intermédiaire.
func _exit_tree() -> void:
	_lever_attente()


func _lever_attente() -> void:
	if _attente_page != null:
		_attente_page.lever()


func _check_session() -> void:
	_retry.visible = false
	if not Session.is_logged_in():
		Router.goto_login()
		return

	_status.text = "Vérification de la session…"
	var result: ApiResult = await Api.me()
	if result.ok:
		Router.ouvrir_sur_titre = true
		Router.goto_home()
	elif result.status == 0:
		# Serveur injoignable : on garde la session, le joueur peut réessayer.
		_status.text = result.error
		_retry.visible = true
		_lever_attente()
	else:
		# 401 est déjà géré par Api (session vidée + retour connexion) ;
		# tout autre refus invalide aussi la session.
		Session.clear()
		Router.goto_login()
