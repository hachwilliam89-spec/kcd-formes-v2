extends Control
## Écran de démarrage : vérifie la session enregistrée puis oriente vers
## l'accueil (token valide) ou la connexion. Le décor de l’accueil se prépare
## derrière cet écran, dont la jauge avance.

@onready var _status: Label = %Status
@onready var _retry: Button = %Retry
@onready var _jauge: ProgressBar = %Jauge


func _ready() -> void:
	HabillageBataille.charger()
	_retry.pressed.connect(_check_session)
	if Router.bench_requested():
		Router.goto_bench()
		return
	await _preparer_accueil()
	_check_session()


func _preparer_accueil() -> void:
	var preparation: PreparationAccueil = PreparationAccueil.new()
	add_child(preparation)
	preparation.avancee.connect(_jauge.set_value)
	await preparation.preparer(Router.HOME if Session.is_logged_in() else Router.LOGIN)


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
	else:
		# 401 est déjà géré par Api (session vidée + retour connexion) ;
		# tout autre refus invalide aussi la session.
		Session.clear()
		Router.goto_login()
