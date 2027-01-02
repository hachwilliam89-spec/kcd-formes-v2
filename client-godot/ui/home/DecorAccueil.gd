class_name DecorAccueil
extends Control
## Décor commun aux écrans d’accueil, avec son titre et son cadre : le panorama en relief pour le
## titre, le menu et le compte, puis le plateau des duchés, atteint à travers les nuages.

signal monde_redimensionne

const AIDE_HAUTEUR_MINIMUM: float = 540.0
const IMAGES: String = "res://assets/accueil/"
const PANORAMA: Vector2 = ReliefAccueil.PANORAMA
## Au-delà, l’image demande plus de calcul sans gagner en détail : l’illustration fait 941 px de haut.
const HAUTEUR_MAX: float = 1440.0
## Le paysage flou se calcule sur une image quatre fois plus petite.
const FINESSE_ESTOMPE: float = 0.25
const PLATEAU: String = "res://ui/home/plateau/PlateauDuches.tscn"
## Durée pour couvrir l’écran de nuages, puis pour le dégager.
const FERMER: float = 0.62
const OUVRIR: float = 0.8
## Largeur du titre, en unités : en grand à l’accueil, en petit quand un panneau est ouvert.
const TITRE_GRAND: float = 40.0
const TITRE_PETIT: float = 24.0
const DUREE_TITRE: float = 0.9
## À côté du formulaire de compte, le titre rejoint le château à gauche.
const TITRE_DE_COTE: float = 31.0
const CENTRE_DE_COTE: float = 0.3
## Il faut cette largeur d’écran pour montrer le château et le formulaire côte à côte.
const FORMAT_LARGE: float = 1.45
## Finition de l’image pour chaque plan : bandes floues, flou et halo des lumières.
const FINITION_PANORAMA: Dictionary[StringName, float] = {&"bande_haute": 0.1, &"bande_basse": 0.1, &"flou": 5.0, &"halo": 0.0}
const FINITION_PLATEAU: Dictionary[StringName, float] = {&"bande_haute": 0.2, &"bande_basse": 0.15, &"flou": 6.5, &"halo": 0.6}
# Positions et ordre des châteaux de warScene.ts. Textes de MapSelector et de seasons.ts.
const DUCHES: Array[Dictionary] = [
	{"id": "spring", "titre": "Duché du Printemps", "position": Vector2(323, 580),
		"porte": Vector2(144, 568), "base": 731, "couleur": "bce5c0", "niveau": 3,
		"terrain": "Ton château au milieu du lac, assiégé par deux ponts."},
	{"id": "desert", "titre": "Duché de l’Été", "position": Vector2(728, 612),
		"porte": Vector2(547, 578), "base": 722, "couleur": "f1d484", "niveau": 1,
		"terrain": "Un long serpentin, parfait pour apprendre à défendre."},
	{"id": "autumn", "titre": "Duché de l’Automne", "position": Vector2(1183, 608),
		"porte": Vector2(990, 579), "base": 723, "couleur": "f3bd75", "niveau": 2,
		"terrain": "Un raccourci, de la boue et de la brume qui changent à chaque vague."},
	{"id": "fourche", "titre": "Duché de l’Hiver", "position": Vector2(1566, 546),
		"porte": Vector2(1394, 570), "base": 698, "couleur": "bedfe9", "niveau": 2,
		"terrain": "Trois chemins se rejoignent devant ton château."},
]

enum Passage { AUCUN, FERMETURE, OUVERTURE }

## Les lanternes et le dragon poursuivent leur course d’un écran à l’autre.
static var _temps: float = 0.0

## Duché demandé, ou vide pour le panorama. Le plan montré le rejoint à travers les nuages.
var _duche: String = ""
var _dernier_duche: String = ""
var _sur_plateau: bool = false
var _passage: Passage = Passage.AUCUN
var _avance_passage: float = 0.0
var _plateau: PlateauDuches
var _ambiance: AmbianceDuches = AmbianceDuches.new()
var _petit_titre: float = 0.0
var _titre_de_cote: bool = false
var _retrait: float = 0.0
var _mouvement_retrait: Tween
var _mouvement_titre: Tween
var _fixe: bool = false
var _finesse: FinesseImage = FinesseImage.new()
var _pointeur: Vector2
var _cinematique: CinematiqueAccueil
var _commandes: VBoxContainer

@onready var _monde: TextureRect = %Monde
@onready var _vue: SubViewport = %Vue
@onready var _estompe: SubViewport = %Estompe
@onready var _relief: ReliefAccueil = %Relief
@onready var _calque: SubViewport = %Calque
@onready var _animation: AnimationAccueil = %AnimationAccueil
@onready var _titre: TitreJeu = %Titre
@onready var _curseur: CurseurMenu = %Curseur
@onready var _cadre: NinePatchRect = %Cadre
@onready var _aide: AideTouches = %Aide
@onready var _finition: ShaderMaterial = _monde.material


## Présentation d’un duché, vide pour une carte que l’accueil ne connaît pas.
static func duche_de(carte: String) -> Dictionary:
	for duche: Dictionary in DUCHES:
		if duche["id"] == carte:
			return duche
	return {}


func _ready() -> void:
	HabillageBataille.charger()
	_habiller_theme()
	_fixe = AnimationAccueil.mouvement_reduit()
	_monde.texture = _vue.get_texture()
	(%Paysage as TextureRect).texture = _vue.get_texture()
	_finition.set_shader_parameter(&"paysage_flou", _estompe.get_texture())
	# Une première image compile le nuanceur avant l’ouverture d’une fenêtre.
	_estompe.render_target_update_mode = SubViewport.UPDATE_ONCE
	_relief.installer(_calque.get_texture())
	_animation.installer(DUCHES)
	_cinematique = CinematiqueAccueil.charger(IMAGES)
	%TitreSansImage.visible = _titre.texture == null
	_cadre.texture = TextureCache.get_texture(IMAGES + "frame-screen.png")
	_curseur.fixe = _fixe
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
	if _finesse.suivre(delta):
		_disposer()


func _animer(delta: float) -> void:
	_avancer_passage(delta)
	_ambiance.glisser(_duche if not _duche.is_empty() else AmbianceDuches.ACCUEIL, delta)
	if _sur_plateau:
		_plateau.animer(_temps, delta, _pointeur, _ambiance)
	else:
		_relief.animer(_temps, delta, _pointeur)
	_finition.set_shader_parameter(&"temps", _temps)
	_finition.set_shader_parameter(&"brume", _ambiance.brume)
	_finition.set_shader_parameter(&"rais", _ambiance.soleil)
	_finition.set_shader_parameter(&"force_rais", _ambiance.rais)
	if _fixe:
		_vue.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	if _sur_plateau:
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


func suivre_commandes(commandes: VBoxContainer) -> void:
	_commandes = commandes
	_curseur.suivre(commandes)
	for enfant: Node in _commandes.get_children():
		# Le titre et le menu n’ont pas la même hauteur de départ.
		(enfant as Control).visibility_changed.connect(func() -> void: _disposer_commandes.call_deferred())
	_disposer_commandes()


func afficher_menu(glisser: bool = true) -> void:
	_rejoindre_panorama(ReliefAccueil.Cadrage.MENU, glisser)


func afficher_titre(glisser: bool = true) -> void:
	_rejoindre_panorama(ReliefAccueil.Cadrage.TITRE, glisser)


## Montre un duché sur le plateau. Une carte inconnue garde la vue d’ensemble.
func afficher_duche(carte: String, glisser: bool = true) -> void:
	_duche = carte
	_dernier_duche = carte
	if _sur_plateau and _passage != Passage.FERMETURE:
		_plateau.aller(carte, glisser and not _fixe)
		_figer()
		return
	if not _sur_plateau:
		_relief.plonger(_centre_du_chateau(carte), glisser and not _fixe)
	_traverser(glisser)


func _rejoindre_panorama(cadrage: ReliefAccueil.Cadrage, glisser: bool) -> void:
	_duche = ""
	_relief.aller(cadrage, glisser and not _fixe)
	if _sur_plateau:
		_plateau.aller(PlateauDuches.ENSEMBLE, glisser and not _fixe)
		_traverser(glisser)
	_figer()


func _centre_du_chateau(carte: String) -> Vector2:
	var duche: Dictionary = duche_de(carte)
	if duche.is_empty():
		return ReliefAccueil.CENTRE
	var haut: Vector2 = duche["position"]
	return Vector2(haut.x, (haut.y + float(duche["base"])) * 0.5)


## Un nouveau passage ne commence pas pendant un autre : la fin du premier le relance au besoin.
func _traverser(glisser: bool) -> void:
	if not glisser or _fixe:
		_passage = Passage.AUCUN
		_finition.set_shader_parameter(&"nuages", 0.0)
		_monter_le_plan(false)
		_figer()
	elif _passage == Passage.AUCUN:
		_passage = Passage.FERMETURE
		_avance_passage = 0.0


func _avancer_passage(delta: float) -> void:
	if _passage == Passage.AUCUN:
		return
	var fermeture: bool = _passage == Passage.FERMETURE
	_avance_passage = minf(1.0, _avance_passage + delta / (FERMER if fermeture else OUVRIR))
	_finition.set_shader_parameter(&"nuages", _avance_passage if fermeture else 1.0 - _avance_passage)
	if _avance_passage < 1.0:
		return
	_avance_passage = 0.0
	if fermeture:
		_monter_le_plan(true)
		_passage = Passage.OUVERTURE
		return
	_passage = Passage.AUCUN
	# Le joueur a fait demi-tour pendant la traversée.
	if _sur_plateau == _duche.is_empty():
		_passage = Passage.FERMETURE


## Échange les deux plans, cachés par les nuages.
func _monter_le_plan(glisser: bool) -> void:
	_sur_plateau = not _duche.is_empty()
	if _sur_plateau:
		_preparer_plateau()
		_plateau.aller(PlateauDuches.ENSEMBLE, false)
		_plateau.aller(_duche, glisser)
		_plateau.camera().make_current()
	else:
		if glisser and not _dernier_duche.is_empty():
			_relief.plonger(_centre_du_chateau(_dernier_duche), false)
			_relief.aller(ReliefAccueil.Cadrage.MENU, true)
		_relief.camera().make_current()
	_relief.visible = not _sur_plateau
	if _plateau != null:
		_plateau.visible = _sur_plateau
	var finition: Dictionary[StringName, float] = FINITION_PLATEAU if _sur_plateau else FINITION_PANORAMA
	for reglage: StringName in finition:
		_finition.set_shader_parameter(reglage, finition[reglage])


func plateau() -> PlateauDuches:
	return _plateau


func _preparer_plateau() -> void:
	if _plateau != null:
		return
	_plateau = (load(PLATEAU) as PackedScene).instantiate()
	_vue.add_child(_plateau)
	_plateau.adapter(_vue.size)


## Sans animation, l’image n’est dessinée qu’à chaque changement.
func _figer() -> void:
	if not _fixe:
		return
	_ambiance.adopter(_duche if not _duche.is_empty() else AmbianceDuches.ACCUEIL)
	_animer(0.0)


## Le titre laisse la place aux panneaux.
func reduire_titre(petit: bool) -> void:
	var but: float = 1.0 if petit else 0.0
	if _mouvement_titre != null:
		_mouvement_titre.kill()
	if _fixe:
		_placer_titre(but)
		return
	_mouvement_titre = create_tween()
	_mouvement_titre.tween_method(_placer_titre, _petit_titre, but, DUREE_TITRE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


## Le formulaire de compte prend la droite de l’écran, ou son milieu si la place manque.
func montrer_compte(ouvert: bool, glisser: bool = true) -> void:
	_titre_de_cote = compte_de_cote()
	var cadrage: ReliefAccueil.Cadrage = ReliefAccueil.Cadrage.TITRE
	if ouvert and _titre_de_cote:
		cadrage = ReliefAccueil.Cadrage.COMPTE
	_rejoindre_panorama(cadrage, glisser)
	estomper(ouvert and not _titre_de_cote)
	if glisser:
		reduire_titre(ouvert)
	else:
		_placer_titre(1.0 if ouvert else 0.0)


func compte_de_cote() -> bool:
	return size.x >= size.y * FORMAT_LARGE


## Le paysage devient flou et sombre derrière une fenêtre.
func estomper(oui: bool) -> void:
	var but: float = 1.0 if oui else 0.0
	if _mouvement_retrait != null:
		_mouvement_retrait.kill()
	if _fixe:
		_voiler(but)
		_figer()
		return
	_mouvement_retrait = create_tween()
	_mouvement_retrait.tween_method(_voiler, _retrait, but, 0.35).set_trans(Tween.TRANS_SINE)


func _voiler(part: float) -> void:
	_retrait = part
	_finition.set_shader_parameter(&"retrait", part)
	var mode: SubViewport.UpdateMode = SubViewport.UPDATE_ONCE if _fixe else SubViewport.UPDATE_ALWAYS
	_estompe.render_target_update_mode = mode if part > 0.0 else SubViewport.UPDATE_DISABLED


func aider(commandes: Array[Array]) -> void:
	_aide.montrer(commandes)


## Un centième de la largeur de l’image, moins sur un écran très large : c’est la mesure de la maquette.
func unite() -> float:
	if size.x < size.y:
		return minf(size.x * 0.019, size.y * 0.0115)
	return minf(size.x * 0.01, size.y * 0.0178)


## Taille d’un pixel de l’écran dans l’interface.
func pixel() -> float:
	return size.y / maxf(_hauteur_fenetre(), 1.0)


## Place de l’illustration entière à l’écran. Elle déborde souvent du cadre.
func rectangle_monde() -> Rect2:
	var facteur: float = size.y / ReliefAccueil.hauteur_visible(size.x / maxf(size.y, 1.0))
	return Rect2(size * 0.5 - ReliefAccueil.CENTRE * facteur, PANORAMA * facteur)


func _disposer() -> void:
	# La vue 3D compte en pixels de l’écran, et non dans la résolution de base de l’interface.
	var pixels: Vector2 = size * get_viewport().get_final_transform().get_scale()
	pixels *= minf(1.0, HAUTEUR_MAX / maxf(pixels.y, 1.0)) * _finesse.valeur
	_vue.size = Vector2i(pixels.round()).max(Vector2i(2, 2))
	_estompe.size = Vector2i((Vector2(_vue.size) * FINESSE_ESTOMPE).round()).max(Vector2i(2, 2))
	_relief.adapter(_vue.size)
	if _plateau != null:
		_plateau.adapter(_vue.size)
	_disposer_cadre()
	_placer_titre(_petit_titre)
	_disposer_aide()
	_disposer_commandes()
	monde_redimensionne.emit()


func _placer_titre(petit: float) -> void:
	_petit_titre = petit
	var portrait: bool = size.x < size.y
	var largeur: float = lerpf(TITRE_GRAND, TITRE_PETIT, petit) * unite()
	var haut: float = 2.8 * unite()
	var centre: float = 0.5
	if _titre_de_cote:
		largeur = lerpf(TITRE_GRAND, TITRE_DE_COTE, petit) * unite()
		centre = lerpf(0.5, CENTRE_DE_COTE, petit)
	if portrait:
		largeur = size.x * lerpf(0.84, 0.54, petit)
		haut = lerpf(9.0, 8.0, petit) * unite()
	_titre.poser(size.x * centre, haut, largeur)


func _disposer_aide() -> void:
	var hauteur: float = 3.0 * unite()
	_aide.size = Vector2(size.x * 0.6, hauteur)
	_aide.position = size - Vector2(3.6 * unite(), 2.3 * unite()) - _aide.size
	_aide.adapter(unite(), roundi(maxf(0.95 * unite(), 12.0 * pixel())))
	# Au doigt, ou dans une fenêtre étroite, les touches n’aident personne.
	# Dans une petite fenêtre, le rappel chevaucherait la légende et le panneau du duché.
	_aide.visible = size.x > size.y and _hauteur_fenetre() >= AIDE_HAUTEUR_MINIMUM and not _est_tactile()


static func _est_tactile() -> bool:
	return ["mobile", "web_android", "web_ios"].any(OS.has_feature)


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
	var mesure: float = unite()
	var seule: bool = false
	for enfant: Node in _commandes.get_children():
		var bouton: Button = enfant as Button
		if bouton != null and bouton.theme_type_variation == &"CommandeAtlas":
			# Une commande seule, comme « Jouer », prend plus de place.
			var principale: bool = bouton.has_meta(&"principale")
			seule = seule or (principale and bouton.visible)
			var taille: int = taille_texte(4.0 if principale else 2.5, 30.0 if principale else 21.0)
			bouton.custom_minimum_size.y = taille * 1.0 + 1.04 * mesure
			bouton.add_theme_font_size_override("font_size", taille)
		elif enfant is Label:
			(enfant as Label).add_theme_font_size_override("font_size", taille_texte(1.12, 13.0))
			(enfant as Label).custom_minimum_size.y = 2.4 * mesure
			(enfant as Label).vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_commandes.offset_bottom = -(5.6 if seule else 3.6) * mesure
	# La liste pousse vers le haut selon son contenu, même quand une phrase change de longueur.
	_commandes.offset_top = _commandes.offset_bottom
	_curseur.unite = mesure
	_curseur.actualiser.call_deferred()


## Taille de police en unités, avec un minimum en pixels de l’écran.
func taille_texte(unites: float, minimum: float) -> int:
	return roundi(maxf(unites * unite(), minimum * pixel()))


func _hauteur_fenetre() -> float:
	if OS.has_feature("web"):
		return float(JavaScriptBridge.eval("window.innerHeight", true))
	return float(get_window().size.y)


func _habiller_theme() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme.has_stylebox("normal", "FanionCour"):
		return
	var fanion: StyleBoxTexture = _style(IMAGES + "pennant.png", 0.0, 6.0)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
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
