class_name FeuilleAccueil
extends PanelContainer
## Panneau orné au centre de l’écran, pour le compte et les livres. Il prend la hauteur de son
## contenu. Le défilement n’apparaît que si la fenêtre est trop petite pour tout montrer.

## Milieu de la feuille, en part de la hauteur de l’écran.
const MILIEU: float = 0.53
## Place du titre du jeu en haut et du rappel des touches en bas, en unités.
const MARGE_HAUTE: float = 7.4
const MARGE_BASSE: float = 4.4

@export var defilement: ScrollContainer
## Ornement sous le titre.
@export var ornement: TextureRect
## Largeur en unités, et largeur minimale en pixels de l’écran.
@export var largeur: float = 31.0
@export var largeur_minimum: float = 340.0

## Milieu de la feuille, en part de la largeur de l’écran, et place gardée en haut, en unités.
var centre: float = 0.5
var marge_haute: float = MARGE_HAUTE

var _unite: float = 4.0
var _pixel: float = 1.0
var _a_ajuster: bool = false
var _mouvement: Tween


func _ready() -> void:
	ornement.texture = TextureCache.get_texture("res://assets/accueil/divider-ornate.png")
	defilement.child_entered_tree.connect(_suivre)
	for enfant: Node in defilement.get_children():
		_suivre(enfant)
	minimum_size_changed.connect(_demander)


func adapter(unite: float, pixel: float) -> void:
	_unite = unite
	_pixel = pixel
	ornement.custom_minimum_size = Vector2(0, 1.5 * unite)
	_ajuster()


## La feuille se pose devant le paysage au lieu d’apparaître d’un coup.
func apparaitre() -> void:
	if AnimationAccueil.mouvement_reduit():
		return
	_relancer()
	modulate.a = 0.0
	scale = Vector2.ONE * 0.96
	_mouvement.set_parallel()
	_mouvement.tween_property(self, "modulate:a", 1.0, 0.18)
	_mouvement.tween_property(self, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Refus : la feuille hoche la tête, et le message dit pourquoi.
func refuser() -> void:
	if AnimationAccueil.mouvement_reduit():
		return
	_relancer()
	var place: float = position.x
	for ecart: float in [-0.8, 0.7, -0.4, 0.2, 0.0]:
		_mouvement.tween_property(self, "position:x", place + ecart * _unite, 0.05)


func _relancer() -> void:
	if _mouvement != null and _mouvement.is_running():
		# Un mouvement coupé laisserait la feuille de travers.
		_mouvement.custom_step(1.0)
		_mouvement.kill()
	_mouvement = create_tween()


func _suivre(enfant: Node) -> void:
	var corps: Control = enfant as Control
	if corps != null and not corps is ScrollBar and not corps.minimum_size_changed.is_connected(_demander):
		corps.minimum_size_changed.connect(_demander)
		_demander()


## Le texte change de hauteur avec sa largeur : on attend la fin de la mise en page.
func _demander() -> void:
	if _a_ajuster:
		return
	_a_ajuster = true
	_ajuster.call_deferred()


func _ajuster() -> void:
	_a_ajuster = false
	var ecran: Vector2 = get_parent_area_size()
	custom_minimum_size.x = minf(ecran.x * 0.92, maxf(largeur * _unite, largeur_minimum * _pixel))
	var contenu: float = 0.0
	for enfant: Node in defilement.get_children():
		if enfant is Control and not enfant is ScrollBar and enfant.visible:
			contenu = maxf(contenu, (enfant as Control).get_combined_minimum_size().y)
	var habillage: float = get_combined_minimum_size().y - defilement.custom_minimum_size.y
	var haut: float = marge_haute * _unite
	var place: float = ecran.y - haut - MARGE_BASSE * _unite
	defilement.custom_minimum_size.y = clampf(ceilf(contenu) + 1.0, 0.0, maxf(place - habillage, 0.0))
	var hauteur: float = habillage + defilement.custom_minimum_size.y
	size = Vector2(custom_minimum_size.x, hauteur)
	position = Vector2(ecran.x * centre - custom_minimum_size.x * 0.5,
		clampf(ecran.y * MILIEU - hauteur * 0.5, haut, maxf(haut, haut + place - hauteur)))
	pivot_offset = size * 0.5
