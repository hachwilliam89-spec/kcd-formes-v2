extends Control
## Le menu et l’atlas partagent le panorama du web. L’API fournit les cartes
## disponibles et leurs voies. Les positions des blasons servent à l’interface.

const IMAGES: String = "res://assets/accueil/"
const LEGENDES: Dictionary[StringName, String] = {
	&"Solo": "Tiens le plus de vagues possible, seul face au siège.",
	&"ReprendreSolo": "Retrouve ta défense là où tu l’as laissée.",
	&"Coop": "Défendez à deux la même carte.",
	&"Versus": "Défends ta voie et envoie des ennemis à ton adversaire.",
	&"Classement": "Les meilleures défenses du royaume.",
	&"Bestiaire": "Tout savoir sur les ennemis.",
	&"Arsenal": "Les tours et leurs améliorations.",
}

var _cartes: Dictionary[String, Button] = {}
var _duches: Dictionary[String, Dictionary] = {}
var _declencheur: Button
var _bouton_livre: Button
var _lancer: Callable
var _reprise: RepriseSolo
var _carte_choisie: String = ""
var _requete_apercu: int = 0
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
@onready var _scores: LeaderboardPanel = %PanneauClassement
@onready var _atlas: Control = %Atlas
@onready var _autres_cartes: HBoxContainer = %AutresCartes
@onready var _accueil: Button = %Solo
@onready var _entrer: Button = %Entrer
@onready var _legende: Label = %Legende
@onready var _retour: Button = %Retour
@onready var _indication: Label = %Indication
@onready var _erreur: Label = %Erreur
@onready var _reessayer: Button = %Reessayer
@onready var _fiche: ColorRect = %Fiche
@onready var _fermer: Button = %Fermer
@onready var _nom: Label = %Nom
@onready var _saison: Label = %Saison
@onready var _difficulte: Label = %Difficulte
@onready var _gardien: Label = %Gardien
@onready var _forteresse: TextureRect = %Forteresse
@onready var _description: Label = %Description
@onready var _apercu: Control = %Apercu
@onready var _plan: MapView = %Plan
@onready var _etat_apercu: Label = %EtatApercu
@onready var _voies: Button = %Voies
@onready var _jouer: Button = %Jouer
@onready var _mission: Button = %MissionSolkar


func _ready() -> void:
	%TestBoss.visible = OS.is_debug_build()
	%TestBoss.pressed.connect(Router.ouvrir_essai_siege)
	%TestTours.visible = OS.is_debug_build()
	%TestTours.pressed.connect(Router.ouvrir_essai_placement)
	_deconnexion.text = Session.username if not Session.username.is_empty() else "Déconnexion"
	_deconnexion.pressed.connect(_deconnecter)
	var icones: Texture2D = TextureCache.get_texture(IMAGES + "icons.png")
	_deconnexion.icon = TextureCache.icone_cour(icones, 7)
	_ouvrir_scores.icon = TextureCache.icone_cour(icones, 3)
	_bestiaire.icon = TextureCache.icone_cour(icones, 4)
	_arsenal.icon = TextureCache.icone_cour(icones, 5)
	_bestiaire.pressed.connect(_ouvrir_livre.bind(_bestiaire))
	_arsenal.pressed.connect(_ouvrir_livre.bind(_arsenal))
	_livres.ferme.connect(_retour_livre)
	_ouvrir_scores.pressed.connect(_ouvrir_classement)
	_scores.visibility_changed.connect(_fermer_classement)
	%Bench.visible = bool(ProjectSettings.get_setting("war_seasons/debug/show_fps", false))
	%Bench.pressed.connect(Router.goto_bench)
	_accueil.pressed.connect(_ouvrir_atlas.bind(_accueil, "Défendre le château", Router.goto_game))
	_reprise = RepriseSolo.new(Config.api_base_url(), Session.player_id)
	if not _reprise.partie.is_empty():
		%ReprendreSolo.show()
		%ReprendreSolo.tooltip_text = MapNames.label(_reprise.carte)
		%ReprendreSolo.pressed.connect(Router.reprendre_solo.bind(_reprise))
	%Coop.pressed.connect(_ouvrir_atlas.bind(%Coop, "Ouvrir le salon coopératif", Router.goto_coop))
	%Versus.pressed.connect(_ouvrir_atlas.bind(%Versus, "Ouvrir le salon versus", Router.goto_versus))
	_retour.pressed.connect(_retour_menu)
	_fermer.pressed.connect(_fermer_fiche)
	_reessayer.pressed.connect(_charger_cartes)
	_voies.toggled.connect(_afficher_voies)
	_jouer.pressed.connect(_lancer_partie)
	_mission.pressed.connect(Router.goto_conseil_solkar)
	_apercu.resized.connect(_adapter_apercu)
	_decor.monde_redimensionne.connect(_adapter_monde)
	_entrer.pressed.connect(_ouvrir_menu)
	_menu.visibility_changed.connect(func() -> void: %Essais.visible = _menu.visible)
	_suivre_legendes()
	_decor.suivre_commandes(_menu, _deconnexion)
	_adapter_monde()
	if Router.ouvrir_sur_titre and not Router.retour_atlas:
		_afficher_titre()
		_decor.jouer_ouverture()
	else:
		_decor.afficher_menu(false)
		_accueil.grab_focus()
	Router.ouvrir_sur_titre = false
	Sound.music("menu")
	if Router.retour_atlas:
		Router.retour_atlas = false
		await _ouvrir_atlas(_accueil, "Défendre le château", Router.goto_game)
		if _atlas.visible and _cartes.has(Router.current_map_id):
			_ouvrir_fiche(Router.current_map_id)


func _afficher_titre() -> void:
	_basculer_titre(true)
	_legende.text = "Bon retour, %s" % Session.username if not Session.username.is_empty() else ""
	_decor.afficher_titre()
	_entrer.grab_focus()


func _ouvrir_menu() -> void:
	Sound.play("ui_click", 0.5)
	_basculer_titre(false)
	_decor.afficher_menu()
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
	_legende.text = LEGENDES[bouton.name]


func _legender_le_focus() -> void:
	var bouton: Control = get_viewport().gui_get_focus_owner()
	if bouton is Button and LEGENDES.has(bouton.name):
		_legender(bouton as Button)


func _ouvrir_atlas(bouton: Button, libelle: String, action: Callable) -> void:
	_declencheur = bouton
	_lancer = action
	_jouer.text = libelle
	_menu.hide()
	_cour.hide()
	_atlas.show()
	_decor.afficher_atlas(true)
	_retour.grab_focus()
	if _cartes.is_empty():
		await _charger_cartes()


func _charger_cartes() -> void:
	if _chargement_cartes:
		return
	_chargement_cartes = true
	_reessayer.hide()
	_erreur.hide()
	_indication.text = "Chargement des cartes…"
	var resultat: ApiResult = await Api.list_maps()
	_chargement_cartes = false
	var cartes: Array = DtoParse.array(resultat.data)
	if not resultat.ok or cartes.is_empty():
		_indication.text = ""
		_erreur.text = resultat.error if not resultat.ok else "Aucun terrain disponible."
		_erreur.show()
		_reessayer.show()
		if _atlas.visible:
			_reessayer.grab_focus()
		return

	var blasons: Texture2D = TextureCache.get_texture("res://assets/hud/crests.png")
	for index: int in range(DecorAccueil.DUCHES.size()):
		var duche: Dictionary = DecorAccueil.DUCHES[index]
		var carte: String = duche["id"]
		if carte in cartes:
			_duches[carte] = duche
			_ajouter_carte(carte, str(duche["titre"]), blasons, index)
	for carte: Variant in cartes:
		if carte is String and not _cartes.has(carte):
			_ajouter_carte(carte, MapNames.label(carte), null, -1)

	_retablir_indication()
	_adapter_monde()


func _ajouter_carte(carte: String, titre: String, blasons: Texture2D, index: int) -> void:
	var bouton: Button = BlasonAtlas.new() if blasons != null else Button.new()
	bouton.theme_type_variation = &"FlatButton"
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.tooltip_text = titre
	bouton.accessibility_name = titre
	if blasons != null:
		var texture: AtlasTexture = AtlasTexture.new()
		texture.atlas = blasons
		var largeur: float = blasons.get_width() / float(DecorAccueil.DUCHES.size())
		texture.region = Rect2(largeur * index, 0, largeur, blasons.get_height())
		(bouton as BlasonAtlas).blason = texture
	else:
		bouton.text = titre

	var parent: Control = _atlas if _duches.has(carte) else _autres_cartes
	parent.add_child(bouton)
	bouton.pressed.connect(_ouvrir_fiche.bind(carte))
	bouton.focus_entered.connect(_afficher_indication.bind(titre))
	bouton.mouse_entered.connect(_afficher_indication.bind(titre))
	bouton.focus_exited.connect(_retablir_indication)
	bouton.mouse_exited.connect(_retablir_indication)
	_cartes[carte] = bouton


func _ouvrir_fiche(carte: String) -> void:
	_carte_choisie = carte
	if _declencheur == _accueil:
		_jouer.text = "Reprendre la survie" if _reprise.disponible_sur(carte) else "Défendre le château"
	_requete_apercu += 1
	var requete: int = _requete_apercu
	var duche: Dictionary = _duches.get(carte, {})
	_nom.text = MapNames.label(carte)
	var informations: PackedStringArray = str(duche.get("saison", "")).split(" · ", false, 1)
	_saison.text = informations[0] if not informations.is_empty() else ""
	_difficulte.text = informations[1] if informations.size() == 2 else ""
	_difficulte.visible = not _difficulte.text.is_empty()
	_description.text = str(duche.get("terrain", ""))
	_saison.visible = not _saison.text.is_empty()
	_description.visible = not _description.text.is_empty()
	_atlas.hide()
	_compte.hide()
	_fiche.show()
	_fermer.grab_focus()
	_plan.hide()
	_forteresse.hide()
	_gardien.hide()
	_etat_apercu.text = "Chargement de la carte…"
	_etat_apercu.show()
	_voies.disabled = true
	_voies.set_pressed_no_signal(false)
	_afficher_voies(false)
	_jouer.disabled = true
	_mission.visible = carte == Router.CARTE_SOLKAR and _declencheur == _accueil
	_mission.disabled = true

	var resultat: ApiResult = await Api.get_map_layout(carte)
	if requete != _requete_apercu:
		return
	var disposition: MapLayoutDto = MapLayoutDto.from_variant(resultat.data) if resultat.ok else null
	if disposition == null:
		_etat_apercu.text = resultat.error if not resultat.ok else "Carte illisible."
		return

	var decor: DecorSet = DecorSet.load_for(carte)
	_presenter_forteresse(decor)
	_plan.show_layout(disposition, decor.ground if decor != null else null)
	_adapter_apercu()
	_plan.show()
	_etat_apercu.hide()
	_voies.disabled = false
	_jouer.disabled = false
	_mission.disabled = false


func _presenter_forteresse(decor: DecorSet) -> void:
	if decor == null:
		return
	var bestiaire: Dictionary = DtoParse.dict(decor.presentation.get("bestiaire"))
	var gardien: Dictionary = DtoParse.dict(bestiaire.get("BOSS_WARLORD"))
	if gardien.has("title"):
		_gardien.text = "Boss · %s" % gardien["title"]
		_gardien.show()
	for element: DecorSet.Item in decor.items:
		if not element.chateau:
			continue
		var image: AtlasTexture = AtlasTexture.new()
		image.atlas = element.texture
		image.region = element.frame
		_forteresse.texture = image
		_forteresse.show()
		break


func _fermer_fiche() -> void:
	_requete_apercu += 1
	_fiche.hide()
	_atlas.show()
	_compte.show()
	_cartes[_carte_choisie].grab_focus()


func _retour_menu() -> void:
	_atlas.hide()
	_decor.afficher_atlas(false)
	_menu.show()
	_cour.show()
	_declencheur.grab_focus()


func _ouvrir_livre(bouton: Button) -> void:
	_masquer_commandes(bouton)
	if bouton == _bestiaire:
		_livres.ouvrir_bestiaire(_carte_du_menu())
	else:
		_livres.ouvrir_arsenal()


func _ouvrir_classement() -> void:
	_masquer_commandes(_ouvrir_scores)
	_scores.open(_carte_du_menu())


func _fermer_classement() -> void:
	if not _scores.visible and _bouton_livre != null:
		_retour_livre()


func _carte_du_menu() -> String:
	return Router.current_map_id if _carte_choisie.is_empty() else _carte_choisie


func _masquer_commandes(bouton: Button) -> void:
	_bouton_livre = bouton
	_menu.hide()
	_cour.hide()
	_compte.hide()


func _retour_livre() -> void:
	_menu.show()
	_cour.show()
	_compte.show()
	var bouton: Button = _bouton_livre
	_bouton_livre = null
	if bouton != null:
		bouton.grab_focus()


func _lancer_partie() -> void:
	_jouer.disabled = true
	if _declencheur == _accueil and _reprise.disponible_sur(_carte_choisie):
		Router.reprendre_solo(_reprise)
		return
	_lancer.call(_carte_choisie)


func _afficher_indication(titre: String) -> void:
	_indication.text = titre


func _retablir_indication() -> void:
	_indication.text = "Choisis le château à défendre"


func _afficher_voies(visible_voies: bool) -> void:
	_plan.surligner_voies(visible_voies)
	_voies.text = "Masquer les voies" if visible_voies else "Étudier les voies"


func _adapter_monde() -> void:
	_disposer_cour()
	_legende.custom_minimum_size.x = minf(size.x * 0.84, 300.0)
	_compte.offset_right = -size.x * 0.035
	_compte.offset_left = _compte.offset_right - _compte.get_combined_minimum_size().x
	_compte.offset_top = maxf(size.x * 0.024, size.y * 0.025)
	var monde: Rect2 = _decor.rectangle_monde()
	var facteurs: Vector2 = monde.size / DecorAccueil.PANORAMA
	for carte: String in _duches:
		var bouton: Button = _cartes[carte]
		var duche: Dictionary = _duches[carte]
		var point: Vector2 = duche["position"]
		var dimensions: Vector2 = Vector2(float(duche["largeur"]), float(duche["base"]) - point.y) * facteurs
		var blason: BlasonAtlas = bouton as BlasonAtlas
		var hauteur_sup: float = monde.size.x * 0.036 if blason != null else 0.0
		bouton.size = dimensions + Vector2(0, hauteur_sup)
		bouton.position = monde.position + point * facteurs - Vector2(dimensions.x * 0.5, hauteur_sup)
		if blason != null:
			blason.largeur_panorama = monde.size.x
			blason.haut_chateau = hauteur_sup
			blason.queue_redraw()


## Les noms sont plus larges que les fanions : ils décident de l’écart entre eux.
func _disposer_cour() -> void:
	var largeur_nom: float = 0.0
	for fanion: FanionAccueil in [_ouvrir_scores, _bestiaire, _arsenal]:
		fanion.adapter(_decor.taille_texte(0.0215, 14.0, 32.0))
		largeur_nom = maxf(largeur_nom, fanion.largeur_nom())
	var largeur_fanion: float = _ouvrir_scores.custom_minimum_size.x
	_cour.add_theme_constant_override("separation", roundi(maxf(18.0, largeur_nom - largeur_fanion + 6.0)))
	_cour.position = Vector2(size.x * 0.036 + maxf(0.0, largeur_nom - largeur_fanion) * 0.5,
		size.x * 0.0115 + size.y * 0.011)
	if size.x < size.y:
		# En portrait, le titre occupe déjà toute la largeur en haut.
		_cour.position = Vector2((size.x - _cour.get_combined_minimum_size().x) * 0.5, size.y * 0.1)


func _adapter_apercu() -> void:
	var dimensions: Vector2 = _plan.local_size()
	if dimensions == Vector2.ZERO or _apercu.size.x <= 0.0 or _apercu.size.y <= 0.0:
		return
	var facteur: float = minf(_apercu.size.x / dimensions.x, _apercu.size.y / dimensions.y)
	_plan.scale = Vector2.ONE * facteur
	_plan.position = (_apercu.size - dimensions * facteur) * 0.5


func _unhandled_key_input(evenement: InputEvent) -> void:
	if not evenement.is_action_pressed("ui_cancel"):
		return
	if _livres.visible:
		_livres.fermer()
	elif _scores.visible:
		_scores.hide()
	elif _fiche.visible:
		_fermer_fiche()
	elif _atlas.visible:
		_retour_menu()
	elif _menu.visible and not _sur_titre:
		_afficher_titre()
	else:
		return
	get_viewport().set_input_as_handled()


func _deconnecter() -> void:
	Session.clear()
	Router.goto_login()
