class_name TerrainHd
extends CouchesTerrain
## Forme du terrain : des couches empilées, du lit de la rivière aux crêtes, chacune
## bornée par un contour naturel. Les cases viennent du serveur et gardent leur hauteur
## exacte ; seul le tracé des talus s'assouplit, toujours du côté de la voie.

## Paysage autour du plateau, en cases : gauche, fond, droite, devant.
const MARGES: Vector4i = Vector4i(8, 12, 8, 7)
const LIT: float = -2.2
const RIVIERE: float = -1.72
const ETAGES: Array[float] = [-1.5, 0.0, CadreHd.HAUTEUR_TERRASSE, 1.7, 2.95, 4.3]
enum { RIVE, VOIE, TERRASSE, CRETE }
const HALTE: float = 4.3
const PROFONDEUR_ALCOVE: int = 4
const LARGEUR_BASSIN: float = 1.15

## Pied de la chute d'eau, hors de la grille, ou infini sans chute.
var chute: Vector2 = Vector2.INF

var _disposition: MapLayoutDto
var _haltes: Dictionary
var _relief: FastNoiseLite = FastNoiseLite.new()


func _init(disposition: MapLayoutDto, haltes: Dictionary, lieu_de_chute: Vector2 = Vector2.INF) -> void:
	etages = ETAGES
	lit = LIT
	_disposition = disposition
	_haltes = haltes
	chute = lieu_de_chute
	origine = -Vector2i(MARGES.x, MARGES.y)
	var cases: Vector2i = disposition.size() + Vector2i(MARGES.x + MARGES.z, MARGES.y + MARGES.w)
	cotes = cases * FINESSE + Vector2i.ONE
	_relief.seed = 7
	_relief.frequency = 0.13
	_relief.fractal_octaves = 2
	var dentelle: PackedFloat32Array = _dentelle()
	for etage: int in ETAGES.size():
		champs.append(_champ(etage, cases, dentelle))


## Hauteur du sol en ce point du monde.
func hauteur_en(lieu: Vector2) -> float:
	var case := Vector2i(lieu.floor())
	if _disposition.contains(case):
		return CadreHd.hauteur_de(case, _disposition)
	var point: Vector2i = Vector2i(((lieu - Vector2(origine)) * FINESSE).round()).clamp(Vector2i.ZERO, cotes - Vector2i.ONE)
	return _hauteur_du_point(point.y * cotes.x + point.x)


func alcove(x: int, z: int) -> bool:
	var bord: int = 0 if x < 0 else _disposition.width - 1
	if absi(x - bord) >= PROFONDEUR_ALCOVE:
		return false
	for entree: Vector2i in _disposition.spawns:
		if entree.x == bord and absi(entree.y - z) <= 1:
			return true
	return _disposition.castle.x == bord and absi(_disposition.castle.y - z) <= 2 and _disposition.is_corridor(Vector2i(bord, z))


func _ampleur(etage: int) -> float:
	return 0.34 if etage in [VOIE, TERRASSE] else 0.9


func _presence(etage: int, lieu: Vector2) -> float:
	match etage:
		RIVE:
			var milieu: float = _disposition.height + 2.3 + 0.3 * sin(lieu.x * 0.42)
			return clampf(absf(lieu.y - milieu) - 1.05 + 0.5, 0, 1)
		VOIE:
			return minf(_devant(lieu), _part(lieu, func(case: Vector2i) -> bool: return not _disposition.is_water(case)))
		TERRASSE:
			var sec: float = _part(lieu, func(case: Vector2i) -> bool:
				return not _disposition.is_water(case) and not _disposition.is_corridor(case) and not _en_alcove(case))
			if lieu.y >= _disposition.height:
				# Sur la falaise du devant, la terrasse et la voie finissent au même contour.
				sec = 1.0
			return minf(minf(_devant(lieu), sec), clampf((lieu - chute).length() - LARGEUR_BASSIN + 0.5, 0, 1))
	return clampf(_altitude(lieu) - [0.0, 2.0, 3.9][etage - CRETE] + 0.5, 0, 1)


func _en_alcove(case: Vector2i) -> bool:
	return not _disposition.contains(case) and alcove(case.x, case.y)


func _devant(lieu: Vector2) -> float:
	return clampf(_disposition.height + 0.32 - lieu.y + SEUIL, 0, 1)


## Part des quatre cases voisines qui répondent au critère.
func _part(lieu: Vector2, critere: Callable) -> float:
	var somme: float = 0.0
	for ecart: Vector2 in [Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(-0.25, 0.25), Vector2(0.25, 0.25)]:
		if critere.call(Vector2i((lieu + ecart).floor())):
			somme += 0.25
	return somme


## Élan des hauteurs hors du plateau : négatif sur les replats, croissant vers le fond.
func _altitude(lieu: Vector2) -> float:
	var largeur: int = _disposition.width
	var flanc: float = maxf(-lieu.x, lieu.x - largeur)
	var fond: float = -lieu.y - 2.35
	var bosse: float = _relief.get_noise_2d(lieu.x, lieu.y)
	var elan: float = fond + bosse * 1.5
	if lieu.y > -1.5 and flanc < 0.4:
		return -1.0
	var retrait: float = HALTE
	if not _haltes.has(Vector2i(-1 if lieu.x < 0 else 1, floori(lieu.y))):
		retrait = 2.5
	elan = maxf(elan, minf(flanc - retrait, 2.5) + bosse * 1.2)
	# Les flancs s'abaissent vers la rivière.
	elan -= 4.0 * smoothstep(_disposition.height - 4.5, _disposition.height - 1.0, lieu.y)
	for decalage: int in [-1, 0, 1, 2]:
		if flanc > 0 and alcove(floori(lieu.x), floori(lieu.y) - decalage):
			return minf(elan, -0.6)
	if chute.is_finite() and absf(lieu.x - chute.x) < 1.6:
		# La paroi de la chute est droite et haute, sans rocher devant son bassin.
		elan = lerpf(elan, clampf((chute.y - 0.72 - lieu.y) * 24.0, -1.0, 2.9), smoothstep(1.6, 1.0, absf(lieu.x - chute.x)))
	return elan


## Masque du lac, d'après le contour réel des berges : un demi sur la rive.
func masque_du_lac() -> ImageTexture:
	var taille: Vector2i = _disposition.size() * FINESSE
	var masque: Image = Image.create_empty(taille.x, taille.y, false, Image.FORMAT_R8)
	var depart: Vector2i = -origine * FINESSE
	for case: Vector2i in _disposition.water_cells:
		for dz: int in range(-FINESSE, 2 * FINESSE):
			for dx: int in range(-FINESSE, 2 * FINESSE):
				var point: Vector2i = case * FINESSE + Vector2i(dx, dz)
				if Rect2i(Vector2i.ZERO, taille).has_point(point):
					var sec: float = maxf(_valeur(TERRASSE, depart + point), _valeur(VOIE, depart + point))
					masque.set_pixelv(point, Color(clampf(0.5 - sec, 0, 1), 0, 0))
	return ImageTexture.create_from_image(masque)


## Contour d'une étendue d'eau bordée par cet étage : un demi sur la rive, un au large.
func rives(etage: int) -> ImageTexture:
	var octets: PackedByteArray = []
	octets.resize(cotes.x * cotes.y)
	for i: int in octets.size():
		octets[i] = clampi(int((0.5 - champs[etage][i]) * 255), 0, 255)
	return ImageTexture.create_from_image(Image.create_from_data(cotes.x, cotes.y, false, Image.FORMAT_R8, octets))
