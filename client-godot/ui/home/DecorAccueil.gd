class_name DecorAccueil
extends Control
## Panorama commun à la connexion, au menu et à l’atlas.

signal monde_redimensionne

const IMAGES: String = "res://assets/accueil/"
const PANORAMA: Vector2 = Vector2(1672, 941)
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

@export var introduction: bool = false

var _atlas: bool = false
var _commandes: VBoxContainer
var _compte: Button

@onready var _monde: TextureRect = %Monde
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
	_monde.texture = TextureCache.get_texture(IMAGES + "duches.png")
	_titre.texture = TextureCache.get_texture(IMAGES + "war-seasons.png")
	%TitreSansImage.visible = _titre.texture == null
	_logo.texture = TextureCache.get_texture(IMAGES + "logo.webp")
	_cadre.texture = TextureCache.get_texture(IMAGES + "frame-screen.png")
	_ornement_gauche.texture = TextureCache.get_texture(IMAGES + "divider-ornate.png")
	_ornement_droit.texture = _ornement_gauche.texture
	_epee.texture = TextureCache.get_texture(IMAGES + "sword.png")
	var jouer_intro: bool = introduction and _monde.texture != null and not AnimationAccueil.mouvement_reduit()
	var ouverture: CinematiqueAccueil = CinematiqueAccueil.charger(IMAGES) if jouer_intro else null
	_animation.installer(_monde, DUCHES, ouverture)
	resized.connect(_disposer)
	_disposer()
	if jouer_intro:
		_jouer_ouverture()


func _jouer_ouverture() -> void:
	_approcher(0.0)
	create_tween().tween_method(_approcher, 0.0, 1.0, 3.2)
	if _titre.texture != null:
		var reflet: ShaderMaterial = ShaderMaterial.new()
		reflet.shader = preload("res://ui/home/reflet_titre.gdshader")
		_titre.material = reflet
		var brillance: Tween = create_tween()
		brillance.tween_interval(2.85)
		var deplacer_reflet: Callable = func(avancee: float) -> void:
			reflet.set_shader_parameter(&"position_reflet", avancee)
		brillance.tween_method(deplacer_reflet, -0.5, 1.5, 1.15)


func _approcher(temps: float) -> void:
	# L’approche suit la courbe cubic-bezier(.15, .55, .18, 1) de kingdom.css.
	var bas: float = 0.0
	var haut: float = 1.0
	for _etape: int in 10:
		var milieu: float = (bas + haut) * 0.5
		if _bezier(milieu, 0.15, 0.18) < temps:
			bas = milieu
		else:
			haut = milieu
	var progression: float = _bezier((bas + haut) * 0.5, 0.55, 1.0)
	_monde.scale = Vector2.ONE * lerpf(1.115, 1.0, progression)
	var luminosite: float = lerpf(0.44, 1.0, progression)
	_monde.modulate = Color(luminosite, luminosite, luminosite)
	_animation.saturation(lerpf(0.72, 1.0, progression))


static func _bezier(t: float, premier: float, second: float) -> float:
	var reste: float = 1.0 - t
	return 3.0 * reste * reste * t * premier + 3.0 * reste * t * t * second + t * t * t


func suivre_commandes(commandes: VBoxContainer, compte: Button = null) -> void:
	_commandes = commandes
	_compte = compte
	_commandes.visibility_changed.connect(_actualiser_epee)
	for enfant: Node in _commandes.get_children():
		var bouton: Button = enfant as Button
		if bouton == null or bouton.theme_type_variation != &"CommandeAtlas":
			continue
		bouton.focus_entered.connect(_actualiser_epee)
		bouton.focus_exited.connect(func() -> void: _actualiser_epee.call_deferred())
		bouton.mouse_entered.connect(_actualiser_epee)
		bouton.mouse_exited.connect(func() -> void: _actualiser_epee.call_deferred())
	_disposer_commandes()


func afficher_atlas(actif: bool) -> void:
	_atlas = actif
	_disposer()


func rectangle_monde() -> Rect2:
	return Rect2(_monde.position, _monde.size)


func _disposer() -> void:
	var disponible: Vector2 = Vector2(size.x, size.y if _atlas else size.y * 0.94)
	# Comme dans kingdom.css, le fond occupe le rectangle disponible avec des
	# limites indépendantes en largeur et en hauteur. Les calques le suivent.
	_monde.size = Vector2(minf(disponible.x, size.y * 2.05), minf(disponible.y, size.x * 0.70))
	_monde.position = (disponible - _monde.size) * 0.5
	_monde.pivot_offset = _monde.size * Vector2(0.5, 0.4)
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
	var hauteur_vue: float = float(get_window().size.y)
	if OS.has_feature("web"):
		hauteur_vue = float(JavaScriptBridge.eval("window.innerHeight", true))
	if hauteur_vue <= 0.0:
		return
	var echelle: float = size.y / hauteur_vue
	# Reprend les tailles de .sky-entry, dans les pixels de l’interface Godot.
	var hauteur_ligne: float = clampf(hauteur_vue * 0.053, 34.0, 75.0) * echelle
	var taille_police: int = roundi(clampf(hauteur_vue * 0.038, 23.0, 58.0) * echelle)
	for enfant: Node in _commandes.get_children():
		var bouton: Button = enfant as Button
		if bouton != null and bouton.theme_type_variation == &"CommandeAtlas":
			bouton.custom_minimum_size.y = hauteur_ligne
			bouton.add_theme_font_size_override("font_size", taille_police)
	_commandes.offset_bottom = -size.y * 0.035
	_commandes.offset_top = _commandes.offset_bottom - _commandes.get_combined_minimum_size().y
	if _compte != null:
		var largeur_vue: float = size.x / echelle
		var taille_pseudo: int = roundi(clampf(largeur_vue * 0.014, 16.0, 27.0) * echelle)
		_compte.add_theme_font_size_override("font_size", taille_pseudo)
	_actualiser_epee.call_deferred()


func _actualiser_epee() -> void:
	_epee.hide()
	if _commandes == null or not _commandes.is_visible_in_tree() or _epee.texture == null:
		return
	var choix: Button = _commandes.get_child(0) as Button
	for enfant: Node in _commandes.get_children():
		var bouton: Button = enfant as Button
		if bouton == null or bouton.theme_type_variation != &"CommandeAtlas":
			continue
		if bouton.is_hovered():
			choix = bouton
			break
		if bouton.has_focus():
			choix = bouton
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
