extends Control
## Titre, menu, livres et choix du duché. Ce contrôleur relie les écrans au serveur : les vues
## ne font que montrer des données et émettre des intentions.

const IMAGES: String = "res://assets/accueil/"
const AIDE_TITRE: Array[Array] = [["Entrée", "Jouer"]]
const AIDE_MENU: Array[Array] = [["vertical", "Choisir"], ["Entrée", "Valider"], ["Échap", "Accueil"]]
const AIDE_DUCHES: Array[Array] = [["horizontal", "Changer de duché"], ["Entrée", "Défendre"], ["Échap", "Menu"]]
const AIDE_LIVRE: Array[Array] = [["Échap", "Menu"]]
const LEGENDES: Dictionary[StringName, String] = {
	&"Solo": "Tiens le plus de vagues possible, seul face au siège.",
	&"ReprendreSolo": "Retrouve ta défense là où tu l’as laissée.",
	&"Coop": "Défendez à deux la même carte.",
	&"Versus": "Défends ta voie et envoie des ennemis à ton adversaire.",
	&"Classement": "Les meilleures défenses du royaume.",
	&"Bestiaire": "Tout savoir sur les ennemis.",
	&"Arsenal": "Les tours et leurs améliorations.",
}
## Le serveur refuse le temps réel aux invités.
const MODES_AVEC_COMPTE: Array[StringName] = [&"Coop", &"Versus"]

var _cartes: Array[String] = []
var _declencheur: Button
var _bouton_livre: Button
var _libelle: String = ""
var _lancer: Callable
var _reprise: RepriseSolo
var _chargement_cartes: bool = false
var _sur_titre: bool = false

@onready var _decor: DecorAccueil = %DecorAccueil
@onready var _menu: VBoxContainer = %Menu
@onready var _compte: HBoxContainer = %Compte
@onready var _deconnexion: Button = %Deconnexion
@onready var _cour: HBoxContainer = %Cour
@onready var _bestiaire: FanionAccueil = %Bestiaire
@onready var _arsenal: FanionAccueil = %Arsenal
@onready var _livres: LivresAccueil = %LivresAccueil
@onready var _ouvrir_scores: FanionAccueil = %Classement
@onready var _duches: ChoixDuche = %ChoixDuche
@onready var _accueil: Button = %Solo
@onready var _entrer: Button = %Entrer
@onready var _legende: Label = %Legende


func _ready() -> void:
	%TestBoss.visible = OS.is_debug_build()
	%TestBoss.pressed.connect(Router.ouvrir_essai_siege)
	%TestTours.visible = OS.is_debug_build()
	%TestTours.pressed.connect(Router.ouvrir_essai_placement)
	_preparer_compte()
	var icones: Texture2D = TextureCache.get_texture(IMAGES + "icons.png")
	_deconnexion.icon = TextureCache.icone_cour(icones, 7)
	_ouvrir_scores.icon = TextureCache.icone_cour(icones, 3)
	_bestiaire.icon = TextureCache.icone_cour(icones, 4)
	_arsenal.icon = TextureCache.icone_cour(icones, 5)
	_bestiaire.pressed.connect(_ouvrir_livre.bind(_bestiaire))
	_arsenal.pressed.connect(_ouvrir_livre.bind(_arsenal))
	_livres.ferme.connect(_retour_livre)
	_ouvrir_scores.pressed.connect(_ouvrir_livre.bind(_ouvrir_scores))
	%Bench.visible = bool(ProjectSettings.get_setting("war_seasons/debug/show_fps", false))
	%Bench.pressed.connect(Router.goto_bench)
	_accueil.pressed.connect(_ouvrir_duches.bind(_accueil, "Défendre le château", Router.goto_game))
	_reprise = RepriseSolo.new(Config.api_base_url(), Session.player_id)
	if not _reprise.partie.is_empty():
		%ReprendreSolo.show()
		%ReprendreSolo.tooltip_text = MapNames.avec_saison(_reprise.carte)
		%ReprendreSolo.pressed.connect(Router.reprendre_solo.bind(_reprise))
	if Session.invite:
		%Coop.pressed.connect(Router.goto_login)
		%Versus.pressed.connect(Router.goto_login)
	else:
		%Coop.pressed.connect(_ouvrir_duches.bind(%Coop, "Ouvrir le salon coopératif", Router.goto_coop))
		%Versus.pressed.connect(_ouvrir_duches.bind(%Versus, "Ouvrir le salon versus", Router.goto_versus))
	_duches.duche_change.connect(_montrer_duche)
	_duches.defendre_demande.connect(_lancer_partie)
	_duches.mission_demandee.connect(_lancer_mission)
	_duches.retour_demande.connect(_retour_menu)
	_duches.reessai_demande.connect(_charger_cartes)
	(%Manette as ManetteAccueil).retour.connect(_revenir)
	_decor.monde_redimensionne.connect(_adapter_monde)
	_entrer.pressed.connect(_ouvrir_menu)
	_menu.visibility_changed.connect(func() -> void: %Essais.visible = _menu.visible)
	_suivre_legendes()
	_decor.suivre_commandes(_menu)
	_adapter_monde()
	if Router.ouvrir_sur_titre and not Router.retour_atlas:
		_afficher_titre()
		_decor.jouer_ouverture()
	else:
		_decor.afficher_menu(false)
		_decor.aider(AIDE_MENU)
		_accueil.grab_focus()
	Router.ouvrir_sur_titre = false
	Sound.music("menu")
	if Router.retour_atlas:
		Router.retour_atlas = false
		await _ouvrir_duches(_accueil, "Défendre le château", Router.goto_game)


## Un invité n’a pas de mot de passe : se déconnecter lui ferait perdre sa partie. Le bouton
## lui propose donc de créer un compte, en gardant sa session.
func _preparer_compte() -> void:
	if Session.invite:
		_deconnexion.text = "Créer un compte"
		_deconnexion.tooltip_text = "Garder ta progression et entrer au classement"
		_deconnexion.pressed.connect(Router.goto_login)
		return
	_deconnexion.text = Session.username if not Session.username.is_empty() else "Déconnexion"
	_deconnexion.pressed.connect(_deconnecter)


func _afficher_titre() -> void:
	_basculer_titre(true)
	_legende.text = "Bon retour, %s" % Session.username if not Session.username.is_empty() else ""
	_decor.afficher_titre()
	_decor.aider(AIDE_TITRE)
	_entrer.grab_focus()


func _ouvrir_menu() -> void:
	Sound.play("ui_click", 0.5)
	_basculer_titre(false)
	_decor.afficher_menu()
	_decor.aider(AIDE_MENU)
	AnimationAccueil.cascade(_menu.get_children() + _cour.get_children())
	_accueil.grab_focus()


## Le titre ne montre que « Jouer ». Les modes et la cour arrivent avec le menu.
func _basculer_titre(titre: bool) -> void:
	_sur_titre = titre
	_entrer.visible = titre
	for commande: Button in [_accueil, %Coop, %Versus]:
		commande.visible = not titre
	%ReprendreSolo.visible = not titre and not _reprise.partie.is_empty()
	_cour.visible = not titre
	_deconnexion.visible = not titre


func _suivre_legendes() -> void:
	for groupe: Node in [_menu, _cour]:
		for enfant: Node in groupe.get_children():
			var bouton: Button = enfant as Button
			if bouton == null or not LEGENDES.has(bouton.name):
				continue
			bouton.focus_entered.connect(_legender.bind(bouton))
			bouton.mouse_entered.connect(_legender.bind(bouton))
			bouton.mouse_exited.connect(_legender_le_focus)


func _legender(bouton: Button) -> void:
	if Session.invite and bouton.name in MODES_AVEC_COMPTE:
		_legende.text = "Crée un compte pour jouer à deux."
		return
	_legende.text = LEGENDES[bouton.name]


func _legender_le_focus() -> void:
	var bouton: Control = get_viewport().gui_get_focus_owner()
	if bouton is Button and LEGENDES.has(bouton.name):
		_legender(bouton as Button)


func _ouvrir_duches(bouton: Button, libelle: String, action: Callable) -> void:
	_declencheur = bouton
	_libelle = libelle
	_lancer = action
	_masquer_commandes(true)
	_decor.aider(AIDE_DUCHES)
	_duches.ouvrir(bouton.text, Router.current_map_id, bouton == _accueil, _libelle_action)
	if _cartes.is_empty():
		# La traversée des nuages commence sans attendre la réponse du serveur.
		_decor.afficher_duche(Router.current_map_id)
		await _charger_cartes()


func _charger_cartes() -> void:
	if _chargement_cartes:
		return
	_chargement_cartes = true
	_duches.attendre()
	var resultat: ApiResult = await Api.list_maps()
	_chargement_cartes = false
	var cartes: Array[String] = []
	if resultat.ok:
		cartes = _ordonner(DtoParse.strings(resultat.data))
	if cartes.is_empty():
		_duches.signaler(resultat.error if not resultat.ok else "Aucun terrain disponible.")
		return
	_cartes = cartes
	_duches.proposer(cartes, Router.current_map_id)


## Les duchés suivent l’ordre du panorama. Une carte que l’accueil ne connaît pas vient après.
func _ordonner(cartes: Array[String]) -> Array[String]:
	var ordre: Array[String] = []
	for duche: Dictionary in DecorAccueil.DUCHES:
		if duche["id"] in cartes:
			ordre.append(duche["id"])
	for carte: String in cartes:
		if not carte in ordre:
			ordre.append(carte)
	return ordre


func _libelle_action(carte: String) -> String:
	if _declencheur == _accueil and _reprise.disponible_sur(carte):
		return "Reprendre la survie"
	return _libelle


## Le choix est gardé pour le retour d’une partie et pour les livres.
func _montrer_duche(carte: String) -> void:
	Router.current_map_id = carte
	if _duches.visible:
		_decor.afficher_duche(carte)


func _retour_menu() -> void:
	_duches.hide()
	_decor.afficher_menu()
	_decor.aider(AIDE_MENU)
	_masquer_commandes(false)
	_declencheur.grab_focus()


func _ouvrir_livre(bouton: Button) -> void:
	_bouton_livre = bouton
	_decor.aider(AIDE_LIVRE)
	if bouton == _bestiaire:
		_livres.ouvrir_bestiaire(Router.current_map_id)
	elif bouton == _arsenal:
		_livres.ouvrir_arsenal()
	else:
		_livres.ouvrir_classement(Router.current_map_id)
	_masquer_commandes(true)


func _retour_livre() -> void:
	_masquer_commandes(false)
	_decor.aider(AIDE_MENU)
	_bouton_livre.grab_focus()


## Un panneau ouvert prend la place du menu, et le titre du jeu se fait plus petit.
func _masquer_commandes(masquer: bool) -> void:
	_menu.visible = not masquer
	_cour.visible = not masquer
	_compte.visible = not masquer
	_decor.reduire_titre(masquer)
	_decor.estomper(masquer and _livres.visible)


func _lancer_partie(carte: String) -> void:
	_duches.bloquer()
	if _declencheur == _accueil and _reprise.disponible_sur(carte):
		Router.reprendre_solo(_reprise)
		return
	_lancer.call(carte)


func _lancer_mission() -> void:
	_duches.bloquer()
	Router.goto_conseil_solkar()


func _adapter_monde() -> void:
	var unite: float = _decor.unite()
	theme = ThemeAccueil.creer(unite, _decor.pixel())
	ThemeAccueil.adoucir_textes(self)
	_disposer_cour()
	_legende.custom_minimum_size.x = minf(size.x * 0.84, 60.0 * unite)
	_compte.size = _compte.get_combined_minimum_size()
	_compte.position = Vector2(size.x - 4.0 * unite - _compte.size.x, 2.4 * unite)
	_duches.adapter(unite)
	_livres.adapter(unite, _decor.pixel())


## Les noms sont plus larges que les fanions : ils décident de l’écart entre eux.
func _disposer_cour() -> void:
	var unite: float = _decor.unite()
	var fanion_unite: float = maxf(unite, 6.5 * _decor.pixel())
	var largeur_nom: float = 0.0
	for fanion: FanionAccueil in [_ouvrir_scores, _bestiaire, _arsenal]:
		fanion.custom_minimum_size = Vector2(4.25, 6.0) * fanion_unite
		fanion.adapter(_decor.taille_texte(1.25, 14.0))
		largeur_nom = maxf(largeur_nom, fanion.largeur_nom())
	var largeur_fanion: float = _ouvrir_scores.custom_minimum_size.x
	var ecart: float = maxf(3.55 * fanion_unite, largeur_nom - largeur_fanion + 1.5 * unite)
	_cour.add_theme_constant_override("separation", roundi(ecart))
	_cour.size = _cour.get_combined_minimum_size()
	_cour.position = Vector2(4.0 * unite + maxf(0.0, largeur_nom - largeur_fanion) * 0.5, 1.2 * unite)
	if size.x < size.y:
		# En portrait, le titre occupe déjà toute la largeur en haut.
		_cour.position = Vector2((size.x - _cour.size.x) * 0.5, 23.0 * unite)


func _unhandled_key_input(evenement: InputEvent) -> void:
	if evenement.is_action_pressed("ui_cancel") and _revenir():
		get_viewport().set_input_as_handled()


## Un cran en arrière. Faux sur le titre, d’où l’on ne recule plus.
func _revenir() -> bool:
	if _livres.visible:
		_livres.fermer()
	elif _duches.visible:
		_retour_menu()
	elif _menu.visible and not _sur_titre:
		_afficher_titre()
	else:
		return false
	return true


func _deconnecter() -> void:
	Session.clear()
	Router.goto_login()
