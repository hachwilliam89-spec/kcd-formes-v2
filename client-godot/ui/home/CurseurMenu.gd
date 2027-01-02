class_name CurseurMenu
extends Control
## Commande choisie dans le menu : un ruban sombre bordé d’or glisse derrière elle, entre deux
## épées. Une ombre douce sépare aussi tout le menu du paysage.

const EPEE: String = "res://assets/accueil/sword.png"
const RUBAN: Color = Color("0b0a1ec8")
const FILET: Color = Color("f0c667")
## Vitesse du glissement : neuf dixièmes du chemin en un dixième de seconde environ.
const VIVACITE: float = 20.0

var fixe: bool = false
var unite: float = 4.0

var _commandes: VBoxContainer
var _epee: Texture2D = TextureCache.get_texture(EPEE)
var _ombre: GradientTexture2D = _fabriquer_ombre()
## Centre du ruban et largeur du texte, affichés puis demandés.
var _centre: Vector2
var _largeur: float = 0.0
var _centre_voulu: Vector2
var _largeur_voulue: float = 0.0
var _hauteur: float = 0.0
var _montre: bool = false
var _temps: float = 0.0


func suivre(commandes: VBoxContainer) -> void:
	_commandes = commandes
	_commandes.visibility_changed.connect(actualiser)
	_commandes.resized.connect(_actualiser_plus_tard)
	for bouton: Button in _boutons():
		bouton.focus_entered.connect(actualiser)
		bouton.mouse_entered.connect(actualiser)
		bouton.focus_exited.connect(_actualiser_plus_tard)
		bouton.mouse_exited.connect(_actualiser_plus_tard)


func _actualiser_plus_tard() -> void:
	actualiser.call_deferred()


func _boutons() -> Array[Button]:
	var boutons: Array[Button] = []
	for enfant: Node in _commandes.get_children():
		var bouton: Button = enfant as Button
		if bouton != null and bouton.theme_type_variation == &"CommandeAtlas":
			boutons.append(bouton)
	return boutons


## La souris passe avant le clavier. Sans l’une ni l’autre, le ruban reste sur la première commande.
func _choix() -> Button:
	var choix: Button
	for bouton: Button in _boutons():
		if not bouton.visible:
			continue
		if bouton.is_hovered():
			return bouton
		if choix == null or bouton.has_focus():
			choix = bouton
	return choix


func actualiser() -> void:
	var choix: Button = _choix() if _commandes != null and _commandes.is_visible_in_tree() else null
	visible = choix != null
	if choix == null:
		_montre = false
		return
	var police: Font = choix.get_theme_font("font")
	var taille: int = choix.get_theme_font_size("font_size")
	_largeur_voulue = police.get_string_size(choix.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	_centre_voulu = choix.get_global_rect().get_center() - global_position
	_hauteur = taille * 1.0 + 1.2 * unite
	# À l’ouverture, le ruban est déjà à sa place.
	if not _montre or fixe:
		_centre = _centre_voulu
		_largeur = _largeur_voulue
	_montre = true
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or fixe:
		return
	_temps += delta
	var part: float = 1.0 - exp(-VIVACITE * delta)
	_centre = _centre.lerp(_centre_voulu, part)
	_largeur = lerpf(_largeur, _largeur_voulue, part)
	queue_redraw()


func _draw() -> void:
	if not _montre:
		return
	_tracer_ombre()
	var demi: float = _largeur * 0.5 + 12.0 * unite
	var haut: float = _centre.y - _hauteur * 0.5
	_bande(Rect2(_centre.x - demi, haut, demi * 2.0, _hauteur), RUBAN)
	var epaisseur: float = maxf(0.11 * unite, 0.5)
	for bord: float in [haut, haut + _hauteur - epaisseur]:
		_bande(Rect2(_centre.x - demi, bord, demi * 2.0, epaisseur), FILET)
	_tracer_epees()


func _tracer_ombre() -> void:
	var place: Rect2 = _commandes.get_global_rect()
	place.position -= global_position
	var demi: Vector2 = Vector2(maxf(place.size.x * 0.5, 20.0 * unite) + 8.0 * unite, place.size.y * 0.5 + 6.0 * unite)
	draw_texture_rect(_ombre, Rect2(place.get_center() - demi, demi * 2.0), false)


## Bande pleine au milieu, qui s’efface vers ses deux bouts.
func _bande(place: Rect2, couleur: Color) -> void:
	var efface: Color = Color(couleur, 0.0)
	var quart: float = place.size.x * 0.32
	var xs: Array[float] = [place.position.x, place.position.x + quart, place.end.x - quart, place.end.x]
	var teintes: Array[Color] = [efface, couleur, couleur, efface]
	for index: int in 3:
		var points: PackedVector2Array = [Vector2(xs[index], place.position.y), Vector2(xs[index + 1], place.position.y),
			Vector2(xs[index + 1], place.end.y), Vector2(xs[index], place.end.y)]
		draw_polygon(points, PackedColorArray([teintes[index], teintes[index + 1], teintes[index + 1], teintes[index]]))


func _tracer_epees() -> void:
	if _epee == null:
		return
	var taille: Vector2 = Vector2(4.0, 1.52) * unite
	var ecart: float = _largeur * 0.5 + (1.1 + 0.22 * sin(_temps * 3.2)) * unite
	for cote: float in [-1.0, 1.0]:
		# L’épée de droite est le reflet de celle de gauche : les deux pointes visent le texte.
		draw_set_transform(_centre + Vector2(cote * ecart, 0), 0.0, Vector2(-cote, 1))
		draw_texture_rect(_epee, Rect2(Vector2(-taille.x, -taille.y * 0.5), taille), false)
	draw_set_transform(Vector2.ZERO)


static func _fabriquer_ombre() -> GradientTexture2D:
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	texture.gradient.colors = PackedColorArray([Color("090b1eb0"), Color("090b1e70"), Color("090b1e00")])
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture
