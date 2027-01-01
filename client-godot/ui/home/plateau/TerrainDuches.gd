class_name TerrainDuches
extends RefCounted
## Relief en blocs des quatre duchés, posés côte à côte et séparés par des rivières.
## Une case mesure une unité. Les rangées vont du fond vers la caméra.

const SAISONS: Array[String] = ["spring", "desert", "autumn", "fourche"]
const LARGEUR: int = 14
const LONGUEUR: int = 18
## Rangée qui passe par le milieu du monde.
const RANGEE_MILIEU: float = 10.0
const FOND_DU_VIDE: float = -9.0
const PENTES: Dictionary[String, float] = {"spring": 0.55, "desert": 0.6, "autumn": 0.85, "fourche": 1.1}
const LISERE: float = 0.16
const TUILE_ROCHE: float = 4.0
## Route du portail au château, large de deux cases, comme celle dessinée sur les sols.
const ROUTE: Array[Rect2i] = [
	Rect2i(2, 4, 2, 6), Rect2i(4, 8, 8, 2), Rect2i(10, 10, 2, 4), Rect2i(7, 12, 3, 2), Rect2i(7, 14, 2, 1),
]
## Terrain plat devant le château et sous le gardien.
const PARVIS: Array[Rect2i] = [Rect2i(5, 13, 8, 4), Rect2i(6, 5, 5, 2)]

static var _hauteurs: Array[PackedFloat32Array] = []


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


## Passe d’un point du duché, en cases, à sa place dans le monde, posée au sol.
static func vers_monde(duche: int, point: Vector2) -> Vector3:
	return Vector3(centre(duche) - LARGEUR * 0.5 + point.x, hauteur_sous(duche, point), point.y - RANGEE_MILIEU)


static func hauteur_sous(duche: int, point: Vector2) -> float:
	var case: Vector2i = Vector2i(clampi(floori(point.x), 0, LARGEUR - 1), clampi(floori(point.y - 0.05), 0, LONGUEUR - 1))
	return _hauteur(duche * LARGEUR + case.x, case.y)


static func est_route(case: Vector2i) -> bool:
	return ROUTE.any(func(troncon: Rect2i) -> bool: return troncon.has_point(case))


static func est_rive(duche: int, colonne: int) -> bool:
	return (colonne == 0 and duche > 0) or (colonne == LARGEUR - 1 and duche < SAISONS.size() - 1)


static func _hauteur(colonne_monde: int, rangee: int) -> float:
	if colonne_monde < 0 or colonne_monde >= LARGEUR * SAISONS.size() or rangee < 0 or rangee >= LONGUEUR:
		return FOND_DU_VIDE
	if _hauteurs.is_empty():
		for duche: int in SAISONS.size():
			_hauteurs.append(_lever(duche))
	return _hauteurs[colonne_monde / LARGEUR][rangee * LARGEUR + colonne_monde % LARGEUR]


static func _lever(duche: int) -> PackedFloat32Array:
	var hauteurs: PackedFloat32Array = PackedFloat32Array()
	for rangee: int in LONGUEUR:
		for colonne: int in LARGEUR:
			hauteurs.append(_hauteur_de_case(duche, Vector2i(colonne, rangee)))
	return hauteurs


static func _hauteur_de_case(duche: int, case: Vector2i) -> float:
	if est_rive(duche, case.x):
		# La rivière descend du fond par paliers.
		return 1.5 - case.y * 0.5 if case.y < 3 else -0.6
	if est_route(case) or PARVIS.any(func(zone: Rect2i) -> bool: return zone.has_point(case)):
		return 0.0
	var relief: float = _hasard(floori(case.x / 2.0) + duche * 9, floori(case.y / 2.0))
	var hauteur: float = maxf(0.0, 5.0 - case.y) * PENTES[SAISONS[duche]] * (0.55 + relief * 0.9)
	if case.y > 9 and _distance_a_la_route(case) > 1:
		hauteur += floorf(relief * 2.4) * 0.5
	if case.y < 7 and case.x > 10:
		hauteur += 1.0 + relief
	hauteur = floorf(hauteur * 2.0 + 0.5) * 0.5
	# Le bord avant reste bas pour ne rien cacher.
	return minf(hauteur, 0.5) if case.y >= 16 else hauteur


static func _distance_a_la_route(case: Vector2i) -> int:
	var distance: int = LONGUEUR
	for troncon: Rect2i in ROUTE:
		var proche: Vector2i = case.clamp(troncon.position, troncon.end - Vector2i.ONE)
		distance = mini(distance, maxi(absi(proche.x - case.x), absi(proche.y - case.y)))
	return distance


static func _hasard(x: float, y: float) -> float:
	var valeur: float = sin(x * 127.1 + y * 311.7) * 43758.5453
	return valeur - floorf(valeur)


## Dessus et parois d’un duché, dans cet ordre.
static func construire(duche: int) -> Array[ArrayMesh]:
	var dessus: Surface = Surface.new()
	var parois: Surface = Surface.new()
	for rangee: int in LONGUEUR:
		for colonne: int in LARGEUR:
			_poser_dessus(dessus, duche, Vector2i(colonne, rangee))
			for cote: Vector2i in [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]:
				_poser_paroi(dessus, parois, duche, Vector2i(colonne, rangee), cote)
	return [dessus.livrer(), parois.livrer()]


static func _coin(duche: int, case: Vector2i) -> Vector2:
	return Vector2(centre(duche) - LARGEUR * 0.5 + case.x, case.y - RANGEE_MILIEU)


static func _repere(case: Vector2i, part: Vector2) -> Vector2:
	return (Vector2(case) + part) / Vector2(LARGEUR, LONGUEUR)


static func _poser_dessus(dessus: Surface, duche: int, case: Vector2i) -> void:
	var haut: float = _hauteur(duche * LARGEUR + case.x, case.y)
	var origine: Vector2 = _coin(duche, case)
	var coins: Array[Vector3] = []
	var uv: Array[Vector2] = []
	var ombres: Array[float] = []
	for part: Vector2 in [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]:
		coins.append(Vector3(origine.x + part.x, haut, origine.y + part.y))
		uv.append(_repere(case, part))
		ombres.append(_ombre_de_coin(duche, case, Vector2i(part * 2.0 - Vector2.ONE), haut))
	dessus.ajouter(coins, uv, Vector3.UP, ombres)


## Un coin s’assombrit au pied des blocs plus hauts.
static func _ombre_de_coin(duche: int, case: Vector2i, vers: Vector2i, haut: float) -> float:
	var plus_hauts: int = 0
	for pas: Vector2i in [Vector2i(vers.x, 0), Vector2i(0, vers.y), vers]:
		if _hauteur(duche * LARGEUR + case.x + pas.x, case.y + pas.y) > haut:
			plus_hauts += 1
	return 1.0 - plus_hauts * 0.15


static func _poser_paroi(dessus: Surface, parois: Surface, duche: int, case: Vector2i, cote: Vector2i) -> void:
	var haut: float = _hauteur(duche * LARGEUR + case.x, case.y)
	var bas: float = _hauteur(duche * LARGEUR + case.x + cote.x, case.y + cote.y)
	if bas >= haut:
		return
	var milieu: Vector2 = _coin(duche, case) + Vector2(0.5, 0.5) + Vector2(cote) * 0.5
	var demi: Vector2 = Vector2(cote.y, -cote.x) * 0.5
	var gauche: Vector2 = milieu - demi
	var droite: Vector2 = milieu + demi
	var debut: float = (gauche.x + gauche.y) / TUILE_ROCHE
	var fin: float = debut + 1.0 / TUILE_ROCHE
	var normale: Vector3 = Vector3(cote.x, 0, cote.y)
	parois.ajouter(_dresser(gauche, droite, bas, haut), [Vector2(debut, -bas / TUILE_ROCHE), Vector2(fin, -bas / TUILE_ROCHE),
		Vector2(fin, -haut / TUILE_ROCHE), Vector2(debut, -haut / TUILE_ROCHE)], normale, [0.55, 0.55, 1.0, 1.0])
	# Le sol retombe un peu sur la paroi.
	var ecart: Vector2 = Vector2(cote) * 0.015
	dessus.ajouter(_dresser(gauche + ecart, droite + ecart, haut - LISERE, haut), [_repere(case, Vector2(0.1, 0.84)),
		_repere(case, Vector2(0.9, 0.84)), _repere(case, Vector2(0.9, 0.99)), _repere(case, Vector2(0.1, 0.99))],
		normale * 0.6 + Vector3.UP * 0.6, [0.72, 0.72, 1.02, 1.02])


static func _dresser(gauche: Vector2, droite: Vector2, bas: float, haut: float) -> Array[Vector3]:
	return [Vector3(gauche.x, bas, gauche.y), Vector3(droite.x, bas, droite.y),
		Vector3(droite.x, haut, droite.y), Vector3(gauche.x, haut, gauche.y)]
