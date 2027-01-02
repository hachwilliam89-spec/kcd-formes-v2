class_name TerrainDuches
extends RefCounted
## Les quatre duchés posés côte à côte et séparés par des rivières. Chacun a les talus,
## les sols et les falaises de sa carte de jeu (ReliefDuche).
## Une case mesure une unité. Les rangées vont du fond vers la caméra.

const SAISONS: Array[String] = ["spring", "desert", "autumn", "fourche"]
const LARGEUR: int = 14
const LONGUEUR: int = 18
## Rangée qui passe par le milieu du monde.
const RANGEE_MILIEU: float = 10.0
## Route du portail au château, large de deux cases, puis cour du château.
const ROUTE: Array[Rect2] = [
	Rect2(2, 4, 2, 6), Rect2(2, 8, 10, 2), Rect2(10, 8, 2, 6), Rect2(6.4, 12, 5.6, 2), Rect2(6.4, 12, 4.4, 3.8),
]

static var _reliefs: Dictionary[int, ReliefDuche] = {}


class Surface:
	var places: PackedVector3Array = PackedVector3Array()
	var normales: PackedVector3Array = PackedVector3Array()
	var reperes: PackedVector2Array = PackedVector2Array()
	var teintes: PackedColorArray = PackedColorArray()

	## Coins dans l’ordre : deux en bas, puis deux en haut.
	func ajouter(coins: Array[Vector3], uv: Array[Vector2], normale: Vector3, ombres: Array[float]) -> void:
		for coin: int in [0, 1, 2, 0, 2, 3]:
			places.append(coins[coin])
			reperes.append(uv[coin])
			normales.append(normale)
			teintes.append(Color(ombres[coin], ombres[coin], ombres[coin]))

	func livrer() -> ArrayMesh:
		var donnees: Array = []
		donnees.resize(Mesh.ARRAY_MAX)
		donnees[Mesh.ARRAY_VERTEX] = places
		donnees[Mesh.ARRAY_NORMAL] = normales
		donnees[Mesh.ARRAY_TEX_UV] = reperes
		donnees[Mesh.ARRAY_COLOR] = teintes
		var volume: ArrayMesh = ArrayMesh.new()
		volume.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, donnees)
		return volume


static func centre(duche: int) -> float:
	return (duche - 1.5) * LARGEUR


## Coin du fond à gauche du duché, dans le monde.
static func coin(duche: int) -> Vector3:
	return Vector3(centre(duche) - LARGEUR * 0.5, 0, -RANGEE_MILIEU)


## Passe d’un point du duché, en cases, à sa place dans le monde, posée au sol.
static func vers_monde(duche: int, point: Vector2) -> Vector3:
	return coin(duche) + Vector3(point.x, hauteur_sous(duche, point), point.y)


static func hauteur_sous(duche: int, point: Vector2) -> float:
	return relief(duche).hauteur_en(point)


static func distance_a_la_route(point: Vector2) -> float:
	var distance: float = INF
	for troncon: Rect2 in ROUTE:
		distance = minf(distance, point.distance_to(point.clamp(troncon.position, troncon.end)))
	return distance


## Le relief ne change jamais : il est calculé une fois par duché.
static func relief(duche: int) -> ReliefDuche:
	if not _reliefs.has(duche):
		_reliefs[duche] = ReliefDuche.new(duche)
	return _reliefs[duche]


## Replats et parois d’un duché, dans cet ordre, à poser sur son coin.
static func construire(duche: int) -> Array[Mesh]:
	return relief(duche).mailler()
