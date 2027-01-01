class_name DecorAccueil
extends Control
## Panorama en relief commun à la connexion, au menu et à l’atlas, avec son titre et son cadre.

signal monde_redimensionne

const IMAGES: String = "res://assets/accueil/"
const PANORAMA: Vector2 = ReliefAccueil.PANORAMA
## Au-delà, l’image demande plus de calcul sans gagner en détail : l’illustration fait 941 px de haut.
const HAUTEUR_MAX: float = 1440.0
const IMAGES_MINIMUM: float = 42.0
const FINESSE_MINIMUM: float = 0.5
# Positions et ordre des blasons de warScene.ts.
const DUCHES: Array[Dictionary] = [
	{"id": "spring", "titre": "Duché du Printemps", "position": Vector2(323, 580), "largeur": 213,
		"porte": Vector2(144, 568), "base": 731,
		"saison": "Printemps · Redoutable", "terrain": "Ton château au milieu du lac, assiégé par deux ponts."},
	{"id": "desert", "titre": "Duché de l’Été", "position": Vector2(728, 612), "largeur": 213,
		"porte": Vector2(547, 578), "base": 722,
		"saison": "Été · Abordable", "terrain": "Un long serpentin, parfait pour apprendre à défendre."},
	{"id": "autumn", "titre": "Duché de l’Automne", "position": Vector2(1183, 608), "largeur": 182,
		"porte": Vector2(990, 579), "base": 723,
		"saison": "Automne · Rude", "terrain": "Un raccourci, de la boue et de la brume qui changent à chaque vague."},
	{"id": "fourche", "titre": "Duché de l’Hiver", "position": Vector2(1566, 546), "largeur": 179,
		"porte": Vector2(1394, 570), "base": 698,
		"saison": "Hiver · Rude", "terrain": "Trois chemins se rejoignent devant ton château."},
]

## Les lanternes et le dragon poursuivent leur course d’un écran à l’autre.
static var _temps: float = 0.0

var _cadrage: ReliefAccueil.Cadrage = ReliefAccueil.Cadrage.TITRE
var _fixe: bool = false
var _finesse: float = 1.0
var _secondes_lentes: int = 0
var _prochain_releve: float = 1.0
var _pointeur: Vector2
var _cinematique: CinematiqueAccueil
var _commandes: VBoxContainer
var _compte: Button

@onready var _monde: TextureRect = %Monde
@onready var _vue: SubViewport = %Vue
@onready var _relief: ReliefAccueil = %Relief
@onready var _calque: SubViewport = %Calque
@onready var _animation: AnimationAccueil = %AnimationAccueil
@onready var _titre: TextureRect = %Titre
@onready var _logo: TextureRect = %Logo
@onready var _ornement_gauche: TextureRect = %OrnementGauche
@onready var _ornement_droit: TextureRect = %OrnementDroit
@onready var _epee: TextureRect = %Epee
@onready var _cadre: NinePatchRect = %Cadre


func _ready() -> void:
	HabillageBataille.charger()
	_habiller_theme()
	_fixe = AnimationAccueil.mouvement_reduit()
	_monde.texture = _vue.get_texture()
	_relief.installer(_calque.get_texture())
	_animation.installer(DUCHES)
	_cinematique = CinematiqueAccueil.charger(IMAGES)
	_titre.texture = TextureCache.get_texture(IMAGES + "war-seasons.png")
	%TitreSansImage.visible = _titre.texture == null
	_logo.texture = TextureCache.get_texture(IMAGES + "logo.webp")
	_cadre.texture = TextureCache.get_texture(IMAGES + "frame-screen.png")
	_ornement_gauche.texture = TextureCache.get_texture(IMAGES + "divider-ornate.png")
	_ornement_droit.texture = _ornement_gauche.texture
	_epee.texture = TextureCache.get_texture(IMAGES + "sword.png")
	resized.connect(_disposer)
	_disposer()
	_animer(0.0)
	set_process(not _fixe)


func _process(delta: float) -> void:
	_temps += delta
	var cible: Vector2 = Vector2.ZERO
	if get_global_rect().has_point(get_global_mouse_position()):
		cible = get_local_mouse_position() / size * 2.0 - Vector2.ONE
	_pointeur = _pointeur.lerp(cible, minf(1.0, delta * 3.0))
	_animer(delta)
	_prochain_releve -= delta
	if _prochain_releve <= 0.0:
		_prochain_releve = 1.0
		_alleger_si_lent(Engine.get_frames_per_second())


## Un appareil trop lent affiche un décor un peu moins fin plutôt qu’un décor saccadé.
func _alleger_si_lent(images_par_seconde: float) -> void:
	_secondes_lentes = _secondes_lentes + 1 if images_par_seconde < IMAGES_MINIMUM else 0
	if _secondes_lentes < 3 or _finesse <= FINESSE_MINIMUM:
		return
	_secondes_lentes = 0
	_finesse -= 0.2
	_disposer()


func _animer(delta: float) -> void:
	_relief.animer(_temps, delta, _pointeur)
	(_monde.material as ShaderMaterial).set_shader_parameter(&"temps", _temps)
	if _fixe:
		_vue.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	_relief.montrer_dragon(_cinematique)
	if _animation.avancer(_temps):
		_calque.render_target_update_mode = SubViewport.UPDATE_ONCE


## Ouverture du jeu : la caméra recule depuis le château, et un reflet passe sur le titre.
func jouer_ouverture() -> void:
	if _fixe:
		return
	_temps = 0.0
	_animation.salves = _cinematique
	_relief.approcher()
	_monde.modulate = Color(0.44, 0.44, 0.44)
	create_tween().tween_property(_monde, "modulate", Color.WHITE, 2.4).set_trans(Tween.TRANS_SINE)
	if _titre.texture == null:
		return
	var reflet: ShaderMaterial = ShaderMaterial.new()
	reflet.shader = preload("res://ui/home/reflet_titre.gdshader")
	_titre.material = reflet
	var brillance: Tween = create_tween()
	brillance.tween_interval(2.85)
	var deplacer_reflet: Callable = func(avancee: float) -> void:
		reflet.set_shader_parameter(&"position_reflet", avancee)
	brillance.tween_method(deplacer_reflet, -0.5, 1.5, 1.15)


func suivre_commandes(commandes: VBoxContainer, compte: Button = null) -> void:
	_commandes = commandes
	_compte = compte
	_commandes.visibility_changed.connect(_actualiser_epee)
	_commandes.resized.connect(func() -> void: _actualiser_epee.call_deferred())
	for enfant: Node in _commandes.get_children():
		var bouton: Button = enfant as Button
		if bouton == null or bouton.theme_type_variation != &"CommandeAtlas":
			continue
		bouton.focus_entered.connect(_actualiser_epee)
		bouton.focus_exited.connect(func() -> void: _actualiser_epee.call_deferred())
		bouton.mouse_entered.connect(_actualiser_epee)
		bouton.mouse_exited.connect(func() -> void: _actualiser_epee.call_deferred())
	_disposer_commandes()


func afficher_menu(glisser: bool = true) -> void:
	_changer_cadrage(ReliefAccueil.Cadrage.MENU, glisser)


func afficher_titre(glisser: bool = true) -> void:
	_changer_cadrage(ReliefAccueil.Cadrage.TITRE, glisser)


func afficher_atlas(actif: bool, glisser: bool = true) -> void:
	_changer_cadrage(ReliefAccueil.Cadrage.ATLAS if actif else ReliefAccueil.Cadrage.MENU, glisser)


func _changer_cadrage(cadrage: ReliefAccueil.Cadrage, glisser: bool) -> void:
	_cadrage = cadrage
	_relief.aller(cadrage, glisser and not _fixe)
	_disposer()
	if _fixe:
		_animer(0.0)


## Place de l’illustration entière à l’écran. Elle déborde souvent du cadre.
func rectangle_monde() -> Rect2:
	var hauteur: float = ReliefAccueil.hauteur_visible(_cadrage, size.x / maxf(size.y, 1.0))
	var facteur: float = size.y / hauteur
	return Rect2(size * 0.5 - ReliefAccueil.CENTRE * facteur, PANORAMA * facteur)


func _disposer() -> void:
	# La vue 3D compte en pixels de l’écran, et non dans la résolution de base de l’interface.
	var pixels: Vector2 = size * get_viewport().get_screen_transform().get_scale()
	pixels *= minf(1.0, HAUTEUR_MAX / maxf(pixels.y, 1.0)) * _finesse
	_vue.size = Vector2i(pixels.round()).max(Vector2i(2, 2))
	_relief.adapter(_vue.size)
	_disposer_cadre()
	var largeur: float = minf(size.x * 0.38, size.y * 0.67)
	var hauteur: float = largeur * 48.0 / 362.0
	var origine: Vector2 = Vector2((size.x - largeur) * 0.5, size.y * 0.042)
	_titre.position = origine
	_titre.size = Vector2(largeur, hauteur)
	_logo.position = origine + Vector2(largeur * 0.3236, 0)
	_logo.size = Vector2(largeur * 0.1208, largeur * 0.1208 * 397.0 / 360.0)
	var largeur_ornement: float = size.x * 0.08
	var marge: float = largeur * 0.05
	_ornement_gauche.size = Vector2(largeur_ornement, size.x * 0.012)
	_ornement_droit.size = _ornement_gauche.size
	_ornement_gauche.position = origine + Vector2(-largeur_ornement - marge, hauteur * 0.35)
	_ornement_droit.position = origine + Vector2(largeur + marge, hauteur * 0.35)
	_disposer_commandes()
	monde_redimensionne.emit()


func _disposer_cadre() -> void:
	# Les 16 px de l’image source s’étirent comme le border-image du web.
	var epaisseur: float = clampf(size.x * 0.0175, size.y * 0.020, size.y * 0.056)
	if epaisseur <= 0.0:
		return
	var facteur: float = epaisseur / 16.0
	_cadre.scale = Vector2.ONE * facteur
	_cadre.size = size / facteur


func _disposer_commandes() -> void:
	if _commandes == null or size.y <= 0.0:
		return
	var hauteur_vue: float = _hauteur_fenetre()
	var echelle: float = size.y / hauteur_vue
	# Reprend les tailles de .sky-entry, dans les pixels de l’interface Godot.
	var hauteur_ligne: float = clampf(hauteur_vue * 0.053, 34.0, 75.0) * echelle
	var taille_police: int = taille_texte(0.038, 23.0, 58.0)
	for enfant: Node in _commandes.get_children():
		var bouton: Button = enfant as Button
		if bouton != null and bouton.theme_type_variation == &"CommandeAtlas":
			# Une commande seule, comme « Jouer », prend plus de place.
			var facteur: float = 1.6 if bouton.has_meta(&"principale") else 1.0
			bouton.custom_minimum_size.y = hauteur_ligne * facteur
			bouton.add_theme_font_size_override("font_size", roundi(taille_police * facteur))
		elif enfant is Label:
			(enfant as Label).add_theme_font_size_override("font_size", taille_texte(0.0195, 13.0, 30.0))
	_commandes.offset_bottom = -size.y * 0.035
	# La liste pousse vers le haut selon son contenu, même quand une phrase change de longueur.
	_commandes.offset_top = _commandes.offset_bottom
	if _compte != null:
		var largeur_vue: float = size.x / echelle
		var taille_pseudo: int = roundi(clampf(largeur_vue * 0.014, 16.0, 27.0) * echelle)
		_compte.add_theme_font_size_override("font_size", taille_pseudo)
	_actualiser_epee.call_deferred()


## Taille de police lisible à l’écran, en part de sa hauteur et bornée en pixels réels.
func taille_texte(part: float, minimum: float, maximum: float) -> int:
	var hauteur_vue: float = maxf(_hauteur_fenetre(), 1.0)
	return roundi(clampf(hauteur_vue * part, minimum, maximum) * size.y / hauteur_vue)


func _hauteur_fenetre() -> float:
	if OS.has_feature("web"):
		return float(JavaScriptBridge.eval("window.innerHeight", true))
	return float(get_window().size.y)


func _actualiser_epee() -> void:
	_epee.hide()
	if _commandes == null or not _commandes.is_visible_in_tree() or _epee.texture == null:
		return
	var choix: Button
	for enfant: Node in _commandes.get_children():
		var bouton: Button = enfant as Button
		if bouton == null or not bouton.visible or bouton.theme_type_variation != &"CommandeAtlas":
			continue
		if bouton.is_hovered():
			choix = bouton
			break
		if choix == null or bouton.has_focus():
			choix = bouton
	if choix == null:
		return
	var police: Font = choix.get_theme_font("font")
	var taille_police: int = choix.get_theme_font_size("font_size")
	var largeur: float = police.get_string_size(choix.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille_police).x
	var taille: Vector2 = Vector2(1.75, 0.72) * taille_police
	var centre: Vector2 = choix.get_global_rect().get_center() - global_position
	_epee.size = taille
	_epee.position = centre - Vector2(largeur * 0.5 + taille.x + 5.0, taille.y * 0.5)
	_epee.show()


func _habiller_theme() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme.has_stylebox("panel", "PanneauArdoise"):
		return
	var ardoise: StyleBoxTexture = _style(IMAGES + "panel-slate.png", 12.0, 10.0)
	if ardoise != null:
		theme.set_stylebox("panel", "PanneauArdoise", ardoise)
	var fanion: StyleBoxTexture = _style(IMAGES + "pennant.png", 0.0, 6.0)
	var bouton: StyleBoxTexture = _style(IMAGES + "btn-slate.png", 8.0, 6.0)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		if bouton != null:
			theme.set_stylebox(etat, "BoutonArdoise", bouton)
		if fanion != null:
			theme.set_stylebox(etat, "FanionCour", fanion)


func _style(chemin: String, bord: float, marge: float) -> StyleBoxTexture:
	var texture: Texture2D = TextureCache.get_texture(chemin)
	if texture == null:
		return null
	var style: StyleBoxTexture = StyleBoxTexture.new()
	style.texture = texture
	style.set_texture_margin_all(bord)
	style.set_content_margin_all(marge)
	return style
