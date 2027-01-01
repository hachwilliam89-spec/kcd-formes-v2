class_name CadreHd
extends Camera3D
## Caméra fixe de la 2D HD et passage entre les cases du serveur, le monde et l'écran.
## Une case mesure une unité. Un entier désigne le centre de la case, comme côté serveur.

const INCLINAISON: float = 50.0
## Champ étroit : les planches debout penchent à peine sur les bords.
const CHAMP: float = 9.0
const HAUTEUR_TERRASSE: float = 0.45
const HAUTEUR_EAU: float = -0.12
## Une planche debout paraît écrasée vue de haut. On l'étire d'autant pour garder
## les proportions dessinées, sans la coucher dans le décor.
const REDRESSEMENT: float = 1.0 / cos(deg_to_rad(INCLINAISON))
const DUREE_MOUVEMENT: float = 0.9

var _vise: Vector3
var _recul: float


static func vers_monde(case: Vector2, hauteur: float = 0.0) -> Vector3:
	return Vector3(case.x + 0.5, hauteur, case.y + 0.5)


## Cadre le rectangle de sol demandé, quel que soit le format de la fenêtre.
func cadrer(sol: Rect2, glisser: bool = false) -> void:
	fov = CHAMP
	keep_aspect = Camera3D.KEEP_HEIGHT
	rotation = Vector3(-deg_to_rad(INCLINAISON), 0, 0)
	var ecran: Vector2 = get_viewport().get_visible_rect().size
	var hauteur_vue: float = maxf(sol.size.y * sin(deg_to_rad(INCLINAISON)), sol.size.x * ecran.y / ecran.x)
	var recul: float = hauteur_vue * 0.5 / tan(deg_to_rad(CHAMP * 0.5))
	var vise: Vector3 = Vector3(sol.get_center().x, 0, sol.get_center().y)
	if not glisser:
		_placer(1.0, vise, vise, recul, recul)
		return
	var mouvement: Tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	mouvement.tween_method(_placer.bind(_vise, vise, _recul, recul), 0.0, 1.0, DUREE_MOUVEMENT)


func _placer(avance: float, depart: Vector3, arrivee: Vector3, recul_depart: float, recul_arrivee: float) -> void:
	_vise = depart.lerp(arrivee, avance)
	_recul = lerpf(recul_depart, recul_arrivee, avance)
	position = _vise + basis.z * _recul


## Case visée par le pointeur. Les terrasses sont testées avant la route, plus basse,
## parce que leur bord avant peut la masquer. L'eau, en creux, vient en dernier.
func case_sous(point: Vector2, disposition: MapLayoutDto) -> Vector2i:
	var origine: Vector3 = project_ray_origin(point)
	var direction: Vector3 = project_ray_normal(point)
	for hauteur: float in [HAUTEUR_TERRASSE, 0.0, HAUTEUR_EAU]:
		var touche: Variant = Plane(Vector3.UP, hauteur).intersects_ray(origine, direction)
		if touche == null:
			continue
		var lieu: Vector3 = touche
		var case: Vector2i = Vector2i(floori(lieu.x), floori(lieu.z))
		if disposition.contains(case) and is_equal_approx(hauteur_de(case, disposition), hauteur):
			return case
	return _case_au_pied(origine, direction, disposition)


## Reste la face d'un talus. Elle se confond à l'écran avec la route ou l'eau qu'elle borde :
## c'est cette case que le joueur vise. Sans elle, près de la moitié d'une voie étroite
## ne répondrait pas au clic.
func _case_au_pied(origine: Vector3, direction: Vector3, disposition: MapLayoutDto) -> Vector2i:
	var touche: Variant = Plane(Vector3.UP, HAUTEUR_TERRASSE).intersects_ray(origine, direction)
	if touche == null:
		return Vector2i(-1, -1)
	var case: Vector2i = Vector2i(floori(touche.x), floori(touche.z))
	return case if disposition.contains(case) else Vector2i(-1, -1)


static func hauteur_de(case: Vector2i, disposition: MapLayoutDto) -> float:
	if disposition.is_water(case):
		return HAUTEUR_EAU
	return 0.0 if disposition.is_corridor(case) else HAUTEUR_TERRASSE


func recul() -> float:
	return _recul
