class_name ReliefDuche
extends CouchesTerrain
## Relief d’un duché de l’écran de choix : lit des rivières, route, prairie, puis les crêtes
## qui montent vers le fond. Les couches portent les mêmes rangs que TerrainHd, pour que
## le même peintre dessine les sols des deux.

enum { RIVE, ROUTE, PRAIRIE, CRETE }
const ETAGES: Array[float] = [-1.0, 0.0, 0.38, 1.2, 2.1, 3.1, 4.2, 5.4]
const VIDE: float = -9.0
## Altitude que doit atteindre la pente pour qu’une crête se dresse.
const SEUILS: Array[float] = [0.8, 1.7, 2.8, 4.0, 5.3]
const PENTES: Dictionary[String, float] = {"spring": 0.62, "desert": 0.6, "autumn": 0.7, "fourche": 0.88}
const DEMI_RIVIERE: float = 0.95
## Les rivières sautent d’une crête au fond du décor, à cette rangée.
const SAUT: float = 2.4
const HAUTEUR_SAUT: float = 2.25
const BORD_AVANT: float = 17.25

var _duche: int
var _relief: FastNoiseLite = FastNoiseLite.new()


func _init(duche: int) -> void:
	_duche = duche
	etages = ETAGES
	lit = VIDE
	var cases: Vector2i = Vector2i(TerrainDuches.LARGEUR, TerrainDuches.LONGUEUR)
	cotes = cases * FINESSE + Vector2i.ONE
	_relief.seed = 11
	_relief.frequency = 0.15
	_relief.fractal_octaves = 2
	# Le bruit suit le monde entier : deux duchés voisins se rejoignent sous la rivière.
	var dentelle: PackedFloat32Array = _dentelle(Vector2(duche * TerrainDuches.LARGEUR, 0))
	for etage: int in ETAGES.size():
		champs.append(_champ(etage, cases, dentelle))


func hauteur_en(point: Vector2) -> float:
	var proche: Vector2i = Vector2i((point * FINESSE).round()).clamp(Vector2i.ZERO, cotes - Vector2i.ONE)
	return maxf(_hauteur_du_point(proche.y * cotes.x + proche.x), ETAGES[RIVE])


## Distance à l’axe de la rivière la plus proche. Les bords du monde n’en ont pas.
func distance_a_la_riviere(point: Vector2) -> float:
	var ecart: float = INF
	if _duche > 0:
		ecart = absf(point.x - meandre(_duche, point.y))
	if _duche < TerrainDuches.SAISONS.size() - 1:
		ecart = minf(ecart, absf(point.x - TerrainDuches.LARGEUR - meandre(_duche + 1, point.y)))
	return ecart


static func meandre(riviere: int, rangee: float) -> float:
	return 0.24 * sin(rangee * 0.62 + riviere * 2.1)


func _presence(etage: int, lieu: Vector2) -> float:
	var terre: float = _rivage(lieu)
	if etage == RIVE:
		return terre
	var berge: float = distance_a_la_riviere(lieu) - DEMI_RIVIERE + 0.5
	if lieu.y < SAUT and etage <= CRETE + 1:
		berge = 1.0
	terre = minf(terre, clampf(berge, 0, 1))
	if etage == ROUTE:
		return terre
	if etage == PRAIRIE:
		return minf(terre, clampf(TerrainDuches.distance_a_la_route(lieu) * 1.2 + 0.04, 0, 1))
	return minf(terre, clampf(altitude(lieu) - SEUILS[etage - CRETE] + 0.5, 0, 1))


## Le devant et les deux flancs du monde finissent en falaise, jamais en ligne droite.
func _rivage(lieu: Vector2) -> float:
	var monde: float = lieu.x + _duche * TerrainDuches.LARGEUR
	# Droit sous les rivières : l’eau se jette dans le vide d’une seule nappe.
	var houle: float = smoothstep(0.9, 2.6, distance_a_la_riviere(lieu))
	var bord: float = BORD_AVANT + houle * (0.2 * sin(monde * 0.9) + 0.13 * sin(monde * 2.3 + 1.0)) - lieu.y
	if _duche == 0:
		bord = minf(bord, lieu.x - 0.45 - 0.25 * sin(lieu.y * 1.3))
	if _duche == TerrainDuches.SAISONS.size() - 1:
		bord = minf(bord, TerrainDuches.LARGEUR - 0.45 - 0.25 * sin(lieu.y * 1.1) - lieu.x)
	return clampf(bord + 0.5, 0, 1)


## Pente du duché, avant d’être taillée en crêtes.
func altitude(lieu: Vector2) -> float:
	var monde: Vector2 = lieu + Vector2(_duche * TerrainDuches.LARGEUR, 0)
	var relief: float = clampf(_relief.get_noise_2dv(monde) * 1.1 + 0.5, 0, 1)
	var pente: float = PENTES[TerrainDuches.SAISONS[_duche]]
	var haut: float = maxf(0.0, 6.6 - lieu.y) * pente * (0.72 + relief * 0.56)
	# Des buttes sur les côtés, et un contrefort à droite du gardien.
	haut += 1.25 * smoothstep(0.52, 0.66, relief) * smoothstep(10.4, 11.4, lieu.y) * smoothstep(16.6, 15.4, lieu.y)
	haut += 1.5 * smoothstep(10.6, 11.8, lieu.x) * smoothstep(8.0, 6.6, lieu.y)
	haut *= smoothstep(0.35, 1.5, TerrainDuches.distance_a_la_route(lieu)) * smoothstep(0.6, 1.6, _distance_au_gardien(lieu))
	# Près d’une rivière, les deux duchés voisins ont la même altitude.
	var rive: float = smoothstep(0.9, 2.6, distance_a_la_riviere(lieu))
	return lerpf(HAUTEUR_SAUT * smoothstep(SAUT + 0.5, SAUT - 0.5, lieu.y), haut, rive)


## Le gardien se tient sur la prairie, au-dessus de la route.
func _distance_au_gardien(lieu: Vector2) -> float:
	return lieu.distance_to(lieu.clamp(Vector2(6.6, 5.6), Vector2(10.2, 7.4)))
