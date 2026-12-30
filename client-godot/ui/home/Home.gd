extends Control
## Le menu et l’atlas partagent le panorama du web. L’API fournit les cartes
## disponibles et leurs voies. Les positions des blasons servent à l’interface.

const IMAGES: String = "res://assets/accueil/"
const PANORAMA: Vector2 = Vector2(1672, 941)
# Positions et ordre des blasons de warScene.ts.
const DUCHES: Array[Dictionary] = [
	{"id": "spring", "titre": "Duché du Printemps", "position": Vector2(323, 580),
		"porte": Vector2(144, 568), "base": 731,
		"saison": "Printemps · Redoutable", "terrain": "Ton château au milieu du lac, assiégé par deux ponts."},
	{"id": "desert", "titre": "Duché de l’Été", "position": Vector2(728, 612),
		"porte": Vector2(547, 578), "base": 722,
		"saison": "Été · Abordable", "terrain": "Un long serpentin, parfait pour apprendre à défendre."},
	{"id": "autumn", "titre": "Duché de l’Automne", "position": Vector2(1183, 608),
		"porte": Vector2(990, 579), "base": 723,
		"saison": "Automne · Rude", "terrain": "Un raccourci, de la boue et de la brume qui changent à chaque vague."},
	{"id": "fourche", "titre": "Duché de l’Hiver", "position": Vector2(1566, 546),
		"porte": Vector2(1394, 570), "base": 698,
		"saison": "Hiver · Rude", "terrain": "Trois chemins se rejoignent devant ton château."},
]

var _cartes: Dictionary[String, Button] = {}
var _duches: Dictionary[String, Dictionary] = {}
var _declencheur: Button
var _bouton_livre: Button
var _lancer: Callable
var _carte_choisie: String = ""
var _requete_apercu: int = 0
var _chargement_cartes: bool = false

@onready var _monde: TextureRect = %Monde
@onready var _animation: AnimationAccueil = %AnimationAccueil
@onready var _menu: VBoxContainer = %Menu
@onready var _compte: HBoxContainer = %Compte
@onready var _cour: HBoxContainer = %Cour
@onready var _bestiaire: Button = %Bestiaire
@onready var _arsenal: Button = %Arsenal
@onready var _livres: LivresAccueil = %LivresAccueil
@onready var _atlas: Control = %Atlas
@onready var _autres_cartes: HBoxContainer = %AutresCartes
@onready var _accueil: Button = %Solo
@onready var _retour: Button = %Retour
@onready var _indication: Label = %Indication
@onready var _erreur: Label = %Erreur
@onready var _reessayer: Button = %Reessayer
@onready var _fiche: ColorRect = %Fiche
@onready var _fermer: Button = %Fermer
@onready var _nom: Label = %Nom
@onready var _saison: Label = %Saison
@onready var _description: Label = %Description
@onready var _apercu: Control = %Apercu
@onready var _plan: MapView = %Plan
@onready var _etat_apercu: Label = %EtatApercu
@onready var _voies: Button = %Voies
@onready var _jouer: Button = %Jouer


func _ready() -> void:
	HabillageBataille.charger()
	_monde.texture = TextureCache.get_texture(IMAGES + "duches.png")
	_animation.installer(_monde, DUCHES)
	%Titre.texture = TextureCache.get_texture(IMAGES + "war-seasons.png")
	%TitreSansImage.visible = %Titre.texture == null
	%Logo.texture = TextureCache.get_texture(IMAGES + "logo.webp")
	%Cadre.texture = TextureCache.get_texture(IMAGES + "frame-screen.png")
	%NomJoueur.text = Session.username
	%Deconnexion.pressed.connect(_deconnecter)
	%Conseil.pressed.connect(Router.goto_conseil_solkar)
	var icones: Texture2D = TextureCache.get_texture(IMAGES + "icons.png")
	_illustrer_livre(_bestiaire, icones, 4)
	_illustrer_livre(_arsenal, icones, 5)
	_bestiaire.pressed.connect(_ouvrir_livre.bind(_bestiaire))
	_arsenal.pressed.connect(_ouvrir_livre.bind(_arsenal))
	_livres.ferme.connect(_retour_livre)
	%Bench.visible = bool(ProjectSettings.get_setting("war_seasons/debug/show_fps", false))
	%Bench.pressed.connect(Router.goto_bench)
	_accueil.pressed.connect(_ouvrir_atlas.bind(_accueil, "Défendre le château", Router.goto_game))
	%Coop.pressed.connect(_ouvrir_atlas.bind(%Coop, "Ouvrir le salon coopératif", Router.goto_coop))
	%Versus.pressed.connect(_ouvrir_atlas.bind(%Versus, "Ouvrir le salon versus", Router.goto_versus))
	_retour.pressed.connect(_retour_menu)
	_fermer.pressed.connect(_fermer_fiche)
	_reessayer.pressed.connect(_charger_cartes)
	_voies.toggled.connect(_afficher_voies)
	_jouer.pressed.connect(_lancer_partie)
	_apercu.resized.connect(_adapter_apercu)
	resized.connect(_adapter_monde)
	_adapter_monde()
	_accueil.grab_focus()
	Sound.music("menu")


func _ouvrir_atlas(bouton: Button, libelle: String, action: Callable) -> void:
	_declencheur = bouton
	_lancer = action
	_jouer.text = libelle
	_menu.hide()
	_cour.hide()
	_atlas.show()
	_retour.grab_focus()
	if _cartes.is_empty():
		await _charger_cartes()
	elif _cartes.has(Router.current_map_id):
		_cartes[Router.current_map_id].grab_focus()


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
	for index: int in range(DUCHES.size()):
		var duche: Dictionary = DUCHES[index]
		var carte: String = duche["id"]
		if carte in cartes:
			_duches[carte] = duche
			_ajouter_carte(carte, str(duche["titre"]), blasons, index)
	for carte: Variant in cartes:
		if carte is String and not _cartes.has(carte):
			_ajouter_carte(carte, MapNames.label(carte), null, -1)

	_retablir_indication()
	_adapter_monde()
	if _atlas.visible and _cartes.has(Router.current_map_id):
		_cartes[Router.current_map_id].grab_focus()


func _ajouter_carte(carte: String, titre: String, blasons: Texture2D, index: int) -> void:
	var bouton: Button = Button.new()
	bouton.theme_type_variation = &"FlatButton"
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.tooltip_text = titre
	if blasons != null:
		var texture: AtlasTexture = AtlasTexture.new()
		texture.atlas = blasons
		var largeur: float = blasons.get_width() / float(DUCHES.size())
		texture.region = Rect2(largeur * index, 0, largeur, blasons.get_height())
		bouton.icon = texture
		bouton.expand_icon = true
		bouton.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	_requete_apercu += 1
	var requete: int = _requete_apercu
	var duche: Dictionary = _duches.get(carte, {})
	_nom.text = MapNames.label(carte)
	_saison.text = str(duche.get("saison", ""))
	_description.text = str(duche.get("terrain", ""))
	_saison.visible = not _saison.text.is_empty()
	_description.visible = not _description.text.is_empty()
	_atlas.hide()
	_compte.hide()
	_fiche.show()
	_fermer.grab_focus()
	_plan.hide()
	_etat_apercu.text = "Chargement de la carte…"
	_etat_apercu.show()
	_voies.disabled = true
	_voies.set_pressed_no_signal(false)
	_afficher_voies(false)
	_jouer.disabled = true

	var resultat: ApiResult = await Api.get_map_layout(carte)
	if requete != _requete_apercu:
		return
	var disposition: MapLayoutDto = MapLayoutDto.from_variant(resultat.data) if resultat.ok else null
	if disposition == null:
		_etat_apercu.text = resultat.error if not resultat.ok else "Carte illisible."
		return

	var decor: DecorSet = DecorSet.load_for(carte)
	_plan.show_layout(disposition, decor.ground if decor != null else null)
	_adapter_apercu()
	_plan.show()
	_etat_apercu.hide()
	_voies.disabled = false
	_jouer.disabled = false


func _fermer_fiche() -> void:
	_requete_apercu += 1
	_fiche.hide()
	_atlas.show()
	_compte.show()
	_cartes[_carte_choisie].grab_focus()


func _retour_menu() -> void:
	_atlas.hide()
	_menu.show()
	_cour.show()
	_declencheur.grab_focus()


func _illustrer_livre(bouton: Button, icones: Texture2D, index: int) -> void:
	if icones == null:
		return
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = icones
	var largeur: float = icones.get_width() / 12.0
	atlas.region = Rect2(largeur * index, 0, largeur, icones.get_height())
	bouton.icon = atlas
	bouton.tooltip_text = bouton.text
	bouton.accessibility_name = bouton.text
	bouton.text = ""


func _ouvrir_livre(bouton: Button) -> void:
	_bouton_livre = bouton
	_menu.hide()
	_cour.hide()
	_compte.hide()
	if bouton == _bestiaire:
		var carte: String = Router.current_map_id if _carte_choisie.is_empty() else _carte_choisie
		_livres.ouvrir_bestiaire(carte)
	else:
		_livres.ouvrir_arsenal()


func _retour_livre() -> void:
	_menu.show()
	_cour.show()
	_compte.show()
	_bouton_livre.grab_focus()


func _lancer_partie() -> void:
	_jouer.disabled = true
	_lancer.call(_carte_choisie)


func _afficher_indication(titre: String) -> void:
	_indication.text = titre


func _retablir_indication() -> void:
	_indication.text = "Choisis le château à défendre"


func _afficher_voies(visible_voies: bool) -> void:
	_plan.surligner_voies(visible_voies)
	_voies.text = "Masquer les voies" if visible_voies else "Étudier les voies"


func _adapter_monde() -> void:
	var facteur: float = minf(size.x / PANORAMA.x, size.y / PANORAMA.y)
	_monde.size = PANORAMA * facteur
	_monde.position = (size - _monde.size) * 0.5
	for carte: String in _duches:
		var bouton: Button = _cartes[carte]
		var point: Vector2 = _duches[carte]["position"]
		var dimension: float = clampf(110.0 * facteur, 36.0, 76.0)
		bouton.size = Vector2(maxf(dimension, bouton.get_minimum_size().x), dimension)
		bouton.position = _monde.position + point * facteur - bouton.size * Vector2(0.5, 0.62)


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
	elif _fiche.visible:
		_fermer_fiche()
	elif _atlas.visible:
		_retour_menu()
	else:
		return
	get_viewport().set_input_as_handled()


func _deconnecter() -> void:
	Session.clear()
	Router.goto_login()
